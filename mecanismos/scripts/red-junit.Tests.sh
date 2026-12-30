#!/bin/sh
# Testes do red-junit.sh: o código de saída vem do JUnit XML, não do comando.
dir=$(cd "$(dirname "$0")" && pwd)
. "$dir/testlib.sh"

r=$(mktemp -d)
# rj <conteúdo do XML ou -> [código do comando]: limpa out/, roda o red-junit com um comando que grava o XML.
rj() {
  rm -rf "$r/out"; mkdir -p "$r/out"
  if [ "$1" = - ]; then
    sh "$dir/red-junit.sh" "$r/out/*.xml" -- sh -c "exit ${2:-0}"
  else
    printf '%s\n' "$1" > "$r/xml"
    sh "$dir/red-junit.sh" "$r/out/*.xml" -- sh -c "cp '$r/xml' '$r/out/TEST-a.xml'; exit ${2:-0}"
  fi
}

tl_espera 1 "junit: failure é RED" rj '<testsuite><testcase name="a"><failure message="x"/></testcase></testsuite>' 1
tl_contem "red-junit: casos 1 failure 1 error 0 -> 1" "junit: resumo na saída"
tl_espera 0 "junit: casos sem falha passam" rj '<testsuite><testcase name="a"/><testcase name="b"></testcase></testsuite>' 1
tl_contem "red-junit: casos 2 failure 0 error 0 -> 0" "junit: o código do comando é ignorado"
tl_espera 126 "junit: sem XML não é evidência" rj - 1
tl_espera 126 "junit: zero casos não é evidência" rj '<testsuite tests="0"></testsuite>' 1
tl_espera 126 "junit: só error (compilação/coleta) não é evidência" rj '<testsuite><testcase name="a"><error message="boom"/></testcase></testsuite>' 1
tl_espera 1 "junit: failure e error juntos é RED" rj '<testsuite><testcase name="a"><failure/></testcase><testcase name="b"><error/></testcase></testsuite>' 1
tl_espera 0 "junit: atributos failures= e errors= não contam como elemento" rj '<testsuite failures="0" errors="0"><testcase name="a"/></testsuite>'
tl_espera 126 "junit: sem -- é uso inválido" sh "$dir/red-junit.sh" "$r/out/*.xml" sh -c 'exit 0'
tl_contem "uso:" "junit: explica o uso"
tl_espera 126 "junit: sem comando é uso inválido" sh "$dir/red-junit.sh" "$r/out/*.xml" --
rm -rf "$r/out"; mkdir -p "$r/out"
printf '<testsuite><testcase name="a"/></testsuite>
' > "$r/x1"
printf '<testsuite><testcase name="b"><failure/></testcase></testsuite>
' > "$r/x2"
tl_espera 1 "junit: soma os arquivos do glob" sh "$dir/red-junit.sh" "$r/out/*.xml" -- sh -c "cp '$r/x1' '$r/out/TEST-1.xml'; cp '$r/x2' '$r/out/TEST-2.xml'"
tl_contem "casos 2 failure 1 error 0 -> 1" "junit: contagem somada"

# rj_error <XML>: como o rj, com --error-red.
rj_error() {
  rm -rf "$r/out"; mkdir -p "$r/out"; printf '%s\n' "$1" > "$r/xml"
  sh "$dir/red-junit.sh" --error-red "$r/out/*.xml" -- cp "$r/xml" "$r/out/TEST-a.xml"
}
# O texto que o teste imprime (CDATA) não é marca: não vira falha, erro nem caso.
tl_espera 0 "CDATA: caso que passou e imprimiu <failure> segue verde" rj '<testsuite><testcase name="a"><system-out><![CDATA[resposta: <failure message="x"/> <error/>
<failure>]]></system-out></testcase></testsuite>'
tl_contem "casos 1 failure 0 error 0 -> 0" "CDATA: nada de dentro é contado"
tl_espera 126 "CDATA: <testcase> impresso não é caso" rj '<testsuite tests="0"><system-out><![CDATA[<testcase name="a"/>]]></system-out></testsuite>'
tl_espera 1 "CDATA: a falha depois do texto impresso conta" rj '<testsuite><testcase name="a"><system-out><![CDATA[a ]] > <failure/> b]]></system-out><failure message="m"/></testcase><testcase name="b"><failure><![CDATA[x <error> y]]></failure></testcase></testsuite>'
tl_contem "casos 2 failure 2 error 0 -> 1" "CDATA: conta só as marcas de fora"
tl_espera 1 "CDATA: --error-red não conta o <error> impresso" rj_error '<testsuite><testcase name="a"><system-out><![CDATA[<error/>]]></system-out><error message="m"/></testcase></testsuite>'
tl_contem "casos 1 failure 0 error 1 -> 1" "CDATA: --error-red conta só o de fora"

latin1() { rm -rf "$r/out"; mkdir -p "$r/out"; printf '<testsuite><testcase name="a\347\343o_um"><failure message="n\343o deu"/></testcase></testsuite>' > "$r/xml"
  sh "$dir/red-junit.sh" "$r/out/*.xml" -- cp "$r/xml" "$r/out/TEST-a.xml"; }
tl_espera 1 "latin-1: relatório que não é UTF-8" latin1
tl_contem "o_um: n" "latin-1: mantém o caso e o motivo"

# Casos que falharam, com a primeira linha do motivo.
tl_espera 1 "motivo: do atributo message" rj '<testsuite><testcase classname="pkg.T" name="a &lt;b&gt;" time="1"><failure message="esperado &quot;1&quot; &amp; 2&#10;  segunda" type="X">pilha</failure></testcase><testcase name="ok"/></testsuite>'
tl_contem 'red-junit: failure pkg.T::a <b>: esperado "1" & 2' "motivo: caso e primeira linha, sem escape"
tl_nao_contem "segunda" "motivo: só a primeira linha"
tl_nao_contem "::ok" "motivo: caso que passa não aparece"
tl_espera 1 "motivo: do texto" rj '<testsuite><testcase name="t"><failure type="X">
  java.lang.AssertionError: faltou
	at x</failure></testcase></testsuite>'
tl_contem "red-junit: failure t: java.lang.AssertionError: faltou" "motivo: sem message, vai a primeira linha do texto"
tl_espera 1 "motivo: do CDATA" rj '<testsuite><testcase name="t"><failure><![CDATA[1 < 2 falhou
at x]]></failure></testcase></testsuite>'
tl_contem "red-junit: failure t: 1 " "motivo: lê o CDATA"
tl_contem "red-junit: failure t: 1 < 2 falhou" "motivo: o < dentro do CDATA não corta"
tl_espera 1 "motivo: marca dentro do CDATA não é caso" rj "<testsuite><testcase name='x' classname='K'><failure message='m1'/><system-out><![CDATA[<failure message=\"falso\"/>
]]></system-out></testcase></testsuite>"
tl_contem "red-junit: failure K::x: m1" "motivo: aspas simples"
tl_nao_contem "failure K::x: falso" "motivo: o texto do CDATA não vira falha na lista"
tl_espera 126 "motivo: erro da suíte" rj '<testsuite><testcase name="ok"/><testcase name="ok2"></testcase><error message="suite caiu"/></testsuite>'
tl_contem "red-junit: error (fora de caso): suite caiu" "motivo: o erro da suíte não leva o nome do último caso"
tl_espera 1 "motivo: ausente" rj '<testsuite><testcase name="t"><failure/></testcase></testsuite>'
tl_contem "red-junit: failure t: sem motivo no relatório" "motivo: ausente, diz"
tl_espera 126 "motivo: só error" rj '<testsuite><testcase name="t"><error message="sem banco"/></testcase></testsuite>'
tl_contem "red-junit: error t: sem banco" "motivo: o error aparece como error"
tl_contem "casos 1 failure 0 error 1 -> 126" "motivo: e não muda o código"

# Auditoria A1: só conta o XML que o comando gravou. No mesmo worktree, o XML de um arquivo anterior (Surefire sem
# clean: um XML por classe) não vira RED do arquivo seguinte.
rm -rf "$r/out"; mkdir -p "$r/out"
printf '<testsuite><testcase name="a"><failure/></testcase></testsuite>
' > "$r/out/TEST-A.xml"
tl_espera 126 "junit: XML anterior ao comando não conta (comando não grava nada)" sh "$dir/red-junit.sh" "$r/out/*.xml" -- true
tl_contem "casos 0 failure 0 error 0 -> 126" "junit: XML anterior fora da contagem"
tl_espera 0 "junit: XML anterior não conta; o novo, verde, decide" sh "$dir/red-junit.sh" "$r/out/*.xml" -- sh -c "cp '$r/x1' '$r/out/TEST-B.xml'"
tl_contem "casos 1 failure 0 error 0 -> 0" "junit: só o XML novo"
printf '<testsuite><testcase name="a"><failure/></testcase></testsuite>
' > "$r/out/TEST-A.xml"
tl_espera 0 "junit: XML reescrito pelo comando conta" sh "$dir/red-junit.sh" "$r/out/*.xml" -- sh -c "cp '$r/x1' '$r/out/TEST-A.xml'"
tl_contem "casos 1 failure 0 error 0 -> 0" "junit: o XML reescrito entra com o conteúdo novo"

# --error-red (Maven Surefire): exceção que não é asserção vira <error> no <testcase>, medido no Surefire 3.5.2
# com JUnit 5.11 e 4.12 (stub que lança, NPE, @BeforeEach e @BeforeAll quebrados: todos <error>, sem <failure>).
sf_stub='<testsuite name="ex.PrecoTest" tests="1" errors="1" failures="0"><testcase name="stubLanca" classname="ex.PrecoTest" time="0.019"><error message="não implementado" type="java.lang.UnsupportedOperationException"><![CDATA[java.lang.UnsupportedOperationException: não implementado]]></error></testcase></testsuite>'
sf_ok='<testsuite name="ex.PrecoTest" tests="1" errors="0" failures="0"><testcase name="ok" classname="ex.PrecoTest" time="0.001"/></testsuite>'
# rje <conteúdo do XML ou ->: como rj, com --error-red.
rje() {
  rm -rf "$r/out"; mkdir -p "$r/out"
  if [ "$1" = - ]; then
    sh "$dir/red-junit.sh" --error-red "$r/out/*.xml" -- sh -c 'exit 1'
  else
    printf '%s\n' "$1" > "$r/xml"
    sh "$dir/red-junit.sh" --error-red "$r/out/*.xml" -- sh -c "cp '$r/xml' '$r/out/TEST-a.xml'; exit 1"
  fi
}
tl_espera 126 "junit: sem --error-red, o <error> do Surefire não é RED" rj "$sf_stub" 1
tl_espera 1 "junit --error-red: <error> do Surefire é RED" rje "$sf_stub"
tl_contem "red-junit: casos 1 failure 0 error 1 -> 1" "junit --error-red: resumo na saída"
tl_espera 1 "junit --error-red: failure continua RED" rje '<testsuite><testcase name="a"><failure/></testcase></testsuite>'
tl_espera 0 "junit --error-red: casos sem falha passam" rje "$sf_ok"
tl_espera 126 "junit --error-red: sem XML não é evidência" rje -
tl_espera 126 "junit --error-red: zero casos não é evidência" rje '<testsuite tests="0"></testsuite>'
tl_espera 126 "junit --error-red: sem -- é uso inválido" sh "$dir/red-junit.sh" --error-red "$r/out/*.xml" true
tl_contem "uso:" "junit --error-red: explica o uso"
tl_espera 126 "junit --error-red: sem comando é uso inválido" sh "$dir/red-junit.sh" --error-red "$r/out/*.xml" --

# --lote: de quem é cada caso. Tabela "<xml>\t<arquivo>" (relatório de cada arquivo) ou "\t<arquivo>" e o XML único no fim.
# Saída, por arquivo: "<casos> <failure> <error> <ambíguo>\t<arquivo>"; a última linha, sem arquivo, é o que não tem dono.
d=$(mktemp -d)
lote() { sh "$dir/red-junit.sh" --lote "$d/tab" "$d/casos." ${1:+"$d/$1"}; }
dono() { tl_espera 0 "$1" lote "${4-u.xml}"; tl_contem "$2$(printf '\t')$3" "$1: $2 $3"; }
printf '\t%s\n' backend/tests/a/test_x.py backend/tests/b/test_x.py backend/tests/b/test_y.py web/src/x.test.ts web/t/c.test.mjs > "$d/tab"
cat > "$d/u.xml" <<'FIM'
<testsuites name="pytest tests"><testsuite name="pytest" failures="1"><testcase classname="tests.a.test_x" name="ok" time="0.1" />
<testcase classname="tests.a.test_x.TestX" name="p[a.b/c]"><failure message="assert 1 == 2&#10; x">self = &lt;x&gt;</failure></testcase>
<testcase classname="tests.b.test_x" name="ok"/></testsuite></testsuites>
FIM
dono "lote pytest: classname dá o módulo" "2 1 0 0" backend/tests/a/test_x.py
tl_contem "1 0 0 0$(printf '\t')backend/tests/b/test_x.py" "lote pytest: homônimo noutra pasta é outro arquivo"
tl_contem "0 0 0 0$(printf '\t')backend/tests/b/test_y.py" "lote pytest: quem não aparece fica com zero"
tl_espera 0 "lote: motivo guardado por arquivo" grep -qF 'red-junit: failure tests.a.test_x.TestX::p[a.b/c]: assert 1 == 2' "$d/casos.1"
tl_espera 0 "lote: sem motivo para quem passou" sh -c "! [ -s '$d/casos.2' ]"
# Erro de coleta: classname vazio, módulo no name.
echo '<testsuite><testcase classname="" name="tests.b.test_y"><error message="collection failure">x</error></testcase></testsuite>' > "$d/u.xml"
dono "lote pytest: erro de coleta tem dono" "1 0 1 0" backend/tests/b/test_y.py
# jest-junit com addFileAttribute: o file decide; o título do describe não é módulo, nem quando tem o nome de outro arquivo.
printf '\t%s\n' web/__tests__/auth.js web/__tests__/login.js > "$d/tab.jest"; cp "$d/tab" "$d/tab.0"; cp "$d/tab.jest" "$d/tab"
cat > "$d/u.xml" <<'FIM'
<testsuites name="jest tests"><testsuite name="auth" failures="1"><testcase classname="auth" name="limite" file="__tests__\login.js"><failure>x</failure></testcase><testcase classname="auth.service" name="b"/></testsuite>
<testsuite name="ok"><testcase classname="ok" name="a" file="__tests__\auth.js"/></testsuite></testsuites>
FIM
dono "lote jest: o file decide, e não o título" "1 1 0 0" web/__tests__/login.js
tl_contem "1 0 0 0$(printf '\t')web/__tests__/auth.js" "lote jest: o título com o nome de outro arquivo não é dono"
cp "$d/tab.0" "$d/tab"
# Pistas que apontam arquivos diferentes (teste herdado no pytest com xunit1: o file é o da classe base): ninguém é dono.
echo '<testsuite><testcase classname="tests.b.test_y.TestY" name="a" file="tests\a\test_x.py"><failure/></testcase></testsuite>' > "$d/u.xml"
dono "lote: pistas que discordam não têm dono" "0 0 0 1" backend/tests/b/test_y.py
tl_contem "0 0 0 1$(printf '\t')backend/tests/a/test_x.py" "lote: pistas que discordam, os dois ambíguos"
# node --test: o file é onde o test() foi escrito, e não o arquivo que rodou. Sem dono.
cat > "$d/u.xml" <<'FIM'
<testsuites><testcase name="um" classname="test" file="C:\tmp\wt\web\t\c.test.mjs"/><testsuite name="g"><testcase name="dois" classname="test" file="C:\tmp\wt\web\t\c.test.mjs"><failure message="1 == 2"/></testcase></testsuite></testsuites>
FIM
dono "lote node: ninguém é dono" "0 0 0 0" web/t/c.test.mjs
tl_contem "2 1 0 0$(printf '\t')" "lote node: os casos ficam sem dono"
# Caminho absoluto de outra ferramenta; caminho de fora do lote que termina igual ao de um arquivo da raiz.
echo '<testsuites><testsuite name="C:\tmp\wt\web\t\c.test.mjs"><testcase classname="g" name="a"><failure/></testcase></testsuite><testsuite name="outro/web/t/c.test.mjs"><testcase classname="g" name="a"/></testsuite></testsuites>' > "$d/u.xml"
dono "lote: caminho absoluto casa, e o de fora do lote não" "1 1 0 0" web/t/c.test.mjs
# O file de fora do lote não deixa o título decidir; suíte aninhada que aponta outro arquivo também não.
echo '<testsuites><testsuite name="x.test.ts"><testcase classname="g" name="a" file="packages/y/z.test.ts"><failure/></testcase></testsuite></testsuites>' > "$d/u.xml"
dono "lote: file de fora do lote, sem dono" "0 0 0 0" web/src/x.test.ts
echo '<testsuites><testsuite name="web/t/c.test.mjs"><testsuite name="x.test.ts"><testcase name="a"><failure/></testcase></testsuite></testsuite></testsuites>' > "$d/u.xml"
dono "lote: suítes que discordam são ambíguas" "0 0 0 1" web/src/x.test.ts
# Caminho relativo à subpasta no nome da suíte e no classname (vitest), e só no nome da suíte.
echo '<testsuites><testsuite name="src/x.test.ts"><testcase classname="src/x.test.ts" name="a &gt; b"/><testcase classname="título" name="c"><failure/></testcase></testsuite></testsuites>' > "$d/u.xml"
dono "lote vitest: caminho na suíte" "2 1 0 0" web/src/x.test.ts
# Depois de fechada, a suíte não é mais dona.
echo '<testsuites><testsuite name="src/x.test.ts"><testcase name="a"/></testsuite><testcase classname="título" name="c"><failure/></testcase></testsuites>' > "$d/u.xml"
dono "lote: suíte fechada não é dona do caso seguinte" "1 0 0 0" web/src/x.test.ts
tl_contem "1 1 0 0$(printf '\t')" "lote: o caso sem dono aparece à parte"
# Falha da suíte, fora de caso, não é do último caso dela.
echo '<testsuite name="pytest"><testcase classname="tests.b.test_y" name="a"/><error message="x"/></testsuite>' > "$d/u.xml"
dono "lote: falha fora de caso não tem dono" "1 0 0 0" backend/tests/b/test_y.py
tl_contem "0 0 1 0$(printf '\t')" "lote: falha fora de caso aparece à parte"
# Só o nome do arquivo, que serve a dois: ninguém é dono, e os dois ficam marcados.
echo '<testsuite name="p"><testcase classname="test_x" name="a"><failure/></testcase></testsuite>' > "$d/u.xml"
dono "lote: nome que serve a dois é ambíguo" "0 0 0 1" backend/tests/a/test_x.py
tl_contem "0 0 0 1$(printf '\t')backend/tests/b/test_x.py" "lote: ambíguo nos dois"
# O texto impresso pelo teste não conta, nem abre suíte.
echo '<testsuite><testcase classname="tests.b.test_y" name="a"><system-out><![CDATA[<failure/><testsuite name="src/x.test.ts"><testcase/>]]></system-out></testcase></testsuite>' > "$d/u.xml"
dono "lote: CDATA não conta" "1 0 0 0" backend/tests/b/test_y.py
# Um relatório por arquivo: tudo o que está nele é do arquivo; as classes aninhadas têm linha própria na tabela.
echo '<testsuite name="com.x.AIT"><testcase classname="com.x.AIT" name="a"/></testsuite>' > "$d/a.xml"
echo '<testsuite><testcase classname="z" name="b"><error type="java.lang.NullPointerException"/></testcase></testsuite>' > "$d/a\$Dentro.xml"
printf '%s\t%s\n' "$d/a.xml" src/AIT.java "$d/a\$Dentro.xml" src/AIT.java "$d/nao-existe.xml" src/BIT.java > "$d/tab"
dono "lote por arquivo: soma as aninhadas" "2 0 1 0" src/AIT.java ""
tl_contem "0 0 0 0$(printf '\t')src/BIT.java" "lote por arquivo: sem relatório, zero"
# O mesmo relatório para dois arquivos não prova nenhum.
printf '%s\t%s\n' "$d/a.xml" src/a/AIT.java "$d/A.xml" src/b/AIT.java > "$d/tab"
dono "lote por arquivo: relatório repetido é ambíguo" "0 0 0 1" src/a/AIT.java ""
rm -rf "$d"
tl_fim

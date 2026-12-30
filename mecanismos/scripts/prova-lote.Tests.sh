#!/bin/sh
# Testes da prova em lote (lib-prova.sh, prova_lotes): no RED, com um relatório por arquivo e com um só para todos; no GREEN, com
# um só (um por arquivo está no verifica-green.Tests.sh). Projeto mínimo; os "testes" são .py rodados pelo sh.
dir=$(cd "$(dirname "$0")" && pwd)
. "$dir/testlib.sh"

t1=agentic/projeto/specs/x/tasks/001-a.md
commita() { git -C "$r" add -A; git -C "$r" commit -q -m "$1"; }
# teste <nome> <0 passa | 1 falha | 2 erro> [linha extra]: app/tests/<nome>.py, com esse resultado enquanto um() não devolve 1.
teste() { printf '# assert_igual\n. ./app/f.sh\n%s\n[ "$(um)" = 1 ] || exit %s\n' "${3-#}" "$2" > "$r/app/tests/$1.py"; }
# prepara <LOTE> <LOTE_RELATORIO> [opção do red-junit]: branch x/001 com a task. O run.sh roda os arquivos e grava um caso por
# arquivo em $1: "-" é um relatório por arquivo (rel/<arquivo>.xml); outro nome, um só, com o módulo a partir de app/.
prepara() {
  r=$(tl_repo); cont=$(mktemp); : > "$cont"
  mkdir -p "$r/agentic/projeto/specs/x/tasks" "$r/app/tests"
  cat > "$r/run.sh" <<'FIM'
x=$1; shift; rc=0; corpo=""
for f in "$@"; do
  m=$(printf '%s' "${f#app/}" | sed 's/\.py$//; s#/#.#g'); sh "$f"; k=$?
  case $k in 0) c="<testcase classname='$m' name='a'/>" ;; 1) c="<testcase classname='$m' name='a'><failure message='motivo de $m'/></testcase>" ;;
    *) c="<testcase classname='$m' name='a'><error message='erro de $m'/></testcase>" ;; esac
  [ $k = 0 ] || rc=1
  if [ "$x" = - ]; then mkdir -p "rel/$(dirname "$f")"; echo "<testsuite>$c</testsuite>" > "rel/$f.xml"; else corpo="$corpo$c"; fi
done
[ "$x" = - ] || echo "<testsuite name='s'>$corpo</testsuite>" > "$x"
exit $rc
FIM
  { printf 'PR_POR="intent"\nDIRS_TESTE="app/tests/"\nMARCADOR_ASSERCAO="assert_igual"\nCMD_TESTE="echo suite >> @CONT@"\n'
    printf 'TESTE_1_PADROES="app/tests/*.py"\nTESTE_1_RC_RED="1"\n'
    printf 'TESTE_1_COMANDO="echo {} >> @CONT@; sh {kit}/red-junit.sh %s o.xml -- sh run.sh o.xml {}"\n' "${3-}"
    printf "TESTE_1_LOTE='echo lote >> @CONT@; %s'\nTESTE_1_LOTE_RELATORIO='%s'\n" "$1" "$2"
  } | sed "s#@CONT@#$cont#g" > "$r/agentic/config"
  printf 'agentic/.estado/\n' > "$r/.gitignore"
  printf 'um() { echo 0; }\n' > "$r/app/f.sh"
  commita base; git -C "$r" checkout -q -b x/001
  printf '# T1\n**Branch:** x/001\n**Base:** main\n\n## Critérios de pronto\n- CA1 (R1): um → test: app/tests/test_a.py::um\n' > "$r/$t1"
  commita "docs: task"
}
vr() { ( cd "$r" && sh "$dir/verifica-red.sh" ) </dev/null; }
vg() { ( cd "$r" && sh "$dir/verifica-green.sh" "$t1" ) </dev/null; }
# rodaram <…>: exatamente isto rodou desde a última chamada, nesta ordem.
rodaram() { rd=$(tr '\n' ' ' < "$cont"); : > "$cont"; [ "$rd" = "$*${1:+ }" ] || { echo "rodaram: $rd"; return 1; }; }
a=app/tests/test_a.py; b=app/tests/test_b.py; c=app/tests/test_c.py
unico="sh run.sh t.xml {arquivos}"; cada="sh run.sh - {arquivos}"

blocos=${1:-"red-unico red-cada red-java green"}
for bloco in $blocos; do case $bloco in
red-unico)
  prepara "$unico" t.xml
  teste test_a 1; teste test_b 1; teste test_c 1; commita "test(red): tres"
  tl_espera 0 "red, um relatório só: os três falham" vr
  tl_contem "falhava ($c) (ok)" "red: diz cada um"
  tl_contem "3 de 3 arquivo(s) provados numa execução" "red: diz quantos o lote provou"
  tl_nao_contem "sozinho" "red: ninguém sobrou"
  tl_espera 0 "red: uma execução só" rodaram lote
  tl_espera 0 "red: a árvore de trabalho fica como estava" sh -c "[ -z \"\$(git -C '$r' status --porcelain)\" ]"
  tl_espera 0 "red: o motivo é o de cada arquivo" sh -c "grep -A1 'test_b.py' '$r/agentic/.estado/red-casos.txt' | grep -q 'motivo de tests.test_b'"
  tl_espera 0 "red: o motivo de um não vai para o outro" sh -c "[ \"\$(grep -c 'motivo de' '$r/agentic/.estado/red-casos.txt')\" -eq 3 ]"
  tl_espera 0 "red: de novo no mesmo commit" vr
  tl_contem "já provado ($c) (ok)" "red: a prova guardada é de cada arquivo"
  tl_espera 0 "red: nada rodou" rodaram
  echo '# retoque' >> "$r/$b"; git -C "$r" add -A; git -C "$r" commit -q --amend --no-edit
  tl_espera 0 "red: retoque num arquivo" vr
  tl_espera 0 "red: um arquivo só não usa o lote" rodaram $b

  # Quem passa, ou dá erro sem falha, roda sozinho, e vale esse resultado.
  prepara "$unico" t.xml
  teste test_a 1; teste test_b 0; teste test_c 1; commita "test(red): tres"
  tl_espera 1 "red: teste que passa bloqueia" vr
  tl_contem "os testes PASSAVAM no RED" "red: diz que passava"
  tl_espera 0 "red: só o que passou roda sozinho" rodaram lote $b
  prepara "$unico" t.xml
  teste test_a 1; teste test_b 2; teste test_c 1; commita "test(red): tres"
  tl_espera 1 "red: erro sem falha não é RED" vr
  tl_contem "nada foi provado no RED" "red: erro sem falha, a mensagem é a de quem roda sozinho"
  tl_espera 0 "red: só o do erro roda sozinho" rodaram lote $b

  # Sem relatório, com relatório velho versionado, ou interrompido: ninguém é provado pelo lote.
  prepara ": {arquivos}" t.xml
  echo "<testsuite><testcase classname='tests.test_a'><failure/></testcase></testsuite>" > "$r/t.xml"
  teste test_a 1; teste test_b 1; commita "test: relatório velho"
  echo '#' >> "$r/$a"; echo '#' >> "$r/$b"; commita "test(red): dois"; git -C "$r" rm -q --cached t.xml
  tl_espera 0 "red: relatório velho não conta" vr
  tl_espera 0 "red: relatório velho, os dois rodam sozinhos" rodaram lote $a $b
  prepara "$unico; cp t.xml o.xml; exit 130" t.xml
  teste test_a 1; teste test_b 1; commita "test(red): dois"
  tl_espera 0 "red: lote interrompido não prova" vr
  tl_espera 0 "red: lote interrompido, os dois rodam sozinhos" rodaram lote $a $b

  # Nome de arquivo que serve a dois: os dois rodam sozinhos.
  prepara "$unico; sed -i \"s/tests[.]x[.]test_a/test_a/; s/tests[.]test_a/test_a/\" t.xml" t.xml
  mkdir "$r/app/tests/x"; teste test_a 1; teste x/test_a 0; teste test_b 1; commita "test(red): homônimos"
  tl_espera 1 "red: homônimo que passa bloqueia" vr
  tl_espera 0 "red: os homônimos rodam sozinhos" rodaram lote $a app/tests/x/test_a.py ;;
red-cada)
  prepara "$cada" 'rel/{}.xml'
  teste test_a 1; teste test_b 0; teste test_c 1; commita "test(red): tres"
  tl_espera 1 "red, um relatório por arquivo: o que passa bloqueia" vr
  tl_contem "falhava ($c) (ok)" "red, por arquivo: os outros são provados no lote"
  tl_espera 0 "red, por arquivo: só o que passou roda sozinho" rodaram lote $b
  tl_espera 0 "red, por arquivo: a árvore de trabalho fica como estava" sh -c "[ -z \"\$(git -C '$r' status --porcelain)\" ]"
  # O primeiro que roda sozinho não acha caso (126), mas o lote já provou outros: não é o ambiente, e os demais rodam.
  prepara "$cada; rm rel/app/tests/test_b.py.xml rel/app/tests/test_c.py.xml" 'rel/{}.xml'
  teste test_a 1; teste test_b 2; teste test_c 1; commita "test(red): tres"
  tl_espera 1 "red, por arquivo: sem relatório roda sozinho" vr
  tl_espera 0 "red, por arquivo: o 126 depois do lote não para os outros" rodaram lote $b $c
  # Lote que não roda nada: o primeiro sozinho mostra o ambiente quebrado, e os outros não rodam.
  prepara ": {arquivos}; exit 127" 'rel/{}.xml'; sed -i 's/sh run.sh o.xml {}/true/' "$r/agentic/config"; commita "chore: executor"
  teste test_a 1; teste test_b 1; teste test_c 1; commita "test(red): tres"
  tl_espera 1 "red, por arquivo: ambiente quebrado bloqueia" vr
  tl_espera 0 "red, por arquivo: ambiente quebrado, só o primeiro roda sozinho" rodaram lote $a ;;
red-java)
  # --error-red no COMANDO: a exceção (<error>) também é falha no lote, como em quem roda sozinho.
  prepara "$cada" 'rel/{}.xml' --error-red
  teste test_a 2; teste test_b 2; commita "test(red): dois"
  tl_espera 0 "red, --error-red: exceção conta" vr
  tl_contem "2 de 2 arquivo(s)" "red, --error-red: os dois pelo lote"
  tl_espera 0 "red, --error-red: ninguém sozinho" rodaram lote
  tl_espera 0 "red, --error-red: guarda o motivo" grep -q 'error tests.test_a::a: erro de tests.test_a' "$r/agentic/.estado/red-casos.txt"
  # A subpasta sai do caminho dentro do lote, como no exemplo do config.padrao.
  prepara ": {arquivos}" t.xml
  sed -i "s#^TESTE_1_LOTE=.*#TESTE_1_LOTE=\"sh -c 'echo lote >> $cont; cd app \&\& for f do shift; set -- \\\\\"\\\\\$@\\\\\" \\\\\"\\\\\${f\\#app/}\\\\\"; done; ls \\\\\"\\\\\$@\\\\\" >> $cont' _ {arquivos}\"#" "$r/agentic/config"; commita "chore: executor"
  teste test_a 1; teste test_b 1; commita "test(red): dois"
  tl_espera 0 "lote com subpasta: passa" vr
  tl_espera 0 "lote com subpasta: tira o prefixo" rodaram lote tests/test_a.py tests/test_b.py $a $b ;;
green)
  prepara "$unico" t.xml
  teste test_a 1; teste test_b 1; teste test_c 1; commita "test(red): tres"
  sed -i 's/echo 0/echo 1/' "$r/app/f.sh"; commita "feat(green): um"
  tl_espera 0 "green, um relatório só: os três passam" vg
  tl_contem "passa ($b) (ok)" "green: diz cada um"
  tl_espera 0 "green: uma execução só" rodaram lote
  echo 'exit 1' >> "$r/$c"; commita "test: quebra c"
  tl_espera 1 "green: quem falha bloqueia" vg
  tl_contem "$c falha" "green: nomeia quem falha"
  tl_contem "já provado ($a) (ok)" "green: o que o lote provou vale pelo conteúdo"
  # A ferramenta parou na primeira falha, e o relatório não traz o que deixou de rodar: ninguém passa por ele.
  prepara "$unico; echo \"<testsuite><testcase classname=\\\"tests.test_a\\\"><failure/></testcase><testcase classname=\\\"tests.test_b\\\"/></testsuite>\" > t.xml; exit 1" t.xml
  teste test_a 1; teste test_b 1; commita "test(red): dois"
  sed -i 's/echo 0/echo 1/' "$r/app/f.sh"; commita "feat(green): um"
  tl_espera 0 "green: uma falha no lote" vg
  tl_espera 0 "green: uma falha no lote, todos rodam sozinhos" rodaram lote $a $b
  # Caminho que sai do worktree, ou com *: o kit apaga o relatório, e não pode apagar o dos outros.
  prepara "$unico" 'rel/*.xml'
  teste test_a 1; teste test_b 1; commita "test(red): dois"
  for x in 'rel/*.xml' '../x.xml' 'rel/../../{classe}.xml' '/tmp/x.xml' 'C:/x.xml'; do
    sed -i "s#^TESTE_1_LOTE_RELATORIO=.*#TESTE_1_LOTE_RELATORIO='$x'#" "$r/agentic/config"
    tl_espera 1 "relatório do lote em $x bloqueia" vr
    tl_contem "TESTE_1_LOTE_RELATORIO inválido" "relatório do lote em $x: diz a chave"
  done
  # Falha que não se sabe de quem é: ninguém passa pelo lote.
  prepara "$unico; echo \"<testsuite><testcase classname=\\\"tests.test_a\\\"/><testcase classname=\\\"tests.test_b\\\"/><testcase classname=\\\"outro\\\"><failure/></testcase></testsuite>\" > t.xml; exit 1" t.xml
  teste test_a 1; teste test_b 1; commita "test(red): dois"
  sed -i 's/echo 0/echo 1/' "$r/app/f.sh"; commita "feat(green): um"
  tl_espera 0 "green: falha sem dono, cada um roda sozinho" vg
  tl_espera 0 "green: falha sem dono, os dois sozinhos" rodaram lote $a $b ;;
esac; done
tl_fim

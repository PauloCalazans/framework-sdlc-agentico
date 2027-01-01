#!/bin/sh
# Testes da prova do agente (PROVA_DA_TASK=agente): o dev prova o RED na própria árvore (verifica-red.sh --da-task), o verify da
# task não roda teste, e o completo prova o RED que faltar; o RED reprovado nele se resolve sem repetir a suíte.
dir=$(cd "$(dirname "$0")" && pwd)
. "$dir/testlib.sh"
unset AGENTIC_VERIFY_SEM_CACHE AGENTIC_RED_SEM_CACHE
blocos="lugar mudou copia erro versionado task citados porTask empilhada config fim corrigido ruim dispensa docs suite invalida stackred passos"
if [ $# -eq 0 ]; then
  saidas=$(mktemp -d); rc=0
  for b in $blocos; do ( sh "$dir/prova-agente.Tests.sh" "$b" > "$saidas/$b" 2>&1; echo $? > "$saidas/$b.rc" ) & done
  wait
  for b in $blocos; do
    echo "-- bloco $b"; cat "$saidas/$b"
    [ "$(cat "$saidas/$b.rc" 2>/dev/null)" = 0 ] || rc=1
  done
  rm -rf "$saidas"; exit $rc
fi

commita() { git -C "$r" add -A; git -C "$r" commit -q -m "$1"; }
v() { ( cd "$r" && sh "$dir/verify.sh" "$@" ) </dev/null; }
red() { ( cd "$r" && sh "$dir/verifica-red.sh" "$@" ) </dev/null; }
# rodaram <…>: exatamente isto rodou desde a última chamada, nesta ordem.
rodaram() { rd=$(tr '\n' ' ' < "$cont"); : > "$cont"; [ "$rd" = "$*${1:+ }" ] || { echo "rodaram: $rd"; return 1; }; }
limpa() { [ -z "$(git -C "$r" status --porcelain)" ]; }
curto() { git -C "$r" rev-parse --short "${1:-HEAD}"; }
t1=agentic/projeto/specs/x/tasks/001-a.md
a=tests/t_a.sh; b=tests/t_b.sh
# prepara [linhas do config]: a branch x/001 com a task e um RED de dois arquivos que falham. $cont diz o que rodou: o preparo,
# cada arquivo (com "aqui" quando é na árvore de trabalho) e a stack.
prepara() {
  r=$(tl_repo); r=$(cd "$r" && pwd); cont=$(mktemp); : > "$cont"
  git -C "$r" config core.hooksPath agentic/mecanismos/githooks
  mkdir -p "$r/tests" "$r/src" "$r/agentic/projeto/specs/x/tasks" "$r/agentic/mecanismos/githooks"; : > "$r/agentic/mecanismos/githooks/.gitkeep"
  { printf 'PR_POR="intent"\nCMD_VERIFY_STACK="sh tests/stack.sh"\nCMD_TESTE="sh tests/stack.sh"\nDIRS_TESTE="tests/"\nMARCADOR_ASSERCAO="confere"\n'
    printf 'TESTE_1_PADROES="tests/t_*"\nTESTE_1_PREPARO="echo preparo >> @C@"\nTESTE_1_COMANDO="sh tests/um.sh {}"\nTESTE_1_RC_RED="1"\n%s\n' "${1:-}"; } | sed "s#@C@#'$cont'#g" > "$r/agentic/config"
  printf 'x=$1; [ "$(git rev-parse --git-dir)" = .git ] && x="aqui:$1"; echo "$x" >> "%s"; sh "$1"; k=$?; [ -n "$MUDA" ] || echo "red-um: casos 1 -> $k"; exit $k\n' "$cont" > "$r/tests/um.sh"
  printf 'echo stack >> "%s"; ! grep -q PROIBIDA src/*.sh || exit 1; for t in tests/t_*.sh; do sh "$t" || exit 1; done\n' "$cont" > "$r/tests/stack.sh"
  printf 'agentic/.estado/\n' > "$r/.gitignore"
  echo 'a() { echo 0; }; b() { echo 0; }' > "$r/src/f.sh"
  commita base; git -C "$r" checkout -q -b x/001
  printf '# T1\n**Status:** pendente\n**Branch:** x/001\n\n## Arquivos\n- src/f.sh\n- tests/*\n\n## Rulings\n- R-1 (RED): t_b é apoio\n\n## Critérios de pronto\n- CA1 (R1): a → test: %s::a\n- CA2 (R1): b → test: %s::b\n' $a $b > "$r/$t1"
  commita "docs: task"
  teste a 1; teste b 2
}
teste() { printf '. ./src/f.sh\nconfere() { [ "$1" = "$2" ]; }\nconfere "$(%s)" %s\n' "$1" "$2" > "$r/tests/t_$1.sh"; }
codigo() { echo 'a() { echo 1; }; b() { echo 2; }' > "$r/src/f.sh"; commita "feat(green): a e b"; }
revisao() { sed -i 's/^\*\*Status:\*\*.*/**Status:** em-revisão/' "$r/$t1"; commita "docs(task): x em revisão"; }

case $1 in
passos)
# Uma task grande anda em passos: um RED e um GREEN por passo, na mesma branch (ciclo.md, "Passos dentro da task").
prepara; mv "$r/$b" "$r/b.guardado"; sed -i "s# → test: $b::b##;s/^## Critérios de pronto/## Passos\n1. a — CA1\n2. b — CA2\n\n&/" "$r/$t1"; commitado=$(cat "$r/b.guardado"); rm "$r/b.guardado"; commita "test(red): passo 1, a"
tl_espera 0 "passo 1: o RED falha, com o CA do passo 2 ainda sem teste" red --da-task
tl_contem "aviso: CA2 ainda sem → test:" "passo 1: diz o que falta"
tl_espera 0 "passo 1: só o teste dele" rodaram aqui:$a
echo 'a() { echo 1; }; b() { echo 0; }' > "$r/src/f.sh"; commita "feat(green): passo 1, a"
tl_espera 0 "passo 1: o rápido do dev passa" v --rapido
tl_espera 1 "passo 1: o revisor não aprova com CA sem teste" v --revisor
tl_contem "CA2 sem → test:" "passo 1: o --revisor nomeia o CA"
tl_espera 1 "passo 1: nem o completo" v
: > "$cont"
printf '%s\n' "$commitado" > "$r/$b"; sed -i "s#^- CA2 (R1): b.*#- CA2 (R1): b → test: $b::b#" "$r/$t1"; commita "test(red): passo 2, b"
tl_espera 0 "passo 2: o RED falha com o código do passo 1 no lugar" red --da-task
tl_contem "já provado ($a) (ok)" "passo 2: a prova do passo 1 continua valendo"
tl_espera 0 "passo 2: só o teste dele, e na própria árvore" rodaram aqui:$b
codigo
tl_espera 0 "passos: o verify da task passa" v --rapido
tl_contem "VERIFY DA TASK: OK" "passos: linha final"
revisao
tl_espera 0 "passos: o completo passa, sem refazer a prova dos REDs" v
tl_espera 0 "passos: só a stack rodou" rodaram stack

# Task com passos é nova: sem anotação nenhuma, não passa por task antiga. Espaço no fim do título não muda nada.
prepara; sed -i "s# → test: .*::[ab]\$##;s/^## Critérios de pronto/## Passos \n1. a — CA1\n2. b — CA2\n\n&/" "$r/$t1"; commita "test(red): a e b"
tl_espera 0 "passos sem anotação: o RED avisa" red --da-task
tl_contem "aviso: CA1 ainda sem → test:" "passos sem anotação: diz qual"
codigo
tl_espera 1 "passos sem anotação: o revisor não aprova" v --revisor
tl_contem "CA1 sem → test:" "passos sem anotação: o --revisor nomeia o CA"
tl_espera 1 "passos sem anotação: nem o completo" v
;;
lugar)
prepara; commita "test(red): a e b"
sed -i 's/^- R-1.*/&\n- R-2 (RED): x/' "$r/$t1" # a Ruling espera o commit do papel
tl_espera 0 "no lugar: o RED falha" red --da-task
tl_contem "falhava ($a) (ok)" "no lugar: diz cada arquivo"
tl_espera 0 "no lugar: sem cópia e sem preparo" rodaram aqui:$a aqui:$b
tl_espera 0 "no lugar: a árvore continua lá, com o que tinha" sh -c "[ -f '$r/$a' ] && [ -d '$r/.git' ] && grep -q R-2 '$r/$t1'"
tl_espera 0 "no lugar: de novo" red --da-task
tl_contem "já provado ($b) (ok)" "no lugar: a prova fica guardada"
tl_espera 0 "no lugar: nada rodou de novo" rodaram
tl_espera 0 "no lugar: casos registrados" grep -q "$a" "$r/agentic/.estado/red-casos.txt"
codigo
tl_espera 0 "no lugar: a conferência de sempre, depois do código, acha a prova" red
tl_espera 0 "no lugar: e não roda nada" rodaram

# Teste que já passa volta ao testes, antes de haver código.
prepara; teste b 0; commita "test(red): a e b"
tl_espera 1 "no lugar: teste que passa bloqueia" red --da-task
tl_contem "PASSAVAM no RED" "no lugar: diz que passava"
tl_nao_contem "RED-dispensado" "no lugar: não oferece a dispensa antes do código"
;;
mudou)
# Quem mexe no código enquanto a prova roda não a leva: o teste falhou com outro código.
prepara; printf '. ./src/f.sh\nsleep 3\nconfere() { [ "$1" = "$2" ]; }\nconfere "$(b)" 0\n' > "$r/$b"; commita "test(red): a e b"
( while ! grep -q "aqui:$b" "$cont"; do sleep 0.2; done; echo 'b() { echo 9; }' >> "$r/src/f.sh" ) &
tl_espera 1 "mudou durante a prova: refeita na cópia, e pega o teste que passava" red --da-task
tl_contem "na cópia isolada, com o preparo" "mudou durante a prova: diz onde refez"
tl_contem "PASSAVAM no RED" "mudou durante a prova: diz que passava"
wait; git -C "$r" checkout -q -- src/f.sh
tl_espera 1 "mudou durante a prova: não ficou guardada" red
tl_contem "PASSAVAM no RED" "mudou durante a prova: o completo ainda pega"
;;
copia)
# Com código em cima, ou com a árvore suja, a prova é na cópia isolada, com o preparo.
prepara; commita "test(red): a e b"; codigo
tl_espera 0 "com código em cima: prova na cópia" red --da-task
tl_espera 0 "com código em cima: preparo e cópia" rodaram preparo $a $b
prepara; commita "test(red): a e b"; echo 'a() { echo 1; }' >> "$r/src/f.sh"
tl_espera 0 "árvore suja: prova na cópia" red --da-task
tl_espera 0 "árvore suja: preparo e cópia" rodaram preparo $a $b
prepara; commita "test(red): a e b"; echo x > "$r/src/novo.sh"
tl_espera 0 "arquivo novo fora do commit: prova na cópia" red --da-task
tl_espera 0 "arquivo novo: preparo e cópia" rodaram preparo $a $b
prepara; commita "test(red): a e b"
tl_espera 0 "sem --da-task, a prova é na cópia, como antes" red
tl_espera 0 "sem --da-task: preparo e cópia" rodaram preparo $a $b
# Ambiente sem preparo: não conclui na própria árvore, e a cópia, com o preparo, decide.
prepara 'TESTE_1_PREPARO="echo preparo >> @C@; echo : > dep.sh"'; sed -i 's/^conf.*{/[ -f dep.sh ] || exit 126\n&/' "$r/$a"; commita "test(red): a e b"
tl_espera 0 "ambiente sem preparo: provado na cópia" red --da-task
tl_espera 0 "ambiente sem preparo: tentou aqui e refez, com o resto" rodaram aqui:$a preparo $a $b
# Comando com RC_RED, mas sem ajuda que separe falha de ambiente.
prepara 'TESTE_1_COMANDO="MUDA=1 sh tests/um.sh {}"'; commita "test(red): a e b"
tl_espera 0 "sem o resumo da ajuda: provado na cópia" red --da-task
tl_espera 0 "sem o resumo da ajuda: um aqui, todos na cópia" rodaram aqui:$a preparo $a $b
# Sem RC_RED, "falhou" e "o ambiente não está pronto" saem iguais: só na cópia, com o preparo.
prepara 'TESTE_1_RC_RED=""'; commita "test(red): a e b"
tl_espera 0 "executor sem RC_RED: prova na cópia" red --da-task
tl_espera 0 "executor sem RC_RED: preparo e cópia" rodaram preparo $a $b
;;
erro)
# Com --error-red, <error> pode ser o teste ou o ambiente: na própria árvore, só vale se não há preparo a rodar.
um='x=$1; [ "$(git rev-parse --git-dir)" = .git ] && x="aqui:$1"; echo "$x" >> "@C@"; [ -f dep.sh ] || { echo "red-junit: error $1::a: banco fora"; echo "red-junit: casos 1 failure 0 error 1 -> 1"; exit 1; }; sh "$1"; k=$?; echo "red-junit: casos 1 -> $k"; exit $k'
escreve_um() { printf '%s\n' "$um" | sed "s#@C@#$cont#" > "$r/tests/um.sh"; }
prepara 'TESTE_1_PREPARO="echo preparo >> @C@; echo : > dep.sh"'; escreve_um; commita "chore: um"; teste a 3; teste b 0; commita "test(red): a e b"
tl_espera 1 "só <error> com preparo: refeito na cópia, e pega o teste que passava" red --da-task
tl_contem "PASSAVAM no RED" "só <error>: diz que passava"
tl_espera 0 "só <error>: um aqui, todos na cópia" rodaram aqui:$a preparo $a $b
prepara 'TESTE_1_PREPARO=""'; escreve_um; commita "chore: um"; teste a 3; teste b 3; commita "test(red): a e b"
tl_espera 0 "só <error> sem preparo: vale aqui" red --da-task
tl_espera 0 "só <error> sem preparo: nada na cópia" rodaram aqui:$a aqui:$b
# No lote, o mesmo: quem tem <failure> fica provado, quem só tem <error> vai para a cópia.
prepara "TESTE_1_LOTE='echo lote >> @C@; sh tests/lote.sh {arquivos}'
TESTE_1_LOTE_RELATORIO='rel/t.xml'
TESTE_1_COMANDO='sh tests/um.sh {} # --error-red'
TESTE_1_PREPARO='echo preparo >> @C@; echo : > dep.sh'"
printf 'mkdir -p rel; c=""; k=failure; for f in "$@"; do c="$c<testcase classname=\\"$f\\" name=\\"a\\"><$k message=\\"m\\"/></testcase>"; k=error; done; echo "<testsuite>$c</testsuite>" > rel/t.xml; exit 1\n' > "$r/tests/lote.sh"
echo rel/ >> "$r/.gitignore"; commita "chore: lote"; teste a 3; teste b 3; commita "test(red): a e b"
tl_espera 0 "lote com um <error>: os dois provados" red --da-task
tl_espera 0 "lote com um <error>: só ele na cópia" rodaram lote preparo $b
;;
versionado)
# O lote apaga o relatório. Na árvore de trabalho, o versionado não pode sumir: cada arquivo roda sozinho.
lote="TESTE_1_LOTE='echo lote >> @C@; sh tests/lote.sh {arquivos}'
TESTE_1_LOTE_RELATORIO='rel/t.xml'"
escreve_lote() {
  printf 'mkdir -p rel; c=""; for f in "$@"; do sh "$f" || c="$c<testcase classname=\\"$f\\" name=\\"a\\"><failure message=\\"m\\"/></testcase>"; done; echo "<testsuite>$c</testsuite>" > rel/t.xml; exit 1\n' > "$r/tests/lote.sh"
}
prepara "$lote"; escreve_lote; echo rel/ >> "$r/.gitignore"; commita "chore: lote"; teste a 3; teste b 3; commita "test(red): a e b"
tl_espera 0 "lote no lugar: os dois falham" red --da-task
tl_espera 0 "lote no lugar: uma execução" rodaram lote
tl_espera 0 "lote no lugar: a árvore fica limpa" limpa
prepara "$lote"; escreve_lote; mkdir -p "$r/rel"; echo '<testsuite/>' > "$r/rel/t.xml"; commita "chore: lote"; teste a 3; teste b 3; commita "test(red): a e b"
tl_espera 0 "relatório versionado: os dois falham" red --da-task
tl_espera 0 "relatório versionado: sem lote" rodaram aqui:$a aqui:$b
tl_espera 0 "relatório versionado: não foi apagado" limpa
;;
task)
prepara; commita "test(red): a e b"; codigo
for n in --rapido --revisor; do
  tl_espera 0 "task sem prova guardada: verify $n passa" v $n
  tl_contem "VERIFY DA TASK: OK (testes não rodados: vale a rodada do dev; 2 arquivo(s) do RED sem prova guardada)" "verify $n: a última linha diz o que falta"
  tl_contem "sem prova guardada ($a)" "verify $n: diz o arquivo"
  tl_nao_contem "== green" "verify $n: sem a etapa green"
done
tl_espera 0 "verify da task: nenhum teste rodou" rodaram
red >/dev/null 2>&1; : > "$cont"
tl_espera 0 "task com a prova guardada" v --rapido
tl_contem "0 arquivo(s) do RED sem prova guardada" "task com a prova guardada: nada falta"
# O que não roda teste continua bloqueando.
echo x > "$r/fora.txt"; commita "feat: fora do escopo"
tl_espera 1 "verify da task: escopo bloqueia" v --rapido
tl_contem "VERIFY DA TASK: FALHOU em: escopo" "verify da task: diz a etapa"
git -C "$r" reset -q --hard HEAD~1; sed -i '/^confere "/d' "$r/$a"; commita "feat: tira a asserção"
tl_espera 1 "verify da task: asserção removida bloqueia" v --revisor
tl_contem "FALHOU em: red" "verify da task: asserção removida, na etapa red"
;;
citados)
prepara; commita "test(red): a e b"; codigo
echo x >> "$r/src/f.sh"
tl_espera 1 "mudança por commitar bloqueia a task" v --rapido
tl_contem "FALHOU em: testes-citados" "mudança por commitar: diz a etapa"
git -C "$r" checkout -q -- src/f.sh
sed -i 's/^- CA2.*/&\n- Não regressão: x → test (existente): sem nome/' "$r/$t1"; commita "docs(task): x"
tl_espera 1 "citação que não dá para ler bloqueia a task" v --rapido
sed -i 's/existente): sem nome/existente): tests\/t_sumiu.sh::x/' "$r/$t1"; commita "docs(task): y"
tl_espera 1 "teste citado que não existe bloqueia a task" v --revisor
tl_contem "tests/t_sumiu.sh, citado em $t1, não existe em HEAD" "teste citado que não existe: diz qual"
tl_espera 0 "citados: nenhum teste rodou" rodaram
;;
empilhada)
# A **Base:** já integrada, com a branch apagada: a principal vale no lugar dela.
prepara 'PR_POR="task"'; sed -i 's/^\*\*Branch:\*\*.*/&\n**Base:** x\/000/' "$r/$t1"; commita "test(red): a e b"
tl_espera 0 "base integrada e apagada: prova o RED" red --da-task
tl_espera 0 "base integrada e apagada: no lugar" rodaram aqui:$a aqui:$b
;;
porTask)
# Com um PR por task também: nem a stack nem o rápido rodam; o completo, antes do PR, roda.
prepara 'PR_POR="task"
CMD_VERIFY_RAPIDO="echo rapido >> @C@"'; commita "test(red): a e b"; codigo
tl_espera 0 "PR por task: --rapido" v --rapido
tl_contem "VERIFY DA TASK: OK (testes não rodados" "PR por task: a mesma linha"
tl_espera 0 "PR por task: --revisor" v --revisor
tl_espera 0 "PR por task: nada rodou" rodaram
tl_espera 0 "PR por task: o completo prova o RED e roda a stack" v
tl_espera 0 "PR por task: o que o completo rodou" rodaram preparo $a $b stack
# Trilha rápida: branch sem task fica como era.
git -C "$r" checkout -q main; git -C "$r" checkout -q -b chore/y
tl_espera 0 "sem task: o rápido de sempre" v --rapido
tl_contem "VERIFY RÁPIDO: OK" "sem task: a linha de sempre"
tl_espera 0 "sem task: o comando rápido rodou" rodaram rapido
;;
config)
prepara 'PROVA_DA_TASK="script"'; commita "test(red): a e b"; codigo
tl_espera 0 "script: a prova da task roda os testes" v --rapido
tl_contem "== green" "script: com a etapa green"
tl_contem "VERIFY DA TASK: OK" "script: linha final"
tl_nao_contem "vale a rodada do dev" "script: não cita o dev"
prepara 'PROVA_DA_TASK="agent"'; commita "test(red): a e b"
tl_espera 1 "valor inválido bloqueia" v --rapido
tl_contem "PROVA_DA_TASK inválido: 'agent' (aceitos: agente, script)" "valor inválido: diz os aceitos"
;;
fim)
prepara; commita "test(red): a e b"; red --da-task >/dev/null 2>&1; codigo; revisao; : > "$cont"
tl_espera 0 "fim: completo com o RED já provado" v
tl_contem "já provado ($a) (ok)" "fim: aproveita a prova do dev"
tl_espera 0 "fim: só a stack rodou" rodaram stack
# Sem a prova do dev, o completo prova; o teste que não falhava bloqueia, e a stack roda assim mesmo.
prepara; teste b 0; commita "test(red): a e b"; echo 'a() { echo 1; }; b() { echo 0; }' > "$r/src/f.sh"; commita "feat(green): a"; revisao
tl_espera 1 "fim: teste que não falhava antes do código bloqueia" v
tl_contem "VERIFY: FALHOU em: red" "fim: só o red"
tl_contem "RED-dispensado: $b em $(curto HEAD~2) (<ref>)" "fim: diz a dispensa"
tl_contem "RED-corrigido: $b em $(curto HEAD~2)." "fim: diz a correção"
tl_espera 0 "fim: a stack rodou" sh -c "grep -qx stack '$cont'"
;;
corrigido)
# O teste do RED passava. Corrigido num commit test:, a versão nova roda sobre o commit RED e falha ali.
prepara; printf '. ./src/f.sh\nconfere() { :; }\nconfere "$(b)" 2\n' > "$r/$b"; commita "test(red): a e b"; codigo; revisao
tl_espera 1 "corrigido: o completo bloqueia no red" v
tl_contem "VERIFY: FALHOU em: red" "corrigido: só o red"
sred=$(curto HEAD~2)
teste b 2; commita "test: b confere de verdade

RED-corrigido: $b em $sred"; echo "- Correção da série: b não provava → test (existente): $b::b" >> "$r/$t1"; commita "docs(task): correção"; : > "$cont"
tl_espera 0 "corrigido: a correção fecha a série" v --revisor
tl_contem "falhava na versão corrigida ($b) (ok)" "corrigido: provado sobre o commit RED"
tl_contem "VERIFY DA SÉRIE: OK" "corrigido: linha da série"
tl_espera 0 "corrigido: a suíte não se repete" sh -c "! grep -qx stack '$cont'"
: > "$cont"
tl_espera 0 "corrigido: de novo" v --revisor
tl_contem "já provado ($b) (ok), na versão corrigida" "corrigido: a prova fica guardada"
tl_espera 0 "corrigido: nada rodou de novo" rodaram
# Mudou o teste outra vez: a prova da versão anterior não vale para ele.
echo '# retoque' >> "$r/$b"; commita "test: b, retoque"
tl_espera 0 "corrigido: retoque prova de novo" red
tl_contem "falhava na versão corrigida ($b) (ok)" "corrigido: a versão nova é a que roda"
# Passo seguinte na mesma branch: outro RED acrescenta um caso ao arquivo já corrigido. Vale a versão de antes dele.
passo2() { printf '%s || exit 1\nconfere "$(c)" 3\n' "$(cat "$r/$b")" > "$r/$b"; commita "test(red): passo 2"
  echo 'a() { echo 1; }; b() { echo 2; }; c() { echo 3; }' > "$r/src/f.sh"; commita "feat(green): passo 2"; }
corrige() { printf '. ./src/f.sh\nconfere() { :; }\nconfere "$(b)" 2\n' > "$r/$b"; commita "test(red): a e b"; x=$(curto); codigo
  [ -n "$1" ] && teste b 2 || echo '# x' >> "$r/$b"; commita "test: b

RED-corrigido: $b em $x"; }
prepara; corrige sim
tl_espera 0 "corrigido, passos: antes do passo 2" red
passo2; : > "$cont"
tl_espera 0 "corrigido, passos: o RED do passo 2 não derruba a correção do passo 1" red
tl_contem "já provado ($b) (ok), na versão corrigida" "corrigido, passos: a prova guardada continua valendo"
tl_espera 0 "corrigido, passos: sem a prova guardada" env AGENTIC_RED_SEM_CACHE=1 sh -c "cd '$r' && sh '$dir/verifica-red.sh' </dev/null"
tl_contem "falhava na versão corrigida ($b) (ok)" "corrigido, passos: roda a versão de antes do passo 2"
# A correção que não corrige continua reprovada: a falha do caso do passo 2 não a salva.
prepara; corrige ""; printf '. ./src/f.sh\nconfere() { [ "$1" = "$2" ]; }\nconfere "$(c)" 3\n' > "$r/$b"; commita "test(red): passo 2"
echo 'a() { echo 1; }; b() { echo 2; }; c() { echo 3; }' > "$r/src/f.sh"; commita "feat(green): passo 2"
tl_espera 1 "corrigido, passos: correção ruim não passa pelo caso do passo 2" red
tl_contem "a versão corrigida de $b também não falhou como RED" "corrigido, passos: correção ruim, diz"
;;
ruim)
passa() { printf '. ./src/f.sh\nconfere() { :; }\nconfere "$(b)" 2\n' > "$r/$b"; }
# A versão corrigida também passa no commit RED.
corr() { commita "test: b

RED-corrigido: $b em $1"; }
prepara; passa; commita "test(red): a e b"; x=$(curto); codigo; echo '# x' >> "$r/$b"; corr $x
tl_espera 1 "correção que não falha no RED bloqueia" red
tl_contem "a versão corrigida de $b também não falhou como RED" "correção ruim: diz"
tl_contem "PASSAVAM no RED" "correção ruim: a mensagem do original continua"
# Um RED posterior mudou o mesmo arquivo: a falha seria dos casos dele.
prepara; passa; commita "test(red): a e b"; x=$(curto); teste b 2; commita "test(red): b de novo"; codigo; echo '# x' >> "$r/$b"; corr $x
tl_espera 1 "outro RED no mesmo arquivo: a versão corrigida não vale" red
tl_nao_contem "versão corrigida" "outro RED: nem roda"
# Quem mudou foi o dev, num commit de código.
prepara; passa; commita "test(red): a e b"; x=$(curto); teste b 2; codigo; echo '# x' >> "$r/$b"; corr $x
tl_espera 1 "teste mudado em commit de código não é correção" red
tl_nao_contem "versão corrigida" "commit de código: nem roda"
# Sem declarar, ou sem RC_RED, a falha da versão nova não diz que é a correção.
prepara; passa; commita "test(red): a e b"; codigo; teste b 2; commita "test: b"
tl_espera 1 "correção sem o trailer não vale" red
tl_nao_contem "versão corrigida" "sem o trailer: nem roda"
prepara 'TESTE_1_RC_RED=""'; passa; commita "test(red): a e b"; x=$(curto); codigo; echo '. ./tests/apoio.sh || exit 1' >> "$r/$b"; corr $x
tl_espera 1 "sem RC_RED, a correção não vale" red
tl_nao_contem "RED-corrigido:" "sem RC_RED: só oferece a dispensa"
prepara 'TESTE_1_COMANDO="MUDA=1 sh tests/um.sh {}"'; passa; commita "test(red): a e b"; x=$(curto); codigo; echo '. ./tests/apoio.sh || exit 1' >> "$r/$b"; corr $x
tl_espera 1 "correção que falha por arquivo ausente, sem o resumo da ajuda, não vale" red
tl_contem "falhou, mas o comando não imprime o resumo da ajuda" "correção por arquivo ausente: diz"
tl_nao_contem "com o trailer RED-corrigido:" "correção sem o resumo: só oferece a dispensa"
;;
dispensa)
prepara; teste b 0; commita "test(red): a e b"; echo 'a() { echo 1; }; b() { echo 0; }' > "$r/src/f.sh"; commita "feat(green): a"; revisao
tl_espera 1 "dispensa: o completo bloqueia no red" v
git -C "$r" commit -q --allow-empty -m "docs(task): dispensa

RED-dispensado: $b em $(curto HEAD~2) (R-1)"; : > "$cont"
tl_espera 0 "dispensa: fecha a série sem repetir a suíte" v --revisor
tl_contem "dispensado ($b) por R-1" "dispensa: diz o arquivo e a referência"
tl_contem "== RED dispensado de prova (vai no PR)" "dispensa: repetida no fim, para o PR"
tl_contem "VERIFY DA SÉRIE: OK (completo em $(curto HEAD~1), vermelho só no red; RED conferido agora; suíte não repetida)" "dispensa: linha da série"
tl_espera 0 "dispensa: a stack não rodou" sh -c "! grep -qx stack '$cont'"
tl_espera 0 "dispensa: completo, pedido depois" v
tl_espera 0 "dispensa: completo reaproveitado" v
tl_contem "já provado nesta árvore" "dispensa: nenhuma etapa rodou"
tl_contem "== RED dispensado de prova (vai no PR)" "dispensa: o completo reaproveitado também a mostra"
;;
docs)
# Só o red falhou, mas docs/ mudou depois, ou há mudança por commitar: a stack não está provada.
prepara; teste b 0; commita "test(red): a e b"; x=$(curto); echo 'a() { echo 1; }; b() { echo 0; }' > "$r/src/f.sh"; commita "feat(green): a"; revisao; v >/dev/null 2>&1
git -C "$r" commit -q --allow-empty -m "docs(task): dispensa

RED-dispensado: $b em $x (R-1)"
echo '# y' >> "$r/src/f.sh"
tl_espera 0 "por commitar: a conferência passa" v --revisor
tl_contem "falta o completo: há mudança por commitar" "por commitar: não fecha a série"
git -C "$r" checkout -q -- src/f.sh; mkdir -p "$r/docs"; echo x > "$r/docs/x.md"; sed -i 's/^- tests\/\*/&\n- docs\/x.md/' "$r/$t1"; commita "docs: x"
tl_espera 0 "docs mudou: a conferência passa" v --revisor
tl_contem "falta o completo: docs/ mudou" "docs mudou: não fecha a série"
echo '# z' >> "$r/$a"; echo "- Correção da série: x → test (existente): $a::a" >> "$r/$t1"; commita "test: a"
tl_espera 0 "docs e teste mudaram: a conferência passa" v --revisor
tl_contem "falta o completo: docs/ mudou" "docs e teste mudaram: não fecha a série"
;;
suite)
# Sem executor: a prova é pela suíte, e a dispensa é por arquivo.
prepara 'TESTE_1_PADROES=""'; echo 'exit 0' > "$r/tests/stack.sh"; commita "test(red): a e b"; x=$(curto); codigo
tl_espera 1 "suíte: RED que passava bloqueia" red
tl_contem "RED-dispensado: <arquivo> em $x (<ref>), um por arquivo" "suíte: a dispensa é por arquivo"
git -C "$r" commit -q --allow-empty -m "docs: x

RED-dispensado: $a em $x (R-1)"
tl_espera 1 "suíte: dispensa de um só não basta" red
git -C "$r" commit -q --allow-empty -m "docs: x

RED-dispensado: $b em $x (R-1)"
tl_espera 0 "suíte: todos dispensados" red
;;
invalida)
prepara; teste b 0; commita "test(red): a e b"; red1=$(curto); echo 'a() { echo 1; }; b() { echo 0; }' > "$r/src/f.sh"; commita "feat(green): a"
for x in "$b em $red1 (R-9)|R-9 não foi registrada" "$b em $red1 (porque sim)|referência não é" "$b (R-1)|use <arquivo> em <sha> (<ref>)" "$b em abcdef1 (R-1)|inexistente" "$b em HEAD~1 (R-1)|use o sha do RED" "tests/outro.sh em $red1 (R-1)|não é tocado pelo RED"; do
  git -C "$r" commit -q --allow-empty -m "docs: x

RED-dispensado: ${x%%|*}"
  tl_espera 1 "dispensa inválida (${x##*|}) não vale" red
  tl_contem "${x##*|}" "dispensa inválida: diz por quê (${x##*|})"
done
;;
stackred)
# Vermelho em red e stack: a correção dos dois fecha a série.
prepara; printf '. ./src/f.sh\nconfere() { :; }\nconfere "$(b)" 2\n' > "$r/$b"; commita "test(red): a e b"; codigo; echo '# PROIBIDA' >> "$r/src/f.sh"; commita "refactor: x"; revisao
tl_espera 1 "red e stack: o completo falha nos dois" v
tl_contem "VERIFY: FALHOU em: red stack" "red e stack: diz as duas"
sred=$(curto HEAD~3)
teste b 2; commita "test: b confere de verdade

RED-corrigido: $b em $sred"
tl_espera 0 "red e stack: sem a linha da correção, falta o completo" v --revisor
tl_contem "falta o completo:" "red e stack: diz que falta"
tl_contem "sem prova guardada ($b)" "red e stack: não roda o RED que o completo vai rodar"
sed -i '/PROIBIDA/d' "$r/src/f.sh"; echo "- Correção da série: palavra → test (existente): $a::a" >> "$r/$t1"; commita "fix: palavra"
tl_espera 0 "red e stack: corrigidos, fecha a série" v --revisor
tl_contem "vermelho só em red e stack; correção provada" "red e stack: linha da série"
;;
*) echo "bloco desconhecido: $1"; exit 2 ;;
esac
tl_fim

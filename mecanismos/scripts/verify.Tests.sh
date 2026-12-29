#!/bin/sh
# Testes do verify.sh do projeto.
dir=$(cd "$(dirname "$0")" && pwd)
. "$dir/testlib.sh"

# Os cenários de etapa repetem o verify na mesma árvore; sem isto, a prova do completo os responderia.
# A seção "Prova do completo", no fim, liga a prova de novo.
AGENTIC_VERIFY_SEM_CACHE=1; export AGENTIC_VERIFY_SEM_CACHE

# Instância com os githooks ligados, como o instalar.sh deixa (a etapa hooks exige).
repo() {
  rr=$(tl_repo); git -C "$rr" config core.hooksPath agentic/mecanismos/githooks
  # a pasta dos githooks existe na árvore (etapa hooks), já no commit inicial
  mkdir -p "$rr/agentic/mecanismos/githooks"; : > "$rr/agentic/mecanismos/githooks/.gitkeep"
  git -C "$rr" add -A; git -C "$rr" commit -q --amend --no-edit
  printf '%s\n' "$rr"
}

prepara() {
  r=$(repo)
  mkdir -p "$r/agentic/.estado" "$r/tests" "$r/sub/dir" "$r/agentic/projeto/specs/x/tasks"
  printf 'PROVA_DA_TASK="script"\nCMD_VERIFY_STACK="sh tests/stack.sh"\nCMD_TESTE="sh tests/stack.sh"\nDIRS_TESTE="tests/"\n' > "$r/agentic/config"
  echo 'exit 0' > "$r/tests/stack.sh"
  printf '# T\n**Status:** em-andamento\n**Branch:** x/001\n\n## Arquivos\n- tests/*\n' > "$r/agentic/projeto/specs/x/tasks/001-t.md"
  git -C "$r" add -A; git -C "$r" commit -q -m "base"
  git -C "$r" checkout -q -b x/001
  printf '%s\n' "$r"
}

r=$(prepara)
tl_espera 0 "passa quando a stack passa e o escopo é respeitado" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "VERIFY: OK" "resumo de sucesso"
tl_contem "escopo: OK" "encontrou a task pela branch"

tl_espera 0 "funciona chamado de um subdiretório" sh -c "cd '$r/sub/dir' && sh '$dir/verify.sh'"

echo 'exit 1' > "$r/tests/stack.sh"
tl_espera 1 "falha quando a stack falha" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "VERIFY: FALHOU em: stack" "nomeia a etapa que falhou"
echo 'exit 0' > "$r/tests/stack.sh"

# etapa decisões (trilha rápida, sem task): referência a decisão inexistente derruba o verify
r2=$(repo); mkdir -p "$r2/agentic/projeto" "$r2/tests"
printf 'PROVA_DA_TASK="script"\nCMD_VERIFY_STACK="sh tests/stack.sh"\n' > "$r2/agentic/config"; echo 'exit 0' > "$r2/tests/stack.sh"
printf '# Decisões\n\n### D1 — t\n' > "$r2/agentic/projeto/decisoes.md"
git -C "$r2" add -A; git -C "$r2" commit -q -m "base"; git -C "$r2" checkout -q -b chore/d
printf 'Ver D2.\n' > "$r2/agentic/projeto/nota.md"; git -C "$r2" add -A; git -C "$r2" commit -q -m "nota"
tl_espera 1 "falha quando há referência a decisão inexistente" sh -c "cd '$r2' && sh '$dir/verify.sh'"
tl_contem "VERIFY: FALHOU em: decisoes" "nomeia a etapa decisoes"

# etapa hooks: clone sem core.hooksPath (outra máquina, agente de nuvem) tem os githooks desligados
git -C "$r" config --unset core.hooksPath
tl_espera 1 "falha quando os githooks estão desligados no clone" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "VERIFY: FALHOU em: hooks" "nomeia a etapa hooks"
tl_contem "git config core.hooksPath agentic/mecanismos/githooks" "mostra o comando que liga os githooks"
git -C "$r" config core.hooksPath .outro
tl_espera 1 "falha quando core.hooksPath aponta para outro lugar" sh -c "cd '$r' && sh '$dir/verify.sh'"
git -C "$r" config core.hooksPath agentic/mecanismos/githooks

# Produto que impõe o próprio nome de branch (ex.: copilot/…): a task vem por --task e o escopo vale.
git -C "$r" checkout -q -b copilot/tarefa-qualquer
tl_espera 0 "branch sem task associada: escopo pulado com aviso" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "aviso: nenhuma task com **Branch:** copilot/tarefa-qualquer" "avisa que o escopo não foi verificado"
tl_espera 0 "com --task, o escopo é verificado em qualquer branch" sh -c "cd '$r' && sh '$dir/verify.sh' --task agentic/projeto/specs/x/tasks/001-t.md"
tl_contem "escopo: OK" "--task: escopo verificado"
echo z > "$r/fora.txt"
tl_espera 1 "com --task, arquivo fora do escopo é bloqueado" sh -c "cd '$r' && sh '$dir/verify.sh' --task agentic/projeto/specs/x/tasks/001-t.md"
rm "$r/fora.txt"
git -C "$r" checkout -q x/001

# Clone novo de CI ou de agente de nuvem: só existe origin/main, sem a principal local.
c=$(mktemp -d); git clone -q "$r" "$c"; git -C "$c" checkout -q x/001; git -C "$c" branch -q -D main
git -C "$c" config core.hooksPath agentic/mecanismos/githooks
tl_espera 0 "clone sem a principal local: usa origin/main como base" sh -c "cd '$c' && sh '$dir/verify.sh'"
tl_contem "escopo: OK" "clone sem a principal local: escopo verificado contra origin/main"

echo z > "$r/fora.txt"
tl_espera 1 "falha quando o escopo é violado" sh -c "cd '$r' && sh '$dir/verify.sh'"
rm "$r/fora.txt"

mkdir "$r/agentic/.estado/verify.lock"; echo $$ > "$r/agentic/.estado/verify.lock/pid"
tl_espera 3 "recusa rodar com outro verify vivo" sh -c "cd '$r' && sh '$dir/verify.sh'"
echo 999999 > "$r/agentic/.estado/verify.lock/pid"
tl_espera 0 "recupera lock abandonado" sh -c "cd '$r' && sh '$dir/verify.sh'"

git -C "$r" checkout -q main
tl_espera 0 "na branch principal, sem task: pula escopo (trilha rápida)" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "pulado" "declara a etapa pulada"
tl_contem "aviso: nenhuma task com **Branch:** main" "avisa que o escopo não foi verificado (há tasks)"

# Trilha enxuta: o documento único (template real) é achado pela **Branch:** e o escopo vale.
r=$(repo)
mkdir -p "$r/agentic/.estado" "$r/tests" "$r/src" "$r/agentic/projeto/specs/desc/tasks"
printf 'PROVA_DA_TASK="script"\nCMD_VERIFY_STACK="sh tests/stack.sh"\nCMD_TESTE="sh tests/stack.sh"\nDIRS_TESTE="tests/"\n' > "$r/agentic/config"
echo 'exit 0' > "$r/tests/stack.sh"
sed -e 's|<nome>/001-<nome>|desc/001-desc|' -e 's|<caminho/exato>|src/desc.txt|' -e 's|<diretorio/\*>|tests/*|' \
  "$dir/../../core/templates/mudanca.md" > "$r/agentic/projeto/specs/desc/tasks/001-desc.md"
git -C "$r" add -A; git -C "$r" commit -q -m "base"
git -C "$r" checkout -q -b desc/001-desc
echo a > "$r/src/desc.txt"
tl_espera 0 "trilha enxuta: acha o documento pela Branch e respeita o escopo" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "escopo: OK (agentic/projeto/specs/desc/tasks/001-desc.md)" "trilha enxuta: escopo verificado pelo documento único"
echo z > "$r/fora.txt"
tl_espera 1 "trilha enxuta: arquivo fora de ## Arquivos é bloqueado" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "fora.txt" "trilha enxuta: nomeia o arquivo fora do escopo"
rm "$r/fora.txt"
git -C "$r" checkout -q -b desc/002-sem-doc main
tl_espera 0 "trilha enxuta: documento ausente da branch não quebra o verify" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "aviso: nenhuma task com **Branch:** desc/002-sem-doc" "trilha enxuta: sem documento na branch, avisa que o escopo não foi verificado"

r=$(tl_repo)
tl_espera 1 "falha se CMD_VERIFY_STACK não está configurado" sh -c "cd '$r' && sh '$dir/verify.sh'"

# Branches empilhadas: a task declara **Base:** com a branch da task anterior ainda não integrada.
r=$(prepara)
printf 'a\n' > "$r/tests/a.txt"
printf '# T2\n**Status:** em-andamento\n**Branch:** x/002\n**Base:** x/001\n\n## Arquivos\n- src/*\n' > "$r/agentic/projeto/specs/x/tasks/002-t.md"
git -C "$r" add -A; git -C "$r" commit -q -m "task 1"
git -C "$r" checkout -q -b x/002
mkdir -p "$r/src"; printf 'b\n' > "$r/src/b.txt"; git -C "$r" add -A; git -C "$r" commit -q -m "task 2"
tl_espera 0 "branch empilhada: escopo comparado com a ponta da **Base:**" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "escopo: OK" "empilhada: escopo verificado"
tl_contem "base: x/001 (branch empilhada" "declara a base empilhada"
sed -i.bak '/^\*\*Base:\*\*/d' "$r/agentic/projeto/specs/x/tasks/002-t.md"; rm -f "$r/agentic/projeto/specs/x/tasks/002-t.md.bak"
tl_espera 1 "empilhada sem **Base:**: arquivos da task anterior ficam fora do escopo" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "tests/a.txt" "aponta o arquivo da task anterior"
git -C "$r" checkout -q -- agentic/projeto/specs/x/tasks/002-t.md
git -C "$r" checkout -q main; git -C "$r" merge -q --no-ff x/001 -m "integra x/001" >/dev/null 2>&1; git -C "$r" checkout -q x/002
tl_espera 0 "**Base:** já integrada: volta a comparar com a principal" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "já integrada ou ausente" "declara a volta à principal"
git -C "$r" branch -q -d x/001
tl_espera 0 "**Base:** removida depois da integração: compara com a principal" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "escopo: OK" "base removida: escopo verificado"

# PR por intent (PR_POR=intent): a série é conferida contra a principal, pelos arquivos de task, sem depender da ref
# da branch anterior (o mesmo resultado local e na CI).
prepara_intent() {
  r=$(prepara)
  git -C "$r" checkout -q main
  printf '%s\n' "${1:-PR_POR=\"intent\"}" >> "$r/agentic/config"
  printf '# T2\n**Status:** pendente\n**Branch:** x/002\n**Base:** x/001\n\n## Arquivos\n- src/*\n' > "$r/agentic/projeto/specs/x/tasks/002-t.md"
  git -C "$r" add -A; git -C "$r" commit -q -m "config e tasks"
  git -C "$r" branch -q -f x/001 main; git -C "$r" checkout -q x/001
  printf 'a\n' > "$r/tests/a.txt"; git -C "$r" add -A; git -C "$r" commit -q -m "task 1"
  git -C "$r" checkout -q -b x/002
  mkdir -p "$r/src"; printf 'b\n' > "$r/src/b.txt"; git -C "$r" add -A; git -C "$r" commit -q -m "task 2"
}
prepara_intent
tl_espera 0 "intent: série com a branch anterior presente" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "série: 2 tasks" "intent: declara a série"
tl_contem "escopo: OK (série:" "intent: escopo pela união da série"
tl_nao_contem "branch empilhada" "intent: não compara com a **Base:**"
git -C "$r" checkout -q x/001; printf 'c\n' > "$r/tests/a2.txt"; git -C "$r" add -A; git -C "$r" commit -q -m "correção 1"
git -C "$r" checkout -q x/002; git -C "$r" merge -q --no-edit x/001 >/dev/null 2>&1
tl_espera 0 "intent: correção da anterior trazida por merge" sh -c "cd '$r' && sh '$dir/verify.sh'"
git -C "$r" branch -q -D x/001
tl_espera 0 "intent: série sem a branch anterior (CI)" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "série: 2 tasks" "intent sem a anterior: declara a série"
tl_contem "escopo: OK (série:" "intent sem a anterior: mesmo escopo"
mkdir -p "$r/outro"; printf 'c\n' > "$r/outro/c.txt"
tl_espera 1 "intent: arquivo fora da união" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "outro/c.txt" "intent: nomeia o arquivo fora"
prepara_intent; git -C "$r" checkout -q x/001
tl_espera 0 "intent: primeira task (sem **Base:**) segue o caminho de hoje" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_nao_contem "série:" "intent: primeira task sem linha de série"
git -C "$r" checkout -q -b sem-task
tl_espera 0 "intent: branch sem task" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "escopo: nenhuma task associada" "intent sem task: escopo pulado como hoje"
prepara_intent 'PR_POR="pr"'
tl_espera 1 "PR_POR inválido bloqueia" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "PR_POR inválido" "PR_POR inválido: diz por quê"

# Etapas na ordem barata: hooks, escopo, decisões, red, stack, skip.
r=$(prepara)
tl_espera 0 "etapas na ordem barata" sh -c "cd '$r' && sh '$dir/verify.sh'"
ord=$(mktemp); cp "$TL_SAIDA" "$ord"
tl_espera 0 "etapas aparecem na ordem hooks, escopo, decisoes, red, stack, skip" sh -c "awk '/^== (hooks|escopo|decisoes|red|stack|skip)/ { o = o \$2 \" \" } END { exit (o == \"hooks escopo decisoes red stack skip \" ? 0 : 1) }' '$ord'"
rm -f "$ord"

# A base da task empilhada chega à stack por AGENTIC_BASE.
r=$(prepara)
printf '# T2
**Status:** em-andamento
**Branch:** x/002
**Base:** x/001

## Arquivos
- src/*
' > "$r/agentic/projeto/specs/x/tasks/002-t.md"
printf 'PROVA_DA_TASK="script"\nCMD_VERIFY_STACK="echo base=\$AGENTIC_BASE"
DIRS_TESTE="tests/"
' > "$r/agentic/config"
git -C "$r" add -A; git -C "$r" commit -q -m "task 1"
git -C "$r" checkout -q -b x/002
mkdir -p "$r/src"; printf 'b
' > "$r/src/b.txt"; git -C "$r" add -A; git -C "$r" commit -q -m "task 2"
tl_espera 0 "stack recebe AGENTIC_BASE da task empilhada" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "base=x/001" "stack vê a base empilhada"
git -C "$r" checkout -q main; git -C "$r" merge -q --no-ff x/001 -m "integra x/001" >/dev/null 2>&1; git -C "$r" checkout -q x/002
git -C "$r" branch -q -d x/001
tl_espera 0 "Base apagada depois de integrada cai para a principal" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "base: principal" "Base integrada e apagada: declara a principal"
tl_contem "VERIFY: OK" "Base integrada e apagada: verify ok"


# --- Prova da task (PR_POR=intent): --rapido e --revisor rodam só os testes da task; o completo fica para o fim da série.
# prova_task: série de duas tasks na branch x/002; a 001 (tests/t_um.sh) já publicada na x/001; a 002 prova tests/t_dois.sh.
# $cont registra cada teste executado; as duas stacks deixam rastro na saída.
prova_task() {
  pt1=agentic/projeto/specs/x/tasks/001-a.md; pt2=agentic/projeto/specs/x/tasks/002-b.md
  r=$(repo); cont=$(mktemp); : > "$cont"
  mkdir -p "$r/tests" "$r/src" "$r/agentic/projeto/specs/x/tasks"
  printf 'PROVA_DA_TASK="script"\nPR_POR="intent"\nCMD_VERIFY_STACK="echo STACK_COMPLETA"\nCMD_VERIFY_RAPIDO="echo STACK_RAPIDA"\nVERIFY_REVISOR="invalido"\nCMD_TESTE="echo SUITE; exit 1"\nCMD_TESTE_ARQUIVO="echo {} >> %s; sh {}"\nDIRS_TESTE="tests/"\nMARCADOR_ASSERCAO="confere"\nMARCADOR_DESABILITADO="PULA"\n' "'$cont'" > "$r/agentic/config"
  printf 'agentic/.estado/\n' > "$r/.gitignore"; printf '1\n2\n3\n4\n5\n6\n7\n8\n9\n' > "$r/src/comum.txt"
  echo 'um() { echo 0; }' > "$r/src/um.sh"; echo 'dois() { echo 0; }' > "$r/src/dois.sh"
  printf '# T1\n**Status:** em-revisão\n**Branch:** x/001\n\n## Arquivos\n- src/um.sh\n- tests/t_um.sh\n\n## Critérios de pronto\n- CA1 (R1): um → test: tests/t_um.sh::um\n' > "$r/$pt1"
  printf '# T2\n**Status:** em-andamento\n**Branch:** x/002\n**Base:** x/001\n\n## Arquivos\n- src/dois.sh\n- tests/t_dois.sh\n\n## Critérios de pronto\n- CA1 (R1): dois → test: tests/t_dois.sh::dois\n' > "$r/$pt2"
  git -C "$r" add -A; git -C "$r" commit -q -m base
  git -C "$r" checkout -q -b x/001; fatia um 1
  git -C "$r" checkout -q -b x/002; fatia dois 2
}
# fatia <nome> <valor>: RED e GREEN de src/<nome>.sh na branch atual de $r.
fatia() {
  printf '. ./src/%s.sh\nconfere() { [ "$1" = "$2" ]; }\nconfere "$(%s)" %s\n' "$1" "$1" "$2" > "$r/tests/t_$1.sh"
  git -C "$r" add -A; git -C "$r" commit -q -m "test(red): $1"
  echo "$1() { echo $2; }" > "$r/src/$1.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "feat(green): $1"
}
v() { v_r=$1; shift; ( cd "$v_r" && sh "$dir/verify.sh" "$@" ) </dev/null; }
rodou() { [ "$(grep -cxF -- "$1" "$cont")" -eq "$2" ]; }
prova_task
tl_espera 0 "prova da task: --rapido passa" v "$r" --rapido
tl_contem "VERIFY DA TASK: OK" "prova da task: linha final própria"
tl_nao_contem "STACK_" "prova da task: nenhuma das duas stacks roda"
tl_contem "passa (tests/t_dois.sh) (ok)" "prova da task: o GREEN da task é provado"
tl_nao_contem "série:" "prova da task: o escopo não é o da série"
tl_espera 0 "prova da task: o teste da task 001 não rodou" rodou tests/t_um.sh 0
tl_espera 0 "prova da task: guarda a saída no verify-rapido.log" grep -q "^VERIFY DA TASK: OK" "$r/agentic/.estado/verify-rapido.log"
: > "$cont"
com_prova() { ( unset AGENTIC_VERIFY_SEM_CACHE; v "$@" ); } # a suíte desliga o reaproveitamento lá em cima
tl_espera 0 "prova da task: --revisor passa, sem ler VERIFY_REVISOR" com_prova "$r" --revisor
tl_contem "VERIFY DA TASK: OK" "prova da task: --revisor com a mesma linha final"
tl_contem "GREEN $(git -C "$r" rev-parse --short HEAD): já provado (tests/t_dois.sh) (ok)" "prova da task: o revisor reaproveita a prova do mesmo commit"
tl_espera 0 "prova da task: o revisor não roda de novo" rodou tests/t_dois.sh 0
tl_espera 0 "prova da task: sem opção, o completo" v "$r"
tl_contem "STACK_COMPLETA" "completo: roda a stack"
tl_contem "VERIFY: OK" "completo: linha final de sempre"
tl_nao_contem "== green" "completo: sem a etapa green"
git -C "$r" checkout -q x/001; sed -i 's/em-revisão/em-andamento/' "$r/$pt1"; git -C "$r" commit -q -am "docs: status"
tl_espera 0 "prova da task: vale na primeira task (sem **Base:**)" v "$r" --rapido
tl_contem "passa (tests/t_um.sh) (ok)" "primeira task: prova o teste dela"

# Falha: nomeia a etapa; arquivo da task 001 mexido na 002 é fora do escopo da task, e dentro do da série.
prova_task
echo '# nota' >> "$r/src/um.sh"; git -C "$r" commit -q -am "refactor: um"
tl_espera 1 "prova da task: arquivo da task 001 mexido na 002 bloqueia" v "$r" --rapido
tl_contem "VERIFY DA TASK: FALHOU em: escopo" "prova da task: nomeia o escopo"
tl_contem "src/um.sh" "prova da task: nomeia o arquivo"
tl_espera 0 "completo: o mesmo arquivo passa pela união da série" v "$r"
echo 'dois() { echo 9; }' > "$r/src/dois.sh"; git -C "$r" checkout -q x/001 -- src/um.sh; git -C "$r" commit -q -am "fix: errado"
tl_espera 1 "prova da task: teste da task que não passa bloqueia" v "$r" --revisor
tl_contem "VERIFY DA TASK: FALHOU em: green" "prova da task: nomeia o green"

# Correção da série: a task da branch já em-revisão (também com CRLF ou espaço no fim) ou publicada (PR aberto).
for fim in em-revisão 'em-revisão ' 'em-revisão\r' publicada; do
  prova_task
  sed -i "s/em-andamento/$fim/" "$r/$pt2"; echo '# nota' >> "$r/src/um.sh"; git -C "$r" commit -q -am "fix: correção da série"
  tl_espera 0 "correção (Status '$fim'): arquivo de outra task da série passa" v "$r" --rapido
  tl_contem "VERIFY DA CORREÇÃO: OK (testes não rodados; falta o completo: " "correção (Status '$fim'): linha final própria"
  tl_nao_contem "== green" "correção (Status '$fim'): sem a etapa green"
done
tl_contem "escopo: OK (série:" "correção: escopo pela união da série"
tl_nao_contem "STACK_" "correção: nenhuma stack roda"
echo x > "$r/src/outro.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "fix: outro"
tl_espera 1 "correção: arquivo fora da série bloqueia" v "$r" --revisor
tl_contem "VERIFY DA CORREÇÃO: FALHOU em: escopo" "correção: nomeia a etapa"

# **Base:** ausente bloqueia a prova, e não o completo. Só em origin/, a prova funciona.
prova_task
git -C "$r" update-ref refs/remotes/origin/x/001 x/001; git -C "$r" branch -q -D x/001
tl_espera 0 "prova da task: **Base:** só em origin/" v "$r" --rapido
git -C "$r" update-ref -d refs/remotes/origin/x/001
tl_espera 1 "prova da task: **Base:** ausente bloqueia" v "$r" --rapido
tl_contem "x/001" "**Base:** ausente: nomeia a branch"
tl_espera 0 "completo: não depende da **Base:**" v "$r"

# Principal integrada direto numa task do meio: o que veio dela (RED, teste pulado, arquivo que a 001 também mexeu) não é
# da task; o que a task mexe fora do escopo continua bloqueado.
# principal_no_meio <linha>: a 001 muda a linha 1 de src/comum.txt, a principal a <linha> e traz outro PR; tudo na x/002.
principal_no_meio() {
  prova_task
  git -C "$r" checkout -q x/001; sed -i 's/^1$/um/' "$r/src/comum.txt"; git -C "$r" commit -q -am "refactor: comum"
  git -C "$r" checkout -q main; sed -i "s/^$1\$/outro/" "$r/src/comum.txt"; mkdir -p "$r/tests"; echo 'confere # PULA' > "$r/tests/t_alheio.sh"
  git -C "$r" add -A; git -C "$r" commit -q -m "test(red): de outro PR"
  git -C "$r" checkout -q x/002; git -C "$r" merge -q --no-edit x/001
}
principal_no_meio 9
git -C "$r" merge -q --no-edit main; : > "$cont"
tl_espera 0 "principal no meio: a prova da task passa" v "$r" --rapido
tl_contem "VERIFY DA TASK: OK" "principal no meio: linha final"
tl_nao_contem "t_alheio" "principal no meio: o RED do outro PR não entra na prova"
tl_espera 0 "principal no meio: o teste da task rodou, no RED e no GREEN" rodou tests/t_dois.sh 2
sed -i 's/^5$/cinco/' "$r/src/comum.txt"; git -C "$r" commit -q -am "refactor: fora do escopo"
tl_espera 1 "principal no meio: arquivo que a task mexe fora do escopo segue bloqueado" v "$r" --rapido
tl_contem "VERIFY DA TASK: FALHOU em: escopo" "principal no meio: só o escopo falha"
tl_contem "src/comum.txt" "principal no meio: nomeia o arquivo"
tl_nao_contem "t_alheio" "principal no meio: não acusa o arquivo do outro PR"
principal_no_meio 1 # conflito com a 001, resolvido na 002
git -C "$r" merge -q --no-edit main >/dev/null 2>&1; git -C "$r" checkout -q --theirs src/comum.txt; git -C "$r" add -A; git -C "$r" commit -q -m "merge main"
tl_espera 1 "principal no meio: conflito em arquivo de outra task, resolvido aqui, bloqueia" v "$r" --rapido
tl_contem "src/comum.txt" "conflito: nomeia o arquivo"
tl_nao_contem "t_alheio" "conflito: não acusa o que veio limpo da principal"
tl_contem "resolva o conflito na branch da task dona do arquivo" "conflito: diz o que fazer"

# Degradado na última linha; trilha enxuta e branch sem task seguem o caminho de hoje.
prova_task
sed -i '/^CMD_TESTE_ARQUIVO/d; s/^CMD_TESTE=.*/CMD_TESTE="sh tests\/t_dois.sh"/' "$r/agentic/config"; git -C "$r" commit -q -am "chore: config"
sed -i 's/^- src.dois.sh/&\n- agentic\/config/' "$r/$pt2"
tl_espera 0 "degradado: passa" v "$r" --rapido
tl_contem "VERIFY DA TASK: OK (degradado: 1 arquivo(s) sem prova do GREEN)" "degradado: a última linha conta os arquivos"
prova_task
sed -i 's/^\*\*Branch.*/&\n**Trilha:** enxuta/' "$r/$pt2"; git -C "$r" commit -q -am "docs: enxuta"
tl_espera 0 "enxuta: --rapido segue o rápido de hoje" v "$r" --rapido
tl_contem "VERIFY RÁPIDO: OK" "enxuta: rótulo de hoje"
tl_contem "STACK_RAPIDA" "enxuta: stack rápida"
git -C "$r" checkout -q -b sem-task
tl_espera 0 "trilha rápida: --rapido segue o rápido de hoje" v "$r" --rapido
tl_contem "VERIFY RÁPIDO: OK" "trilha rápida: rótulo de hoje"

# --- Nível rápido: hooks → escopo → decisões → red → skip-marcadores (sem o JUnit) → stack-rapido; rótulo próprio.
r=$(prepara)
# o config é reescrito a cada cenário: entra no escopo da task deste repositório de teste
echo "- agentic/config" >> "$r/agentic/projeto/specs/x/tasks/001-t.md"
printf 'PROVA_DA_TASK="script"\nCMD_VERIFY_STACK="echo STACK_COMPLETA"\nCMD_VERIFY_RAPIDO="echo STACK_RAPIDA"\nCMD_TESTE="sh tests/stack.sh"\nDIRS_TESTE="tests/"\n' > "$r/agentic/config"
tl_espera 0 "rápido usa CMD_VERIFY_RAPIDO" sh -c "cd '$r' && sh '$dir/verify.sh' --rapido"
tl_contem "STACK_RAPIDA" "roda o comando rápido"
tl_contem "VERIFY RÁPIDO: OK" "linha final própria"
copia=$(mktemp); cp "$TL_SAIDA" "$copia"
tl_espera 1 "rápido não imprime VERIFY: OK" grep -q "^VERIFY: OK" "$copia"
tl_espera 0 "rápido confere os marcadores do skip" grep -q "^== skip-marcadores$" "$copia"
tl_espera 1 "rápido não roda o skip do completo" grep -q "^== skip$" "$copia"
# barata primeiro: um rápido cortado no meio da stack (limite de tempo do agente) já conferiu os marcadores
tl_espera 0 "rápido confere os marcadores antes da stack rápida" awk '/^== skip-marcadores$/ { ok = 1; exit } /^== stack-rapido$/ { exit } END { exit !ok }' "$copia"
tl_espera 1 "rápido não roda a stack completa" grep -q "STACK_COMPLETA" "$copia"
tl_espera 0 "completo continua com o rótulo de sempre" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "VERIFY: OK" "completo: VERIFY: OK"
tl_contem "STACK_COMPLETA" "completo roda a stack completa"
printf 'PROVA_DA_TASK="script"\nCMD_VERIFY_STACK="echo STACK_COMPLETA"\nCMD_VERIFY_RAPIDO="exit 1"\nCMD_TESTE="sh tests/stack.sh"\nDIRS_TESTE="tests/"\n' > "$r/agentic/config"
tl_espera 1 "rápido falha quando o comando rápido falha" sh -c "cd '$r' && sh '$dir/verify.sh' --rapido"
tl_contem "VERIFY RÁPIDO: FALHOU em: stack-rapido" "nomeia a etapa stack-rapido"
printf 'PROVA_DA_TASK="script"\nCMD_VERIFY_STACK="echo STACK_COMPLETA"\nCMD_TESTE="sh tests/stack.sh"\nDIRS_TESTE="tests/"\n' > "$r/agentic/config"
tl_espera 0 "rápido sem a variável usa o stack completo com aviso" sh -c "cd '$r' && sh '$dir/verify.sh' --rapido"
tl_contem "aviso: CMD_VERIFY_RAPIDO não configurado — usando CMD_VERIFY_STACK" "avisa"
tl_contem "STACK_COMPLETA" "usou o stack completo"
printf 'PROVA_DA_TASK="script"\nCMD_VERIFY_STACK="echo STACK_COMPLETA"\nCMD_VERIFY_RAPIDO="{{CMD_VERIFY_RAPIDO}}"\nCMD_TESTE="sh tests/stack.sh"\nDIRS_TESTE="tests/"\n' > "$r/agentic/config"
tl_espera 0 "rápido com placeholder não preenchido conta como não configurado" sh -c "cd '$r' && sh '$dir/verify.sh' --rapido"
tl_contem "aviso: CMD_VERIFY_RAPIDO" "avisa com placeholder"
# Marcador novo de teste desabilitado: o rápido barra na hora (a etapa skip do completo achava só no fim da série).
printf 'PROVA_DA_TASK="script"\nCMD_VERIFY_STACK="echo STACK_COMPLETA"\nCMD_VERIFY_RAPIDO="echo STACK_RAPIDA"\nCMD_TESTE="sh tests/stack.sh"\nDIRS_TESTE="tests/"\nMARCADOR_DESABILITADO="skip_test"\n' > "$r/agentic/config"
printf 'skip_test caso_novo\n' > "$r/tests/marcado.sh"
tl_espera 1 "rápido barra marcador novo de teste desabilitado" sh -c "cd '$r' && sh '$dir/verify.sh' --rapido"
tl_contem "VERIFY RÁPIDO: FALHOU em: skip-marcadores" "rápido: nomeia a etapa skip-marcadores"
rm "$r/tests/marcado.sh"
tl_espera 0 "--task e --rapido em qualquer ordem (1)" sh -c "cd '$r' && sh '$dir/verify.sh' --rapido --task agentic/projeto/specs/x/tasks/001-t.md"
tl_contem "escopo: OK" "--rapido --task: escopo verificado"
tl_espera 0 "--task e --rapido em qualquer ordem (2)" sh -c "cd '$r' && sh '$dir/verify.sh' --task agentic/projeto/specs/x/tasks/001-t.md --rapido"
tl_contem "VERIFY RÁPIDO: OK" "--task --rapido: rótulo rápido"
# --- Nível do revisor: --revisor lê VERIFY_REVISOR; ausente = completo.
printf 'PROVA_DA_TASK="script"\nCMD_VERIFY_STACK="echo STACK_COMPLETA"\nCMD_VERIFY_RAPIDO="echo STACK_RAPIDA"\nCMD_TESTE="sh tests/stack.sh"\nDIRS_TESTE="tests/"\n' > "$r/agentic/config"
tl_espera 0 "revisor sem a chave roda o completo" sh -c "cd '$r' && sh '$dir/verify.sh' --revisor"
tl_contem "nível do revisor: completo" "revisor: imprime o nível completo"
tl_contem "STACK_COMPLETA" "revisor sem a chave: stack completa"
tl_contem "VERIFY: OK" "revisor sem a chave: VERIFY: OK"
# Rápido fixo (não recorta pelo diff): o revisor aprovaria sem testar a mudança. O --revisor bloqueia.
printf 'PROVA_DA_TASK="script"\nCMD_VERIFY_STACK="echo STACK_COMPLETA"\nCMD_VERIFY_RAPIDO="echo STACK_RAPIDA"\nCMD_TESTE="sh tests/stack.sh"\nDIRS_TESTE="tests/"\nVERIFY_REVISOR="rapido"\n' > "$r/agentic/config"
tl_espera 1 "revisor rápido com rápido fixo bloqueia" sh -c "cd '$r' && sh '$dir/verify.sh' --revisor"
tl_contem "VERIFY_REVISOR=rapido exige um CMD_VERIFY_RAPIDO que recorte pelo diff" "revisor rápido fixo: explica a exigência"
tl_nao_contem "STACK_RAPIDA" "revisor rápido fixo: nenhuma etapa roda"
# Aspas duplas no config expandem o $AGENTIC_ALTERADOS ao ler o arquivo (vazio): o comando chega sem ele e bloqueia.
printf 'PROVA_DA_TASK="script"\nCMD_VERIFY_STACK="echo STACK_COMPLETA"\nCMD_VERIFY_RAPIDO="echo STACK_RAPIDA $AGENTIC_ALTERADOS"\nCMD_TESTE="sh tests/stack.sh"\nDIRS_TESTE="tests/"\nVERIFY_REVISOR="rapido"\n' > "$r/agentic/config"
tl_espera 1 "revisor rápido com o recorte entre aspas duplas bloqueia" sh -c "cd '$r' && sh '$dir/verify.sh' --revisor"
tl_contem "entre aspas simples" "revisor rápido, aspas duplas: diz como escrever"
cat > "$r/agentic/config" <<'EOT'
PROVA_DA_TASK="script"
CMD_VERIFY_STACK="echo STACK_COMPLETA"
CMD_VERIFY_RAPIDO='echo STACK_RAPIDA; sed "s/^/ALTERADO: /" "$AGENTIC_ALTERADOS"'
CMD_TESTE="sh tests/stack.sh"
DIRS_TESTE="tests/"
VERIFY_REVISOR="rapido"
EOT
printf 'novo\n' > "$r/tests/alterado-agora.sh"
tl_espera 0 "revisor com VERIFY_REVISOR=rapido e recorte pelo diff roda o rápido" sh -c "cd '$r' && sh '$dir/verify.sh' --revisor"
tl_contem "nível do revisor: rápido (VERIFY_REVISOR=rapido); o completo roda uma vez antes do PR" "revisor: imprime o nível rápido"
tl_contem "STACK_RAPIDA" "revisor rápido: comando rápido"
tl_contem "ALTERADO: tests/alterado-agora.sh" "revisor rápido: o comando recebe a lista dos alterados"
tl_nao_contem "ALTERADO: agentic/.estado" "lista dos alterados: sem o estado do kit"
tl_contem "VERIFY RÁPIDO: OK" "revisor rápido: rótulo rápido"
tl_nao_contem "STACK_COMPLETA" "revisor rápido: sem a stack completa"
rm "$r/tests/alterado-agora.sh"
tl_espera 0 "--revisor e --task em qualquer ordem" sh -c "cd '$r' && sh '$dir/verify.sh' --task agentic/projeto/specs/x/tasks/001-t.md --revisor"
tl_contem "VERIFY RÁPIDO: OK" "--task --revisor: nível da config"
printf 'PROVA_DA_TASK="script"\nCMD_VERIFY_STACK="echo STACK_COMPLETA"\nCMD_TESTE="sh tests/stack.sh"\nDIRS_TESTE="tests/"\nVERIFY_REVISOR="rápido"\n' > "$r/agentic/config"
tl_espera 1 "revisor com valor inválido bloqueia" sh -c "cd '$r' && sh '$dir/verify.sh' --revisor"
tl_contem "VERIFY_REVISOR inválido: 'rápido'" "revisor: nomeia o valor inválido"
tl_nao_contem "STACK_COMPLETA" "revisor inválido: nenhuma etapa roda"
tl_espera 2 "--revisor com --rapido é erro de uso" sh -c "cd '$r' && sh '$dir/verify.sh' --revisor --rapido"
tl_contem "uso: verify.sh [--rapido | --revisor] [--task <task.md>]" "--revisor --rapido: mostra o uso"
printf 'PROVA_DA_TASK="script"\nCMD_VERIFY_STACK="echo STACK_COMPLETA"\nCMD_VERIFY_RAPIDO="echo STACK_RAPIDA"\nCMD_TESTE="sh tests/stack.sh"\nDIRS_TESTE="tests/"\n' > "$r/agentic/config"
tl_espera 2 "opção desconhecida é erro de uso" sh -c "cd '$r' && sh '$dir/verify.sh' --foo"
tl_contem "uso: verify.sh [--rapido | --revisor] [--task <task.md>]" "mostra o uso"

# --- Interrupção: TERM/INT não deixam o verify seguir para a etapa seguinte, nem soltar o lock com ele vivo.
# interrompe <repo> <sinal>: sobe o verify, espera a etapa stack começar, manda o sinal e devolve o código de saída.
# A saída do verify vai para a saída padrão; o estado do lock no instante do sinal, para <repo>/lock-no-sinal.
interrompe() {
  i_log=$(mktemp)
  ( cd "$1" && exec sh "$dir/verify.sh" ) > "$i_log" 2>&1 &
  i_pid=$!
  i_n=0
  until grep -q '^== stack' "$i_log" || [ "$i_n" -ge 60 ]; do sleep 1; i_n=$((i_n + 1)); done
  kill -s "$2" "$i_pid"
  if [ -d "$1/agentic/.estado/verify.lock" ]; then echo preso; else echo solto; fi > "$1/lock-no-sinal"
  wait "$i_pid"; i_rc=$?
  cat "$i_log"; rm -f "$i_log"
  return "$i_rc"
}
r=$(prepara)
echo "- agentic/config" >> "$r/agentic/projeto/specs/x/tasks/001-t.md"
printf 'PROVA_DA_TASK="script"\nCMD_VERIFY_STACK="sh tests/lenta.sh"\nCMD_TESTE="sh tests/stack.sh"\nDIRS_TESTE="tests/"\n' > "$r/agentic/config"
printf 'sleep 4\necho STACK_TERMINOU\n' > "$r/tests/lenta.sh"
tl_espera 143 "TERM no meio da stack: sai com 143" interrompe "$r" TERM
tl_contem "VERIFY: INTERROMPIDO" "declara a interrupção"
copia=$(mktemp); cp "$TL_SAIDA" "$copia"
tl_espera 1 "interrompido não segue para a etapa seguinte (skip)" grep -q "^== skip" "$copia"
tl_espera 1 "interrompido não imprime VERIFY: OK" grep -q "^VERIFY: OK" "$copia"
tl_espera 0 "o lock continua preso enquanto a etapa em curso não termina" grep -qx preso "$r/lock-no-sinal"
tl_espera 1 "o lock é solto na saída" test -d "$r/agentic/.estado/verify.lock"
rm -f "$r/lock-no-sinal"
tl_espera 0 "depois da interrupção, o verify roda de novo" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "VERIFY: OK" "verify seguinte à interrupção passa"

# --- Tempo por etapa: cada linha de fechamento traz a duração em segundos.
r=$(prepara)
tl_espera 0 "verify com tempo por etapa" sh -c "cd '$r' && sh '$dir/verify.sh'"
copia=$(mktemp); cp "$TL_SAIDA" "$copia"
for e in hooks escopo decisoes red stack skip; do
  tl_espera 0 "etapa $e fecha com a duração" grep -qE "^-- $e: OK \([0-9]+ s\)$" "$copia"
done

# --- Log: a saída inteira fica em agentic/.estado/verify.log (rápido: verify-rapido.log), e a etapa que
# falhou é repetida no fim, logo antes da linha VERIFY. Um `| tail` basta para ver o motivo.
r=$(prepara)
echo "- agentic/config" >> "$r/agentic/projeto/specs/x/tasks/001-t.md"
printf 'PROVA_DA_TASK="script"\nCMD_VERIFY_STACK="echo SAIDA_COMPLETA"\nCMD_VERIFY_RAPIDO="echo SAIDA_RAPIDA"\nCMD_TESTE="sh tests/stack.sh"\nDIRS_TESTE="tests/"\n' > "$r/agentic/config"
tl_espera 0 "completo grava o log" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "log: agentic/.estado/verify.log" "aponta o log"
tl_espera 0 "o log tem a saída da stack" grep -q SAIDA_COMPLETA "$r/agentic/.estado/verify.log"
tl_espera 0 "o log termina com a linha VERIFY" sh -c "tail -n 1 '$r/agentic/.estado/verify.log' | grep -qx 'VERIFY: OK'"
tl_espera 0 "rápido grava o próprio log" sh -c "cd '$r' && sh '$dir/verify.sh' --rapido"
tl_contem "log: agentic/.estado/verify-rapido.log" "rápido aponta o próprio log"
tl_espera 0 "rápido: o log tem a saída rápida" grep -q SAIDA_RAPIDA "$r/agentic/.estado/verify-rapido.log"
tl_espera 0 "rápido não sobrescreve o log do completo" grep -q SAIDA_COMPLETA "$r/agentic/.estado/verify.log"
tl_espera 0 "o log não conta como arquivo fora do escopo" sh -c "cd '$r' && sh '$dir/verify.sh'"
cat > "$r/tests/longa.sh" <<'EOF'
i=0; while [ $i -lt 200 ]; do echo "linha $i"; i=$((i + 1)); done
echo MOTIVO_DA_FALHA
exit 1
EOF
printf 'PROVA_DA_TASK="script"\nCMD_VERIFY_STACK="sh tests/longa.sh"\nCMD_TESTE="sh tests/stack.sh"\nDIRS_TESTE="tests/"\n' > "$r/agentic/config"
tl_espera 1 "stack longa que falha" sh -c "cd '$r' && sh '$dir/verify.sh'"
copia=$(mktemp); cp "$TL_SAIDA" "$copia"
tl_espera 0 "o motivo da falha aparece nas últimas linhas da saída" sh -c "tail -n 8 '$copia' | grep -q MOTIVO_DA_FALHA"
tl_espera 0 "a linha VERIFY continua a última" sh -c "tail -n 1 '$copia' | grep -qx 'VERIFY: FALHOU em: stack'"
tl_espera 0 "o fim repete só o trecho final da etapa" sh -c "[ \$(grep -c '^linha 10\$' '$copia') -eq 1 ]"

# TMPDIR com espaço e duas etapas falhando: os dois trechos aparecem no fim e o TMPDIR fica vazio.
r_tmp=$(prepara)
mkdir -p "$r_tmp/tmp com espaco"
echo "- tmp com espaco/" >> "$r_tmp/.gitignore"
echo z > "$r_tmp/fora.txt"
printf 'echo FALHA_DA_STACK\nexit 1\n' > "$r_tmp/tests/stack.sh"
tl_espera 1 "TMPDIR com espaço e duas etapas falhando" env TMPDIR="$r_tmp/tmp com espaco" sh -c "cd '$r_tmp' && sh '$dir/verify.sh'"
tl_contem "== escopo (falhou; últimas 40 linhas da etapa)" "TMPDIR com espaço: repete trecho de escopo"
tl_contem "== stack (falhou; últimas 40 linhas da etapa)" "TMPDIR com espaço: repete trecho de stack"
tl_contem "FALHA_DA_STACK" "TMPDIR com espaço: conteúdo do trecho da stack"
tl_espera 0 "TMPDIR com espaço: diretório temporário fica vazio" sh -c "[ -z \"\$(ls -A '$r_tmp/tmp com espaco')\" ]"

# --- Prova do completo: OK numa árvore limpa fica guardada em <git-common-dir>/agentic/verify-provados;
# o completo seguinte na mesma árvore, base e config não roda de novo.
unset AGENTIC_VERIFY_SEM_CACHE
prova() {
  r=$(prepara)
  printf 'agentic/.estado/\n' > "$r/.gitignore"
  printf 'echo x >> "%s/contagem"\n' "$r/.git" > "$r/tests/conta.sh"
  echo "- agentic/config" >> "$r/agentic/projeto/specs/x/tasks/001-t.md"
  echo "- .gitignore" >> "$r/agentic/projeto/specs/x/tasks/001-t.md"
  printf 'PROVA_DA_TASK="script"\nCMD_VERIFY_STACK="sh tests/conta.sh"\nCMD_VERIFY_RAPIDO="sh tests/conta.sh"\nCMD_TESTE="sh tests/stack.sh"\nDIRS_TESTE="tests/"\n' > "$r/agentic/config"
  git -C "$r" add -A; git -C "$r" commit -q -m "config com contagem"
  printf '%s\n' "$r"
}
contagem() { [ "$(wc -l < "$1/.git/contagem" | tr -d ' ')" -eq "$2" ]; }
r=$(prova)
tl_espera 0 "1º completo roda" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_espera 0 "2º completo na mesma árvore" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "VERIFY: OK (já provado nesta árvore)" "declara a prova reaproveitada"
tl_contem "AGENTIC_VERIFY_SEM_CACHE=1" "diz como refazer"
tl_espera 0 "a stack rodou uma vez só" contagem "$r" 1
tl_espera 0 "a prova fica no git-common-dir" test -s "$r/.git/agentic/verify-provados"
tl_espera 0 "AGENTIC_VERIFY_SEM_CACHE=1 roda de novo" env AGENTIC_VERIFY_SEM_CACHE=1 sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_espera 0 "sem cache: a stack rodou" contagem "$r" 2
tl_espera 0 "rápido nunca usa a prova" sh -c "cd '$r' && sh '$dir/verify.sh' --rapido"
tl_espera 0 "rápido: a stack rodou" contagem "$r" 3
printf '%s\n' 'VERIFY_REVISOR="rapido"' "CMD_VERIFY_RAPIDO='sh tests/conta.sh \"\$AGENTIC_ALTERADOS\"'" >> "$r/agentic/config"
git -C "$r" add -A; git -C "$r" commit -q -m "revisor rápido"
tl_espera 0 "revisor rápido roda" sh -c "cd '$r' && sh '$dir/verify.sh' --revisor"
tl_espera 0 "completo depois do revisor rápido" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_nao_contem "já provado nesta árvore" "revisor rápido não deixa prova para o completo"
d=$(mktemp -d)/wt; git -C "$r" worktree add -q --detach "$d" x/001 2>/dev/null
git -C "$d" config core.hooksPath agentic/mecanismos/githooks
tl_espera 0 "outro worktree no mesmo commit reaproveita a prova" sh -c "cd '$d' && sh '$dir/verify.sh' --task agentic/projeto/specs/x/tasks/001-t.md"
tl_contem "já provado nesta árvore" "worktree: prova reaproveitada"
tl_espera 0 "worktree: a stack não rodou" contagem "$r" 5
printf 'a\n' > "$r/tests/novo.txt"; git -C "$r" add -A; git -C "$r" commit -q -m "muda a árvore"
tl_espera 0 "árvore nova roda de novo" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_espera 0 "árvore nova: a stack rodou" contagem "$r" 6
printf 'b\n' > "$r/tests/solto.txt"
tl_espera 0 "árvore suja roda" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_espera 0 "árvore suja não usa a prova" contagem "$r" 7
tl_espera 0 "árvore suja de novo" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_espera 0 "árvore suja não guarda prova" contagem "$r" 8
rm "$r/tests/solto.txt"

r=$(prova)
printf 'echo x >> "%s/contagem"\nexit 1\n' "$r/.git" > "$r/tests/conta.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "stack vermelha"
tl_espera 1 "falha não vira prova (1)" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_espera 1 "falha não vira prova (2)" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_espera 0 "falha: a stack rodou as duas vezes" contagem "$r" 2

r=$(prova)
printf 'echo x >> "%s/contagem"\necho y > tests/gerado.txt\n' "$r/.git" > "$r/tests/conta.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "stack suja a árvore"
tl_espera 0 "stack que suja a árvore" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "prova do completo não guardada" "avisa que a stack sujou a árvore"
tl_contem "tests/gerado.txt" "nomeia o arquivo"
tl_espera 0 "stack que suja: roda de novo" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_espera 0 "stack que suja: a stack rodou as duas vezes" contagem "$r" 2

r=$(prova)
tl_espera 0 "prova guardada na branch x/001" sh -c "cd '$r' && sh '$dir/verify.sh'"
inicial=$(git -C "$r" rev-list --max-parents=0 HEAD)
tl_espera 0 "mesma árvore com outra base" env AGENTIC_BASE="$inicial" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_espera 0 "outra base: a stack rodou" contagem "$r" 2

# A config fora da árvore (ignorada): só a assinatura distingue uma mudança nas chaves TESTE_<n>_*.
# refaz <repo>: o completo passa e não responde pela prova guardada.
refaz() { o=$(sh -c "cd '$1' && sh '$dir/verify.sh'") || { echo "$o"; return 1; }; ! printf '%s' "$o" | grep -q 'já provado nesta árvore'; }
r=$(prova)
printf 'agentic/.estado/\nagentic/config\n' > "$r/.gitignore"
git -C "$r" rm -q --cached agentic/config; git -C "$r" add -A; git -C "$r" commit -q -m "config fora da árvore"
tl_espera 0 "config ignorada: 1º completo" sh -c "cd '$r' && sh '$dir/verify.sh'"
printf 'TESTE_1_PADROES="tests/a_*"\nTESTE_1_COMANDO="sh {}"\n' >> "$r/agentic/config"
tl_espera 0 "prova do completo: ligar TESTE_1_* roda tudo de novo" refaz "$r"
tl_espera 0 "prova do completo: mesma config TESTE_1_* reaproveita" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "já provado nesta árvore" "prova do completo: a assinatura com TESTE_1_* foi guardada"
printf 'TESTE_1_COMANDO="sh -x {}"\n' >> "$r/agentic/config"
tl_espera 0 "prova do completo: mudar TESTE_1_COMANDO roda tudo de novo" refaz "$r"
tl_espera 0 "prova do completo: a stack rodou nas três mudanças" contagem "$r" 3

# Auditoria A2: a prova leva as mensagens dos commits da branch e o auto-mode da árvore principal. Mensagem emendada
# ou commit vazio (docs: N<n>, #46) não mudam a árvore, mas mudam o que o verifica-decisoes e o verifica-red leem.
r=$(prova)
printf 'agentic/.estado/\nagentic/auto-mode\n' > "$r/.gitignore"; git -C "$r" add -A; git -C "$r" commit -q -m "ignora o auto-mode"
tl_espera 0 "mensagens: 1º completo" sh -c "cd '$r' && sh '$dir/verify.sh'"
git -C "$r" commit -q --amend -m "ignora o auto-mode (mensagem emendada)"
tl_espera 0 "mensagens: mensagem emendada, mesma árvore, roda de novo" refaz "$r"
git -C "$r" commit -q --allow-empty -m "docs: N1 (humano:2026-12-01)" -m "N1: corrigir os menores antes do PR"
tl_espera 0 "mensagens: commit vazio roda de novo" refaz "$r"
tl_espera 0 "mensagens: a stack rodou nas três" contagem "$r" 3
# Duas tasks na mesma máquina, um só auto-mode na árvore principal: mudá-lo invalida a prova dos dois worktrees.
git -C "$r" branch -q y/001 x/001
wy=$(mktemp -d)/wy; git -C "$r" worktree add -q "$wy" y/001 2>/dev/null
printf '# T\n**Status:** em-andamento\n**Branch:** y/001\n**Base:** x/001\n\n## Arquivos\n- tests/*\n' > "$wy/agentic/projeto/specs/x/tasks/002-y.md"
printf 'y\n' > "$wy/tests/y.txt"; git -C "$wy" add -A; git -C "$wy" commit -q -m "y"
tl_espera 0 "duas tasks: x/001 já provada" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "já provado nesta árvore" "duas tasks: x/001 reaproveita"
tl_espera 0 "duas tasks: y/001 roda" sh -c "cd '$wy' && sh '$dir/verify.sh'"
tl_espera 0 "duas tasks: y/001 já provada" sh -c "cd '$wy' && sh '$dir/verify.sh'"
tl_contem "já provado nesta árvore" "duas tasks: y/001 reaproveita"
tl_espera 0 "duas tasks: a stack rodou uma vez para y" contagem "$r" 4
printf 'enabled: true\ngate1: x, y\n' > "$r/agentic/auto-mode"
tl_espera 0 "auto-mode novo: x/001 roda de novo" refaz "$r"
tl_espera 0 "auto-mode novo: y/001 roda de novo" refaz "$wy"
tl_espera 0 "auto-mode novo: a stack rodou nos dois" contagem "$r" 6
printf 'enabled: true\ngate1: x\n' > "$r/agentic/auto-mode"
tl_espera 0 "y revogada: x/001 roda de novo e segue verde" refaz "$r"
tl_espera 0 "y revogada: y/001 (sem registro de delegação) roda de novo e segue verde" refaz "$wy"
# Auditoria A2 (borda): auto-mode ausente (categoria N, passa) vs. arquivo vazio de 0 bytes (categoria F, bloqueia)
# não podem gerar a mesma assinatura de prova.
r=$(prova)
printf 'agentic/.estado/\nagentic/auto-mode\n' > "$r/.gitignore"
mkdir -p "$r/agentic/projeto/planos"; printf '# plano\n' > "$r/agentic/projeto/planos/x.md"
echo "- agentic/projeto/planos/*" >> "$r/agentic/projeto/specs/x/tasks/001-t.md"
git -C "$r" add -A
git -C "$r" commit -q -m "docs(spec): x aprovada (Gate 1 delegado)" -m "gate1: x
plano: agentic/projeto/planos/x.md"
tl_espera 0 "auto-mode ausente: 1º completo passa (delegação não verificável)" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_espera 0 "auto-mode ausente: 2º completo reaproveita a prova" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "já provado nesta árvore" "auto-mode ausente: prova reaproveitada"
: > "$r/agentic/auto-mode"
tl_espera 1 "auto-mode vazio (0 bytes): invalida a prova e bloqueia na etapa decisoes" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_nao_contem "já provado nesta árvore" "auto-mode vazio: não reaproveitou a prova do ausente"
tl_contem "sem delegação vigente" "auto-mode vazio: bloqueado pelo verifica-decisoes"

# Auditoria A5: hooksPath certo e a pasta ausente na árvore é etapa hooks vermelha, como no status-projeto.
r=$(prepara); git -C "$r" rm -q -r agentic/mecanismos/githooks; git -C "$r" commit -q -m "sem a pasta dos githooks"
tl_espera 1 "hooks: pasta agentic/mecanismos/githooks ausente falha" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "agentic/mecanismos/githooks não existe nesta árvore" "hooks: explica a pasta ausente"

# Configuração fora do git sai também no verify (#37): a saída do verify vai para o PR e chega ao Gate 2.
r=$(prepara)
printf '.claude/settings.local.json
CLAUDE.local.md
agentic/.estado/
' > "$r/.gitignore"
# o .gitignore vai para a base (principal), não para a branch da task, que só pode tocar tests/*
git -C "$r" checkout -q main; git -C "$r" add .gitignore; git -C "$r" commit -q -m "gitignore"
git -C "$r" branch -q -f x/001 main; git -C "$r" checkout -q x/001
tl_espera 0 "sem configuração local, verify OK" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_nao_contem "fora do git" "sem configuração local, sem a seção"
mkdir -p "$r/.claude"
printf '{ "disableAllHooks": true, "autoCompactWindow": 1000000 }
' > "$r/.claude/settings.local.json"
printf 'regra local
' > "$r/CLAUDE.local.md"
tl_espera 0 "com configuração local, o verify não falha por ela" sh -c "cd '$r' && AGENTIC_VERIFY_SEM_CACHE=1 sh '$dir/verify.sh'"
tl_contem "== fora do git" "o verify mostra a configuração fora do git"
tl_contem "- .claude/settings.local.json: autoCompactWindow, disableAllHooks" "o verify lista as chaves do settings.local.json"
tl_contem "- CLAUDE.local.md: não versionado" "o verify lista o CLAUDE.local.md"
copia_v=$(mktemp); cp "$TL_SAIDA" "$copia_v"
tl_espera 0 "a seção sai depois da última etapa e antes da linha VERIFY (o PR leva as últimas linhas)" \
  awk '/^== fora do git/ { f = NR } /^-- / { e = NR } /^VERIFY/ { v = NR } END { exit (f > e && f < v) ? 0 : 1 }' "$copia_v"
tl_espera 0 "prova reaproveitada" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_contem "VERIFY: OK (já provado nesta árvore)" "a configuração ignorada não suja a árvore"
tl_contem "== fora do git" "a seção sai também quando a prova é reaproveitada"
git -C "$r" worktree add -q "$r/agentic/.estado/worktrees/w" -b x/002
tl_espera 0 "verify no worktree" sh -c "cd '$r/agentic/.estado/worktrees/w' && sh '$dir/verify.sh'"
tl_contem "- CLAUDE.local.md: não versionado" "no worktree, o verify lê a configuração da árvore principal"

tl_fim

#!/bin/sh
# Testes do verify.sh no fim da série (PR_POR=intent): o completo vermelho só na stack, com a correção provada, não se repete.
dir=$(cd "$(dirname "$0")" && pwd)
. "$dir/testlib.sh"
unset AGENTIC_VERIFY_SEM_CACHE

# Cada verify custa segundos no Windows: sem argumento, os blocos rodam em paralelo, cada um nos próprios repositórios.
# Um bloco só: sh verify-serie.Tests.sh <bloco>.
blocos="antes caminho depois conserto mudado linhas etapas principal config degradado sujo cortado refeito outra cedo repete fora"
if [ $# -eq 0 ]; then
  saidas=$(mktemp -d); rc=0
  for b in $blocos; do ( sh "$dir/verify-serie.Tests.sh" "$b" > "$saidas/$b" 2>&1; echo $? > "$saidas/$b.rc" ) & done
  wait
  for b in $blocos; do
    echo "-- bloco $b"; cat "$saidas/$b"
    [ "$(cat "$saidas/$b.rc" 2>/dev/null)" = 0 ] || rc=1
  done
  rm -rf "$saidas"; exit $rc
fi

commita() { git -C "$r" add -A; git -C "$r" commit -q -m "$1"; }
v() { ( cd "$r" && sh "$dir/verify.sh" "$@" ) </dev/null; }
rodou() { [ "$(grep -cxF -- "$1" "$cont")" -eq "$2" ]; }
# registros <n>: completos que foram até o fim (o que começou grava antes uma linha "interrompido").
registros() { [ "$(cat "$r/.git/agentic/completos-da-serie" 2>/dev/null | grep -vc ' interrompido ')" -eq "$1" ]; }
t1=agentic/projeto/specs/x/tasks/001-a.md; t2=agentic/projeto/specs/x/tasks/002-b.md
# cita <linha>: acrescenta a linha aos critérios de pronto da última task e commita.
cita() { printf '%s\n' "$1" >> "$r/$t2"; commita "docs(task): correção da série"; }
linha_global='- Correção da série: palavra proibida em dois.sh → test (existente): tests/t_global.sh::sem_proibida'

# serie: duas tasks. A 002, em-revisão, deixou em src/dois.sh a palavra que só o teste global (tests/t_global.sh, da base)
# recusa, e que ela não cita. A stack roda tests/t_*.sh; $cont registra cada teste executado e cada stack ("stack").
serie() {
  r=$(tl_repo); cont=$(mktemp); : > "$cont"
  git -C "$r" config core.hooksPath agentic/mecanismos/githooks
  mkdir -p "$r/tests" "$r/src" "$r/agentic/projeto/specs/x/tasks" "$r/agentic/mecanismos/githooks"; : > "$r/agentic/mecanismos/githooks/.gitkeep"
  printf 'PROVA_DA_TASK="script"\nPR_POR="intent"\nCMD_VERIFY_STACK="sh tests/stack.sh"\nCMD_TESTE="sh tests/stack.sh"\nCMD_TESTE_ARQUIVO="echo {} >> %s; sh {}"\nDIRS_TESTE="tests/"\nMARCADOR_ASSERCAO="confere"\n%s\n' "'$cont'" "${1:-}" > "$r/agentic/config"
  printf 'echo stack >> "%s"; ! grep -q CORTA src/*.sh || exit 143; rc=0; for t in tests/t_*.sh; do sh "$t" || { echo "falhou $t"; rc=1; }; done; exit $rc\n' "$cont" > "$r/tests/stack.sh"
  printf 'confere() { ! grep -q PROIBIDA src/*.sh; }\nconfere\n' > "$r/tests/t_global.sh"
  printf 'agentic/.estado/\n' > "$r/.gitignore"
  echo 'um() { echo 0; }' > "$r/src/um.sh"; echo 'dois() { echo 0; }' > "$r/src/dois.sh"
  printf '# T1\n**Status:** em-revisão\n**Branch:** x/001\n\n## Arquivos\n- src/um.sh\n- tests/t_um.sh\n\n## Critérios de pronto\n- CA1 (R1): um → test: tests/t_um.sh::um\n' > "$r/$t1"
  printf '# T2\n**Status:** em-revisão\n**Branch:** x/002\n**Base:** x/001\n\n## Arquivos\n- src/dois.sh\n- tests/t_dois.sh\n\n## Critérios de pronto\n- CA1 (R1): dois → test: tests/t_dois.sh::dois\n' > "$r/$t2"
  commita base
  git -C "$r" checkout -q -b x/001; fatia um 1
  git -C "$r" checkout -q -b x/002; fatia dois 2; echo '# PROIBIDA' >> "$r/src/dois.sh"; commita "refactor: dois"
}
fatia() {
  printf '. ./src/%s.sh\nconfere() { [ "$1" = "$2" ]; }\nconfere "$(%s)" %s\n' "$1" "$1" "$2" > "$r/tests/t_$1.sh"; commita "test(red): $1"
  echo "$1() { echo $2; }" > "$r/src/$1.sh"; commita "feat(green): $1"
}
corrige() { sed -i '/PROIBIDA/d' "$r/src/dois.sh"; commita "fix: palavra proibida (fim da série)"; }
# falta <motivo> <descrição>: a correção confere, mas o completo continua faltando, com o motivo na última linha.
falta() {
  tl_espera 0 "$2: a conferência passa" v --revisor
  tl_contem "VERIFY DA CORREÇÃO: OK (" "$2: não vale como fim da série"
  tl_contem "falta o completo: $1" "$2: diz o motivo"
  tl_nao_contem "VERIFY DA SÉRIE" "$2: sem a linha da série"
}

case $1 in
antes)
# Sem completo nenhum: a rodada dos Menores, antes dele.
serie
falta "nenhum completo terminou nesta série" "sem completo"
tl_nao_contem "== green" "sem completo: nenhum teste roda"

# O caminho todo: completo vermelho só na stack, correção provada, sem repetir a stack.
tl_espera 1 "completo: o teste global derruba a stack" v
tl_contem "VERIFY: FALHOU em: stack" "completo: só a stack falhou"
tl_espera 0 "completo: fica registrado" registros 1
falta "nada mudou desde o completo" "sem correção"
corrige
falta "nenhuma linha \`- Correção da série:\`" "sem a falha citada"
;;
caminho)
serie; v >/dev/null 2>&1; corrige; cita "$linha_global"; : > "$cont"
tl_espera 0 "correção provada: --rapido passa" v --rapido
tl_contem "VERIFY DA SÉRIE: OK (completo em $(git -C "$r" rev-parse --short HEAD~2), vermelho só em stack; correção provada em 1 arquivo(s); suíte não repetida)" "correção provada: linha final"
tl_contem "passa (tests/t_global.sh) (ok)" "correção provada: o teste citado rodou"
tl_espera 0 "correção provada: a stack não rodou" rodou stack 0
tl_espera 0 "correção provada: o teste da task, que a correção não tocou, não rodou" rodou tests/t_dois.sh 0
tl_espera 0 "correção provada: --revisor passa" v --revisor
tl_contem "já provado (tests/t_global.sh) (ok)" "correção provada: o revisor reaproveita"
tl_contem "VERIFY DA SÉRIE: OK" "correção provada: o revisor vê a mesma linha"
;;
depois)
serie; v >/dev/null 2>&1; corrige; cita "$linha_global"; v --revisor >/dev/null 2>&1; : > "$cont"
tl_espera 0 "o fim da série não é prova do completo" v
tl_espera 0 "o completo, pedido depois, roda a stack" rodou stack 1
falta "o completo em $(git -C "$r" rev-parse --short HEAD) deu verde" "depois do completo verde"

# PR aberto: a correção pedida nele continua com o completo.
sed -i 's/^\*\*Status:\*\* em-revisão/**Status:** publicada/' "$r/$t2"; commita "docs(task): x publicada"
falta "o PR já está aberto" "publicada"

;;
conserto)
# O teste citado que ainda falha; o que a correção mudou, sem citar, também roda; anotação que não dá para ler.
serie; v >/dev/null 2>&1; echo '# nota' >> "$r/src/dois.sh"; commita "fix: errado"; cita "$linha_global"
tl_espera 1 "correção que não corrige bloqueia" v --revisor
tl_contem "VERIFY DA CORREÇÃO: FALHOU em: green" "correção que não corrige: nomeia a etapa"
;;
mudado)
serie; v >/dev/null 2>&1; cita "$linha_global"
corrige; echo '# nota' >> "$r/tests/t_dois.sh"; commita "test: nota"; : > "$cont"
tl_espera 0 "teste mudado na correção: passa" v --revisor
tl_contem "passa (tests/t_dois.sh) (ok)" "teste mudado na correção: roda sem estar citado"
tl_contem "correção provada em 2 arquivo(s)" "teste mudado na correção: conta na linha final"
sed -i 's/echo 2/echo 5/' "$r/src/dois.sh"; commita "fix: quebra dois"
tl_espera 1 "teste mudado na correção que falha bloqueia" v --revisor
;;
linhas)
serie; v >/dev/null 2>&1; corrige; cita "$linha_global"
cita '- Correção da série: palavra → test (existente): tests/t_global.sh'
tl_espera 1 "linha da correção sem ::<nome> bloqueia" v --revisor
tl_contem "não dá para ler" "linha da correção malformada: explica"
serie; v >/dev/null 2>&1; corrige; cita "$linha_global"; cita '- Correção da série: lint em dois.sh'
tl_espera 1 "linha da correção sem teste bloqueia" v --revisor
tl_contem "Correção da série: lint em dois.sh" "linha da correção sem teste: mostra a linha"
# Nenhuma linha da correção some calada: ou rende um teste, ou bloqueia.
le() { ( cd "$r" && sh "$dir/verifica-red.sh" --testes-correcao "$t2" ) </dev/null; }
sed -i '/Correção da série/d' "$r/$t2"; echo "$linha_global" >> "$r/$t2"; cp "$r/$t2" "$r/boa"
tl_espera 0 "linha boa: lida" le
tl_contem "tests/t_global.sh" "linha boa: rende o teste"
for ruim in '- Correção da série: lint → test: nenhum (delegado N1)' '- **Correção da série:** lint' '- Correção da série (completo): lint' '- CA9 (R1): Correção da série: lint'; do
  cp "$r/boa" "$r/$t2"; echo "$ruim" >> "$r/$t2"
  tl_espera 1 "linha da correção que não rende teste bloqueia ('$ruim')" le
done
cp "$r/boa" "$r/$t2"; printf '\n## Rulings\n- Correção da série: a → test (existente): tests/t_um.sh::um\n' >> "$r/$t2"
tl_espera 1 "linha da correção fora de Critérios de pronto bloqueia" le
cp "$r/boa" "$r/$t2"; echo '- **Correção da série:** b → test (existente): tests/t_um.sh::um' >> "$r/$t2"
tl_espera 0 "linha em negrito: lida" le
tl_contem "tests/t_um.sh" "linha em negrito: rende o teste"

;;
etapas)
# Outra etapa vermelha no completo.
serie; echo x > "$r/src/outro.sh"; commita "feat: fora do escopo"; v >/dev/null 2>&1
git -C "$r" rm -q src/outro.sh; corrige; cita "$linha_global"
falta "o completo em $(git -C "$r" rev-parse --short HEAD~2) falhou também em: escopo" "outra etapa vermelha"

;;
principal)
# Principal integrada depois do completo; configuração da stack mudada.
serie; v >/dev/null 2>&1; corrige; cita "$linha_global"
git -C "$r" checkout -q main; echo z > "$r/src/z.sh"; commita "feat: z"; git -C "$r" checkout -q x/002; git -C "$r" merge -q --no-edit main
falta "a principal entrou depois do completo" "principal integrada depois"
;;
config)
serie; v >/dev/null 2>&1; corrige; cita "$linha_global"
printf 'CMD_VERIFY_STACK="sh tests/stack.sh; true"\n' >> "$r/agentic/config"; git -C "$r" update-index --assume-unchanged agentic/config
falta "a configuração da stack mudou" "configuração mudada"

;;
degradado)
# Arquivo sem executor.
serie 'CMD_TESTE_ARQUIVO=""'; v >/dev/null 2>&1; corrige; cita "$linha_global"
falta "arquivo sem prova do GREEN" "degradado"
tl_contem "degradado: 1 arquivo(s) sem prova do GREEN" "degradado: conta na última linha"

;;
sujo)
# Só o completo que vai até o fim, numa árvore limpa, fica registrado.
serie; echo '# nota' >> "$r/src/dois.sh"; v >/dev/null 2>&1
tl_espera 0 "árvore suja: não registra" registros 0
;;
cortado)
serie "CMD_VERIFY_STACK='kill -TERM \$PPID; exit 1'"; v >/dev/null 2>&1
tl_espera 0 "completo morto no meio: não conta como terminado" registros 0
tl_espera 0 "completo morto no meio: fica anotado como interrompido" grep -q ' interrompido ' "$r/.git/agentic/completos-da-serie"
# Vermelho, corrigido, e o completo seguinte cortado (a stack sai com código de sinal): o primeiro não volta a valer.
serie; v >/dev/null 2>&1; corrige; cita "$linha_global"
echo '# CORTA' >> "$r/src/dois.sh"; commita "refactor: corta"; v >/dev/null 2>&1
sed -i '/CORTA/d' "$r/src/dois.sh"; commita "fix: não corta"
falta "o completo em $(git -C "$r" rev-parse --short HEAD^) foi interrompido" "completo cortado depois do vermelho"
;;
refeito)
# O commit do completo saiu da branch (amend, rebase).
serie; v >/dev/null 2>&1; git -C "$r" commit -q --amend -m "refactor: dois, de novo"; corrige; cita "$linha_global"
falta "o completo em " "commit do completo refeito"
tl_contem "não está mais nesta branch" "commit do completo refeito: explica"
;;
outra)
# O completo de uma task anterior não cobriu o que veio depois dela.
serie; git -C "$r" checkout -q x/001; echo '# PROIBIDA' >> "$r/src/um.sh"; commita "refactor: um"
tl_espera 1 "completo na 001: vermelho" v
tl_contem "VERIFY: FALHOU em: stack" "completo na 001: só a stack"
git -C "$r" checkout -q x/002; git -C "$r" merge -q --no-edit x/001 >/dev/null 2>&1
sed -i '/PROIBIDA/d' "$r/src/um.sh"; corrige; cita "$linha_global"
falta "nenhum completo terminou nesta série" "completo de outra task"
;;
cedo)
# Completo rodado com a última task ainda em andamento.
serie; sed -i 's/^\*\*Status:.*/**Status:** pendente/' "$r/$t2"; commita "docs: pendente"; v >/dev/null 2>&1
sed -i 's/^\*\*Status:.*/**Status:** em-revisão/' "$r/$t2"; corrige; cita "$linha_global"
falta "o completo em " "completo antes da revisão"
tl_contem "rodou antes de a task ficar em-revisão" "completo antes da revisão: explica"
;;
repete)
# Segundo completo vermelho: a linha da rodada anterior não prova a nova.
serie; v >/dev/null 2>&1; corrige; cita "$linha_global"
echo '# PROIBIDA' >> "$r/src/dois.sh"; commita "refactor: volta"; v >/dev/null 2>&1; corrige
falta "nenhuma linha \`- Correção da série:\`" "só a linha da rodada anterior"
cita '- Correção da série: palavra proibida de volta → test (existente): tests/t_global.sh::sem_proibida'
tl_espera 0 "linha nova depois do segundo completo" v --revisor
tl_contem "VERIFY DA SÉRIE: OK" "linha nova depois do segundo completo: prova"
;;
fora)
serie 'PR_POR="task"'; git -C "$r" checkout -q x/001; echo '# PROIBIDA' >> "$r/src/um.sh"; commita "refactor: um"
tl_espera 1 "PR_POR=task: o completo vai até o fim" v
tl_contem "VERIFY: FALHOU em: stack" "PR_POR=task: só a stack falhou"
tl_espera 0 "PR_POR=task: não registra" registros 0
serie; sed -i 's/^\*\*Base:.*/&\n**Trilha:** enxuta/' "$r/$t2"; commita "docs: enxuta"
tl_espera 1 "trilha enxuta: o completo vai até o fim" v
tl_contem "stack" "trilha enxuta: a stack rodou"
tl_espera 0 "trilha enxuta: não registra" registros 0
;;
*) echo "bloco desconhecido: $1" >&2; exit 2 ;;
esac
tl_fim

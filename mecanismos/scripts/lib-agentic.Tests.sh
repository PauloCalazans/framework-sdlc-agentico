#!/bin/sh
# Testes das funções de classificação e de executores do lib-agentic.sh.
dir=$(cd "$(dirname "$0")" && pwd)
. "$dir/testlib.sh"

# cfg <conteúdo>: repo novo com agentic/config igual ao conteúdo.
cfg() {
  r=$(tl_repo)
  mkdir -p "$r/agentic"
  printf '%s\n' "$1" > "$r/agentic/config"
}
# lib <comando>: roda o comando na raiz do repo, com a lib carregada.
lib() { sh -c "cd '$r' && . '$dir/lib-agentic.sh' && $1"; }

cfg 'DIRS_TESTE="tests/"
TESTE_1_PADROES="frontend/src/*.spec.ts"
TESTE_2_PADROES="backend/a/src/test/* backend/b/src/test/*"'
tl_espera 0 "e_teste: prefixo de DIRS_TESTE" lib 'agentic_e_teste tests/x.sh'
tl_espera 0 "e_teste: colocalizado casa padrão" lib 'agentic_e_teste frontend/src/app/x/x.component.spec.ts'
tl_espera 1 "e_teste: produção ao lado não casa" lib 'agentic_e_teste frontend/src/app/x/x.component.ts'
tl_espera 0 "executor: segundo padrão do bloco 2" lib '[ "$(agentic_executor backend/b/src/test/T.kt)" = 2 ]'
tl_espera 1 "executor: nenhum bloco" lib 'agentic_executor src/main.kt'
tl_espera 0 "executores: 1 e 2" lib '[ "$(agentic_executores | tr "\n" " ")" = "1 2 " ]'
tl_espera 0 "e_teste: padrão não expande contra o disco" sh -c "mkdir -p '$r/frontend/src' && touch '$r/frontend/src/a.spec.ts' && cd '$r' && . '$dir/lib-agentic.sh' && agentic_e_teste frontend/src/b.spec.ts"
tl_espera 0 "e_teste: preserva o set -f de quem chama" lib 'set -f; agentic_e_teste tests/x.sh; case $- in *f*) ;; *) exit 1 ;; esac'

cfg 'TESTE_1_PADROES="a/*"
TESTE_3_PADROES="c/*"'
tl_espera 0 "executores: para no buraco" lib '[ "$(agentic_executores 2>/dev/null)" = 1 ] && agentic_executores >/dev/null'
tl_contem "aviso: TESTE_3_PADROES ignorado — falta TESTE_2_PADROES" "executores: avisa o bloco ignorado"
tl_espera 1 "campo: n não numérico" lib 'agentic_executor_campo x COMANDO'
tl_espera 1 "campo: campo fora da lista" lib 'agentic_executor_campo 1 OUTRO'
tl_espera 0 "campo: lê o campo do bloco" lib '[ "$(agentic_executor_campo 1 PADROES)" = "a/*" ]'

cfg 'DIRS_TESTE="tests/"'
tl_espera 0 "executores: sem bloco, nada" lib '[ -z "$(agentic_executores)" ]'
tl_espera 0 "ambiente: TESTE_<n>_* exportado não vira executor (só o agentic/config vale)" env TESTE_1_PADROES='*' TESTE_1_COMANDO='exit 1' TESTE_2_PREPARO=x sh -c "cd '$r' && . '$dir/lib-agentic.sh' && [ -z \"\$(agentic_executores)\" ] && [ -z \"\${TESTE_2_PREPARO:-}\" ] && ! agentic_e_teste src/prod.sh"
tl_espera 1 "e_teste: sem bloco, só DIRS_TESTE" lib 'agentic_e_teste src/x.spec.ts'

# agentic_task_da_branch (auditoria A6): **Branch:** com crases ou espaço no fim acha a task; a branch é texto, não regex.
cfg 'DIRS_TESTE="tests/"'
mkdir -p "$r/agentic/projeto/specs/x/tasks"
printf '# T\n**Branch:** `x/001` \n' > "$r/agentic/projeto/specs/x/tasks/001-a.md"
printf '# T\n**Branch:** x.002\n**Base:** `x/001`\n' > "$r/agentic/projeto/specs/x/tasks/002-b.md"
printf '# T\n**Branch:** xa002\n' > "$r/agentic/projeto/specs/x/tasks/000-z.md" # vem antes no glob: x.002 como regex casaria
git -C "$r" add -A; git -C "$r" commit -q -m tasks
git -C "$r" checkout -q -b x/001
tl_espera 0 "task_da_branch: **Branch:** entre crases acha a task" lib '[ "$(agentic_task_da_branch)" = agentic/projeto/specs/x/tasks/001-a.md ]'
tl_espera 0 "task_da_branch: branch dada como argumento, comparada como texto (não acha xa002)" lib '[ "$(agentic_task_da_branch x.002)" = agentic/projeto/specs/x/tasks/002-b.md ]'
tl_espera 0 "task_da_branch: branch sem task, vazio" lib '[ -z "$(agentic_task_da_branch x-002)" ]'
git -C "$r" commit -q --allow-empty -m "x/001 à frente"
printf '# T\n**Branch:** `x/002`\n**Base:** `x/001`\n' > "$r/agentic/projeto/specs/x/tasks/003-c.md"
git -C "$r" add -A; git -C "$r" commit -q -m "task 003"
git -C "$r" checkout -q -b x/002
tl_espera 0 "base_task: **Branch:** e **Base:** entre crases" lib '[ "$(agentic_base_task)" = x/001 ]'
printf 'DIRS_TESTE="tests/"\nPR_POR="intent"\n' > "$r/agentic/config"
tl_espera 0 "base_task: PR_POR=intent ignora a **Base:** (compara com a principal)" lib '[ -z "$(agentic_base_task)" ]'

# PR_POR (PR por intent): ausente = task; CRLF tolerado; valor fora da lista bloqueia.
cfg 'DIRS_TESTE="tests/"'
tl_espera 0 "pr_por: sem chave = task" lib '[ "$(agentic_pr_por)" = task ]'
cfg 'PR_POR="intent"'
tl_espera 0 "pr_por: intent" lib '[ "$(agentic_pr_por)" = intent ]'
r=$(tl_repo); mkdir -p "$r/agentic"; printf 'PR_POR="intent"\r\n' > "$r/agentic/config"
tl_espera 0 "pr_por: intent com CRLF no config" lib '[ "$(agentic_pr_por)" = intent ]'
cfg 'PR_POR="pr"'
tl_espera 1 "pr_por: valor inválido bloqueia" lib 'agentic_pr_por'
tl_contem "PR_POR inválido: 'pr'" "pr_por: nomeia o valor inválido"

# VERIFY_REVISOR (nível do revisor diff): ausente = completo; CRLF tolerado; valor fora da lista bloqueia.
cfg 'DIRS_TESTE="tests/"'
tl_espera 0 "verify_revisor: sem chave = completo" lib '[ "$(agentic_verify_revisor)" = completo ]'
cfg 'VERIFY_REVISOR="completo"'
tl_espera 0 "verify_revisor: completo" lib '[ "$(agentic_verify_revisor)" = completo ]'
cfg 'VERIFY_REVISOR="rapido"'
tl_espera 0 "verify_revisor: rapido" lib '[ "$(agentic_verify_revisor)" = rapido ]'
r=$(tl_repo); mkdir -p "$r/agentic"; printf 'VERIFY_REVISOR="rapido"\r\n' > "$r/agentic/config"
tl_espera 0 "verify_revisor: rapido com CRLF no config" lib '[ "$(agentic_verify_revisor)" = rapido ]'
cfg 'VERIFY_REVISOR="rápido"'
tl_espera 1 "verify_revisor: valor com acento bloqueia" lib 'agentic_verify_revisor'
tl_contem "VERIFY_REVISOR inválido: 'rápido'" "verify_revisor: nomeia o valor inválido"

# agentic_serie: da primeira task à dada, seguindo **Base:** → **Branch:**, só pelos arquivos de task.
cfg 'DIRS_TESTE="tests/"'
t=agentic/projeto/specs/x/tasks
mkdir -p "$r/$t" "$r/agentic/projeto/specs/y/tasks"
printf '# T\n**Branch:** x/001\n' > "$r/$t/001-a.md"
printf '# T\n**Branch:** x/002\n**Base:** x/001\n' > "$r/$t/002-b.md"
printf '# T\r\n**Branch:** x/003\r\n**Base:** `x/002` \r\n' > "$r/$t/003-c.md"
tl_espera 0 "serie: três tasks encadeadas, Base com crases, espaço e CRLF" lib "[ \"\$(agentic_serie $t/003-c.md | tr '\n' ' ')\" = '$t/001-a.md $t/002-b.md $t/003-c.md ' ]"
tl_espera 0 "serie: caminho com ./ (verify --task) é normalizado" lib "[ \"\$(agentic_serie ./$t/003-c.md | tr '\n' ' ')\" = '$t/001-a.md $t/002-b.md $t/003-c.md ' ]"
tl_espera 0 "serie: caminho absoluto é normalizado" lib "[ \"\$(agentic_serie \"\$agentic_raiz/$t/002-b.md\" | tr '\n' ' ')\" = '$t/001-a.md $t/002-b.md ' ]"
tl_espera 0 "serie: task sem Base = só ela" lib "[ \"\$(agentic_serie $t/001-a.md)\" = $t/001-a.md ]"
printf '# T\n**Branch:** x/004\n**Base:** x/999\n' > "$r/$t/004-d.md"
tl_espera 1 "serie: Base sem task bloqueia" lib "agentic_serie $t/004-d.md"
tl_contem "sem task com esse **Branch:**" "serie: diz que a Base não tem task"
printf '# T\n**Branch:** y/002\n**Base:** x/001\n' > "$r/agentic/projeto/specs/y/tasks/002-b.md"
tl_espera 1 "serie: Base de outra spec bloqueia" lib "agentic_serie agentic/projeto/specs/y/tasks/002-b.md"
tl_contem "specs diferentes" "serie: diz que as specs diferem"
printf '# T\n**Branch:** x/005\n**Base:** x/006\n' > "$r/$t/005-e.md"
printf '# T\n**Branch:** x/006\n**Base:** x/005\n' > "$r/$t/006-f.md"
tl_espera 1 "serie: ciclo bloqueia" lib "agentic_serie $t/006-f.md"
tl_contem "ciclo" "serie: diz que há ciclo"

# agentic_auto_chave (auditoria A3): o auto-mode é o da árvore principal, também num worktree; o do worktree é ignorado.
cfg 'DIRS_TESTE="tests/"'
printf 'enabled: true\ngate1: a, b \r\n' > "$r/agentic/auto-mode"
git -C "$r" worktree add -q -b w "$r-w" 2>/dev/null
printf 'enabled: false\ngate1: outra\n' > "$r-w/agentic/auto-mode" 2>/dev/null || { mkdir -p "$r-w/agentic"; printf 'enabled: false\ngate1: outra\n' > "$r-w/agentic/auto-mode"; }
tl_espera 0 "auto_chave: lida da árvore principal dentro do worktree" sh -c "cd '$r-w' && . '$dir/lib-agentic.sh' && [ \"\$(agentic_auto_chave gate1)\" = 'a, b' ] && [ \"\$(agentic_auto_chave enabled)\" = true ]"
tl_espera 0 "auto_ligado: enabled: true na principal" sh -c "cd '$r-w' && . '$dir/lib-agentic.sh' && agentic_auto_ligado"
printf 'enabled: true_foo\n' > "$r/agentic/auto-mode"
tl_espera 1 "auto_ligado: enabled: true_foo não liga" lib 'agentic_auto_ligado'
rm -f "$r/agentic/auto-mode"
tl_espera 1 "auto_ligado: sem auto-mode, desligado" lib 'agentic_auto_ligado'
tl_espera 0 "auto_chave: sem auto-mode, vazio" lib '[ -z "$(agentic_auto_chave gate1)" ]'

# agentic_base / agentic_base_task: origin/<principal> já integrada na branch vence a principal local desatualizada
# (evidência 2026-12-01 executar-report-variante, achado 6); principal local à frente (ff-only) segue valendo.
cfg 'DIRS_TESTE="tests/"'
base_a=$(git -C "$r" rev-parse main)
git -C "$r" checkout -q -b feat/trabalho
git -C "$r" commit -q --allow-empty -m "trabalho na branch"
git -C "$r" checkout -q -b tmp-remota main
git -C "$r" commit -q --allow-empty -m "outro PR na origin/main"
base_b=$(git -C "$r" rev-parse HEAD)
git -C "$r" update-ref refs/remotes/origin/main "$base_b"
git -C "$r" checkout -q feat/trabalho
git -C "$r" branch -q -D tmp-remota
tl_espera 0 "agentic_base: origin/main à frente sem merge na branch mantém o ponto de saída" lib "[ \"\$(agentic_base)\" = '$base_a' ]"
git -C "$r" merge -q --no-edit origin/main
tl_espera 0 "agentic_base: após merge de origin/main com main local atrasada, usa merge-base de origin/main" lib "[ \"\$(agentic_base)\" = '$base_b' ]"
# Fluxo local ff-only: main local à frente de origin/main continua prevalecendo.
git -C "$r" checkout -q main
git -C "$r" merge -q --ff-only origin/main
git -C "$r" commit -q --allow-empty -m "integração local ff-only"
base_c=$(git -C "$r" rev-parse main)
git -C "$r" checkout -q feat/trabalho
git -C "$r" merge -q --no-edit main
tl_espera 0 "agentic_base: main local à frente de origin/main prevalece" lib "[ \"\$(agentic_base)\" = '$base_c' ]"
# Branch empilhada cuja **Base:** já foi integrada em origin/main (main local ainda atrás): volta para a principal.
cfg 'DIRS_TESTE="tests/"'
mkdir -p "$r/agentic/projeto/specs/x/tasks"
printf '# T1\n**Branch:** x/001\n' > "$r/agentic/projeto/specs/x/tasks/001-a.md"
printf '# T2\n**Branch:** x/002\n**Base:** x/001\n' > "$r/agentic/projeto/specs/x/tasks/002-b.md"
git -C "$r" add -A; git -C "$r" commit -q -m tasks
git -C "$r" checkout -q -b x/001
git -C "$r" commit -q --allow-empty -m "commit da 001"
git -C "$r" checkout -q -b x/002
git -C "$r" commit -q --allow-empty -m "commit da 002"
git -C "$r" checkout -q -b tmp-rem x/001
git -C "$r" commit -q --allow-empty -m "outro PR após a 001 na origin/main"
git -C "$r" update-ref refs/remotes/origin/main HEAD
git -C "$r" checkout -q x/002
git -C "$r" branch -q -D tmp-rem
git -C "$r" merge -q --no-edit origin/main
tl_espera 0 "base_task: **Base:** já integrada em origin/main (main local atrás) devolve vazio" lib '[ -z "$(agentic_base_task)" ]'
tl_espera 0 "agentic_base: empilhada cuja base foi para origin/main e trouxe origin/main compara contra origin/main" lib "[ \"\$(agentic_base)\" = \"\$(git rev-parse origin/main)\" ]"
# agentic_base_da_task (prova da task no PR por intent): divergência com a **Base:** (local ou origin/) ou a principal.
cfg 'PR_POR="intent"'
git -C "$r" add -A; git -C "$r" commit -q -m config
mkdir -p "$r/agentic/projeto/specs/x/tasks"
t1=agentic/projeto/specs/x/tasks/001-a.md; t2=agentic/projeto/specs/x/tasks/002-b.md
base_1=$(git -C "$r" rev-parse HEAD)
git -C "$r" checkout -q -b x/001
printf '# T\n**Branch:** x/001\n' > "$r/$t1"
printf '# T\n**Branch:** x/002\n**Base:** `x/001` \r\n' > "$r/$t2"
git -C "$r" add -A; git -C "$r" commit -q -m tasks
base_2=$(git -C "$r" rev-parse HEAD)
tl_espera 0 "base_da_task: sem **Base:**, a divergência com a principal" lib "[ \"\$(agentic_base_da_task $t1)\" = $base_1 ]"
git -C "$r" checkout -q -b x/002; git -C "$r" commit -q --allow-empty -m "x/002"
tl_espera 0 "base_da_task: **Base:** local" lib "[ \"\$(agentic_base_da_task $t2)\" = $base_2 ]"
git -C "$r" update-ref refs/remotes/origin/x/001 "$base_2"; git -C "$r" branch -q -f x/001 "$base_1"
tl_espera 0 "base_da_task: **Base:** local atrasada, vale a origin/ que a branch já contém" lib "[ \"\$(agentic_base_da_task $t2)\" = $base_2 ]"
git -C "$r" branch -q -D x/001
tl_espera 0 "base_da_task: **Base:** só em origin/" lib "[ \"\$(agentic_base_da_task $t2)\" = $base_2 ]"
git -C "$r" update-ref -d refs/remotes/origin/x/001
tl_espera 1 "base_da_task: **Base:** ausente nos dois lugares bloqueia" lib "agentic_base_da_task $t2"
tl_contem "BLOQUEADO — a **Base:** x/001" "base_da_task: nomeia a branch ausente"
# A principal integrada pela branch da primeira task, descendo por merge, fica fora do intervalo da task 002.
git -C "$r" branch -q x/001 "$base_2"
git -C "$r" checkout -q main; git -C "$r" commit -q --allow-empty -m "outro PR na principal"
git -C "$r" checkout -q x/001; git -C "$r" merge -q --no-edit main
git -C "$r" checkout -q x/002; git -C "$r" merge -q --no-edit x/001
tl_espera 0 "base_da_task: principal que desce pela primeira task fica na base" lib "[ \"\$(agentic_base_da_task $t2)\" = \"\$(git rev-parse x/001)\" ] && git merge-base --is-ancestor main x/001"
tl_fim

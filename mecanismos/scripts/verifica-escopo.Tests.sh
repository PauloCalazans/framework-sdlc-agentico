#!/bin/sh
# Testes do verifica-escopo.sh.
dir=$(cd "$(dirname "$0")" && pwd)
. "$dir/testlib.sh"

prepara() {
  r=$(tl_repo)
  mkdir -p "$r/agentic/projeto/specs/pedidos/tasks" "$r/src/pedidos" "$r/tests"
  cat > "$r/agentic/projeto/specs/pedidos/tasks/001-criar.md" <<'EOT'
# Task 001
**Status:** em-andamento
**Branch:** pedidos/001

## Arquivos
- `src/pedidos/*`
- tests/test_pedidos.py — testes da task

## Critérios de pronto
- src/fora.py não deve contar como escopo só por aparecer aqui
EOT
  git -C "$r" add -A; git -C "$r" commit -q -m "task"
  git -C "$r" checkout -q -b pedidos/001
  printf '%s\n' "$r"
}

r=$(prepara)
echo x > "$r/src/pedidos/criar.py"; echo t > "$r/tests/test_pedidos.py"
git -C "$r" add -A; git -C "$r" commit -q -m "impl"
tl_espera 0 "aceita arquivos dentro do escopo (glob e caminho)" sh -c "cd '$r' && sh '$dir/verifica-escopo.sh' agentic/projeto/specs/pedidos/tasks/001-criar.md"

echo y > "$r/agentic/projeto/specs/pedidos/spec.md"
tl_espera 0 "aceita alteração na pasta da própria spec" sh -c "cd '$r' && sh '$dir/verifica-escopo.sh' agentic/projeto/specs/pedidos/tasks/001-criar.md"

echo z > "$r/src/fora.py"
tl_espera 1 "rejeita arquivo não rastreado fora do escopo" sh -c "cd '$r' && sh '$dir/verifica-escopo.sh' agentic/projeto/specs/pedidos/tasks/001-criar.md"
tl_contem "src/fora.py" "lista o arquivo fora do escopo"

r=$(prepara)
mkdir -p "$r/docs"; echo e > "$r/docs/a b.md"
tl_espera 1 "rejeita arquivo com espaço no nome" sh -c "cd '$r' && sh '$dir/verifica-escopo.sh' agentic/projeto/specs/pedidos/tasks/001-criar.md"
tl_contem "docs/a b.md" "reporta o nome com espaço inteiro"

tl_espera 2 "uso incorreto sem task" sh -c "cd '$r' && sh '$dir/verifica-escopo.sh'"

r=$(prepara)
mkdir -p "$r/agentic/.estado/verify.lock" "$r/agentic/.estado/execucao"; echo 1 > "$r/agentic/.estado/verify.lock/pid"; echo l > "$r/agentic/.estado/execucao/log"
tl_espera 0 "ignora estado de runtime do framework (agentic/.estado/verify.lock e execucao)" sh -c "cd '$r' && sh '$dir/verifica-escopo.sh' agentic/projeto/specs/pedidos/tasks/001-criar.md"

r=$(prepara)
tl_espera 1 "base inválida falha fechado" sh -c "cd '$r' && sh '$dir/verifica-escopo.sh' agentic/projeto/specs/pedidos/tasks/001-criar.md base-inexistente"

r=$(prepara)
echo a > "$r/src/pedidos/critérios.py"
tl_espera 0 "aceita nome acentuado dentro do escopo" sh -c "cd '$r' && sh '$dir/verifica-escopo.sh' agentic/projeto/specs/pedidos/tasks/001-criar.md"

r=$(prepara)
echo l > "$r/src/legado.py"; git -C "$r" add -A; git -C "$r" commit -q -m legado
git -C "$r" mv src/legado.py src/pedidos/legado.py; git -C "$r" commit -q -m mv
tl_espera 1 "rename de fora do escopo para dentro lista o caminho antigo" sh -c "cd '$r' && sh '$dir/verifica-escopo.sh' agentic/projeto/specs/pedidos/tasks/001-criar.md HEAD~1"
tl_contem "src/legado.py" "lista o caminho antigo"

r=$(prepara)
echo x > "$r/src/pedidos/criar.py"; git -C "$r" add -A; git -C "$r" commit -q -m "impl"
mkdir -p "$r/agentic/.estado/worktrees/pedidos-002/src"; echo y > "$r/agentic/.estado/worktrees/pedidos-002/src/outro.py"
tl_espera 0 "ignora worktrees aninhados em agentic/.estado/worktrees/ mesmo sem .gitignore" sh -c "cd '$r' && sh '$dir/verifica-escopo.sh' agentic/projeto/specs/pedidos/tasks/001-criar.md"
r=$(prepara)
printf '# Spec\r\n**Intent:** agentic/projeto/intent/001-pedidos.md \r\n' > "$r/agentic/projeto/specs/pedidos/spec.md"
mkdir -p "$r/agentic/projeto/intent"; echo i > "$r/agentic/projeto/intent/001-pedidos.md"
git -C "$r" add -A; git -C "$r" commit -q -m "docs(spec): pedidos aprovada (Gate 1)"
tl_espera 0 "isenta o intent referenciado pela spec da task" sh -c "cd '$r' && sh '$dir/verifica-escopo.sh' agentic/projeto/specs/pedidos/tasks/001-criar.md"

echo i > "$r/agentic/projeto/intent/002-outro.md"
tl_espera 1 "rejeita outro intent não referenciado pela spec" sh -c "cd '$r' && sh '$dir/verifica-escopo.sh' agentic/projeto/specs/pedidos/tasks/001-criar.md"
tl_contem "agentic/projeto/intent/002-outro.md" "lista o intent não referenciado"

r=$(prepara)
mkdir -p "$r/agentic/projeto/intent"; echo i > "$r/agentic/projeto/intent/001-pedidos.md"
tl_espera 1 "sem spec.md não há isenção de intent" sh -c "cd '$r' && sh '$dir/verifica-escopo.sh' agentic/projeto/specs/pedidos/tasks/001-criar.md"
r=$(prepara)
printf '# Spec\n**Intent:** src/pedidos/x.py\n' > "$r/agentic/projeto/specs/pedidos/spec.md"
mkdir -p "$r/src/pedidos"; echo i > "$r/src/pedidos/x.py"
tl_espera 0 "intent fora de agentic/projeto/intent/ não ganha isenção (mas aqui o arquivo está no escopo)" sh -c "cd '$r' && sh '$dir/verifica-escopo.sh' agentic/projeto/specs/pedidos/tasks/001-criar.md"
printf '# Spec\n**Intent:** src/fora/x.py\n' > "$r/agentic/projeto/specs/pedidos/spec.md"
mkdir -p "$r/src/fora"; echo i > "$r/src/fora/x.py"
tl_espera 1 "spec apontando Intent para fora de agentic/projeto/intent/ não isenta o arquivo" sh -c "cd '$r' && sh '$dir/verifica-escopo.sh' agentic/projeto/specs/pedidos/tasks/001-criar.md"

r=$(prepara)
printf '# Spec\n**Intent:** agentic/projeto/intent/../src/x.js\n' > "$r/agentic/projeto/specs/pedidos/spec.md"
mkdir -p "$r/src"; echo i > "$r/src/x.js"
tl_espera 1 "Intent com .. não isenta" sh -c "cd '$r' && sh '$dir/verifica-escopo.sh' agentic/projeto/specs/pedidos/tasks/001-criar.md"

r=$(prepara)
printf '# Spec\n**Intent:** `agentic/projeto/intent/001-pedidos.md`\n' > "$r/agentic/projeto/specs/pedidos/spec.md"
mkdir -p "$r/agentic/projeto/intent"; echo i > "$r/agentic/projeto/intent/001-pedidos.md"
tl_espera 0 "Intent entre crases é isento" sh -c "cd '$r' && sh '$dir/verifica-escopo.sh' agentic/projeto/specs/pedidos/tasks/001-criar.md"

# Base posicional pelo merge-base: o que só a base mudou depois do ponto de saída não conta.
r=$(prepara)
echo x > "$r/src/pedidos/criar.py"; git -C "$r" add -A; git -C "$r" commit -q -m "impl 001"
git -C "$r" checkout -q -b pedidos/002
echo y > "$r/src/pedidos/seg.py"; git -C "$r" add -A; git -C "$r" commit -q -m "impl 002"
git -C "$r" checkout -q pedidos/001
mkdir -p "$r/src"; echo o > "$r/src/outro.py"; git -C "$r" add -A; git -C "$r" commit -q -m "001 muda outro"
git -C "$r" checkout -q pedidos/002
tl_espera 0 "base posicional usa merge-base: arquivo que só a base mudou depois não conta" sh -c "cd '$r' && sh '$dir/verifica-escopo.sh' agentic/projeto/specs/pedidos/tasks/001-criar.md pedidos/001"

r=$(prepara)
mkdir -p "$r/agentic/.estado"; echo l > "$r/agentic/.estado/verifica-red.log"
tl_espera 0 "ignora o log do verifica-red (agentic/.estado/verifica-red.log)" sh -c "cd '$r' && sh '$dir/verifica-escopo.sh' agentic/projeto/specs/pedidos/tasks/001-criar.md"

# Evidência 2026-12-01 (executar-report-variante, achado 6): merge de origin/main na branch com main local atrasada
# não pode acusar arquivos do outro PR como fora do escopo.
r=$(prepara)
echo x > "$r/src/pedidos/criar.py"; git -C "$r" add -A; git -C "$r" commit -q -m "impl"
git -C "$r" checkout -q -b tmp-outro main
mkdir -p "$r/src/outro"; echo o > "$r/src/outro/rap.py"; git -C "$r" add -A; git -C "$r" commit -q -m "outro PR na origin/main"
git -C "$r" update-ref refs/remotes/origin/main HEAD
git -C "$r" checkout -q pedidos/001
git -C "$r" branch -q -D tmp-outro
git -C "$r" merge -q --no-edit origin/main
tl_espera 0 "merge de origin/main com main local atrasada não acusa arquivos do outro PR" sh -c "cd '$r' && sh '$dir/verifica-escopo.sh' agentic/projeto/specs/pedidos/tasks/001-criar.md"

# Várias tasks (série do PR por intent): o escopo é a união dos ## Arquivos.
r=$(prepara)
t=agentic/projeto/specs/pedidos/tasks
printf '# Task 002\n**Branch:** pedidos/002\n**Base:** pedidos/001\n\n## Arquivos\n- `src/itens/*`\n' > "$r/$t/002-itens.md"
mkdir -p "$r/src/itens"; echo x > "$r/src/pedidos/criar.py"; echo y > "$r/src/itens/item.py"
git -C "$r" add -A; git -C "$r" commit -q -m "série"
tl_espera 0 "duas tasks: arquivo de cada uma está na união" sh -c "cd '$r' && sh '$dir/verifica-escopo.sh' $t/001-criar.md $t/002-itens.md"
tl_contem "escopo: OK (série: $t/001-criar.md $t/002-itens.md)" "duas tasks: declara a série"
tl_espera 0 "duas tasks com base explícita" sh -c "cd '$r' && sh '$dir/verifica-escopo.sh' $t/001-criar.md $t/002-itens.md main"
tl_espera 1 "uma task só: o arquivo da outra fica fora" sh -c "cd '$r' && sh '$dir/verifica-escopo.sh' $t/002-itens.md"
mkdir -p "$r/outro"; echo z > "$r/outro/c.txt"
tl_espera 1 "duas tasks: arquivo fora da união" sh -c "cd '$r' && sh '$dir/verifica-escopo.sh' $t/001-criar.md $t/002-itens.md"
tl_contem "outro/c.txt" "duas tasks: nomeia o arquivo fora"
tl_contem "fora do escopo da série" "duas tasks: o bloqueio cita a série"
rm -rf "$r/outro"
mkdir -p "$r/agentic/projeto/specs/outra/tasks"; printf '# T\n**Branch:** outra/001\n\n## Arquivos\n- `src/*`\n' > "$r/agentic/projeto/specs/outra/tasks/001-o.md"
tl_espera 2 "tasks de specs diferentes: uso" sh -c "cd '$r' && sh '$dir/verifica-escopo.sh' $t/001-criar.md agentic/projeto/specs/outra/tasks/001-o.md"
tl_contem "mesma spec" "specs diferentes: diz por quê"

# Prova da task no PR por intent (AGENTIC_BASE_TASK): arquivo que veio da principal não é caso de ampliar o escopo.
tl_espera 1 "prova da task: arquivo fora bloqueia" sh -c "cd '$r' && AGENTIC_BASE_TASK=main sh '$dir/verifica-escopo.sh' $t/002-itens.md main"
tl_contem "a principal entra pela branch da primeira task e desce por merge" "prova da task: diz por onde a principal entra"
tl_espera 1 "fora da prova da task: arquivo fora bloqueia" sh -c "cd '$r' && unset AGENTIC_BASE_TASK && sh '$dir/verifica-escopo.sh' $t/002-itens.md main"
tl_nao_contem "a principal entra pela branch" "fora da prova da task: sem a dica"

tl_fim

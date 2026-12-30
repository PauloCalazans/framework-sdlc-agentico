#!/bin/sh
# verifica-escopo.sh <task.md>… [base] — falha se a branch altera arquivo fora da seção "## Arquivos" da task. Com
# várias tasks (a série do PR por intent, todas da mesma spec), o escopo é a união das listas.
# Ampliar o escopo é Ruling do orquestrador: ele atualiza a lista da task e o próximo commit do papel a inclui.
. "$(dirname "$0")/lib-agentic.sh"
cd "$agentic_raiz" || exit 1
uso="uso: verifica-escopo.sh <task.md relativo à raiz>… [base]"
tasks=""; base_arg=""
for a in "$@"; do
  if [ -z "$base_arg" ] && [ -f "$a" ] && case "$a" in *.md) true ;; *) false ;; esac; then
    tasks="$tasks${tasks:+
}$a"
  elif [ -z "$base_arg" ] && [ -n "$a" ]; then
    base_arg=$a
  else
    echo "$uso" >&2; exit 2
  fi
done
[ -n "$tasks" ] || { echo "$uso" >&2; exit 2; }
task=$(printf '%s\n' "$tasks" | head -n 1)
dir_spec=$(dirname "$(dirname "$task")")
printf '%s\n' "$tasks" | while IFS= read -r t; do
  [ "$(dirname "$(dirname "$t")")" = "$dir_spec" ] || exit 1
done || { echo "$uso — as tasks precisam ser da mesma spec" >&2; exit 2; }
if [ "$(printf '%s\n' "$tasks" | wc -l)" -gt 1 ]; then
  rotulo="série: $(printf '%s\n' "$tasks" | tr '\n' ' ' | sed 's/ $//')"
  rotulo_fora="da série $(printf '%s\n' "$tasks" | tr '\n' ' ' | sed 's/ $//')"
else
  rotulo=$task; rotulo_fora="de $task"
fi
if [ -n "$base_arg" ]; then
  base=$(git merge-base HEAD "$base_arg") || agentic_falha "base inválida: $base_arg"
else
  base=$(agentic_base)
fi
[ -n "$base" ] || agentic_falha "sem base de comparação (a branch principal '$BRANCH_PRINCIPAL' existe?)"
git rev-parse --verify -q "$base^{commit}" >/dev/null || agentic_falha "base inválida: $base"
no_meio=$(agentic_principal_no_meio "$base")
base=$(agentic_base_do_diff "$base")

set -f  # padrões com glob não podem ser expandidos contra o disco
padroes=$(printf '%s\n' "$tasks" | while IFS= read -r t; do
  sed -n '/^## Arquivos/,/^## /p' "$t" | sed -n 's/^[[:space:]]*-[[:space:]]*`\{0,1\}\([^` ]*\)`\{0,1\}.*/\1/p'
done)
# Intent referenciado pela spec da task (só ele é isento, não todo agentic/projeto/intent/): o Gate 1 o commita na branch.
intent_spec=
if [ -f "$dir_spec/spec.md" ]; then
  intent_spec=$(sed -n 's/^\*\*Intent:\*\*[[:space:]]*\(.*\)$/\1/p' "$dir_spec/spec.md" | head -n 1 | tr -d '\r' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
  intent_spec=$(printf '%s' "$intent_spec" | sed 's/^`//;s/`$//;s|^\./||')
  case "$intent_spec" in *..*) intent_spec= ;; agentic/projeto/intent/*) ;; *) intent_spec= ;; esac
fi

lista=$( { git -c core.quotepath=off diff --no-renames --name-only "$base" HEAD \
  && git -c core.quotepath=off diff --no-renames --name-only HEAD \
  && git -c core.quotepath=off ls-files --others --exclude-standard; } ) \
  || agentic_falha "falha ao listar arquivos alterados"

fora=$(
  printf '%s\n' "$lista" \
  | sort -u | while IFS= read -r f; do
      [ -n "$f" ] || continue
      case "$f" in "$dir_spec"/*) continue ;; esac
      [ -n "$intent_spec" ] && [ "$f" = "$intent_spec" ] && continue
      case "$f" in agentic/.estado/verify.lock/*|agentic/.estado/verify.log|agentic/.estado/verify-rapido.log|agentic/.estado/verifica-red.log|agentic/.estado/verifica-green.log|agentic/.estado/red-casos.txt|agentic/.estado/execucao/*|agentic/.estado/worktrees/*) continue ;; esac
      dentro=1
      for p in $padroes; do
        case "$f" in $p) dentro=0; break ;; esac
      done
      [ "$dentro" -eq 0 ] || printf '  %s\n' "$f"
    done
)

if [ -n "$fora" ]; then
  echo "agentic: BLOQUEADO — arquivos fora do escopo $rotulo_fora:"
  printf '%s\n' "$fora"
  echo "Ampliar o escopo é decisão do orquestrador (Ruling): pare e pergunte; ele acrescenta o arquivo em '## Arquivos' da task."
  [ -z "$no_meio" ] || echo "Se é arquivo de outra task, em conflito com a principal integrada aqui: resolva o conflito na branch da task dona do arquivo e desça por merge (ciclo, \"PR por intent\")."
  exit 1
fi
echo "escopo: OK ($rotulo)"

#!/bin/sh
# verifica-green.sh [--correcao <commit>] <task.md> — prova do GREEN de uma task no PR por intent: os testes dela passam no commit HEAD.
#   Arquivos: os de teste, com asserção, tocados pelos commits test(red): da task, e os citados nela com → test: e
#   → test (existente):, em linha de CA<n> ou não (→ test: nenhum não entra). Cada um roda pelo mesmo caminho da prova do RED (TESTE_<n>_COMANDO;
#   sem executor, CMD_TESTE_ARQUIVO), com o mesmo preparo, num worktree isolado em HEAD: só o código mudou.
#   Só o código 0 é GREEN; 126 (nada rodou) e 127 (comando ausente) têm mensagem própria. Todos rodam, mesmo depois de uma
#   falha. Sem executor nem CMD_TESTE_ARQUIVO o arquivo sai como "degradado: <arquivo> sem executor", sem cair na suíte.
#   A prova é do commit: mudança não commitada fora de agentic/.estado/ e agentic/projeto/ bloqueia.
#   Reaproveitamento: <git-common-dir>/agentic/green-provados, "<árvore do HEAD> <assinatura do caminho de prova>
#   <arquivo>" por linha. AGENTIC_VERIFY_SEM_CACHE=1 refaz.
#   Lote (opcional): com TESTE_<n>_LOTE, dois ou mais arquivos do executor rodam num comando só, e o resultado de cada um
#   vem do JUnit XML dele (TESTE_<n>_LOTE_RELATORIO). Só passa por ele quem tem relatório gravado ali, com caso e sem falha
#   nem erro (também nas classes aninhadas); quem não passa roda sozinho, e vale esse resultado.
#   --correcao <commit>: a correção do fim da série, contra o commit do completo. Arquivos: os de teste, com asserção, que
#   mudaram desde ele, e os citados na task em linhas "- Correção da série: <o quê> → test (existente): <arquivo>::<nome>".
#   Base da task: AGENTIC_BASE_TASK (exportada pelo verify.sh) ou a divergência com a **Base:** (agentic_base_da_task).
#   Log: agentic/.estado/verifica-green.log; na falha, as últimas 40 linhas daquela execução são repetidas.
. "$(dirname "$0")/lib-agentic.sh"
agentic_scripts=$(cd "$(dirname "$0")" && pwd)
. "$agentic_scripts/lib-prova.sh"
cd "$agentic_raiz" || exit 1
correcao=""
if [ "${1:-}" = --correcao ]; then
  correcao=$(git rev-parse -q --verify "${2:-}^{commit}") || agentic_falha "--correcao: commit inválido: ${2:-<vazio>}"
  shift 2
fi
task=${1:-}
[ -n "$task" ] && [ -f "$task" ] || agentic_falha "task não encontrada: ${task:-<vazio>}"
base=${AGENTIC_BASE_TASK:-}
[ -n "$base$correcao" ] || base=$(agentic_base_da_task "$task") || exit 1
arvore=$(git rev-parse -q --verify 'HEAD^{tree}') || agentic_falha "HEAD sem commit"

suja=$(git -c core.quotepath=off status --porcelain -- . ':(exclude)agentic/.estado' ':(exclude)agentic/projeto' 2>/dev/null)
if [ -n "$suja" ]; then
  echo "agentic: BLOQUEADO — mudança não commitada; a prova do GREEN é do commit:"
  printf '%s\n' "$suja" | head -n 20
  exit 1
fi

tmpd=$(mktemp -d) || agentic_falha "mktemp falhou"
# Interrompido (INT/TERM) ou em qualquer saída: remove o worktree e os temporários.
trap 'prova_fecha; rm -rf "$tmpd"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
prova_inicia agentic/.estado/verifica-green.log "$tmpd"
status=0

: > "$tmpd/lista"; : > "$tmpd/todos"
if [ -n "$correcao" ]; then
  git -c core.quotepath=off diff --name-only --no-renames --diff-filter=d "$correcao" HEAD > "$tmpd/todos" || agentic_falha "falha ao listar o que mudou desde $correcao"
  citados=--testes-correcao
else
  reds=$(agentic_reds_da_task "$base") || agentic_falha "falha ao listar commits"
  if [ -n "$reds" ]; then
    prova_tocados "$reds" > "$tmpd/tocados" || agentic_falha "falha ao listar arquivos dos commits test(red):"
    cut -f2- "$tmpd/tocados" | sort -u > "$tmpd/todos"
  fi
  citados=--testes
fi
if [ -s "$tmpd/todos" ]; then
  conta_em HEAD "$tmpd/todos" > "$tmpd/com" || agentic_falha "falha ao contar asserções em HEAD (git grep com erro; MARCADOR_ASSERCAO='$MARCADOR_ASSERCAO')"
  while read -r n f; do
    case "$f" in docs/*|agentic/projeto/*) continue ;; esac # documentação não é teste, como na prova do RED
    agentic_e_teste "$f" && printf '%s\n' "$f" >> "$tmpd/lista"
  done < "$tmpd/com"
fi
sh "$agentic_scripts/verifica-red.sh" "$citados" "$task" > "$tmpd/citados" || exit 1
while IFS= read -r f; do
  if git cat-file -e "HEAD:$f" 2>/dev/null; then
    printf '%s\n' "$f" >> "$tmpd/lista"
  else
    echo "agentic: BLOQUEADO — $f, citado em $task, não existe em HEAD (renomeado ou apagado?)"
    status=1
  fi
done < "$tmpd/citados"
sort -u "$tmpd/lista" > "$tmpd/provar"
if [ ! -s "$tmpd/provar" ]; then
  [ "$status" -ne 0 ] || echo "verifica-green: nenhum teste a provar em $task (não cita teste e não tem test(red): com asserção em HEAD)"
  exit $status
fi

prova_confere_executores "$(agentic_executores 2>/dev/null)"
prova_id="GREEN $(git rev-parse --short HEAD)"
cache_dir=$(prova_cache_dir); cache_arq=${cache_dir:+$cache_dir/green-provados}
provas=""
if [ "${AGENTIC_VERIFY_SEM_CACHE:-}" != 1 ] && [ -n "$cache_arq" ] && [ -f "$cache_arq" ]; then
  provas=$(awk -v a="$arvore" '{ sub(/\r$/, "") } $1 == a { print substr($0, length(a) + 2) }' "$cache_arq")
fi

# Pendentes: "<tipo>\t<arquivo>" (tipo = n do executor ou a = CMD_TESTE_ARQUIVO).
: > "$tmpd/pend"
while IFS= read -r f; do
  if tipo=$(agentic_executor "$f"); then
    :
  elif [ -n "$CMD_TESTE_ARQUIVO" ]; then
    tipo=a
  else
    echo "degradado: $f sem executor — GREEN não provado (configure TESTE_<n>_* ou CMD_TESTE_ARQUIVO em agentic/config)"
    continue
  fi
  prova_assina "$tipo" || prova_sig=-
  case "$prova_nl$provas$prova_nl" in
    *"$prova_nl$prova_sig $f$prova_nl"*) echo "$prova_id: já provado ($f) (ok)" ;;
    *) printf '%s\t%s\n' "$tipo" "$f" >> "$tmpd/pend" ;;
  esac
done < "$tmpd/provar"
[ -s "$tmpd/pend" ] || exit $status

# guarda_green <tipo> <arquivo>: guarda a prova pela árvore e pelo conteúdo (lib-prova.sh, prova_conteudo).
guarda_green() {
  prova_assina "$1" && [ -n "$cache_arq" ] && mkdir -p "$cache_dir" 2>/dev/null || return 0
  prova_chave "$2"
  { printf '%s %s %s\n' "$arvore" "$prova_sig" "$2"
    [ -z "$prova_ch" ] || printf '%s %s %s\n' "$prova_ch" "$prova_sig" "$2"; } >> "$cache_arq" 2>/dev/null
  return 0
}

# O que falta pela árvore pode ter sido provado noutra com o mesmo conteúdo (retoque de outro teste, documento).
if [ -n "$cache_arq" ] && prova_conteudo HEAD "$tmpd/provar" "$tmpd/pend" \
  && [ "${AGENTIC_VERIFY_SEM_CACHE:-}" != 1 ] && [ -f "$cache_arq" ]; then
  prova_achadas "$cache_arq" "$tmpd/pend" > "$tmpd/achadas"
  while IFS="$prova_tab" read -r tipo f; do
    echo "$prova_id: já provado ($f) (ok), noutro commit com o mesmo conteúdo"
    guarda_green "$tipo" "$f"
  done < "$tmpd/achadas"
  prova_tira "$tmpd/pend" "$tmpd/achadas"
fi
[ -s "$tmpd/pend" ] || exit $status

prova_abre HEAD || agentic_falha "não foi possível criar worktree para o $prova_id"
prova_prepara "$tmpd/pend" || exit 1
# passa_em <tipo> <arquivo>: diz que o arquivo passa e guarda a prova.
passa_em() {
  echo "$prova_id: passa ($2) (ok)"
  prova_viu "$1"; guarda_green "$1" "$2"
}
for tipo in $(cut -f1 "$tmpd/pend" | grep -E '^[0-9]+$' | sort -n -u); do
  [ -n "$(agentic_executor_campo "$tipo" LOTE)" ] || continue
  awk -v n="$tipo" 'BEGIN { FS = "\t" } $1 == n { print substr($0, length($1) + 2) }' "$tmpd/pend" > "$tmpd/lote"
  lote_n=$(wc -l < "$tmpd/lote" | tr -d ' ')
  [ "$lote_n" -ge 2 ] || continue
  prova_lote "$tipo" "$tmpd/lote" > "$tmpd/verdes"
  while IFS= read -r f; do passa_em "$tipo" "$f"; done < "$tmpd/verdes"
  echo "$prova_id: lote do executor $tipo: $(wc -l < "$tmpd/verdes" | tr -d ' ') de $lote_n arquivo(s); quem não passou nele roda sozinho"
  # FILENAME, e não NR == FNR: com nenhum verde, o primeiro arquivo é vazio e os pendentes sumiriam.
  awk -v n="$tipo" 'FILENAME == ARGV[1] { verde[n "\t" $0]; next } !($0 in verde)' "$tmpd/verdes" "$tmpd/pend" > "$tmpd/resto"
  mv "$tmpd/resto" "$tmpd/pend"
done
while IFS="$prova_tab" read -r tipo f; do
  ! prova_parado "$tipo" || continue
  prova_comando "$tipo" "$f"
  prova_executa "$f" "$prova_origem" "$prova_cmd"
  case $prova_rc in
    0) passa_em "$tipo" "$f"; continue ;;
    126) echo "agentic: BLOQUEADO — nada foi provado no $prova_id ($f, código 126): o executor não rodou caso nenhum, ou o comando não é executável: $prova_cmd" ;;
    127) echo "agentic: BLOQUEADO — comando de teste não encontrado no $prova_id (código 127): $prova_cmd" ;;
    *) echo "agentic: BLOQUEADO — $f falha no $prova_id (código $prova_rc)" ;;
  esac
  case $prova_rc in 126|127) prova_ambiente "$tipo" "$f" "$tmpd/pend" ;; esac
  prova_viu "$tipo"; prova_trecho; status=1
done < "$tmpd/pend"
exit $status

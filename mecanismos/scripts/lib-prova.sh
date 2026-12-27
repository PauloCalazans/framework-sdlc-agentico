# lib-prova.sh — a execução de testes por arquivo num worktree isolado, comum à prova do RED (verifica-red.sh) e à do
# GREEN (verifica-green.sh): as duas rodam o mesmo comando, com o mesmo preparo, e só o commit muda.
# Carregar depois da lib-agentic.sh, com agentic_scripts = diretório dos scripts do kit na árvore atual.
# Caminho de prova de um arquivo (tipo): n = executor TESTE_<n>_*; a = CMD_TESTE_ARQUIVO; s = suíte (CMD_TESTE).
# Estado (globais): prova_id ("RED <sha>" ou "GREEN <sha>", nas mensagens e no log), prova_wt (worktree aberto ou
# vazio), prova_saida (saída da última execução), prova_log, prova_rc (código da última execução), prova_sig.

prova_tab=$(printf '\t')
prova_nl='
'
prova_wt=""

# prova_inicia <log> <tmp>: zera o log (sem diretório gravável, descarta) e guarda o diretório temporário de quem chama.
prova_inicia() {
  prova_log=$1; prova_tmp=$2; prova_saida=$2/saida
  { mkdir -p agentic/.estado && : > "$prova_log"; } 2>/dev/null || prova_log=/dev/null
}

# prova_confere_executores <ns>: bloqueia executor sem COMANDO (o eval vazio daria 0, um GREEN sem prova) ou com RC_RED
# não numérico.
prova_confere_executores() {
  for prova_n in $1; do
    [ -n "$(agentic_executor_campo "$prova_n" COMANDO)" ] || agentic_falha "TESTE_${prova_n}_COMANDO vazio em agentic/config"
    prova_v=$(agentic_executor_campo "$prova_n" RC_RED)
    case $prova_v in *[!0-9]*) agentic_falha "TESTE_${prova_n}_RC_RED não numérico em agentic/config: $prova_v" ;; esac
  done
}

# prova_tocados <shas>: arquivos tocados por cada commit (um sha por linha), "<sha>\t<arquivo>", numa chamada só do git.
prova_tocados() {
  printf '%s\n' "$1" > "$prova_tmp/shas"
  git -c core.quotepath=off diff-tree --stdin --name-only -r < "$prova_tmp/shas" > "$prova_tmp/diff" || return 1
  awk 'NR == FNR { sha[$0]; next } ($0 in sha) { c = $0; next } { print c "\t" $0 }' "$prova_tmp/shas" "$prova_tmp/diff"
}

# conta_em <rev> <lista>: "<n> <arquivo>" por arquivo da lista que tem asserção na revisão, com um git grep só (mais de
# um apenas se a lista não couber na linha de comando); quem não aparece tem zero. Retorna 1 se o git grep falhar.
conta_em() {
  [ -s "$2" ] || return 0
  sed 's/^/:(literal)/' "$2" | tr '\n' '\0' \
    | CE_REV=$1 CE_MARCADOR=$MARCADOR_ASSERCAO xargs -0 sh -c '
        git -c core.quotepath=off grep -c -E -e "$CE_MARCADOR" "$CE_REV" -- "$@" 2>/dev/null; [ $? -le 1 ]' sh > "$prova_tmp/grep" \
    || return 1
  CE_REV=$1 awk 'BEGIN { p = length(ENVIRON["CE_REV"]) + 2 }
    { n = $0; sub(/.*:/, "", n); f = substr($0, p); sub(/:[0-9]+$/, "", f); print n " " f }' "$prova_tmp/grep"
}

# prova_cache_dir: imprime o <git-common-dir>/agentic, compartilhado entre worktrees; vazio se o git não disser.
prova_cache_dir() {
  pc_d=$(git rev-parse --git-common-dir 2>/dev/null | tr -d '\r')
  case "$pc_d" in
    "") ;;
    /*|?:*) printf '%s/agentic\n' "$pc_d" ;;
    *) printf '%s/%s/agentic\n' "$agentic_raiz" "$pc_d" ;;
  esac
}

# prova_assina <tipo>: deixa em prova_sig o hash do caminho de prova: n → os quatro campos do bloco; a ou s →
# CMD_PREPARAR_TESTE, CMD_TESTE_ARQUIVO e CMD_TESTE. Calculado uma vez por tipo. 1 (e vazio) se o hash falhar.
prova_assina() {
  eval "prova_sig=\${prova_sig_$1:-}"
  [ -z "$prova_sig" ] || return 0
  case $1 in
    a|s) prova_sig=$(printf '%s\n%s\n%s\n' "$CMD_PREPARAR_TESTE" "$CMD_TESTE_ARQUIVO" "$CMD_TESTE" | git hash-object --stdin) ;;
    *) eval "prova_sig=\$(printf '%s\n%s\n%s\n%s\n' \"\${TESTE_${1}_PADROES:-}\" \"\${TESTE_${1}_PREPARO:-}\" \
         \"\${TESTE_${1}_COMANDO:-}\" \"\${TESTE_${1}_RC_RED:-}\" | git hash-object --stdin)" ;;
  esac
  [ -n "$prova_sig" ] || return 1
  eval "prova_sig_$1=\$prova_sig"
}

# aspas <texto>: o texto entre aspas simples, pronto para eval.
aspas() { printf "'%s'" "$(printf '%s' "$1" | sed "s/'/'\\\\''/g")"; }

# troca <texto> <marca> <valor>: cada ocorrência literal da marca trocada pelo valor (o valor não é relido).
troca() {
  tr_resto=$1; tr_saida=""
  while :; do
    case "$tr_resto" in
      *"$2"*) tr_saida="$tr_saida${tr_resto%%"$2"*}$3"; tr_resto=${tr_resto#*"$2"} ;;
      *) break ;;
    esac
  done
  printf '%s%s' "$tr_saida" "$tr_resto"
}

# classe_jvm <caminho no disco> <arquivo>: nome qualificado JVM — linha "package" do arquivo + nome sem extensão;
# arquivo sem "package" dá só o nome.
classe_jvm() {
  cj_nome=${2##*/}; cj_nome=${cj_nome%.*}
  cj_pac=$(tr -d '\r' < "$1" 2>/dev/null | sed -n 's/^[[:space:]]*package[[:space:]][[:space:]]*\([A-Za-z0-9_.]*\).*/\1/p' | head -n 1)
  printf '%s\n' "${cj_pac:+$cj_pac.}$cj_nome"
}

# comando_arquivo <modelo> <arquivo> [worktree]: o modelo com cada {} trocado pelo caminho entre aspas simples,
# {kit} pelo diretório dos scripts do kit na árvore atual (também entre aspas simples) e, com o worktree
# (executor), cada {classe} pela classe JVM do arquivo, entre aspas simples.
comando_arquivo() {
  cf_saida=$1
  if [ -n "${3:-}" ]; then
    case "$cf_saida" in *"{classe}"*) cf_saida=$(troca "$cf_saida" '{classe}' "$(aspas "$(classe_jvm "$3/$2" "$2")")") ;; esac
  fi
  case "$cf_saida" in *"{kit}"*) cf_saida=$(troca "$cf_saida" '{kit}' "$(aspas "$agentic_scripts")") ;; esac
  troca "$cf_saida" '{}' "$(aspas "$2")"
}

# prova_abre <commit>: cria o worktree isolado no commit (prova_wt), com as ajudas do kit que ele ainda não tem.
# Quem abre fecha: entre prova_abre e prova_fecha não há saída sem prova_fecha. 1 se o git não criar.
prova_abre() {
  prova_wt=$(mktemp -d) || { prova_wt=""; return 1; }
  rmdir "$prova_wt"
  git worktree add -q --detach "$prova_wt" "$1" || { prova_wt=""; return 1; }
  for pa_ajuda in red-junit.sh red-saida.sh; do
    if [ ! -f "$prova_wt/agentic/mecanismos/scripts/$pa_ajuda" ] && [ -f "$agentic_scripts/$pa_ajuda" ]; then
      mkdir -p "$prova_wt/agentic/mecanismos/scripts" 2>/dev/null \
        && cp "$agentic_scripts/$pa_ajuda" "$prova_wt/agentic/mecanismos/scripts/$pa_ajuda" 2>/dev/null || true
    fi
  done
}
prova_fecha() {
  [ -n "$prova_wt" ] || return 0
  git worktree remove --force "$prova_wt" >/dev/null 2>&1 || git worktree prune >/dev/null 2>&1
  prova_wt=""
}

# prova_executa <rotulo> <origem> <comando>: roda o comando na raiz do worktree, com </dev/null (um comando que lê
# stdin não pode consumir a lista de arquivos); anexa a seção ao log e deixa o código em prova_rc.
prova_executa() {
  ex_ini=$(date +%s)
  ( cd "$prova_wt" && eval "$3" ) >"$prova_saida" 2>&1 </dev/null
  prova_rc=$?
  { echo "== $prova_id $1 ($2)"; cat "$prova_saida"; echo "-- $prova_rc em $(( $(date +%s) - ex_ini )) s"; } >> "$prova_log" 2>/dev/null
  return 0
}
prova_trecho() { echo "== (falhou; últimas 40 linhas)"; tail -n 40 "$prova_saida"; }

# prova_prepara <pendentes>: o preparo dos arquivos pendentes ("<tipo>\t<arquivo>", um por linha): o TESTE_<n>_PREPARO
# de cada executor usado (distintos, na ordem de n) e o CMD_PREPARAR_TESTE quando há prova por CMD_TESTE_ARQUIVO ou
# pela suíte. Na primeira falha, diz por quê e retorna 1: sem preparo não há evidência.
prova_prepara() {
  pp_vistos=$prova_nl
  for pp_n in $(cut -f1 "$1" | grep -E '^[0-9]+$' | sort -n -u); do
    pp_c=$(agentic_executor_campo "$pp_n" PREPARO)
    [ -n "$pp_c" ] || continue
    case "$pp_vistos" in *"$prova_nl$pp_c$prova_nl"*) continue ;; esac
    pp_vistos="$pp_vistos$pp_c$prova_nl"
    prova_executa preparo "executor $pp_n" "$pp_c"
    if [ "$prova_rc" -ne 0 ]; then
      echo "agentic: BLOQUEADO — TESTE_${pp_n}_PREPARO falhou no $prova_id; não há evidência."
      prova_trecho; return 1
    fi
  done
  if [ -n "$CMD_PREPARAR_TESTE" ] && grep -q "^[as]$prova_tab" "$1"; then
    prova_executa preparo CMD_PREPARAR_TESTE "$CMD_PREPARAR_TESTE"
    if [ "$prova_rc" -ne 0 ]; then
      echo "agentic: BLOQUEADO — CMD_PREPARAR_TESTE falhou no $prova_id; não há evidência."
      prova_trecho; return 1
    fi
  fi
  return 0
}

# prova_comando <tipo> <arquivo>: deixa o comando em prova_cmd, o rótulo em prova_rot e a origem em prova_origem.
prova_comando() {
  case $1 in
    s) prova_cmd=$CMD_TESTE; prova_rot="suíte inteira"; prova_origem=CMD_TESTE ;;
    a) prova_cmd=$(comando_arquivo "$CMD_TESTE_ARQUIVO" "$2"); prova_rot=$2; prova_origem=CMD_TESTE_ARQUIVO ;;
    *) prova_cmd=$(comando_arquivo "$(agentic_executor_campo "$1" COMANDO)" "$2" "$prova_wt"); prova_rot=$2
       prova_origem="executor $1" ;;
  esac
}

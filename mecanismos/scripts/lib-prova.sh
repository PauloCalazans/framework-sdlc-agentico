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
    # Lote: um relatório comum a todos daria por verde quem não rodou.
    prova_v=$(agentic_executor_campo "$prova_n" LOTE); prova_r=$(agentic_executor_campo "$prova_n" LOTE_RELATORIO)
    [ -n "$prova_v$prova_r" ] || continue
    case "$prova_v" in *"{classes}"*|*"{arquivos}"*) ;; *) agentic_falha "TESTE_${prova_n}_LOTE precisa citar {classes} ou {arquivos} em agentic/config" ;; esac
    case "$prova_r" in *"{classe}"*|*"{}"*) ;; *) agentic_falha "TESTE_${prova_n}_LOTE_RELATORIO precisa de {classe} ou {} (um relatório por arquivo) em agentic/config" ;; esac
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

# prova_conteudo <commit> <lista> <pendentes>: grava em $prova_tmp/chaves, "<arquivo>\t<chave>", a chave de conteúdo de cada
# pendente ("<tipo>\t<arquivo>"; a suíte não tem). A chave junta o arquivo e a árvore do commit sem a documentação (docs/,
# agentic/projeto/) e sem os testes independentes da lista. Independente: a linguagem obriga a citar o arquivo para reusar o
# que está nele, e nenhum outro arquivo da árvore, fora a documentação, traz o nome dele (sem extensão). A documentação entra
# na chave de quem a cita ("/docs", entre aspas, é rota, e não a pasta), ou de todos quando a cita qualquer outro arquivo que
# não seja .md, do kit ou do adaptador. O documento da task (agentic/projeto/**/tasks/) só entra na de quem cita
# agentic/projeto: ele muda a cada papel, e nenhum código o lê.
# Limite: dependência que não cita o arquivo (teste de arquitetura que varre as classes) só aparece no completo.
# 1 se o git falhar: sem chave, não há reaproveitamento nem gravação por conteúdo.
prova_conteudo() {
  : > "$prova_tmp/chaves"; prova_chaves=""
  git -c core.quotepath=off ls-tree -r --full-tree "$1" > "$prova_tmp/arvore" || return 1
  # conftest, __init__, index, setup* e flutter_test_config são carregados sem que ninguém os cite.
  awk '{ n = $0; sub(/.*\//, "", n) }
    n ~ /\.(py|js|jsx|mjs|cjs|ts|tsx|dart|java)$/ && n !~ /^(conftest|__init__|index|setup[^.]*|flutter_test_config)\./ {
      sub(/\.[^.]*$/, "", n); print n "\t" $0 }' "$2" > "$prova_tmp/nomes"
  : > "$prova_tmp/citacoes.z"
  # git grep: 1 é "nenhum"; mais que isso é falha, e nunca "ninguém cita".
  if [ -s "$prova_tmp/nomes" ]; then
    cut -f1 "$prova_tmp/nomes" | sort -u > "$prova_tmp/nomes.u"
    git -c core.quotepath=off grep -I -F -z -f "$prova_tmp/nomes.u" "$1" -- . ':(exclude,top)docs' ':(exclude,top)agentic/projeto' \
      > "$prova_tmp/citacoes.z" 2>/dev/null
    [ $? -le 1 ] || return 1
  fi
  tr '\000' '\t' < "$prova_tmp/citacoes.z" > "$prova_tmp/citacoes"
  git -c core.quotepath=off grep -I -l -E -e "docs[/\\\\]|(^|[^A-Za-z0-9_/-]|[^\"']/)docs(\$|[^A-Za-z0-9_-])|agentic[\"'/\\\\, ]+projeto" \
    "$1" > "$prova_tmp/le-doc" 2>/dev/null
  [ $? -le 1 ] || return 1
  git -c core.quotepath=off grep -I -l -E -e "agentic[\"'/\\\\, ]+projeto" "$1" > "$prova_tmp/le-projeto" 2>/dev/null
  [ $? -le 1 ] || return 1
  rm -rf "$prova_tmp/partes"; mkdir "$prova_tmp/partes" || return 1
  PC_P=$1 awk -F '\t' -v base="$prova_tmp/partes/base" -v docs="$prova_tmp/partes/docs" -v tarefa="$prova_tmp/partes/tarefa" '
    BEGIN { p = length(ENVIRON["PC_P"]) + 2; printf "" > base; printf "" > docs; printf "" > tarefa }
    FILENAME ~ /nomes$/ { stem[$2] = $1; next }
    FILENAME ~ /citacoes$/ { f = substr($1, p); t = substr($0, length($1) + 2)
      for (x in stem) if (x != f && !(x in citado) && index(t, stem[x])) citado[x]; next }
    FILENAME ~ /le-doc$/ { ledoc[substr($0, p)] = 1; next }
    FILENAME ~ /le-projeto$/ { ledoc[substr($0, p)] = 2; next }
    FILENAME ~ /arvore$/ { f = $2; split($1, m, " ")
      if (f ~ /^agentic\/projeto\/(.*\/)?tasks\//) { print > tarefa; next }
      if (f ~ /^(docs|agentic\/projeto)\//) { print > docs; next }
      blob[f] = m[3]
      if ((f in stem) && !(f in citado)) next
      print > base
      if ((f in ledoc) && f !~ /\.md$/ && (f == "agentic/config" || f !~ /^(agentic|\.claude|\.agents|\.codex|\.github)\//)) todos = 1
      next }
    $1 != "s" && ($2 in blob) { print $2 "\t" blob[$2] "\t" (($2 in ledoc) && ledoc[$2] > todos ? ledoc[$2] : todos + 0) }
  ' "$prova_tmp/nomes" "$prova_tmp/citacoes" "$prova_tmp/le-doc" "$prova_tmp/le-projeto" "$prova_tmp/arvore" "$3" > "$prova_tmp/blobs" || return 1
  pc_h=$(cd "$prova_tmp/partes" && git hash-object --no-filters -- base docs tarefa) || return 1
  pc_h=$(printf '%s' "$pc_h" | tr -s '\r\n' '  ')
  awk -F '\t' -v h="$pc_h" 'BEGIN { split(h, x, " ") }
    { print $1 "\tc" substr(x[1], 1, 20) "." substr($2, 1, 20) ($3 ? "." substr(x[2], 1, 20) : "") ($3 == 2 ? "." substr(x[3], 1, 20) : "") }
  ' "$prova_tmp/blobs" > "$prova_tmp/chaves"
  prova_chaves=$prova_nl$(cat "$prova_tmp/chaves")$prova_nl
}
# prova_chave <arquivo>: deixa em prova_ch a chave de conteúdo dele, calculada antes pela prova_conteudo; vazia se não
# houver. Sem processo: roda uma vez por arquivo.
prova_chaves=""
prova_chave() {
  prova_ch=${prova_chaves#*"$prova_nl$1$prova_tab"}
  if [ "$prova_ch" = "$prova_chaves" ]; then prova_ch=""; else prova_ch=${prova_ch%%"$prova_nl"*}; fi
}
# prova_achadas <cache> <pendentes>: os pendentes provados noutro commit com a mesma chave e a mesma assinatura.
prova_achadas() {
  : > "$prova_tmp/assinaturas"
  for pa_t in $(cut -f1 "$2" | sort -u); do
    prova_assina "$pa_t" && printf '%s\t%s\n' "$pa_t" "$prova_sig" >> "$prova_tmp/assinaturas"
  done
  awk '{ sub(/\r$/, "") }
    FILENAME ~ /chaves$/ { split($0, c, "\t"); chave[c[1]] = c[2]; next }
    FILENAME ~ /assinaturas$/ { split($0, c, "\t"); sig[c[1]] = c[2]; next }
    FILENAME == ARGV[3] { tem[$0]; next }
    { split($0, c, "\t"); if ((c[2] in chave) && ((chave[c[2]] " " sig[c[1]] " " c[2]) in tem)) print }
  ' "$prova_tmp/chaves" "$prova_tmp/assinaturas" "$1" "$2"
}
# prova_tira <pendentes> <arquivo com linhas>: tira dos pendentes essas linhas.
prova_tira() {
  awk 'FILENAME == ARGV[1] { fora[$0]; next } !($0 in fora)' "$2" "$1" > "$prova_tmp/resto" && mv "$prova_tmp/resto" "$1"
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

# prova_ambiente <tipo> <arquivo> <pendentes>: chamada quando a execução não rodou caso nenhum (126, 127). Se foi a primeira do
# tipo, a causa provável é o ambiente ou o comando: os outros arquivos dele não rodam (prova_parado), e a mensagem diz quantos.
prova_vistos=" "; prova_parados=" "
prova_ambiente() {
  case "$prova_vistos" in *" $1 "*) return 0 ;; esac
  pa_n=$(($(grep -c "^$1$prova_tab" "$3") - 1))
  [ "$pa_n" -gt 0 ] || return 0
  prova_parados="$prova_parados$1 "
  echo "  Nenhum caso rodou já no primeiro arquivo: veja abaixo se é o ambiente, o comando ou o próprio arquivo. $pa_n arquivo(s) do $prova_origem não rodaram; corrija e rode de novo."
}
prova_viu() { prova_vistos="$prova_vistos$1 "; }
prova_parado() { case "$prova_parados" in *" $1 "*) return 0 ;; esac; return 1; }

# prova_comando <tipo> <arquivo>: deixa o comando em prova_cmd, o rótulo em prova_rot e a origem em prova_origem.
prova_comando() {
  case $1 in
    s) prova_cmd=$CMD_TESTE; prova_rot="suíte inteira"; prova_origem=CMD_TESTE ;;
    a) prova_cmd=$(comando_arquivo "$CMD_TESTE_ARQUIVO" "$2"); prova_rot=$2; prova_origem=CMD_TESTE_ARQUIVO ;;
    *) prova_cmd=$(comando_arquivo "$(agentic_executor_campo "$1" COMANDO)" "$2" "$prova_wt"); prova_rot=$2
       prova_origem="executor $1" ;;
  esac
}

# junit_verde <xml>: 0 se o relatório existe, tem caso e nem ele nem o das classes aninhadas (<nome>$<Dentro>.xml) traz
# falha ou erro; 2 se algum traz; 1 nos outros casos.
junit_verde() {
  jv_casos=0
  for jv_x in "$1" "${1%.xml}"'$'*.xml; do
    [ -f "$jv_x" ] || continue
    ! grep -qE '<(failure|error)([[:space:]/>]|$)' "$jv_x" || return 2
    ! grep -qE '<testcase([[:space:]/>]|$)' "$jv_x" || jv_casos=1
  done
  [ -f "$1" ] && [ "$jv_casos" -eq 1 ]
}

# prova_lote <n> <lista>: roda o TESTE_<n>_LOTE com os arquivos da lista e imprime os que passaram. O relatório de cada um é
# apagado antes: só conta o que esta execução gravou. Relatório que serve a mais de um arquivo (classes homônimas) não prova
# nenhum deles. Código diferente de zero que nenhum relatório explica (compilação,
# queda da JVM) não prova ninguém.
prova_lote() {
  pl_modelo=$(agentic_executor_campo "$1" LOTE); pl_rel=$(agentic_executor_campo "$1" LOTE_RELATORIO)
  pl_arqs=""; pl_classes=""; : > "$prova_tmp/relatorios"
  while IFS= read -r pl_f; do
    pl_c=$(classe_jvm "$prova_wt/$pl_f" "$pl_f")
    pl_arqs="$pl_arqs${pl_arqs:+ }$(aspas "$pl_f")"; pl_classes="$pl_classes${pl_classes:+,}$pl_c"
    pl_x=$prova_wt/$(troca "$(troca "$pl_rel" '{classe}' "$pl_c")" '{}' "$pl_f")
    rm -f "$pl_x" "${pl_x%.xml}"'$'*.xml
    printf '%s\t%s\n' "$pl_x" "$pl_f" >> "$prova_tmp/relatorios"
  done < "$2"
  pl_cmd=$(troca "$pl_modelo" '{classes}' "$(aspas "$pl_classes")")
  pl_cmd=$(troca "$pl_cmd" '{kit}' "$(aspas "$agentic_scripts")")
  pl_cmd=$(troca "$pl_cmd" '{arquivos}' "$pl_arqs")
  # Sem diferença de maiúsculas: no Windows e no macOS, é o mesmo arquivo.
  awk -F '\t' '{ k = tolower($1); n[k]++; r[NR] = $1; f[NR] = $2; c[NR] = k }
    END { for (i = 1; i <= NR; i++) print (n[c[i]] > 1 ? "repetido" : "so") "\t" r[i] "\t" f[i] }' "$prova_tmp/relatorios" > "$prova_tmp/relatorios.u"
  prova_executa "lote" "executor $1: $pl_classes" "$pl_cmd"
  pl_falha=0; : > "$prova_tmp/lote-verdes"
  while IFS="$prova_tab" read -r pl_u pl_x pl_f; do
    junit_verde "$pl_x"
    case $?$pl_u in 0so) printf '%s\n' "$pl_f" >> "$prova_tmp/lote-verdes" ;; 2*) pl_falha=1 ;; esac
  done < "$prova_tmp/relatorios.u"
  [ "$prova_rc" -ne 0 ] && [ "$pl_falha" -eq 0 ] || cat "$prova_tmp/lote-verdes"
}

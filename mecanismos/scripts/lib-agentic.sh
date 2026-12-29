# lib-agentic.sh — configuração e funções comuns aos hooks e scripts do framework.
# Carregar com ". lib-agentic.sh". Lê <raiz>/agentic/config sobre os padrões abaixo.
agentic_raiz=$(git rev-parse --show-toplevel 2>/dev/null) || {
  echo "agentic: BLOQUEADO — fora de um repositório git" >&2
  exit 1
}

BRANCH_PRINCIPAL="main"
BRANCHES_PROTEGIDAS="main master"
DIRS_TESTE="tests/ test/"
MARCADOR_DESABILITADO=""
MARCADOR_ASSERCAO="assert|expect"
RELATORIO_TESTES=""
CMD_PREPARAR_TESTE=""
CMD_TESTE=""
CMD_TESTE_ARQUIVO=""
CMD_VERIFY_STACK=""
CMD_VERIFY_RAPIDO=""
CMD_VALIDA_CONTRATO=""
CAMINHOS_N3=""
GITLEAKS_BIN="gitleaks"
PR_POR="task"
PROVA_DA_TASK=""
# Executores TESTE_<n>_* só valem do agentic/config (superfície protegida): os herdados do ambiente são apagados.
for agentic_v in $(set | sed -nE 's/^(TESTE_[0-9]+_(PADROES|PREPARO|COMANDO|RC_RED|LOTE|LOTE_RELATORIO))=.*/\1/p'); do
  unset "$agentic_v"
done

if [ -f "$agentic_raiz/agentic/config" ]; then
  . "$agentic_raiz/agentic/config"
fi

# agentic_branch_protegida <branch>: retorna 0 se a branch está em BRANCHES_PROTEGIDAS.
agentic_branch_protegida() {
  for agentic_b in $BRANCHES_PROTEGIDAS; do
    [ "$1" = "$agentic_b" ] && return 0
  done
  return 1
}

# agentic_falha <mensagem>: bloqueia com mensagem padronizada.
agentic_falha() {
  printf 'agentic: BLOQUEADO — %s\n' "$*" >&2
  exit 1
}

# agentic_task_da_branch [branch]: a task (agentic/projeto/specs/*/tasks/*.md) cuja primeira linha **Branch:** é a
# branch dada (ou a atual), comparada como texto, sem crases, \r nem espaço nas pontas. Imprime o caminho da primeira
# (ordem do glob); nada se nenhuma. Um awk para todas as tasks. Usada pelo verify, verifica-red e agentic_base_task.
agentic_task_da_branch() {
  agentic_tb=${1:-$(git symbolic-ref --short -q HEAD)}
  [ -n "$agentic_tb" ] || return 0
  awk -v b="$agentic_tb" '
    FNR == 1 { t = 0 }
    !t && /^\*\*Branch:\*\*/ {
      t = 1; v = $0; sub(/^\*\*Branch:\*\*[ \t]*/, "", v); gsub(/[\r`]/, "", v); sub(/[ \t]*$/, "", v)
      if (v == b) { print FILENAME; exit }
    }' agentic/projeto/specs/*/tasks/*.md 2>/dev/null
  return 0
}

# agentic_pr_por: "task" (padrão; ausente ou vazio) ou "intent" (um PR por spec, tasks numa série de branches
# empilhadas; ciclo, "PR por intent"). Tira \r e espaço nas pontas. Outro valor: BLOQUEADO em stderr e retorno 1
# (sem exit: quem chama em $(…) decide).
agentic_pr_por() {
  agentic_pp=$(printf '%s' "${PR_POR:-}" | tr -d '\r' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
  case "$agentic_pp" in
    ""|task) echo task ;;
    intent) echo intent ;;
    *) echo "agentic: BLOQUEADO — PR_POR inválido: '$agentic_pp' (aceitos: task, intent)" >&2; return 1 ;;
  esac
}

# agentic_prova_da_task: "agente" (padrão; ausente ou vazio: na task vale a rodada do dev, e o completo prova o RED que faltar)
# ou "script" (o verify da task roda os testes dela).
agentic_prova_da_task() {
  agentic_pt=$(printf '%s' "${PROVA_DA_TASK:-}" | tr -d '\r' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
  case "$agentic_pt" in
    ""|agente) echo agente ;;
    script) echo script ;;
    *) echo "agentic: BLOQUEADO — PROVA_DA_TASK inválido: '$agentic_pt' (aceitos: agente, script)" >&2; return 1 ;;
  esac
}

# agentic_verify_revisor: "completo" (padrão; ausente ou vazio) ou "rapido" — nível do revisor diff (verify.sh --revisor).
agentic_verify_revisor() {
  agentic_vr=$(printf '%s' "${VERIFY_REVISOR:-}" | tr -d '\r' | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
  case "$agentic_vr" in
    ""|completo) echo completo ;;
    rapido) echo rapido ;;
    *) echo "agentic: BLOQUEADO — VERIFY_REVISOR inválido: '$agentic_vr' (aceitos: completo, rapido)" >&2; return 1 ;;
  esac
}

# agentic_base_da <task.md>: a **Base:** declarada na task, sem crases, \r nem espaço nas pontas; vazio se não há.
agentic_base_da() {
  sed -n 's/^\*\*Base:\*\*[[:space:]]*//p' "$1" | head -n 1 | tr -d '\r`' | sed 's/[[:space:]]*$//'
}

# agentic_campo <arquivo> <Campo>: valor da primeira linha **Campo:** do arquivo, sem crases, \r nem espaço nas pontas.
agentic_campo() {
  sed -n "s/^\*\*$2:\*\*[[:space:]]*//p" "$1" | head -n 1 | tr -d '\r`' | sed 's/[[:space:]]*$//'
}

# agentic_rel <caminho>: o caminho relativo à raiz, sem ./ no início (absoluto dentro da raiz vira relativo), como os
# caminhos que agentic_task_da_branch devolve; comparar a spec de duas tasks é comparar texto.
agentic_rel() {
  agentic_rl=$1
  case "$agentic_rl" in "$agentic_raiz"/*) agentic_rl=${agentic_rl#"$agentic_raiz"/} ;; esac
  while :; do case "$agentic_rl" in ./*) agentic_rl=${agentic_rl#./} ;; *) break ;; esac; done
  printf '%s\n' "$agentic_rl"
}

# agentic_serie <task.md>: os caminhos da série da task (PR por intent), um por linha, da primeira até ela. Segue a
# **Base:** até a task cujo **Branch:** casa, só pelos arquivos de task (sem depender de ref local ou remota).
# Retorna 1, com BLOQUEADO em stderr, quando uma **Base:** não tem task, aponta para outra spec ou fecha um ciclo.
agentic_serie() {
  agentic_s_t=$(agentic_rel "$1"); agentic_s_lista=$agentic_s_t
  while :; do
    agentic_s_b=$(agentic_base_da "$agentic_s_t")
    [ -n "$agentic_s_b" ] || break
    agentic_s_a=$(agentic_task_da_branch "$agentic_s_b")
    if [ -z "$agentic_s_a" ]; then
      echo "agentic: BLOQUEADO — série: **Base:** $agentic_s_b de $agentic_s_t sem task com esse **Branch:**" >&2
      return 1
    fi
    if [ "$(dirname "$(dirname "$agentic_s_a")")" != "$(dirname "$(dirname "$agentic_s_t")")" ]; then
      echo "agentic: BLOQUEADO — série: $agentic_s_t e $agentic_s_a são de specs diferentes" >&2
      return 1
    fi
    if printf '%s\n' "$agentic_s_lista" | grep -qxF -- "$agentic_s_a"; then
      echo "agentic: BLOQUEADO — série: ciclo em **Base:** a partir de $1" >&2
      return 1
    fi
    agentic_s_lista=$(printf '%s\n%s' "$agentic_s_a" "$agentic_s_lista")
    agentic_s_t=$agentic_s_a
  done
  printf '%s\n' "$agentic_s_lista"
}

# agentic_raiz_principal: a árvore principal do repositório (a primeira de git worktree list), também quando o script
# roda num worktree; sem ela, a raiz atual.
agentic_raiz_principal() {
  agentic_rp=$(git worktree list --porcelain 2>/dev/null | sed -n '1s/^worktree //p')
  [ -n "$agentic_rp" ] && [ -d "$agentic_rp" ] || agentic_rp=$agentic_raiz
  printf '%s\n' "$agentic_rp"
}
# agentic_auto_mode: caminho do agentic/auto-mode, local e fora do git, lido sempre da árvore principal (ciclo,
# "Modo automático"); um auto-mode criado dentro de um worktree é ignorado.
agentic_auto_mode() { printf '%s/agentic/auto-mode\n' "$(agentic_raiz_principal)"; }
# agentic_auto_chave <chave>: valor da primeira linha "<chave>:" do auto-mode, sem \r nem espaço nas pontas; vazio
# sem o arquivo.
agentic_auto_chave() {
  agentic_am=$(agentic_auto_mode)
  [ -f "$agentic_am" ] || return 0
  sed -n "s/^$1:[[:space:]]*//p" "$agentic_am" | head -n 1 | tr -d '\r' | sed 's/[[:space:]]*$//'
}
# agentic_auto_ligado: 0 quando o auto-mode da árvore principal tem enabled: true (exato; true_foo não liga).
agentic_auto_ligado() { [ "$(agentic_auto_chave enabled)" = true ]; }

# agentic_time_data: data (AAAA-MM-DD) da composição atual do time no agentic/time.md da árvore principal, local e fora
# do git (modelos.md, "Onde fica o time"); vazio sem o arquivo ou com ele por preencher.
agentic_time_data() {
  agentic_tm=$(agentic_raiz_principal)/agentic/time.md
  [ -f "$agentic_tm" ] || return 0
  grep '^## Atual' "$agentic_tm" | head -n 1 | grep -oE '[0-9]{4}-[0-9]{2}-[0-9]{2}' | head -n 1
}

# agentic_base_task: imprime a ref da **Base:** da task da branch atual (branch empilhada) enquanto ela
# não estiver integrada na principal (local ou origin/); senão, nada (quem chama cai para a principal). Nunca falha.
# Com $1 (caminho de uma task), usa essa task em vez de procurar pela branch. Com PR_POR=intent, nada: a série
# inteira é conferida contra a principal (ciclo, "PR por intent").
agentic_base_task() {
  [ "$(agentic_pr_por 2>/dev/null)" = intent ] && return 0
  agentic_t=${1:-}
  [ -n "$agentic_t" ] || agentic_t=$(agentic_task_da_branch)
  [ -n "$agentic_t" ] || return 0
  agentic_bt=$(sed -n 's/^\*\*Base:\*\*[[:space:]]*//p' "$agentic_t" | head -n 1 | tr -d '\r`' | sed 's/[[:space:]]*$//')
  [ -n "$agentic_bt" ] || return 0
  for agentic_c in "$agentic_bt" "origin/$agentic_bt"; do
    if git rev-parse --verify -q "$agentic_c^{commit}" >/dev/null; then
      for agentic_pr in "$BRANCH_PRINCIPAL" "origin/$BRANCH_PRINCIPAL"; do
        git rev-parse --verify -q "$agentic_pr^{commit}" >/dev/null 2>&1 || continue
        git merge-base --is-ancestor "$agentic_c" "$agentic_pr" && return 0
      done
      printf '%s\n' "$agentic_c"
      return 0
    fi
  done
  return 0
}

# agentic_base: ponto de divergência entre HEAD e a base de comparação. Ordem: AGENTIC_BASE, a **Base:**
# da task (branch empilhada ainda não integrada) e a principal (local ou origin/). Quando ambas existem e
# HEAD já integrou uma origin/<principal> estritamente à frente da principal local, prefere o merge-base
# com origin/<principal> (evita acusar arquivos de outro PR já integrado quando a principal local está atrás).
agentic_base() {
  agentic_ref=${AGENTIC_BASE:-}
  [ -n "$agentic_ref" ] || agentic_ref=$(agentic_base_task)
  if [ -n "$agentic_ref" ]; then
    git merge-base HEAD "$agentic_ref" 2>/dev/null
    return
  fi
  agentic_ml=$(git merge-base HEAD "$BRANCH_PRINCIPAL" 2>/dev/null)
  agentic_mr=$(git merge-base HEAD "origin/$BRANCH_PRINCIPAL" 2>/dev/null)
  if [ -n "$agentic_ml" ] && [ -n "$agentic_mr" ]; then
    if [ "$agentic_ml" != "$agentic_mr" ] && git merge-base --is-ancestor "$agentic_ml" "$agentic_mr" 2>/dev/null; then
      printf '%s\n' "$agentic_mr"
    else
      printf '%s\n' "$agentic_ml"
    fi
  elif [ -n "$agentic_ml" ]; then
    printf '%s\n' "$agentic_ml"
  elif [ -n "$agentic_mr" ]; then
    printf '%s\n' "$agentic_mr"
  fi
}

# agentic_base_da_task <task.md>: SHA de onde a branch da task saiu: o ponto de divergência de HEAD com a **Base:** (local
# ou origin/; com as duas, a que HEAD já contém mais à frente) ou, sem **Base:**, com a base da série (agentic_base). É
# a base da prova da task no PR por intent. **Base:** ausente nos dois lugares: BLOQUEADO em stderr e retorno 1.
agentic_base_da_task() {
  agentic_dt_b=$(agentic_base_da "$1"); agentic_dt=""
  if [ -z "$agentic_dt_b" ]; then
    agentic_dt=$(agentic_base)
  else
    for agentic_dt_r in "$agentic_dt_b" "origin/$agentic_dt_b"; do
      agentic_dt_m=$(git merge-base HEAD "$agentic_dt_r" 2>/dev/null) || continue
      if [ -z "$agentic_dt" ] || git merge-base --is-ancestor "$agentic_dt" "$agentic_dt_m" 2>/dev/null; then
        agentic_dt=$agentic_dt_m
      fi
    done
  fi
  if [ -z "$agentic_dt" ]; then
    echo "agentic: BLOQUEADO — a **Base:** ${agentic_dt_b:-$BRANCH_PRINCIPAL} de $1 não existe neste clone (nem em origin/): traga a branch (git fetch) para provar a task" >&2
    return 1
  fi
  printf '%s\n' "$agentic_dt"
}

# agentic_principal_no_meio <base-da-task>: o ponto da principal que HEAD já contém e a base da task não (a principal
# integrada direto numa task do meio da série); vazio no caso comum.
agentic_principal_no_meio() {
  agentic_pm=$(agentic_base)
  [ -n "$agentic_pm" ] || return 0
  git merge-base --is-ancestor "$agentic_pm" "$1" 2>/dev/null || printf '%s\n' "$agentic_pm"
}
# agentic_reds_da_task <base-da-task>: os commits test(red): da task, sem os que vieram da principal.
agentic_reds_da_task() {
  agentic_rt=$(agentic_principal_no_meio "$1")
  git log --format=%H --grep='^test(red):' "$1..HEAD" ${agentic_rt:+--not "$agentic_rt"}
}
# agentic_base_do_diff <base-da-task>: contra o que comparar para ver só o que a task mudou: a própria base ou, com a
# principal no meio, a árvore da base já mesclada com ela (git merge-tree). No conflito, o arquivo conflitado difere
# dessa árvore e aparece. Git sem merge-tree --write-tree (antes do 2.38): a própria base.
agentic_base_do_diff() {
  agentic_bd=$(agentic_principal_no_meio "$1")
  [ -z "$agentic_bd" ] || agentic_bd=$(git merge-tree --write-tree "$1" "$agentic_bd" 2>/dev/null | head -n 1)
  git rev-parse -q --verify "${agentic_bd:-$1}^{tree}" >/dev/null 2>&1 || agentic_bd=""
  printf '%s\n' "${agentic_bd:-$1}"
}

# --- Executores por caminho: blocos TESTE_<n>_* do agentic/config (n = 1, 2, …), com os campos
# PADROES PREPARO COMANDO RC_RED e, para a prova em lote, LOTE LOTE_RELATORIO. PADROES são padrões do case do sh separados por espaço (o * cruza /); o bloco
# só existe com PADROES. A leitura para no primeiro n sem PADROES.

# agentic_executores: imprime os n válidos, um por linha; um TESTE_<m>_PADROES além do buraco vira aviso em stderr.
agentic_executores() {
  agentic_n=1
  while eval "[ -n \"\${TESTE_${agentic_n}_PADROES:-}\" ]"; do
    printf '%s\n' "$agentic_n"
    agentic_n=$((agentic_n + 1))
  done
  for agentic_m in $(set | sed -n 's/^TESTE_\([1-9][0-9]*\)_PADROES=.*/\1/p'); do
    [ "$agentic_m" -gt "$agentic_n" ] || continue
    eval "[ -n \"\${TESTE_${agentic_m}_PADROES:-}\" ]" || continue
    echo "aviso: TESTE_${agentic_m}_PADROES ignorado — falta TESTE_${agentic_n}_PADROES" >&2
  done
  return 0
}

# agentic_executor_campo <n> <CAMPO>: imprime TESTE_<n>_<CAMPO> (vazio se não definido); n ou CAMPO inválido → 1.
agentic_executor_campo() {
  case $1 in ''|*[!0-9]*) return 1 ;; esac
  case " PADROES PREPARO COMANDO RC_RED LOTE LOTE_RELATORIO " in *" $2 "*) ;; *) return 1 ;; esac
  eval "agentic_v=\${TESTE_${1}_${2}:-}"
  printf '%s\n' "$agentic_v"
}

# agentic_executor <arquivo>: imprime o primeiro n cujo padrão casa o arquivo; 1 se nenhum. Sem abrir processo: roda uma
# vez por arquivo de teste, e no Windows cada processo custa dezenas de milissegundos.
agentic_executor() {
  case $- in *f*) agentic_sf=1 ;; *) agentic_sf= ;; esac
  agentic_n=1
  while eval "agentic_ps=\${TESTE_${agentic_n}_PADROES:-}"; [ -n "$agentic_ps" ]; do
    set -f
    for agentic_p in $agentic_ps; do
      # shellcheck disable=SC2254
      case "$1" in $agentic_p) [ -n "$agentic_sf" ] || set +f; printf '%s\n' "$agentic_n"; return 0 ;; esac
    done
    [ -n "$agentic_sf" ] || set +f
    agentic_n=$((agentic_n + 1))
  done
  return 1
}

# agentic_e_teste <arquivo>: a única regra de "arquivo de teste": prefixo de DIRS_TESTE ou padrão de algum
# executor. Não trata docs/ nem agentic/projeto/ (quem chama mantém a isenção).
agentic_e_teste() {
  case $- in *f*) agentic_sf=1 ;; *) agentic_sf= ;; esac
  set -f
  for agentic_d in $DIRS_TESTE; do
    case "$1" in "$agentic_d"*) [ -n "$agentic_sf" ] || set +f; return 0 ;; esac
  done
  [ -n "$agentic_sf" ] || set +f
  agentic_executor "$1" >/dev/null
}

# agentic_principal_ref: a branch principal local ou, sem ela, a remota. Vazio se nenhuma existir.
agentic_principal_ref() {
  for agentic_p in "$BRANCH_PRINCIPAL" "origin/$BRANCH_PRINCIPAL"; do
    git rev-parse --verify -q "$agentic_p^{commit}" >/dev/null && { printf '%s\n' "$agentic_p"; return 0; }
  done
  return 1
}

# agentic_fora_do_git: lista, uma por linha ("- ..."), a configuração fora do git que muda o processo do kit, lida da
# árvore principal (os arquivos não versionados não vão para os worktrees, e a sessão da ferramenta roda na principal).
# Vazio se não houver nada. Do .claude/settings.local.json, só as chaves de topo (o awk acompanha a profundidade fora
# de strings): o local tem precedência sobre o .claude/settings.json versionado, ou soma a ele (hooks, permissions).
# Limite: skills globais (~/.claude/skills), plugins do escopo do usuário e a memória da ferramenta não são lidos.
agentic_fora_do_git() {
  agentic_fg_raiz=$(agentic_raiz_principal)
  agentic_fg_local="$agentic_fg_raiz/.claude/settings.local.json"
  if [ -f "$agentic_fg_local" ]; then
    agentic_fg_chaves=$(tr -d '\r' < "$agentic_fg_local" | awk '
      BEGIN { RS = "\001" }
      {
        n = length($0); prof = 0; str = 0; tok = ""; ultimo = ""
        for (i = 1; i <= n; i++) {
          c = substr($0, i, 1)
          if (str) {
            if (c == "\\") { tok = tok c substr($0, i + 1, 1); i++; continue }
            if (c == "\"") { str = 0; ultimo = tok; continue }
            tok = tok c; continue
          }
          if (c == "\"") { str = 1; tok = ""; continue }
          if (c == "{" || c == "[") { prof++; ultimo = ""; continue }
          if (c == "}" || c == "]") { prof--; ultimo = ""; continue }
          if (c == ":") { if (prof == 1 && ultimo != "") chave[ultimo] = 1; ultimo = ""; continue }
          if (c !~ /[ \t\n]/) ultimo = ""
        }
        k = split("autoCompactWindow permissions enabledPlugins hooks disableAllHooks model", ordem, " ")
        for (j = 1; j <= k; j++) if (ordem[j] in chave) saida = saida (saida == "" ? "" : ", ") ordem[j]
        print saida
      }')
    [ -n "$agentic_fg_chaves" ] && \
      printf '%s\n' "- .claude/settings.local.json: $agentic_fg_chaves (precedência sobre o .claude/settings.json do kit, ou soma a ele)"
  fi
  for agentic_fg_f in CLAUDE.local.md .claude/CLAUDE.md; do
    [ -f "$agentic_fg_raiz/$agentic_fg_f" ] || continue
    git -C "$agentic_fg_raiz" ls-files --error-unmatch -- "$agentic_fg_f" >/dev/null 2>&1 && continue
    printf '%s\n' "- $agentic_fg_f: não versionado, lido pela ferramenta em toda sessão"
  done
  agentic_fg_l=$(git -C "$agentic_fg_raiz" -c core.quotepath=off ls-files --others --directory \
      -- .claude/skills .claude/agents .claude/commands .claude/hooks 2>/dev/null \
    | awk '{ n++; if (n <= 8) l = l (n > 1 ? ", " : "") $0 } END { if (n) print l (n > 8 ? " e mais " (n - 8) : "") }')
  [ -n "$agentic_fg_l" ] && printf '%s\n' "- não versionados em .claude/: $agentic_fg_l"
  return 0
}

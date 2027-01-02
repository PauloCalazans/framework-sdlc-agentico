#!/bin/sh
# verify.sh [--rapido | --revisor] [--task <task.md>] — ponto único de verificação do projeto. Só reporta; nunca conserta.
# Task com **Base:** <branch> (branch empilhada): enquanto essa branch não estiver na principal, as etapas
# comparam com ela; depois, com a principal.
# Etapas (as baratas primeiro): hooks → escopo → decisões → red → stack → skip (skip lê os JUnit que a stack produz).
# --rapido (o laço): do skip roda só os marcadores novos, antes da stack (verifica-skip.sh --marcadores; o relatório
# JUnit fica para o completo), troca a stack por CMD_VERIFY_RAPIDO (vazio = CMD_VERIFY_STACK, com aviso) e fecha com
# "VERIFY RÁPIDO: …".
# --revisor (o revisor diff): o nível vem de VERIFY_REVISOR no agentic/config (ausente = completo); rapido exige um
# CMD_VERIFY_RAPIDO que cite AGENTIC_ALTERADOS. O completo roda uma vez antes do PR.
# PR por intent (PR_POR=intent), task da trilha padrão: --rapido e --revisor rodam a prova da task, sem nenhuma das duas
# stacks e sem ler VERIFY_REVISOR nem CMD_VERIFY_RAPIDO; o completo (sem opção) roda uma vez, no fim da série.
#   hooks → escopo (só o da task) → decisões → red (só os RED da task) → skip-marcadores → green (verifica-green.sh), contra
#   a base da task (agentic_base_da_task). Fecha com "VERIFY DA TASK: …"; arquivo sem executor sai contado como degradado.
#   Task da branch já em **Status:** em-revisão (ou publicada: PR aberto) = correção da série: escopo pela união, base
#   principal, sem o green; fecha com "VERIFY DA CORREÇÃO: …", com o motivo de ainda faltar o completo.
#   Depois de um completo que foi até o fim e falhou só na stack, a correção é provada: o green roda os testes que ela
#   mudou e os citados nas linhas "- Correção da série:" da task (verifica-green.sh --correcao), e a última linha é
#   "VERIFY DA SÉRIE: OK": a suíte não se repete. Cada completo de série, com a árvore limpa, fica em
#   <git-common-dir>/agentic/completos-da-serie: "<commit> <base> <assinatura da stack> <resultado> <data> <task>", com o
#   resultado interrompido (ao começar), - (verde), cedo (a task não estava em-revisão) ou as etapas que falharam.
# PROVA_DA_TASK=agente (padrão, também ausente), com qualquer PR_POR: numa task, --rapido e --revisor não rodam teste nem
#   stack; vale a rodada do dev. hooks → escopo → decisões → red sem executar → skip-marcadores → testes-citados
#   (existem em HEAD, e nada por commitar), e a última linha diz quantos
#   arquivos do RED estão sem prova guardada: o completo os roda. PROVA_DA_TASK=script: os níveis descritos acima.
#   O completo da série que falhou em red, em stack ou nos dois aceita a correção sem repetir a suíte.
# Os comandos da stack recebem em AGENTIC_ALTERADOS um arquivo com os caminhos alterados contra a base, um por linha.
# Cada etapa fecha com a duração em segundos. A saída inteira vai também para agentic/.estado/verify.log
# (rápido: verify-rapido.log); a etapa que falhou é repetida no fim (últimas linhas), logo antes da linha VERIFY.
# Prova do completo: um VERIFY: OK numa árvore limpa é guardado em <git-common-dir>/agentic/verify-provados
# (árvore do HEAD + base + assinatura da config), e o completo seguinte com a mesma chave não roda de novo;
# AGENTIC_VERIFY_SEM_CACHE=1 ignora a leitura. O rápido nunca usa a prova.
dir=$(cd "$(dirname "$0")" && pwd)
. "$dir/lib-agentic.sh"
cd "$agentic_raiz" || exit 1

task=""; modo=completo; revisor=0; rapido=0
uso() { echo "uso: verify.sh [--rapido | --revisor] [--task <task.md>]" >&2; exit 2; }
while [ $# -gt 0 ]; do
  case $1 in
    --rapido) rapido=1; modo=rapido; shift ;;
    --revisor) revisor=1; shift ;;
    --task) task=${2:-}; shift; [ $# -gt 0 ] && shift ;;
    *) uso ;;
  esac
done
[ "$rapido" -eq 1 ] && [ "$revisor" -eq 1 ] && uso
[ -n "$CMD_VERIFY_STACK" ] || agentic_falha "CMD_VERIFY_STACK não configurado em agentic/config (rode /bootstrap)"
pr_por=$(agentic_pr_por) || exit 1
# prova: "" (os níveis de sempre), "task" ou "correcao" (PR por intent, trilha padrão) ou "agente" (PROVA_DA_TASK=agente fora
# do PR por intent). por_agente: os testes da task não rodam aqui.
prova=""; por_agente=""
if [ $((rapido + revisor)) -eq 1 ]; then
  p_da=$(agentic_prova_da_task) || exit 1
  [ "$p_da" = script ] || por_agente=1
  [ -n "$task" ] || task=$(agentic_task_da_branch)
  if [ -z "$task" ] || [ ! -f "$task" ]; then
    por_agente="" # trilha rápida: não há dev com prova a guardar
  elif [ "$pr_por" = intent ] && [ "$(agentic_campo "$task" Trilha)" != enxuta ]; then
    prova=task; modo=rapido
    case "$(agentic_campo "$task" Status)" in em-revisão|publicada) prova=correcao ;; esac
  elif [ -n "$por_agente" ]; then
    prova=agente; modo=rapido
  fi
fi
[ "$revisor" -eq 1 ] && [ -z "$prova" ] && { modo=$(agentic_verify_revisor) || exit 1; }
case "$modo$prova" in
  completo) rotulo="VERIFY" ;;
  rapido) rotulo="VERIFY RÁPIDO" ;;
  *task|*agente) rotulo="VERIFY DA TASK" ;;
  *) rotulo="VERIFY DA CORREÇÃO" ;;
esac
case "$CMD_VERIFY_RAPIDO" in "{{"*) CMD_VERIFY_RAPIDO="" ;; esac
# O revisor no rápido só vale com um rápido que recorta pelo diff: com um rápido fixo, aprovaria sem testar a mudança.
if [ "$revisor" -eq 1 ] && [ "$modo" = rapido ] && [ -z "$prova" ]; then
  case "$CMD_VERIFY_RAPIDO" in
    *AGENTIC_ALTERADOS*) ;;
    *) agentic_falha "VERIFY_REVISOR=rapido exige um CMD_VERIFY_RAPIDO que recorte pelo diff: o comando precisa receber \$AGENTIC_ALTERADOS (no agentic/config, entre aspas simples). Sem recorte, use VERIFY_REVISOR=completo." ;;
  esac
fi

mkdir -p agentic/.estado
lock="agentic/.estado/verify.lock"
if ! mkdir "$lock" 2>/dev/null; then
  pid=$(cat "$lock/pid" 2>/dev/null)
  if [ -n "$pid" ] && kill -0 "$pid" 2>/dev/null; then
    echo "verify já em execução (pid $pid)"
    exit 3
  fi
  rm -rf "$lock"
  mkdir "$lock" || exit 3
fi
echo $$ > "$lock/pid"
trap 'rm -rf "$lock"; rm -f "$etapa_saida"' EXIT
etapa_saida=$(mktemp)
log="agentic/.estado/verify.log"; [ "$modo" = rapido ] && log="agentic/.estado/verify-rapido.log"
: > "$log"
# diz <texto>: imprime e grava no log.
diz() { printf '%s\n' "$*"; printf '%s\n' "$*" >> "$log"; }
if [ -n "$por_agente" ] && [ "$prova" != correcao ]; then
  diz "prova da task: a rodada do dev (PROVA_DA_TASK=agente); nenhum teste roda aqui, e o completo, antes do PR, prova o RED que faltar"
elif [ "$prova" = task ]; then
  diz "prova da task (PR por intent): só os testes dela; o completo roda uma vez, no fim da série"
elif [ "$prova" = correcao ]; then
  diz "conferência da correção da série (task em-revisão ou publicada): a stack não roda"
elif [ "$revisor" -eq 1 ]; then
  if [ "$modo" = rapido ]; then
    diz "nível do revisor: rápido (VERIFY_REVISOR=rapido); o completo roda uma vez antes do PR"
  else
    diz "nível do revisor: completo (VERIFY_REVISOR)"
  fi
fi
# INT/TERM: o sh só atende o sinal quando a etapa em primeiro plano volta; até lá o lock fica preso. Depois disso
# nenhuma etapa seguinte roda e a saída é 128 + sinal (o trap de EXIT solta o lock). Um trap que só apagasse o lock
# deixaria o verify seguir sem ele até o fim.
interrompido() {
  diz ""; diz "$rotulo: INTERROMPIDO ($1) — as etapas seguintes não rodaram"
  exit "$2"
}
trap 'interrompido INT 130' INT
trap 'interrompido TERM 143' TERM

falhas=""; trecho_n=0; cortada=0
# etapa <nome> <comando...>: roda o comando com a saída no terminal e no log, e fecha com o resultado e a duração.
# A saída de cada etapa que falha fica guardada para o fim (trechos).
etapa() {
  nome=$1; shift
  diz ""; diz "== $nome"
  e_t0=$(date +%s)
  rm -f "$lock/rc"
  { "$@"; echo $? > "$lock/rc"; } 2>&1 | tee "$etapa_saida"
  # Sem código, ou com o de um sinal, a etapa foi morta no meio: o completo não foi até o fim.
  e_rc=$(cat "$lock/rc" 2>/dev/null); e_rc=${e_rc:-137}
  [ "$e_rc" -lt 128 ] || cortada=1
  cat "$etapa_saida" >> "$log"
  e_dt=$(( $(date +%s) - e_t0 ))
  if [ "$e_rc" -eq 0 ]; then
    diz "-- $nome: OK ($e_dt s)"
  else
    diz "-- $nome: FALHOU ($e_dt s)"; falhas="$falhas $nome"
    trecho_n=$((trecho_n + 1))
    mkdir -p "$lock/trechos"
    tail -n 40 "$etapa_saida" > "$lock/trechos/$(printf '%02d' "$trecho_n")-$nome"
  fi
}

# Os githooks valem para qualquer autor, mas core.hooksPath é configuração local: um clone novo
# (outra máquina, agente de nuvem) roda sem eles e nada avisa.
# A pasta também precisa existir na árvore: com o hooksPath certo e sem ela, o git não roda hook nenhum (como no
# status-projeto.sh).
verifica_hooks() {
  atual=$(git config core.hooksPath)
  if [ "$atual" = "agentic/mecanismos/githooks" ]; then
    [ -d agentic/mecanismos/githooks ] && { echo "githooks ligados"; return 0; }
    echo "githooks desligados neste clone (agentic/mecanismos/githooks não existe nesta árvore)."
    echo "Restaure a pasta do kit (agentic/mecanismos/githooks) na branch; o hooksPath já aponta para ela."
    return 1
  fi
  echo "githooks desligados neste clone (core.hooksPath = '${atual:-<vazio>}')."
  echo "Ligue com: git config core.hooksPath agentic/mecanismos/githooks (ação humana; o agente não altera as próprias proteções)."
  return 1
}
# Base única: todas as etapas comparam com a mesma base (a **Base:** da task empilhada, ainda não integrada,
# ou a principal), calculada uma vez, antes das etapas.
if [ -z "$task" ]; then
  branch=$(git symbolic-ref --short -q HEAD)
  [ -n "$branch" ] && task=$(agentic_task_da_branch "$branch")
fi
# PR por intent (PR_POR=intent): task com **Base:** confere a série inteira contra a principal (agentic_base_task não
# devolve a **Base:** nesse modo), pelos arquivos de task, sem depender da ref da branch anterior.
serie=""; unset AGENTIC_SERIE AGENTIC_BASE_TASK
if [ "$prova" = task ]; then
  AGENTIC_BASE_TASK=$(agentic_base_da_task "$task") || exit 1
  export AGENTIC_BASE_TASK
fi
if [ -n "$task" ]; then
  base_task=$(agentic_base_da "$task")
  if [ -n "$base_task" ] && [ "$pr_por" = intent ]; then
    serie=$(agentic_serie "$task") || exit 1
    s_n=$(printf '%s\n' "$serie" | wc -l | tr -d ' ')
    if [ "$prova" != task ]; then
      diz ""; diz "série: $s_n tasks ($(printf '%s\n' "$serie" | head -n 1) … $task), base: principal"
    fi
    AGENTIC_SERIE=$serie; export AGENTIC_SERIE
  elif [ -n "$base_task" ]; then
    ref=$(agentic_base_task "$task")
    if [ -n "$ref" ]; then
      AGENTIC_BASE=$ref; export AGENTIC_BASE
      diz ""; diz "base: $ref (branch empilhada, **Base:** da task)"
    else
      diz ""; diz "base: principal (**Base:** $base_task já integrada ou ausente)"
    fi
  fi
fi

# A task chega ao verifica-red (vínculo CA → teste) também quando veio de --task.
[ -n "$task" ] && { AGENTIC_TASK=$task; export AGENTIC_TASK; }
# Fora do laço do dev, todos os passos da task já foram: CA sem teste bloqueia, também na task com ## Passos.
unset AGENTIC_TODOS_CA
[ "$rapido" -eq 1 ] && [ "$prova" != correcao ] || { AGENTIC_TODOS_CA=1; export AGENTIC_TODOS_CA; }
# Prova do completo: chave = árvore do HEAD + base + assinatura (config efetiva, githooks, task, mensagens dos commits
# da branch, auto-mode da árvore principal). Só vale com a
# árvore limpa (agentic/.estado fora), antes e depois das etapas: a stack que suja a árvore não guarda prova.
p_dir=$(git rev-parse --git-common-dir 2>/dev/null | tr -d '\r')
case "$p_dir" in ""|/*|?:*) ;; *) p_dir="$agentic_raiz/$p_dir" ;; esac
prova_arq=""; completos=""
[ -z "$p_dir" ] || completos="$p_dir/agentic/completos-da-serie"
[ "$modo" != completo ] || [ -z "$p_dir" ] || prova_arq="$p_dir/agentic/verify-provados"
# Executores TESTE_<n>_* (os quatro campos de cada bloco); sem nenhum, a assinatura é a de antes deles.
p_exec=$(for p_n in $(agentic_executores 2>/dev/null); do
  for p_k in PADROES PREPARO COMANDO RC_RED; do printf 'TESTE_%s_%s=%s\n' "$p_n" "$p_k" "$(agentic_executor_campo "$p_n" "$p_k")"; done
done)
# assina_stack: o que decide o resultado da stack e dos testes, sem o que é da task ou da branch.
assina_stack() {
  printf '%s\n' "$CMD_PREPARAR_TESTE" "$CMD_TESTE" "$CMD_TESTE_ARQUIVO" "$CMD_VERIFY_STACK" "$RELATORIO_TESTES" \
    "$DIRS_TESTE" "$MARCADOR_ASSERCAO" "$MARCADOR_DESABILITADO" ${p_exec:+"$p_exec"} | git hash-object --stdin
}
arvore_suja() { git -c core.quotepath=off status --porcelain --untracked-files=normal -- . ':(exclude)agentic/.estado' 2>/dev/null; }
if [ -n "$prova_arq" ]; then
  p_arvore=$(git rev-parse -q --verify 'HEAD^{tree}' 2>/dev/null)
  p_base=$(agentic_base); p_base=${p_base:--}
  # Mensagens dos commits da branch e o auto-mode da árvore principal: o verifica-decisoes e o verifica-red leem os
  # dois, e nenhum muda a árvore (mensagem emendada, commit vazio docs: N<n>, gate1: revogado) (auditoria A2).
  p_msgs=""
  [ "$p_base" = - ] || p_msgs=$(git log --format='%B%x1e' "$p_base..HEAD" 2>/dev/null | git hash-object --stdin)
  p_am=$(agentic_auto_mode)
  if [ -f "$p_am" ]; then
    p_auto=$(git hash-object --stdin < "$p_am" 2>/dev/null)
  else
    p_auto=ausente
  fi
  p_sig=$(printf '%s\n' "$CMD_PREPARAR_TESTE" "$CMD_TESTE" "$CMD_TESTE_ARQUIVO" "$CMD_VERIFY_STACK" \
    "$RELATORIO_TESTES" "$MARCADOR_DESABILITADO" "$MARCADOR_ASSERCAO" "$DIRS_TESTE" "$CAMINHOS_N3" \
    "$BRANCH_PRINCIPAL" "$(git config core.hooksPath)" "$task" "msgs:$p_msgs" "auto-mode:$p_auto" \
    ${p_exec:+"$p_exec"} ${serie:+"serie:$serie"} | git hash-object --stdin)
  [ -n "$p_arvore" ] && [ -n "$p_sig" ] || prova_arq=""
fi
# mostra_dispensas: o RED que ficou sem prova por decisão ($r_dispensas), repetido no fim porque o PR leva as últimas linhas.
r_dispensas=""
mostra_dispensas() {
  [ -n "$r_dispensas" ] || return 0
  diz ""; diz "== RED dispensado de prova (vai no PR)"
  printf '%s\n' "$r_dispensas" | tee -a "$log"
}
# mostra_fora: a configuração fora do git que muda o processo (#37). Não é etapa e não falha. Sai logo antes da linha
# final, nos dois caminhos (completo e prova reaproveitada), porque o PR leva as últimas linhas da saída do verify:
# assim ela chega ao humano no Gate 2, e não só à sessão que a configurou.
mostra_fora() {
  m_fora=$(agentic_fora_do_git)
  [ -n "$m_fora" ] || return 0
  diz ""; diz "== fora do git (configuração local que muda o processo do kit; não é etapa e não falha)"
  printf '%s\n' "$m_fora" | tee -a "$log"
}
if [ -n "$prova_arq" ] && [ -n "$(arvore_suja)" ]; then
  diz ""; diz "prova do completo: árvore com alterações não commitadas — roda tudo e não guarda prova"
  prova_arq=""
fi
# Só o completo de uma série, com a árvore limpa, fica registrado para a correção dela.
registra=""
if [ -n "$prova_arq" ] && [ "$pr_por" = intent ] && [ -n "$task" ] && [ "$(agentic_campo "$task" Trilha)" != enxuta ]; then
  registra=1
fi
if [ -n "$prova_arq" ] && [ "${AGENTIC_VERIFY_SEM_CACHE:-}" != 1 ] && [ -f "$prova_arq" ]; then
  p_quando=$(awk -v a="$p_arvore" -v b="$p_base" -v s="$p_sig" '$1 == a && $2 == b && $3 == s { q = $4 } END { print q }' "$prova_arq")
  if [ -n "$p_quando" ]; then
    diz ""
    diz "prova do completo: esta árvore ($(printf '%.8s' "$p_arvore")), com esta base e esta config, já deu VERIFY: OK em $p_quando."
    diz "Nenhuma etapa rodou de novo. AGENTIC_VERIFY_SEM_CACHE=1 refaz tudo."
    if [ "$p_base" != - ] && [ -n "$(git log -1 -i --format=%h --grep='^RED-dispensado:' "$p_base..HEAD" 2>/dev/null)" ]; then
      r_dispensas=$(sh "$dir/verifica-red.sh" --sem-executar 2>/dev/null | grep '^RED [0-9a-f]*: dispensado (')
      mostra_dispensas
    fi
    mostra_fora
    diz "log: $log"
    diz "VERIFY: OK (já provado nesta árvore)"
    exit 0
  fi
fi

# Lista dos alterados contra a base (commits, árvore e não rastreados; sem o estado do kit), um caminho por linha, para
# o comando da stack recortar pelo diff. Sem base, só os não rastreados. Some com o lock, no fim.
AGENTIC_ALTERADOS="$agentic_raiz/$lock/alterados"; export AGENTIC_ALTERADOS
a_base=$(agentic_base)
{
  [ -z "$a_base" ] || git -c core.quotepath=off diff --name-only "$a_base" -- . ':(exclude)agentic/.estado'
  git -c core.quotepath=off ls-files --others --exclude-standard -- . ':(exclude)agentic/.estado'
} 2>/dev/null | sort -u > "$AGENTIC_ALTERADOS"

# completo_da_serie: o último completo desta task (c_sha), ou por que ele não dispensa outro (c_motivo). Vale só o último:
# o vermelho anterior não volta a valer porque o seguinte foi cortado ou saiu da branch, e o de outra task não cobriu esta.
# A falha que passa sem nada ter mudado é intermitência, não correção: fica de fora.
completo_da_serie() {
  c_sha=""; c_motivo=""; c_sem_green=""
  [ "$(agentic_campo "$task" Status)" != publicada ] || { c_motivo="o PR já está aberto"; return; }
  c_reg=$(awk -v t="$(agentic_rel "$task")" '$6 == t { r = $1 " " $2 " " $3 " " $4 } END { print r }' "$completos" 2>/dev/null)
  [ -n "$c_reg" ] || { c_motivo="nenhum completo terminou nesta série"; return; }
  c_sha=${c_reg%% *}; c_reg=${c_reg#* }
  c_etapas=${c_reg##* }; c_reg=${c_reg% *}
  c_curto=$(git rev-parse --short "$c_sha" 2>/dev/null) || c_curto=$(printf '%.7s' "$c_sha")
  if ! git merge-base --is-ancestor "$c_sha" HEAD 2>/dev/null; then
    c_motivo="o completo em $c_curto não está mais nesta branch"; return
  fi
  case "$c_etapas" in
    -) c_motivo="o completo em $c_curto deu verde, e há mudança depois dele"; return ;;
    interrompido) c_motivo="o completo em $c_curto foi interrompido, ou a stack saiu com código de sinal"; return ;;
    cedo) c_motivo="o completo em $c_curto rodou antes de a task ficar em-revisão"; return ;;
  esac
  c_outras=$(printf '%s\n' "$c_etapas" | tr ',' '\n' | grep -vxE 'stack|red' | tr '\n' ' ' | sed 's/ $//')
  if [ -n "$c_outras" ]; then c_motivo="o completo em $c_curto falhou também em: $c_outras"
  elif [ "${c_reg%% *}" != "$(agentic_base)" ]; then c_motivo="a principal entrou depois do completo em $c_curto"
  elif [ "${c_reg##* }" != "$(assina_stack)" ]; then c_motivo="a configuração da stack mudou depois do completo em $c_curto"
  elif [ "$c_etapas" = red ] && ! git diff --quiet "$c_sha" HEAD -- docs 2>/dev/null; then
    # A stack passou naquele código, mas pode ler documentação.
    c_motivo="docs/ mudou desde o completo em $c_curto, e a stack pode lê-la"
  elif git diff --quiet "$c_sha" HEAD -- . ':(exclude)docs' ':(exclude)agentic/projeto' 2>/dev/null; then
    # Só o red falhou: a etapa red desta rodada o provou agora (ou foi dispensado), e a stack já tinha passado neste código.
    if [ "$c_etapas" != red ]; then c_motivo="nada mudou desde o completo em $c_curto"
    elif arvore_suja | grep -qv ' "\{0,1\}agentic/projeto/'; then
      c_motivo="há mudança por commitar depois do completo em $c_curto"
    else c_sem_green=1; fi
  else
    # Só contam as linhas escritas depois deste completo: as da rodada anterior provaram outra falha.
    c_t="$agentic_raiz/$lock/task-correcao"
    git show "$c_sha:$(agentic_rel "$task")" 2>/dev/null | tr -d '\r' > "$c_t.antes"
    awk '{ l = $0; sub(/\r$/, "", l) } FILENAME == ARGV[1] { antes[l]; next } !(l ~ /Correção da série/ && l in antes)' "$c_t.antes" "$task" > "$c_t"
    # a linha que não dá para ler segue adiante: a etapa green a mostra e bloqueia
    if c_citados=$(sh "$dir/verifica-red.sh" --testes-correcao "$c_t" 2>/dev/null) && [ -z "$c_citados" ]; then
      c_motivo="nenhuma linha \`- Correção da série:\` com teste escrita em $task depois do completo em $c_curto"
    fi
  fi
}
# anota_completo <etapas>: uma linha no registro dos completos da série.
anota_completo() {
  mkdir -p "${completos%/*}" 2>/dev/null
  printf '%s %s %s %s %s %s\n' "$(git rev-parse HEAD)" "$p_base" "$(assina_stack)" "$1" "$(date +%Y-%m-%dT%H:%M:%S)" "$(agentic_rel "$task")" >> "$completos" 2>/dev/null
}
# O completo começa anotado como interrompido; só o que chega ao fim troca isso, com a linha seguinte.
[ -z "$registra" ] || anota_completo interrompido

etapa hooks verifica_hooks
if [ -n "$task" ]; then
  if [ "$prova" = task ]; then
    etapa escopo sh "$dir/verifica-escopo.sh" "$task" "$AGENTIC_BASE_TASK"
  elif [ -n "$serie" ]; then
    # shellcheck disable=SC2086 # a série são caminhos de task, um por linha, sem espaço
    etapa escopo sh "$dir/verifica-escopo.sh" $serie
  else
    etapa escopo sh "$dir/verifica-escopo.sh" "$task"
  fi
else
  if [ -n "$(ls agentic/projeto/specs/*/tasks/*.md 2>/dev/null | head -n 1)" ]; then
    diz ""; diz "aviso: nenhuma task com **Branch:** ${branch:-?} — escopo não verificado (trilha rápida?)"
  fi
  diz ""; diz "== escopo: nenhuma task associada à branch (trilha rápida) — pulado"
fi
etapa decisoes sh "$dir/verifica-decisoes.sh"
# Na correção que ainda pede o completo, quem roda o RED sem prova é ele.
r_op=""
[ "$prova" != correcao ] || completo_da_serie
[ -z "$por_agente" ] || { [ "$prova" = correcao ] && [ -z "$c_motivo" ]; } || r_op=--sem-executar
etapa red sh "$dir/verifica-red.sh" $r_op
r_faltam=$(grep -c '^RED [0-9a-f]*: sem prova guardada (' "$etapa_saida")
r_dispensas=$(grep '^RED [0-9a-f]*: dispensado (' "$etapa_saida")
degradado=0
if [ -n "$prova" ]; then
  # Com a principal integrada numa task do meio, os marcadores da série inteira contra ela, como no completo.
  no_meio=""; [ "$prova" != task ] || no_meio=$(agentic_principal_no_meio "$AGENTIC_BASE_TASK")
  etapa skip-marcadores sh "$dir/verifica-skip.sh" --marcadores ${AGENTIC_BASE_TASK:+"${no_meio:-$AGENTIC_BASE_TASK}"}
  if [ -n "$por_agente" ] && [ "$prova" != correcao ]; then
    # O GREEN da task é a rodada do dev; aqui, só o que não depende dela.
    etapa testes-citados sh "$dir/verifica-green.sh" --sem-executar "$task"
  elif [ "$prova" = task ]; then
    etapa green sh "$dir/verifica-green.sh" "$task"
    degradado=$(grep -c '^degradado: ' "$etapa_saida")
  else
    if [ -z "$c_motivo" ] && [ -z "$c_sem_green" ]; then
      etapa green sh "$dir/verifica-green.sh" --correcao "$c_sha" "$task"
      degradado=$(grep -c '^degradado: ' "$etapa_saida")
      c_provados=$(grep -cE '^GREEN [0-9a-f]+: (passa|já provado) ' "$etapa_saida")
      [ "$degradado" -eq 0 ] || c_motivo="arquivo sem prova do GREEN"
    fi
  fi
elif [ "$modo" = rapido ]; then
  if [ -z "$CMD_VERIFY_RAPIDO" ]; then
    diz ""; diz "aviso: CMD_VERIFY_RAPIDO não configurado — usando CMD_VERIFY_STACK"
    CMD_VERIFY_RAPIDO=$CMD_VERIFY_STACK
  fi
  # os marcadores não leem JUnit: a etapa barata vem antes da stack rápida
  etapa skip-marcadores sh "$dir/verifica-skip.sh" --marcadores
  etapa stack-rapido sh -c "$CMD_VERIFY_RAPIDO"
else
  etapa stack sh -c "$CMD_VERIFY_STACK"
  etapa skip sh "$dir/verifica-skip.sh"
fi

if [ -z "$falhas" ] && [ -n "$prova_arq" ]; then
  p_suja=$(arvore_suja)
  if [ -n "$p_suja" ]; then
    diz ""; diz "prova do completo não guardada: as etapas deixaram a árvore com alterações:"
    printf '%s\n' "$p_suja" | sed 's/^/  /' | tee -a "$log"
  else
    mkdir -p "${prova_arq%/*}" 2>/dev/null
    printf '%s %s %s %s\n' "$p_arvore" "$p_base" "$p_sig" "$(date +%Y-%m-%dT%H:%M:%S)" >> "$prova_arq" 2>/dev/null
  fi
fi

if [ -n "$registra" ] && [ "$cortada" -eq 0 ]; then
  r_etapas=$(printf '%s' "${falhas# }" | tr ' ' ',')
  case "$(agentic_campo "$task" Status)" in em-revisão|publicada) ;; *) r_etapas=cedo ;; esac
  anota_completo "${r_etapas:--}"
fi

for t in "$lock/trechos/"*; do
  [ -f "$t" ] || continue
  e_nome=${t##*/}; e_nome=${e_nome#*-}
  diz ""; diz "== $e_nome (falhou; últimas 40 linhas da etapa)"
  cat "$t" | tee -a "$log"; rm -f "$t"
done
mostra_dispensas
mostra_fora
diz ""
diz "log: $log"
if [ -z "$falhas" ]; then
  fecho=""
  [ "$degradado" -eq 0 ] || fecho=" (degradado: $degradado arquivo(s) sem prova do GREEN)"
  if [ -n "$por_agente" ] && [ "$prova" != correcao ]; then
    fecho=" (testes não rodados: vale a rodada do dev; $r_faltam arquivo(s) do RED sem prova guardada)"
  elif [ "$prova" = correcao ] && [ -z "$c_motivo" ] && [ -n "$c_sem_green" ]; then
    rotulo="VERIFY DA SÉRIE"
    fecho=" (completo em $c_curto, vermelho só no red; RED conferido agora; suíte não repetida)"
  elif [ "$prova" = correcao ] && [ -z "$c_motivo" ]; then
    rotulo="VERIFY DA SÉRIE"
    fecho=" (completo em $c_curto, vermelho só em $(printf '%s' "$c_etapas" | sed 's/,/ e /'); correção provada em $c_provados arquivo(s); suíte não repetida)"
  elif [ "$prova" = correcao ] && [ "$degradado" -gt 0 ]; then
    fecho=" (degradado: $degradado arquivo(s) sem prova do GREEN; falta o completo: $c_motivo)"
  elif [ "$prova" = correcao ]; then
    fecho=" (testes não rodados; falta o completo: $c_motivo)"
  fi
  diz "$rotulo: OK$fecho"
else
  diz "$rotulo: FALHOU em:$falhas"
  exit 1
fi

#!/bin/sh
# verifica-red.sh [base] — prova que cada commit test(red):
#   (1) não tocou código de produção: só arquivos de teste — prefixo de DIRS_TESTE ou padrão de algum
#       TESTE_<n>_PADROES (teste colocalizado, ex.: src/*.spec.ts); documentação sob docs/ e agentic/projeto/ é
#       isenta (o documento da task pode ser atualizado no mesmo commit);
#   (2) falhava de fato, num worktree isolado no commit RED. Cada arquivo de teste tocado pelo RED (com asserção)
#       é provado pelo caminho dele e precisa falhar: o executor TESTE_<n>_COMANDO cujo padrão casa com o arquivo;
#       sem executor, o CMD_TESTE_ARQUIVO; sem os dois, a suíte inteira (CMD_TESTE), uma vez por RED, com
#       "degradado: <arquivo> sem executor". Sem executor nenhum nem CMD_TESTE_ARQUIVO, o RED inteiro vai pela
#       suíte (modo degradado). O preparo é o TESTE_<n>_PREPARO de cada executor usado (sem repetir) mais o
#       CMD_PREPARAR_TESTE quando há prova por CMD_TESTE_ARQUIVO ou pela suíte. Com TESTE_<n>_RC_RED, só esse
#       código é RED (ajudas: red-junit.sh, red-saida.sh); sem ele, qualquer código fora de 0, 126 e 127;
#   (3) não teve asserções removidas depois, POR ARQUIVO: para cada arquivo de teste tocado pelo RED, o
#       número de linhas que casam MARCADOR_ASSERCAO em HEAD não pode ser menor que no RED (arquivo
#       removido em HEAD conta zero). Arquivos não tocados pelo RED não entram na comparação.
#       Exceção: remoção autorizada, quando uma Ruling, decisão ou emenda de spec tirou o comportamento que as
#       asserções provavam. Um commit da branch declara, num trailer,
#         Assercoes-removidas: <arquivo> <n> [em <sha>] (<R-n | D<n> | D:<slug> | Emenda n>)
#       as n asserções removidas no commit X (<sha>, ou o próprio commit do trailer). O trailer só conta se:
#       X vem depois do RED e não depois do commit do trailer; a referência foi acrescentada sob agentic/projeto/
#       entre a base e o pai de X (registrada antes da remoção). O crédito de X é no máximo a queda de asserções
#       do arquivo em X, mesmo com várias declarações; o limite passa a ser (asserções no RED - créditos).
#   (4) cache: a prova de (2) é guardada por SHA do RED e por conteúdo, com a assinatura do caminho de prova: retocar um
#       teste, ou o documento da task, não refaz a dos outros (ver "Cache (4)" mais abaixo).
#       AGENTIC_RED_SEM_CACHE=1 ignora a leitura. (1) e (3) não dependem dele.
#   (5) vínculo CA → teste, conferido antes de (1) a (3) (com erro, para sem provar o RED): cada CA da task (AGENTIC_TASK, exportada pelo verify.sh, inclusive com --task; ou a
#       task de **Branch:** igual à branch atual; no PR por intent, cada task de AGENTIC_SERIE, com os CA dela) tem
#       uma anotação, numa destas formas:
#         → test: <arquivo>::<nome>[; …]           o arquivo é tocado por commit RED (";" com ou sem espaço; dentro do
#                                                  nome também vale, se o que segue não parece arquivo);
#         → test (existente): <arquivo>::<nome>[; …] não regressão: o arquivo existe em HEAD e na base, ou foi criado
#                                                  por commit test: (caracterização); que passa, a etapa stack prova;
#         → test: nenhum (humano:AAAA-MM-DD N<n>)  critério sem teste automatizado, decidido como N<n>; também
#           nenhum (representante:AAAA-MM-DD N<n>) ou nenhum (delegado N<n>), com o trecho entre aspas depois da N<n>; misturado a teste, bloqueia.
#       Task sem nenhuma anotação só avisa; sem task (trilha rápida), não checa. Task com CA que o RED precisa provar
#       (→ test: com arquivo, ou sem anotação) e nenhum commit RED bloqueia quando a branch tem código além de docs
#       só de documentação, chore e test: só de teste (GREEN sem RED), salvo task de remoção de comportamento
#       (trailer Assercoes-removidas:); task só com existente e nenhum não exige RED, e o vínculo é conferido assim mesmo.
#   (6) log: a saída do preparo e de cada execução fica em agentic/.estado/verifica-red.log (reescrito a cada
#       execução); no bloqueio, as últimas 40 linhas daquela execução são repetidas. Os casos que falharam e o motivo de
#       cada um, também dos arquivos reaproveitados, ficam em agentic/.estado/red-casos.txt. Se o primeiro arquivo de um
#       executor não roda caso nenhum (126) ou o comando não existe (127), os outros dele não rodam.
#       Lote de (2): com TESTE_<n>_LOTE, dois ou mais arquivos do executor rodam num comando só, e vale quem tem falha
#       própria no JUnit XML (TESTE_<n>_LOTE_RELATORIO); os outros rodam sozinhos (lib-prova.sh, prova_lote).
#   (7) prova da task (PR por intent): com AGENTIC_BASE_TASK=<commit>, só os RED depois dele têm o teste executado; o
#       resto continua conferido na série inteira. Task sem RED próprio, que só cita teste do RED de uma anterior, passa
#       com o aviso "RED herdado: <arquivos>".
#   Em (5), task com ## Passos: CA de um passo que ainda não veio, sem anotação, só avisa; com AGENTIC_TODOS_CA=1 (o
#       verify.sh sem --rapido) bloqueia, porque aí todos os passos já foram.
# verifica-red.sh --da-task: o primeiro ato do dev (PROVA_DA_TASK=agente). Roda só os RED da task da branch e, no que é o HEAD
#   (depois dele só mudou agentic/projeto/) com a árvore limpa, na própria árvore, sem a cópia isolada nem o preparo, para o
#   executor com TESTE_<n>_RC_RED. A prova fica guardada como a outra. O que não conclui ali (sem o resumo de uma ajuda
#   "red-<nome>: … -> <código>", ambiente despreparado, árvore mudada durante a execução) é refeito na cópia, com o preparo.
# verifica-red.sh --sem-executar: tudo menos rodar teste (o verify da task com PROVA_DA_TASK=agente); o que não tem prova
#   guardada sai "sem prova guardada (<arquivo>)", sem bloquear: quem o roda é o completo.
#   (8) RED reprovado com código já em cima: a história não é reescrita.
#       Teste corrigido: um commit posterior declara o trailer  RED-corrigido: <arquivo> em <sha>. Se só commits test: tocaram
#       o arquivo depois do RED, e o executor tem TESTE_<n>_RC_RED, a versão corrigida, posta na cópia do commit RED, precisa
#       falhar ali. É a de HEAD ou, se um RED posterior (o do passo seguinte) tocou o arquivo, a de logo antes dele, e a
#       correção tem de vir antes desse RED: a falha seria dos casos dele ("falhava na versão corrigida"), com o resumo da ajuda, que separa falha de ambiente.
#       Não havia o que falhar: um commit posterior declara o trailer  RED-dispensado: <arquivo> em <sha> (<ref>)  com a
#       referência registrada antes, como no Assercoes-removidas:. Sai "dispensado (<arquivo>)", e vai no PR.
# verifica-red.sh --testes <task.md>: só lista os arquivos citados na task com → test: e → test (existente):, um por
# linha, sem repetir. Lê também a anotação em linha sem CA<n> (não regressão que nenhum critério da spec cobre), que não
# entra no vínculo (5) nem conta como RED herdado; a que não dá para ler (sem arquivo, sem ::<nome>) bloqueia.
# verifica-red.sh --testes-correcao <task.md>: o mesmo, só das linhas da "Correção da série" (ciclo, "Fim da série").
# Nenhuma some calada: a que não rende teste, ou está fora de "Critérios de pronto" com anotação, também bloqueia.
. "$(dirname "$0")/lib-agentic.sh"
agentic_scripts=$(cd "$(dirname "$0")" && pwd)
. "$agentic_scripts/lib-prova.sh"
cd "$agentic_raiz" || exit 1
testes_de=""; so_correcao=""; da_task=""; sem_executar=""
case "${1:-}" in
  --da-task) da_task=1; shift ;;
  --sem-executar) sem_executar=1; shift ;;
esac
if [ "${1:-}" = --testes ] || [ "${1:-}" = --testes-correcao ]; then
  testes_de=${2:-}
  [ "$1" = --testes ] || so_correcao=1
  [ -n "$testes_de" ] && [ -f "$testes_de" ] || agentic_falha "$1: task não encontrada: ${testes_de:-<vazio>}"
  base=$(git rev-parse -q --verify HEAD)
elif [ -n "${1:-}" ]; then
  base=$(git merge-base HEAD "$1") || agentic_falha "base inválida: $1"
else
  base=$(agentic_base)
fi
[ -n "$base" ] || agentic_falha "sem base de comparação (a branch principal '$BRANCH_PRINCIPAL' existe?)"
git rev-parse --verify -q "$base^{commit}" >/dev/null || agentic_falha "base inválida: $base"

reds=$(git log --format=%H --grep='^test(red):' "$base..HEAD") || agentic_falha "falha ao listar commits"
if [ -n "$da_task" ] && [ -z "${AGENTIC_BASE_TASK:-}" ]; then
  dt_task=${AGENTIC_TASK:-$(agentic_task_da_branch)}
  if [ -z "$dt_task" ]; then
    :
  elif dt_por=$(agentic_pr_por) && [ "$dt_por" = intent ]; then
    AGENTIC_BASE_TASK=$(agentic_base_da_task "$dt_task") || exit 1
  else # branch empilhada: a **Base:** que já foi integrada (e apagada) dá lugar à principal
    dt_ref=$(agentic_base_task "$dt_task")
    AGENTIC_BASE_TASK=$base
    [ -z "$dt_ref" ] || AGENTIC_BASE_TASK=$(git merge-base HEAD "$dt_ref") || agentic_falha "base inválida: $dt_ref"
  fi
fi
# RED com o teste executado nesta chamada: os da task (AGENTIC_BASE_TASK) ou, sem ela, todos.
reds_prova=$reds
if [ -n "${AGENTIC_BASE_TASK:-}" ]; then
  git rev-parse --verify -q "$AGENTIC_BASE_TASK^{commit}" >/dev/null || agentic_falha "AGENTIC_BASE_TASK inválida: $AGENTIC_BASE_TASK"
  reds_prova=$(agentic_reds_da_task "$AGENTIC_BASE_TASK") || agentic_falha "falha ao listar commits"
fi
# Task da branch: AGENTIC_TASK (exportada pelo verify.sh, inclusive com --task) ou **Branch:** igual ao HEAD.
vinc_task=""
if [ -n "${AGENTIC_TASK:-}" ] && [ -f "$AGENTIC_TASK" ]; then
  vinc_task=$AGENTIC_TASK
else
  vinc_task=$(agentic_task_da_branch)
fi
# ref_valida <ref>: R-<n>, D<n>, D:<slug> ou Emenda <n>. Só referência válida chega à ref_registrada, que a usa numa ERE.
ref_valida() {
  case "$1" in
    R-[0-9]*) rv_num=${1#R-} ;;
    D[0-9]*) rv_num=${1#D} ;;
    "Emenda "[0-9]*) rv_num=${1#Emenda } ;;
    D:*) printf '%s' "${1#D:}" | grep -qE '^[a-z0-9]+(-[a-z0-9]+)*$'; return ;;
    *) return 1 ;;
  esac
  case "$rv_num" in ""|*[!0-9]*) return 1 ;; esac
  return 0
}
# ref_registrada <rev> <ref>: a referência (válida, ref_valida) aparece numa linha acrescentada sob agentic/projeto/
# entre a base e <rev>.
ref_registrada() {
  ref_valida "$2" || return 1
  case "$2" in
    D:*) # arquivo de decisão acrescentado entre a base e <rev>, ou a referência numa linha acrescentada
      rr_slug=${2#D:}
      [ -n "$(git -c core.quotepath=off diff --name-only --diff-filter=A "$base" "$1" -- "agentic/projeto/decisoes/$rr_slug.md" 2>/dev/null)" ] && return 0
      git -c core.quotepath=off diff "$base" "$1" -- agentic/projeto/ 2>/dev/null | sed -n 's/^+//p' | grep -v '^++ ' \
        | grep -qE "(^|[^[:alnum:]])$2([^[:alnum:]-]|$)"
      return ;;
  esac
  git -c core.quotepath=off diff "$base" "$1" -- agentic/projeto/ 2>/dev/null | sed -n 's/^+//p' | grep -v '^++ ' \
    | grep -qE "(^|[^[:alnum:]])$2([^[:alnum:]]|$)"
}

# CAs da task: uma definição só, para o "GREEN sem RED" e para o vínculo, lida numa passada de awk por todas as tasks
# (no Windows, abrir processos por CA ou por teste anotado custa minutos numa série longa).
# Tasks do vínculo: a série do PR por intent (AGENTIC_SERIE, exportada pelo verify.sh, uma por linha, da primeira à
# atual) ou a task da branch.
vinc_tasks=${AGENTIC_SERIE:-$vinc_task}
vinc_nl='
'
vinc_reg=$(printf '\t') # separador do registro "consulta": consulta, CA, task e, por último, o arquivo
# vinc_le <modo>: lê os CA da seção "Critérios de pronto" (task) ou, sem CA nela, "Critérios de aceite" (mudança) de
# cada task de $vinc_tasks, sem \r, backticks e comentários HTML. Modos:
#   red      "ca" por task com CA; "red" por CA que o RED precisa provar (→ test: com arquivo, ou sem anotação);
#   avisos   um aviso por task com CA e sem nenhuma anotação;
#   confere  um BLOQUEADO por vínculo inválido, na ordem das tasks. CA1 de uma task não se confunde com o de outra. Task
#            sem CA, ou sem nenhuma anotação (anterior a esta versão do kit), não é conferida. O arquivo de → test
#            (existente): que não está em HEAD e na base sai como registro "consulta", para o vinculo_confere;
#   testes   "n<arquivo>" por → test: e "e<arquivo>" por → test (existente):, sem conferir nada; "s<arquivo>" por
#            anotação em linha sem CA<n>, e "!<linha>" quando ela não dá para ler (nenhuma outra etapa a confere).
# Pela entrada padrão, em linhas marcadas: t = tocado por commit RED ($vinc_tocados), h = em HEAD, b = na base.
vinc_le() {
  vinc_ifs=$IFS; IFS=$vinc_nl; set -f
  set -- "$1" $vinc_tasks
  IFS=$vinc_ifs; set +f
  vinc_modo=$1; shift
  for vinc_tt in "$@"; do # tira da lista a task que não existe
    shift
    [ ! -f "$vinc_tt" ] || set -- "$@" "$vinc_tt"
  done
  [ "$#" -gt 0 ] || return 0
  if [ "$vinc_modo" = confere ]; then
    printf '%s\n' "$vinc_tocados" | sed 's/^/t/'
    git -c core.quotepath=off ls-tree -r --name-only HEAD | sed 's/^/h/'
    git -c core.quotepath=off ls-tree -r --name-only "$base" | sed 's/^/b/'
  fi | LC_ALL=C awk -v modo="$vinc_modo" -v todos="${AGENTIC_TODOS_CA:-}" -v so="$so_correcao" -v serie="${AGENTIC_SERIE:+1}" -v SEP="$vinc_reg" '
    function apara(s) { sub(/^[ \t]+/, "", s); sub(/[ \t]+$/, "", s); return s }
    # O texto começa pela palavra nenhum (e não por um arquivo chamado nenhum.sh).
    function e_nenhum(s) { return s ~ /^nenhum($|[ \t(;])/ }
    function anotado(l) { return index(l, NOVO) || index(l, EXIST) }
    # Na série, a linha que não cita a task ganha o caminho dela (CA1 existe em todas).
    function bloqueia(m) { if (solta) ilegivel = 1; else if (modo != "testes") print "agentic: BLOQUEADO — " m (serie && !index(m, task) ? " (task " task ")" : "") }
    # Pedaço sem :: que segue um teste com nome é o resto do nome (nome de teste pode ter ";"), salvo quando parece
    # arquivo (tem / sem espaço; a primeira palavra tem extensão; ou tem / e alguma palavra seguinte tem extensão, caminho
    # com espaço) ou é nenhum, sozinho ou com (fonte).
    function extensao(w) { return w ~ /\.[A-Za-z][A-Za-z0-9_]*([:,#(].*)?$/ }
    function continua(s,    w, n, i, palavras) {
      if (index(s, "::") || s ~ /^nenhum[ \t]*($|\()/) return 0
      n = split(s, palavras, /[ \t]+/); w = palavras[1]
      if (extensao(w) || (n == 1 && index(w, "/"))) return 0
      if (index(w, "/")) for (i = 2; i <= n; i++) if (extensao(palavras[i])) return 0
      return 1
    }
    function confere(l,    id, rot, resto, p, n, i, partes, item, arq, nome, com_nome, dica) {
      match(l, /CA[0-9]+/); id = substr(l, RSTART, RLENGTH)
      if (index(l, NOVO) && index(l, EXIST)) {
        bloqueia(id " com → test: e → test (existente): na mesma linha (separe em dois CA) na task " task); return
      }
      if (!anotado(l)) { bloqueia(id " sem → test: na task " task); return }
      rot = index(l, EXIST) ? EXIST : NOVO
      resto = apara(substr(l, index(l, rot) + length(rot)))
      if (rot == NOVO && e_nenhum(resto)) {
        if (resto ~ /^nenhum[ \t]*\([ \t]*((humano|representante):[0-9][0-9][0-9][0-9]-[0-9][0-9]-[0-9][0-9]|delegado)[ \t]+N[0-9]+([ \t]+"[^"]*")?[ \t]*\)$/) return
        if (index(resto, ";")) bloqueia(id " mistura nenhum e teste no → test: da task " task)
        else bloqueia(id " com → test: nenhum sem fonte: use nenhum (humano:AAAA-MM-DD N<n>), nenhum (representante:AAAA-MM-DD N<n>) ou nenhum (delegado N<n>) na task " task)
        return
      }
      if (resto ~ /^[; \t]*$/) { bloqueia(id " com " rot " sem arquivo na task " task); return }
      n = split(resto, partes, ";")
      for (i = 1; i <= n; i++) {
        item = apara(partes[i])
        if (item == "" || (com_nome && continua(item))) continue
        # Pedaço sem :: depois de um teste com nome: pode ser um nome com ";" que parece arquivo; diz a saída.
        dica = com_nome && !index(item, "::") && !e_nenhum(item) ? " (se for parte do nome anterior, troque o ; por vírgula)" : ""
        com_nome = 0
        if (rot == NOVO && e_nenhum(item)) { bloqueia(id " mistura nenhum e teste no → test: da task " task); continue }
        p = index(item, "::")
        arq = apara(p ? substr(item, 1, p - 1) : item)
        nome = p ? apara(substr(item, p + 2)) : ""
        if (arq == "") { bloqueia(id " com " rot " sem arquivo na task " task); continue }
        if (nome == "") { bloqueia(arq " anotado em " id " sem ::<nome> do teste" dica); continue }
        com_nome = 1
        if (modo == "testes") { print (solta ? "s" : rot == NOVO ? "n" : "e") arq; continue }
        if (rot == NOVO) {
          if (!(arq in tocado)) bloqueia(arq " anotado em " id " não foi tocado por commit test(red): (teste que já existia: " EXIST ")")
        } else if (!(arq in head && arq in na_base)) print "consulta" SEP id SEP task SEP arq
      }
    }
    # Linha sem CA<n>: cada anotação dela, das duas formas, lida como a de um CA.
    function le_solta(l,    n, i, pedaco, texto) {
      texto = l; gsub(/→ test [(]existente[)]:/, NOVO, l)
      solta = 1; ilegivel = 0; n = split(l, pedaco, NOVO)
      for (i = 2; i <= n; i++) if (!e_nenhum(apara(pedaco[i]))) confere("CA0 " NOVO pedaco[i]); else if (so) ilegivel = 1
      solta = 0
      if (ilegivel) print "!" apara(texto)
    }
    # Fim de uma task: a seção lida é a de pronto; a de aceite só vale quando a de pronto não cita nenhum CA.
    function fecha(    s, i, anot) {
      if (task == "") return
      s = cita["p"] ? "p" : "a"
      for (i = 1; i <= n_ca[s]; i++) if (anotado(ca[s, i])) anot = 1
      if (passos) anot = 1 # ## Passos só existe em task nova: sem anotação nenhuma, não é task antiga
      if (modo == "red" && n_ca[s]) print "ca"
      if (modo == "avisos" && n_ca[s] && !anot)
        print "aviso: task sem anotação → test: (anterior a esta versão do kit) — vínculo CA → teste não verificado" (serie ? " (" task ")" : "")
      for (i = 1; i <= n_ca[s]; i++) {
        if (anot && passos && !todos && !anotado(ca[s, i])) { # CA de um passo que ainda não veio
          match(ca[s, i], /CA[0-9]+/)
          if (modo == "avisos") print "aviso: " substr(ca[s, i], RSTART, RLENGTH) " ainda sem → test: — passo seguinte da task " task
        } else if ((modo == "confere" || modo == "testes") && anot) confere(ca[s, i])
        if (modo == "red" && !index(ca[s, i], EXIST) \
            && !(index(ca[s, i], NOVO) && e_nenhum(apara(substr(ca[s, i], index(ca[s, i], NOVO) + length(NOVO)))))) print "red"
      }
      for (i = 1; i <= n_solta["p"]; i++) le_solta(soltas["p", i])
      if (s == "a") for (i = 1; i <= n_solta["a"]; i++) le_solta(soltas["a", i])
      n_solta["p"] = n_solta["a"] = passos = 0
      n_ca["p"] = n_ca["a"] = cita["p"] = cita["a"] = lida["p"] = lida["a"] = 0
    }
    BEGIN { NOVO = "→ test:"; EXIST = "→ test (existente):" }
    # "lista" vem antes de "-" e "tasks" antes dos arquivos: contar arquivos por FNR == 1 falha com a entrada vazia.
    etapa == "lista" {
      m = substr($0, 1, 1); f = substr($0, 2)
      if (m == "t") tocado[f]; else if (m == "h") head[f]; else na_base[f]
      next
    }
    FNR == 1 { fecha(); task = FILENAME; sec = "" }
    { gsub(/[\r`]/, "") }
    /^## / {
      sec = $0 == "## Critérios de pronto" ? "p" : ($0 == "## Critérios de aceite" ? "a" : "")
      if (sec != "" && lida[sec]++) sec = "" # seção repetida: só a primeira
      if ($0 ~ /^## Passos[ \t]*$/) passos = 1
      com = 0; next
    }
    so && sec == "" && /Correção da série:/ && anotado($0) { print "!" apara($0) }
    sec != "" {
      l = $0
      while (1) {
        if (com) { i = index(l, "-->"); if (!i) { l = ""; break } l = substr(l, i + 3); com = 0 }
        i = index(l, "<!--"); if (!i) break
        j = index(substr(l, i + 4), "-->")
        if (j) l = substr(l, 1, i - 1) substr(l, i + 4 + j + 2); else { l = substr(l, 1, i - 1); com = 1 }
      }
      if (so) {
        if (l !~ /Correção da série/) next
        if (anotado(l)) soltas[sec, ++n_solta[sec]] = l; else print "!" apara(l)
        next
      }
      if (l ~ /CA[0-9]/) cita[sec] = 1
      if (l ~ /^[ \t]*[-*]?[ \t]*(\[[ xX]\][ \t]*)?CA[0-9]/) ca[sec, ++n_ca[sec]] = l
      else if (modo == "testes" && anotado(l)) soltas[sec, ++n_solta[sec]] = l
    }
    END { fecha() }
  ' etapa=lista - etapa=tasks "$@"
}
# Leitura que falhou não vira "sem erros": o vinc_le devolve o código do awk (task ilegível, awk ausente), e o
# chamador bloqueia.
vinc_ilegivel="agentic: BLOQUEADO — falha ao ler as tasks do vínculo CA → teste (awk)"
# vinculo_confere: a saída do vinc_le confere, com cada registro "consulta" resolvido no git: o arquivo de → test
# (existente): precisa existir em HEAD e na base, ou ter sido criado por commit test: da branch.
vinculo_confere() {
  vinc_regs=$(vinc_le confere) || { echo "$vinc_ilegivel"; return; }
  [ -z "$vinc_regs" ] || printf '%s\n' "$vinc_regs" | while IFS= read -r vinc_l; do
    case "$vinc_l" in
      consulta"$vinc_reg"*) ;;
      *) printf '%s\n' "$vinc_l"; continue ;;
    esac
    vinc_l=${vinc_l#*"$vinc_reg"}; vinc_id=${vinc_l%%"$vinc_reg"*}
    vinc_l=${vinc_l#*"$vinc_reg"}; vinc_tt=${AGENTIC_SERIE:+" (task ${vinc_l%%"$vinc_reg"*})"}
    vinc_a=${vinc_l#*"$vinc_reg"}
    git cat-file -e "HEAD:$vinc_a" 2>/dev/null \
      || { echo "agentic: BLOQUEADO — $vinc_a anotado em $vinc_id como existente não existe em HEAD$vinc_tt"; continue; }
    git cat-file -e "$base:$vinc_a" 2>/dev/null && continue
    # Criado na branch: só vale o commit test: de caracterização (testes.md), nunca test(red): nem produção.
    vinc_cria=$(git log --diff-filter=A --format=%s "$base..HEAD" -- "$vinc_a" | head -n 1)
    case "$vinc_cria" in
      "test(red)"*) ;;
      test:*|"test("*) continue ;;
    esac
    vinc_dica=""
    case "$vinc_cria" in "test(red)"*) [ -z "${AGENTIC_SERIE:-}" ] || vinc_dica=" — teste do RED de uma task anterior: na série, use → test:" ;; esac
    echo "agentic: BLOQUEADO — $vinc_a anotado em $vinc_id como existente foi criado na branch fora de commit test: (caracterização): $vinc_cria$vinc_dica$vinc_tt"
  done
}
if [ -n "$testes_de" ]; then
  vinc_tasks=$testes_de
  vinc_saida=$(vinc_le testes) || agentic_falha "falha ao ler a task (awk): $testes_de"
  vinc_ruins=$(printf '%s\n' "$vinc_saida" | sed -n 's/^!/  /p')
  if [ -n "$vinc_ruins" ]; then
    { echo "agentic: BLOQUEADO — anotação sem CA<n> que não dá para ler (ou linha da correção sem teste) em $testes_de (use <arquivo>::<nome>[; …]):"
      printf '%s\n' "$vinc_ruins"; } >&2
    exit 1
  fi
  [ -z "$vinc_saida" ] || printf '%s\n' "$vinc_saida" | cut -c2- | awk '!visto[$0]++'
  exit 0
fi
# green_sem_red <base>: bloqueia o GREEN sem RED: task com CA e algum commit desde a base que ainda não está na principal
# (sem merges; o que um merge da principal trouxe não conta, o que um merge de sub-branch trouxe conta) e que não é
# registro (docs), contrato executável (chore) nem teste (test: só com arquivos de teste ou documentação). Task de remoção
# de comportamento (trailer Assercoes-removidas:) não tem RED por construção ("Remoção de comportamento" no ciclo).
# Chamada para a branch inteira (série sem RED nenhum) e, na prova da task, só para ela (sem RED próprio nem herdado).
green_sem_red() {
  gr_nao=""
  for gr_p in "$BRANCH_PRINCIPAL" "origin/$BRANCH_PRINCIPAL"; do
    git rev-parse --verify -q "$gr_p^{commit}" >/dev/null 2>&1 && gr_nao="$gr_nao $gr_p"
  done
  gr_commits=$(git log --no-merges --format=%H "$1..HEAD" ${gr_nao:+--not $gr_nao})
  gr_remocao=""; gr_green=""
  for c in $gr_commits; do
    # Remoção só vale com a referência registrada sob agentic/projeto/ antes do commit (ciclo, "Remoção de comportamento").
    # Uma referência por linha de trailer, sem divisão por espaço ("Emenda 1") nem expansão de glob.
    gr_refs=$(git log -1 --format='%(trailers:key=Assercoes-removidas,valueonly,unfold)' "$c" | tr -d '\r' \
      | sed -n 's/^.*(\([^)]*\))[[:space:]]*$/\1/p')
    while IFS= read -r gr_ref; do
      [ -n "$gr_ref" ] || continue
      ref_registrada "$c^" "$gr_ref" && gr_remocao=1
    done <<EOT
$gr_refs
EOT
    gr_s=$(git log -1 --format=%s "$c")
    case "$gr_s" in
      chore:*|chore\(*) continue ;; # contrato executável: o esqueleto é conferido pelo revisor (limite declarado)
      docs:*|docs\(*|test:*|test\(*)
        # docs só com documentação (*.md, docs/, agentic/projeto/); test: também com arquivos de teste.
        gr_tipo=${gr_s%%[(:]*}
        gr_prod=$(git -c core.quotepath=off diff-tree --no-commit-id --name-only -r "$c" | while IFS= read -r f; do
          case "$f" in docs/*|agentic/projeto/*|*.md) continue ;; esac
          [ "$gr_tipo" = test ] && agentic_e_teste "$f" && continue
          echo "$f"
        done)
        [ -n "$gr_prod" ] && gr_green="$gr_green ${c%"${c#???????}"}" ;;
      *) gr_green="$gr_green ${c%"${c#???????}"}" ;;
    esac
  done
  if [ -n "$gr_green" ] && [ -z "$gr_remocao" ]; then
    echo "agentic: BLOQUEADO — a task $vinc_task tem CA e a branch tem código sem nenhum test(red): (commits:$gr_green)"
    exit 1
  fi
}
if [ -z "$reds" ]; then
  vinc_ca=$(vinc_le red) || { echo "$vinc_ilegivel"; exit 1; }
  case "$vinc_ca" in *red*) vinc_precisa_red=1 ;; *) vinc_precisa_red="" ;; esac
  if [ -n "$vinc_ca" ] && [ -z "$vinc_precisa_red" ]; then
    # Só CA sem teste (nenhum) ou de não regressão (existente): não há o que o RED provar, mas o vínculo vale.
    vinc_tocados=""
    vinc_saida=$(vinculo_confere)
    [ -z "$vinc_saida" ] || { printf '%s\n' "$vinc_saida"; exit 1; }
  elif [ -n "$vinc_ca" ]; then
    green_sem_red "$base"
  fi
  echo "verifica-red: nenhum commit test(red): na branch"
  exit 0
fi
[ -n "$CMD_TESTE" ] || agentic_falha "CMD_TESTE não configurado em agentic/config"
[ -n "$MARCADOR_ASSERCAO" ] || agentic_falha "MARCADOR_ASSERCAO vazio em agentic/config — não há como comparar asserções"
agentic_executores >/dev/null # avisa bloco TESTE_<n> ignorado (buraco na numeração)
executores=$(agentic_executores 2>/dev/null)
[ -n "$(printf '%s' "$DIRS_TESTE" | tr -d '[:space:]')" ] || [ -n "$executores" ] || agentic_falha "DIRS_TESTE vazio em agentic/config"
prova_confere_executores "$executores"
# Prova por arquivo: há executor ou CMD_TESTE_ARQUIVO. Sem nenhum dos dois, o RED inteiro vai pela suíte (degradado).
por_arquivo=""
[ -n "$executores" ] || [ -n "$CMD_TESTE_ARQUIVO" ] && por_arquivo=1
if [ -z "$por_arquivo" ] && [ -n "$reds_prova" ]; then
  echo "degradado: CMD_TESTE_ARQUIVO não configurado — RED provado pela suíte inteira"
fi

# Log (6): a saída do preparo e de cada execução vai para agentic/.estado/verifica-red.log, reescrito a cada
# execução do script: "== RED <sha> <arquivo|*suite*|preparo> (<executor n|CMD_TESTE_ARQUIVO|CMD_TESTE|
# CMD_PREPARAR_TESTE>)", a saída e "-- <código> em <s> s". Em bloqueio, as últimas 40 linhas daquela execução
# são repetidas na saída.
tmpd=$(mktemp -d) || agentic_falha "mktemp falhou"
# Interrompido (INT/TERM) ou em qualquer saída: remove o worktree do RED em curso e os temporários.
trap 'prova_fecha; rm -rf "$tmpd"' EXIT
trap 'exit 130' INT
trap 'exit 143' TERM
prova_inicia agentic/.estado/verifica-red.log "$tmpd"
rm -f agentic/.estado/red-casos.txt 2>/dev/null # o de outra execução não explica esta

prova_tocados "$reds" > "$tmpd/tocados" || agentic_falha "falha ao listar arquivos dos commits test(red):"

# --- Vínculo CA -> teste (task da branch, ou cada task da série do PR por intent): cada CA da seção precisa de uma
# anotação do cabeçalho (5), conferida pelo vinculo_confere. Task sem nenhuma anotação (anterior a esta versão do kit)
# só gera aviso; branch sem task (trilha rápida) não é checada. Vem antes da prova: com erro de anotação, mostra todos
# e para sem rodar teste (provar o RED pode levar minutos).
if [ -n "$vinc_tasks" ]; then
  vinc_tocados=$(cut -f2- "$tmpd/tocados" | sort -u)
  vinc_le avisos
  vinc_saida=$(vinculo_confere)
  if [ -n "$vinc_saida" ]; then
    printf '%s\n' "$vinc_saida"
    echo "verifica-red: corrija as anotações acima; o RED não foi provado nesta execução"
    exit 1
  fi
fi
if [ -z "$reds_prova" ] && [ -n "$vinc_task" ]; then
  vinc_tasks=$vinc_task
  herdado=$(vinc_le testes | sed -n 's/^n//p' | sort -u | awk '{ l = l (NR > 1 ? ", " : "") $0 } END { print l }')
  if [ -n "$herdado" ]; then
    echo "RED herdado: $herdado (a task não tem test(red): próprio; o RED é de uma task anterior da série)"
  else # a série tem RED, a task não: sem isto, código sem teste nenhum passaria na prova dela
    vinc_ca=$(vinc_le red) || { echo "$vinc_ilegivel"; exit 1; }
    case "$vinc_ca" in *red*) green_sem_red "$AGENTIC_BASE_TASK" ;; esac
  fi
fi

# conta_assercoes <rev> <arquivo>: imprime o número de linhas com asserção no arquivo naquela revisão
# (0 se o arquivo não existe nela); retorna 1 se o git grep falhar.
conta_assercoes() {
  ca_saida=$(git -c core.quotepath=off grep -c -E -e "$MARCADOR_ASSERCAO" "$1" -- ":(literal)$2" 2>/dev/null)
  ca_rc=$?
  [ "$ca_rc" -le 1 ] || return 1 # 1 = nenhuma ocorrência (ou arquivo ausente); > 1 = erro
  printf '%s\n' "$ca_saida" | awk -F: 'NF { s += $NF } END { print s + 0 }'
}

# ignora_trailer <portador> <motivo> <linha> [trailer]: explica por que uma declaração não conta (em stderr).
ignora_trailer() {
  echo "verifica-red: trailer ${4:-Assercoes-removidas} ignorado em $(git rev-parse --short "$1") ($2): $3" >&2
}

# removidas_autorizadas <rev-red> <arquivo>: créditos de remoção autorizada do arquivo para esse RED, a partir
# dos trailers "Assercoes-removidas:" dos commits <rev-red>..HEAD (regras no cabeçalho, etapa 3).
removidas_autorizadas() {
  ra_tmp=$(mktemp) || return 1
  git -c core.quotepath=off log --format='@@%H%n%(trailers:key=Assercoes-removidas,valueonly,unfold)' "$1..HEAD" 2>/dev/null \
    | tr -d '\r' | while IFS= read -r ra_l; do
    case "$ra_l" in
      @@*) ra_portador=${ra_l#@@}; continue ;;
      "$2 "*) ;;
      *) continue ;;
    esac
    ra_l=$(printf '%s' "$ra_l" | sed 's/[[:space:]]*$//')
    case "$ra_l" in *"("*")") ;; *) ignora_trailer "$ra_portador" "sem (<ref>) no fim" "$ra_l"; continue ;; esac
    ra_ref=${ra_l##*\(}; ra_ref=${ra_ref%\)}
    ra_resto=$(printf '%s' "${ra_l%\(*}" | sed 's/[[:space:]]*$//')
    ra_x=$ra_portador
    ra_ant=${ra_resto% *}
    if [ "${ra_ant##* }" = em ]; then
      ra_x=${ra_resto##* }
      ra_resto=${ra_ant% *}
    fi
    ra_n=${ra_resto##* }
    [ "${ra_resto% *}" = "$2" ] || continue # outro arquivo com o mesmo prefixo
    case "$ra_n" in ""|*[!0-9]*) ignora_trailer "$ra_portador" "número inválido" "$ra_l"; continue ;; esac
    if ! ref_valida "$ra_ref"; then
      ignora_trailer "$ra_portador" "referência não é R-n, D<n>, D:<slug> nem Emenda n" "$ra_l"; continue
    fi
    if ! ra_xc=$(git rev-parse --verify -q "$ra_x^{commit}"); then
      ignora_trailer "$ra_portador" "commit $ra_x inexistente" "$ra_l"; continue
    fi
    if [ "$ra_xc" = "$(git rev-parse "$1")" ] || ! git merge-base --is-ancestor "$1" "$ra_xc" \
      || ! git merge-base --is-ancestor "$ra_xc" "$ra_portador"; then
      ignora_trailer "$ra_portador" "a remoção não está entre o RED $curto e o commit do trailer" "$ra_l"; continue
    fi
    if ! ref_registrada "$ra_xc^" "$ra_ref"; then
      ignora_trailer "$ra_portador" "$ra_ref não foi registrada sob agentic/projeto/ antes da remoção" "$ra_l"; continue
    fi
    printf '%s %s\n' "$ra_xc" "$ra_n" >> "$ra_tmp"
  done
  ra_total=0
  for ra_xc in $(cut -d' ' -f1 "$ra_tmp" | sort -u); do
    ra_decl=$(awk -v x="$ra_xc" '$1 == x { s += $2 } END { print s + 0 }' "$ra_tmp")
    ra_antes=$(conta_assercoes "$ra_xc^" "$2") && ra_depois=$(conta_assercoes "$ra_xc" "$2") || ra_antes=0 ra_depois=0
    ra_queda=$((ra_antes - ra_depois))
    [ "$ra_decl" -gt "$ra_queda" ] && ra_decl=$ra_queda
    [ "$ra_decl" -gt 0 ] && ra_total=$((ra_total + ra_decl))
  done
  rm -f "$ra_tmp"
  echo "$ra_total"
}

# declaradas <trailer>: "<commit>\t<valor>" por trailer da branch, em $tmpd/declaradas.
declaradas() {
  git -c core.quotepath=off log --format="@@%H%n%(trailers:key=$1,valueonly,unfold)" "$base..HEAD" 2>/dev/null \
    | tr -d '\r' | awk '/^@@/ { c = substr($0, 3); next } NF { sub(/[ \t]+$/, ""); print c "\t" $0 }' > "$tmpd/declaradas"
}
# red_citado <commit do trailer> <arquivo> <sha> <linha> <trailer>: 0 se o sha é de um RED anterior ao trailer que toca o
# arquivo; deixa o sha inteiro em di_x. Só hexadecimal: HEAD~2 mudaria de alvo no commit seguinte.
red_citado() {
  case "$3" in *[!0-9a-f]*|"") di_x="" ;; *) di_x=$(git rev-parse --verify -q "$3^{commit}") || di_x="" ;; esac
  if [ -z "$di_x" ]; then
    ignora_trailer "$1" "commit $3 inexistente (use o sha do RED)" "$4" "$5"
  elif [ "$di_x" = "$1" ] || ! git merge-base --is-ancestor "$di_x" "$1"; then
    ignora_trailer "$1" "o RED $3 não vem antes do commit do trailer" "$4" "$5"
  elif ! grep -qxF -- "$di_x$prova_tab$2" "$tmpd/tocados"; then
    ignora_trailer "$1" "$2 não é tocado pelo RED $3" "$4" "$5"
  else
    return 0
  fi
  return 1
}
# RED-corrigido (8): "<sha do RED>\t<commit do trailer>\t<arquivo>" por declaração válida, em $tmpd/corrigidos.
: > "$tmpd/corrigidos"; declaradas RED-corrigido
while IFS="$prova_tab" read -r di_c di_l; do
  case "$di_l" in *" em "*) ;; *) ignora_trailer "$di_c" "use <arquivo> em <sha>" "$di_l" RED-corrigido; continue ;; esac
  ! red_citado "$di_c" "${di_l%" em "*}" "${di_l##*" em "}" "$di_l" RED-corrigido \
    || printf '%s\t%s\t%s\n' "$di_x" "$di_c" "${di_l%" em "*}" >> "$tmpd/corrigidos"
done < "$tmpd/declaradas"
# RED-dispensado (8): "<sha do RED>\t<ref>\t<arquivo>" por declaração válida, em $tmpd/dispensas.
: > "$tmpd/dispensas"; declaradas RED-dispensado
while IFS="$prova_tab" read -r di_c di_l; do
  case "$di_l" in *" em "*" ("*")") ;; *) ignora_trailer "$di_c" "use <arquivo> em <sha> (<ref>)" "$di_l" RED-dispensado; continue ;; esac
  di_ref=${di_l##*\(}; di_ref=${di_ref%\)}; di_r=${di_l%" ("*}; di_sha=${di_r##*" em "}; di_f=${di_r%" em "*}
  if ! red_citado "$di_c" "$di_f" "$di_sha" "$di_l" RED-dispensado; then
    :
  elif ! ref_valida "$di_ref"; then
    ignora_trailer "$di_c" "referência não é R-n, D<n>, D:<slug> nem Emenda n" "$di_l" RED-dispensado
  elif ! ref_registrada "$di_c^" "$di_ref"; then
    ignora_trailer "$di_c" "$di_ref não foi registrada sob agentic/projeto/ antes da dispensa" "$di_l" RED-dispensado
  else
    printf '%s\t%s\t%s\n' "$di_x" "$di_ref" "$di_f" >> "$tmpd/dispensas"
  fi
done < "$tmpd/declaradas"

# Cache (4): uma prova legítima (o teste falhou no RED) é guardada em <git-common-dir>/agentic/red-provados, uma
# linha "<sha do RED> <assinatura> <arquivo>" (prova pela suíte: arquivo = *suite*) e outra com a chave de conteúdo do
# arquivo (lib-prova.sh, prova_conteudo) no lugar do sha: a emenda que não toca o arquivo nem o que ele usa não o refaz. A assinatura depende do caminho
# de prova: pelo executor n, o hash de TESTE_<n>_PADROES, _PREPARO, _COMANDO e _RC_RED (mudar um executor não
# invalida a prova dos outros); por CMD_TESTE_ARQUIVO ou pela suíte, o hash de CMD_PREPARAR_TESTE, CMD_TESTE_ARQUIVO
# e CMD_TESTE. O diretório comum é compartilhado entre
# worktrees. Nunca se guarda RED que passava, comando não encontrado, código fora do RC_RED nem preparo com falha.
# A recusa de produção e a contagem de asserções não dependem do cache. AGENTIC_RED_SEM_CACHE=1 ignora a leitura.
cache_dir=$(prova_cache_dir) # vazio (sem diretório comum) = cache desligado (nem leitura nem gravação)
prova_assina s || cache_dir=""
cache_arq=${cache_dir:+$cache_dir/red-provados}

# provas_do_red <sha>: as provas guardadas do RED, "<assinatura> <arquivo>" por linha; nada com o cache desligado.
provas_do_red() {
  [ "${AGENTIC_RED_SEM_CACHE:-}" != 1 ] && [ -n "$cache_arq" ] && [ -f "$cache_arq" ] || return 0
  awk -v sha="$1" '{ sub(/\r$/, "") } $1 == sha { print substr($0, length(sha) + 2) }' "$cache_arq"
}
# red_provado <arquivo> <assinatura>: consulta $provas, sem processo.
red_provado() {
  [ -n "$2" ] || return 1
  case "$prova_nl$provas$prova_nl" in *"$prova_nl$2 $1$prova_nl"*) return 0 ;; esac
  return 1
}

# guarda_prova <sha> <arquivo> <assinatura>: acrescenta a prova ao cache (falha de gravação não derruba a verificação).
guarda_prova() {
  [ -n "$cache_arq" ] && [ -n "$3" ] || return 0
  [ -d "$cache_dir" ] || mkdir -p "$cache_dir" 2>/dev/null || return 0
  printf '%s %s %s\n' "$1" "$3" "$2" >> "$cache_arq" 2>/dev/null
  return 0
}

# guarda_casos <sha> <arquivo> <assinatura>: guarda, com o sha e com a chave de conteúdo em prova_ch, em <cache>/red-casos os casos que falharam e o motivo ("red-junit: failure
# <caso>: <motivo>" na saída; sem isso, as últimas linhas dela). A linha sem texto abre o registro: a prova refeita o recomeça.
guarda_casos() {
  [ -n "$cache_arq" ] && [ -n "$3" ] || return 0
  [ -d "$cache_dir" ] || mkdir -p "$cache_dir" 2>/dev/null || return 0
  GC_F=$2 GC_K="$1 $prova_ch" awk -v s="$3" '{ gsub(/\r/, ""); gsub(/\t/, " ") }
    /^red-junit: (failure|error) / { sub(/^red-junit: /, ""); caso[++n] = $0; next }
    /[^ ]/ && !/^red-(junit|saida): / { fim[++m] = substr($0, 1, 300) }
    END { q = split(ENVIRON["GC_K"], k, " ")
      for (i = 1; i <= q; i++) { p = k[i] "\t" s "\t" ENVIRON["GC_F"] "\t"; print p
        for (j = 1; j <= n; j++) print p caso[j]
        if (!n) for (j = (m > 5 ? m - 4 : 1); j <= m; j++) print p "saída: " fim[j] } }' "$prova_saida" >> "$cache_dir/red-casos" 2>/dev/null
  return 0
}
# mostra_casos: escreve agentic/.estado/red-casos.txt com os casos e motivos de cada prova desta execução ($tmpd/provados:
# "<curto>\t<sha>\t<assinatura>\t<arquivo>").
mostra_casos() {
  [ -s "$tmpd/provados" ] && [ -n "$cache_dir" ] && [ -d agentic/.estado ] || return 0
  mc_c=$cache_dir/red-casos; [ -f "$mc_c" ] || mc_c=/dev/null
  awk -F '\t' 'FILENAME == ARGV[1] { n++; id[n] = $1; k = $2 FS $3 FS $4; ch[n] = k; arq[n] = $4; quer[k]; next }
    { k = $1 FS $2 FS $3 } !(k in quer) { next }
    { t = substr($0, length(k) + 2); if (t == "") txt[k] = ""; else txt[k] = txt[k] "  " t "\n" }
    END { for (i = 1; i <= n; i++) { print "== RED " id[i] " " arq[i]
      printf "%s", (txt[ch[i]] != "" ? txt[ch[i]] : "  sem registro do motivo (prova anterior a este formato)\n") } }
  ' "$tmpd/provados" "$mc_c" > agentic/.estado/red-casos.txt 2>/dev/null \
    && echo "verifica-red: casos que falharam e o motivo de cada um em agentic/.estado/red-casos.txt"
  return 0
}

# avalia_rc <rc> <rotulo> <comando> <chave-do-cache> [rc_red]: interpreta o código de saída de uma execução de teste no
# RED (com rc_red, só esse código é RED); só a falha legítima é guardada no cache, com a assinatura em $prova_sig.
# Retorna 1 quando a execução bloqueia.
avalia_rc() {
  case $1 in
    0)
      echo "agentic: BLOQUEADO — os testes PASSAVAM no RED $curto ($2): não é evidência de RED."
      echo "  Teste que já passa é caracterização, e classe base ou apoio, sem caso próprio, vai num commit test: antes do test(red):. Refaça o commit RED sem o arquivo."
      if [ -n "$da_task" ]; then :
      elif [ ! -s "$lista" ]; then : # RED sem arquivo com asserção: não há o que dispensar por arquivo
      elif [ "$4" = '*suite*' ]; then
        echo "  Com código já em cima dele: declare num commit posterior o trailer RED-dispensado: <arquivo> em $curto (<ref>), um por arquivo de teste do RED."
      else
        [ -z "${5:-}" ] || [ -n "$sem_resumo" ] || echo "  Com código já em cima dele: corrija o teste num commit test: com o trailer RED-corrigido: $4 em $curto."
        echo "  Se não havia o que falhar, ou não dá para corrigir assim: num commit posterior, o trailer RED-dispensado: $4 em $curto (<ref>)."
      fi
      status=1; return 1 ;;
    127)
      echo "agentic: BLOQUEADO — comando de teste não encontrado no RED $curto (código 127): $3"
      status=1; return 1 ;;
    126)
      # 126: a ajuda (red-junit.sh, red-saida.sh) não achou caso que falhe (nada rodou: compilação, zero casos), ou o
      # comando não é executável. Nos dois, não há evidência.
      echo "agentic: BLOQUEADO — nada foi provado no RED $curto ($2, código 126): o executor não rodou caso que falhe, ou o comando não é executável: $3"
      status=1; return 1 ;;
  esac
  if [ -n "${5:-}" ] && [ "$1" -ne "$5" ]; then
    echo "agentic: BLOQUEADO — $2 não é evidência no RED $curto (código $1, esperado $5)"
    status=1; return 1
  fi
  echo "RED $curto: falhava ($2) (ok)"
  # rc >= 124 é timeout (124) ou sinal (>= 128): execução interrompida não é prova permanente.
  # O motivo fica registrado mesmo assim, só pelo sha.
  if [ "$1" -ge 124 ]; then prova_ch=""; guarda_casos "$c" "$4" "$prova_sig"; anota_provado "$4"; return 0; fi
  guarda_prova "$c" "$4" "$prova_sig"
  prova_chave "$4"
  [ -z "$prova_ch" ] || guarda_prova "$prova_ch" "$4" "$prova_sig"
  guarda_casos "$c" "$4" "$prova_sig"
  anota_provado "$4"
  return 0
}

# falhava_no_lote <n> <arquivo>: o arquivo falhou no lote (lib-prova.sh, prova_lotes); o motivo está em prova_saida.
falhava_no_lote() {
  if [ -n "$prova_aqui" ] && { ! esta_no_red || so_erro "$1"; }; then printf '%s\t%s\n' "$1" "$2" >> "$tmpd/na-copia"; return 0; fi
  prova_assina "$1"; avalia_rc 1 "$2" "lote do executor $1" "$2" ""
}

# corrigida <arquivo>: 0 se o teste foi declarado corrigido depois do RED $c (8), e só commits test: o tocaram desde ele. Deixa em
# co_v o commit da versão corrigida (HEAD ou, com um RED posterior no arquivo, o pai dele, se a declaração já estava lá) e em
# co_ch a chave da prova, "<RED>+<blob dessa versão>".
corrigida() {
  co_ch=""; co_v=HEAD
  grep -q "^$c$prova_tab" "$tmpd/corrigidos" || return 1
  if [ ! -f "$tmpd/mudou" ]; then
    git -c core.quotepath=off diff --name-only --no-renames --diff-filter=d "$c" HEAD > "$tmpd/mudou" 2>/dev/null
  fi
  grep -qxF -- "$1" "$tmpd/mudou" || return 1
  git log --reverse --format='%H %s' "$c..HEAD" -- ":(literal)$1" > "$tmpd/depois"
  ! cut -d' ' -f2- "$tmpd/depois" | grep -qvE '^test(:|\([^)]*\):)' || return 1
  co_r=$(grep -E '^[0-9a-f]+ test\(red\):' "$tmpd/depois" | head -n 1)
  [ -z "$co_r" ] || co_v=${co_r%% *}^
  co_ok=""
  while IFS="$prova_tab" read -r co_x co_d co_f; do
    if [ "$co_x" = "$c" ] && [ "$co_f" = "$1" ] && git merge-base --is-ancestor "$co_d" "$co_v"; then co_ok=1; break; fi
  done < "$tmpd/corrigidos"
  [ -n "$co_ok" ] && co_b=$(git rev-parse -q --verify "$co_v:$1") && [ "$co_b" != "$(git rev-parse -q --verify "$c:$1")" ] || return 1
  co_ch=$c+$co_b
}
# falha_corrigida <tipo> <arquivo> <rc_red>: roda a versão corrigida do arquivo (co_v) na cópia do RED; 0 se ela falha ali. A saída da
# versão original fica guardada, para o bloqueio mostrar as duas.
falha_corrigida() {
  [ -z "$prova_aqui" ] && [ -n "$3" ] && corrigida "$2" || return 1
  fc_rc=$prova_rc; cp "$prova_saida" "$tmpd/original"
  git -C "$prova_wt" checkout -q "$(git rev-parse "$co_v")" -- ":(literal)$2" || return 1
  prova_comando "$1" "$2"
  prova_executa "$2" "$prova_origem, versão corrigida" "$prova_cmd"
  fc_novo=$prova_rc; prova_rc=$fc_rc
  git -C "$prova_wt" checkout -q "$c" -- ":(literal)$2"
  fc_ok=""; prova_rc=$fc_novo; ! conclui "$3" || fc_ok=1; prova_rc=$fc_rc
  if [ -z "$fc_ok" ]; then
    if [ "$fc_novo" -eq "$3" ]; then
      sem_resumo=1
      echo "RED $curto: a versão corrigida de $2 falhou, mas o comando não imprime o resumo da ajuda (red-<nome>: … -> $3): não dá para saber se foi o teste ou o ambiente"
    else
      echo "RED $curto: a versão corrigida de $2 também não falhou como RED (código $fc_novo)"
    fi
    cp "$tmpd/original" "$prova_saida"
    return 1
  fi
  echo "RED $curto: falhava na versão corrigida ($2) (ok)"
  guarda_prova "$co_ch" "$2" "$prova_sig"
  prova_ch=""; guarda_casos "$c" "$2" "$prova_sig"; anota_provado "$2"
}

anota_provado() { printf '%s\t%s\t%s\t%s\n' "$curto" "$c" "$prova_sig" "$1" >> "$tmpd/provados"; }

# esta_no_red: a árvore de trabalho é a do RED $c: desde ele só mudou agentic/projeto/ (Ruling, documento da task), no commit e
# fora dele, também em arquivo novo.
esta_no_red() {
  git diff --quiet "$c" HEAD -- . ':(exclude)agentic/projeto' 2>/dev/null || return 1
  er_s=$(git status --porcelain --untracked-files=normal -- . ':(exclude)agentic/.estado' ':(exclude)agentic/projeto' 2>/dev/null) && [ -z "$er_s" ]
}

# conclui <rc_red>: a última execução diz que um caso falhou, e não que o ambiente faltou: saiu com o RC_RED, e a ajuda que separa
# os dois (red-junit.sh, red-saida.sh ou a do projeto) imprimiu o resumo dela, "red-<nome>: … -> <código>".
conclui() { [ -n "$1" ] && [ "$prova_rc" -eq "$1" ] && grep -qE "^red-[a-z0-9-]+: .*-> *$1[[:space:]]*\$" "$prova_saida"; }
# so_erro <n>: a falha é só <error> (--error-red) e o executor tem preparo: na própria árvore, pode ser o ambiente. Sem preparo,
# vale: a cópia também pode não ter o ambiente, e a sobra local é limite aceito.
so_erro() {
  [ -n "$(agentic_executor_campo "$1" PREPARO)" ] && grep -q '^red-junit: error ' "$prova_saida" \
    && ! grep -q '^red-junit: failure ' "$prova_saida"
}
# rc_do_red <tipo>: o TESTE_<n>_RC_RED do executor; vazio sem ele, no CMD_TESTE_ARQUIVO e na suíte.
rc_do_red() { case $1 in a|s) ;; *) agentic_executor_campo "$1" RC_RED ;; esac; }

# prova_pendentes <pendentes>: roda cada um onde a prova está aberta (prova_wt) e avalia o resultado. Na própria árvore, só vale o
# que conclui: passou (volta ao testes) ou falhou de verdade, com a árvore ainda no RED depois da execução. O resto (ambiente sem
# preparo, código mexido durante a prova) fica em $tmpd/na-copia, com o que ainda não rodou.
prova_pendentes() {
  prova_vistos=" "; prova_parados=" "; : > "$tmpd/na-copia"
  prova_lotes "$1" red falhava_no_lote
  while IFS="$prova_tab" read -r tipo f; do
    [ -n "$tipo" ] && ! prova_parado "$tipo" || continue
    if [ -s "$tmpd/na-copia" ]; then printf '%s\t%s\n' "$tipo" "$f" >> "$tmpd/na-copia"; continue; fi
    rcr=$(rc_do_red "$tipo"); sem_resumo=""
    prova_comando "$tipo" "$f"
    prova_assina "$tipo"
    prova_executa "$f" "$prova_origem" "$prova_cmd"
    if [ -n "$prova_aqui" ]; then
      if ! esta_no_red || { [ "$prova_rc" -ne 0 ] && { ! conclui "$rcr" || so_erro "$tipo"; }; }; then
        printf '%s\t%s\n' "$tipo" "$f" >> "$tmpd/na-copia"; continue
      fi
    # Falhou como RED: não há o que corrigir.
    elif [ -n "$rcr" ] && [ "$prova_rc" -ne "$rcr" ] && falha_corrigida "$tipo" "$f" "$rcr"; then
      prova_viu "$tipo"; continue
    fi
    avalia_rc "$prova_rc" "$prova_rot" "$prova_cmd" "$f" "$rcr" || {
      case $prova_rc in 126|127) prova_ambiente "$tipo" "$f" "$1" ;; esac
      prova_trecho
    }
    prova_viu "$tipo"
  done < "$1"
}

status=0; sem_resumo=""
: > "$tmpd/provados"
lista=$tmpd/lista
pend=$tmpd/pend
marcador_erro="(git grep com erro; MARCADOR_ASSERCAO='$MARCADOR_ASSERCAO')"
cut -f2- "$tmpd/tocados" | sort -u > "$tmpd/todos"
for c in $reds; do
  curto=$(git rev-parse --short "$c")

  prova_id="RED $curto"; rm -f "$tmpd/mudou"
  awk -F '\t' -v c="$c" '$1 == c { print substr($0, length(c) + 2) }' "$tmpd/tocados" > "$tmpd/arquivos"
  conta_em "$c" "$tmpd/arquivos" > "$tmpd/no-red" || agentic_falha "falha ao contar asserções no RED $curto $marcador_erro"
  com_assercao=$prova_nl$(cut -d' ' -f2- "$tmpd/no-red")$prova_nl
  : > "$lista" # arquivos de teste tocados pelo RED que têm asserção no RED, um por linha
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    dentro=1
    teste=1
    # Documentação não é código de produção: os scripts só leem agentic/projeto/specs/*/tasks/*.md e agentic/projeto/intent/.
    # Isentos antes do agentic_e_teste: um padrão de executor amplo (*.md) não transforma documentação em teste.
    case "$f" in docs/*|agentic/projeto/*) continue ;; esac
    if agentic_e_teste "$f"; then dentro=0; teste=0; fi
    if [ "$dentro" -ne 0 ]; then
      echo "agentic: BLOQUEADO — RED $curto toca arquivo fora dos diretórios de teste (código de produção): $f"
      status=1
    elif [ "$teste" -eq 0 ]; then
      case "$com_assercao" in *"$prova_nl$f$prova_nl"*) printf '%s\n' "$f" >> "$lista" ;; esac
    fi
  done < "$tmpd/arquivos"

  if [ -n "$por_arquivo" ] && [ ! -s "$lista" ]; then
    echo "agentic: BLOQUEADO — RED $curto não toca nenhum arquivo de teste com asserção ('$MARCADOR_ASSERCAO'): não há o que provar por arquivo."
    status=1
  fi

  prova_deste=""
  case "$prova_nl$reds_prova$prova_nl" in *"$prova_nl$c$prova_nl"*) prova_deste=1 ;; esac

  # Caminho de prova de cada arquivo ($pend: "<tipo>\t<arquivo>"; tipo = n do executor, a = CMD_TESTE_ARQUIVO,
  # s = suíte, no máximo uma por RED). O que já foi provado neste SHA com a assinatura do caminho sai da lista.
  : > "$pend"
  cp "$lista" "$tmpd/a-provar"
  if [ -n "$prova_deste" ] && grep -q "^$c$prova_tab" "$tmpd/dispensas"; then
    awk -F '\t' -v c="$c" -v id="$curto" -v fica="$tmpd/a-provar" 'BEGIN { printf "" > fica }
      FILENAME == ARGV[1] { if ($1 == c) ref[$3] = $2; next }
      $0 in ref { print "RED " id ": dispensado (" $0 ") por " ref[$0]; next }
      { print > fica }' "$tmpd/dispensas" "$lista"
    # Todo dispensado: nada a provar. RED sem arquivo com asserção não é isso, e segue pela suíte.
    [ -s "$tmpd/a-provar" ] || [ ! -s "$lista" ] || prova_deste=""
  fi
  [ -z "$prova_deste" ] || provas=$(provas_do_red "$c")
  if [ -z "$prova_deste" ]; then
    : # RED de uma task anterior (provado na prova dela e no completo) ou todo dispensado
  elif [ -z "$por_arquivo" ]; then
    prova_assina s
    if red_provado '*suite*' "$prova_sig"; then
      echo "RED $curto: já provado (*suite*) (ok)"; anota_provado '*suite*'
    else
      printf 's\t*suite*\n' > "$pend"
    fi
  else
    suite=""
    while IFS= read -r f; do
      [ -n "$f" ] || continue
      if tipo=$(agentic_executor "$f"); then
        chave=$f
      elif [ -n "$CMD_TESTE_ARQUIVO" ]; then
        tipo=a; chave=$f
      else
        echo "degradado: $f sem executor — RED provado pela suíte inteira"
        [ -z "$suite" ] || continue
        suite=1; tipo=s; chave='*suite*'
      fi
      prova_assina "$tipo"
      if red_provado "$chave" "$prova_sig"; then
        echo "RED $curto: já provado ($chave) (ok)"; anota_provado "$chave"
      else
        printf '%s\t%s\n' "$tipo" "$chave" >> "$pend"
      fi
    done < "$tmpd/a-provar"
  fi

  # O que falta pelo commit pode ter sido provado noutro com o mesmo conteúdo (emenda de outro arquivo, rebase, documento).
  prova_chaves=""
  if [ -s "$pend" ] && [ -n "$cache_arq" ] && grep -qv "^s$prova_tab" "$pend" && prova_conteudo "$c" "$lista" "$pend" \
    && [ "${AGENTIC_RED_SEM_CACHE:-}" != 1 ] && [ -f "$cache_arq" ]; then
    prova_achadas "$cache_arq" "$pend" > "$tmpd/achadas"
    while IFS="$prova_tab" read -r tipo f; do
      echo "RED $curto: já provado ($f) (ok), noutro commit com o mesmo conteúdo"
      prova_assina "$tipo"; prova_chave "$f"
      guarda_prova "$c" "$f" "$prova_sig"
      [ ! -f "$cache_dir/red-casos" ] || {
        CP_F=$f awk -F '\t' -v k="$prova_ch" -v s="$prova_sig" -v c="$c" '$1 == k && $2 == s && $3 == ENVIRON["CP_F"] {
          print c substr($0, length($1) + 1) }' "$cache_dir/red-casos" > "$tmpd/copia" && cat "$tmpd/copia" >> "$cache_dir/red-casos"; } 2>/dev/null
      anota_provado "$f"
    done < "$tmpd/achadas"
    prova_tira "$pend" "$tmpd/achadas"
  fi

  # A versão corrigida (8) já provada neste RED.
  if [ -s "$pend" ] && [ -n "$cache_arq" ] && [ -f "$cache_arq" ] && grep -q "^$c+" "$cache_arq"; then
    : > "$tmpd/achadas"
    while IFS="$prova_tab" read -r tipo f; do
      corrigida "$f" || continue
      prova_assina "$tipo"; provas=$(provas_do_red "$co_ch")
      red_provado "$f" "$prova_sig" || continue
      echo "RED $curto: já provado ($f) (ok), na versão corrigida"; anota_provado "$f"
      printf '%s\t%s\n' "$tipo" "$f" >> "$tmpd/achadas"
    done < "$pend"
    prova_tira "$pend" "$tmpd/achadas"
  fi

  if [ -n "$sem_executar" ]; then
    awk -F '\t' -v id="$curto" '{ print "RED " id ": sem prova guardada (" $2 ")" }' "$pend"
    : > "$pend"
  fi

  if [ -s "$pend" ]; then
    echo "RED $curto: $(wc -l < "$pend" | tr -d ' ') a provar agora"
    # Na própria árvore não há preparo: só vai quem pode distinguir "o teste falhou" de "nada rodou" (RC_RED); o resto, na cópia.
    : > "$tmpd/aqui"
    if [ -n "$da_task" ] && esta_no_red; then
      while IFS="$prova_tab" read -r tipo f; do
        [ -z "$(rc_do_red "$tipo")" ] || printf '%s\t%s\n' "$tipo" "$f" >> "$tmpd/aqui"
      done < "$pend"
      prova_tira "$pend" "$tmpd/aqui"
    fi
    if [ -s "$tmpd/aqui" ]; then
      prova_abre_aqui; prova_pendentes "$tmpd/aqui"; prova_fecha
      cat "$tmpd/na-copia" >> "$pend"
    fi
    if [ -s "$pend" ]; then
      [ -z "$da_task" ] || echo "RED $curto: na cópia isolada, com o preparo (há mudança depois do RED ou durante a prova, ou o resultado não separa falha de ambiente)"
      prova_abre "$c" || agentic_falha "não foi possível criar worktree para $curto"
      # Preparo com falha bloqueia o RED sem rodar os testes.
      if prova_prepara "$pend"; then prova_pendentes "$pend"; else status=1; fi
      prova_fecha
    fi
  fi

  # Asserções por arquivo: só os que têm menos em HEAD do que no RED ("<no RED> <em HEAD> <arquivo>").
  if [ ! -f "$tmpd/em-head" ]; then
    conta_em HEAD "$tmpd/todos" > "$tmpd/em-head" || agentic_falha "falha ao contar asserções em HEAD $marcador_erro"
  fi
  awk -v l="$lista" -v h="$tmpd/em-head" '
    FILENAME == l { teste[$0]; next }
    { n = $1; f = substr($0, length($1) + 2) }
    FILENAME == h { head[f] = n; next }
    (f in teste) && head[f] + 0 < n + 0 { print n, head[f] + 0, f }' "$lista" "$tmpd/em-head" "$tmpd/no-red" > "$tmpd/quedas"
  while read -r a_red a_head f; do
    [ -n "$f" ] || continue
    rem=$(removidas_autorizadas "$c" "$f") || agentic_falha "mktemp falhou"
    if [ "$a_head" -lt $((a_red - rem)) ]; then
      sufixo=""
      [ "$rem" -gt 0 ] && sufixo=" (removidas autorizadas: $rem)"
      echo "agentic: BLOQUEADO — asserções diminuíram desde o RED $curto em $f: $a_red -> $a_head$sufixo"
      status=1
    else
      echo "verifica-red: $f: $a_red -> $a_head desde o RED $curto, com $rem removidas autorizadas por trailer (ok)"
    fi
  done < "$tmpd/quedas"
done
mostra_casos

exit $status

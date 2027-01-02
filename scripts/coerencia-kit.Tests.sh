#!/bin/sh
# Coerência do kit: o texto de core/, adapters/ e docs/ não se contradiz (Princípio 2 aplicado ao próprio kit).
# Confere só estrutura, termos que não podem voltar, ferramentas dos adaptadores e formato dos exemplos;
# frases de conteúdo ficam para a revisão. Design: docs/specs/2026-11-06-brief-e-parecer-design.md.
dir=$(cd "$(dirname "$0")" && pwd)
raiz=$(cd "$dir/.." && pwd)
. "$raiz/mecanismos/scripts/testlib.sh"

# tem <arquivo relativo à raiz> <texto fixo>: o arquivo, sem \r, contém o texto.
tem() { [ -f "$raiz/$1" ] && tr -d '\r' < "$raiz/$1" | grep -qF -- "$2"; }
# linha <arquivo> <ERE>: alguma linha do arquivo, sem \r, casa a ERE.
linha() { [ -f "$raiz/$1" ] && tr -d '\r' < "$raiz/$1" | grep -qE -- "$2"; }
# nenhum <ERE> <caminhos...>: nenhum arquivo dos caminhos casa a ERE (sem distinção de maiúsculas); imprime as ocorrências.
nenhum() { tl_p=$1; shift; ! ( cd "$raiz" && grep -rniE -- "$tl_p" "$@" ); }
# sem_nomes_proibidos <caminhos...>: nenhum caminho cita um nome da lista local .nomes-proibidos (uma ERE por linha,
# fora do git: a lista não pode publicar os nomes que proíbe). Sem a lista, avisa e passa.
sem_nomes_proibidos() {
  [ -f "$raiz/.nomes-proibidos" ] || { echo "aviso: .nomes-proibidos ausente — nomes não conferidos"; return 0; }
  tr -d '\r' < "$raiz/.nomes-proibidos" | while IFS= read -r tl_n; do
    [ -n "$tl_n" ] || continue
    nenhum "$tl_n" "$@" || return 1
  done
}
# ordem <arquivo> <texto A> <texto B>: a primeira linha com A vem antes da primeira linha com B.
ordem() {
  [ -f "$raiz/$1" ] || return 1
  tl_a=$(tr -d '\r' < "$raiz/$1" | grep -nF -- "$2" | head -n 1 | cut -d: -f1)
  tl_b=$(tr -d '\r' < "$raiz/$1" | grep -nF -- "$3" | head -n 1 | cut -d: -f1)
  [ -n "$tl_a" ] && [ -n "$tl_b" ] && [ "$tl_a" -lt "$tl_b" ]
}

# --- Task 1: template de brief; o kit não cita o projeto de referência nem comandos de stack no core/
b=core/templates/brief.md
for l in '^Papel: ' '^Contrato: ' '^Perfil: ' '^Task: '; do
  tl_espera 0 "brief: cabeçalho tem a linha $l" linha $b "$l"
done
tl_espera 0 "brief: cabeçalho ## Impacto" linha $b '^## Impacto$'
for s in '## Escopo' '## O que fazer' '## Já decidido' '## Nunca faz' '## Leia só isto' \
         '## Comandos' '## Teto' '## Entrega' '## Desde a rodada anterior' '## Assinaturas' '## API externa'; do
  tl_espera 0 "brief: seção $s" tem $b "$s"
done
tl_espera 0 "brief: obrigatórias antes das condicionais" ordem $b '## Entrega' '## Desde a rodada anterior'
tl_espera 0 "brief: lista Antes de enviar" tem $b 'Antes de enviar'
tl_espera 0 "brief: lista Ao receber" tem $b 'Ao receber'
tl_espera 1 "brief: sem placeholder {{" tem $b '{{'
tl_espera 0 "kit sem nome do projeto de referência nem de ferramenta de orquestração" nenhum \
  'mocktail|worker_done|maestri|\borca\b' \
  core adapters bootstrap mecanismos README.md docs/portabilidade.md
tl_espera 0 "core/ sem comando de stack" nenhum 'select-object|maven|\bmvn\b|flutter' core

# --- Task 2: template de parecer, na escala do kit
p=core/templates/parecer.md
for s in '## Rodada anterior' '## Critérios de aceite' '## Achados' '## Verificação'; do
  tl_espera 0 "parecer: seção $s" tem $p "$s"
done
tl_espera 0 "parecer: ordem das seções" ordem $p '## Rodada anterior' '## Verificação'
tl_espera 1 "parecer: sem linha **Status:** (status-projeto não o lista)" linha $p '^\*\*Status:\*\*'
tl_espera 0 "kit sem escala alheia" nenhum 'REPROVADO|bloqueante' core adapters README.md

# --- Task 3: seção "No brief" em cada contrato de papel
for papel in dominio arquiteto testes dev revisor; do
  c=core/papeis/$papel.md
  tl_espera 0 "$papel: tem ## No brief" tem $c '## No brief'
  tl_espera 0 "$papel: No brief antes de Ao terminar" ordem $c '## No brief' '## Ao terminar'
  tl_espera 0 "$papel: No brief com 3 a 5 itens" sh -c \
    "n=\$(tr -d '\r' < '$raiz/$c' | sed -n '/^## No brief/,/^## /p' | grep -c '^- '); [ \$n -ge 3 ] && [ \$n -le 5 ]"
  tl_espera 1 "$papel: sem placeholder {{ no contrato" sh -c "grep -q '{{' '$raiz/$c'"
done
for papel in dominio arquiteto testes dev; do
  tl_espera 0 "$papel: No brief depois de Independência" ordem core/papeis/$papel.md '## Independência' '## No brief'
done
tl_espera 0 "revisor: No brief depois de Nunca faz" ordem core/papeis/revisor.md '## Nunca faz' '## No brief'
tl_espera 1 "oráculo não ganha No brief" tem core/papeis/_oraculo.md '## No brief'

# --- Task 4: o revisor escreve só o parecer, em todo o kit
k='core adapters bootstrap mecanismos README.md docs/portabilidade.md'
# shellcheck disable=SC2086 # $k é lista de caminhos
tl_espera 0 "kit não descreve o revisor como sem escrita" nenhum \
  'sem ferramenta de escrita|não tem write/edit|omite write/edit|omite `edit`|negue escrita|editar arquivos\.|edita arquivo ou revisa|revisor. vem sem .edit' $k
tl_espera 0 "adapter Claude Code: revisor com Write" linha adapters/claude-code/agents/revisor.md '^tools: .*\bWrite\b'
tl_espera 1 "adapter Claude Code: revisor sem Edit" linha adapters/claude-code/agents/revisor.md '^tools: .*\bEdit\b'
tl_espera 0 "adapter Copilot: revisor com edit" linha adapters/copilot/agents/revisor.agent.md "^tools: .*'edit'"

# --- Task 5: a orquestração monta o brief pelo template
# shellcheck disable=SC2086 # $k é lista de caminhos
tl_espera 0 "kit sem task-N-brief/relatorio" nenhum 'task-N-(brief|relatorio)' $k

# --- Task 6: formato dos briefs e do parecer de exemplo
for f in "$raiz"/docs/exemplos-brief/*-brief.md; do
  [ -f "$f" ] || continue
  e=docs/exemplos-brief/$(basename "$f")
  tl_espera 0 "$e: primeira linha é Papel de um contrato do kit" sh -c \
    "p=\$(head -n1 '$f' | tr -d '\r' | sed -n 's/^Papel: \([a-z]*\).*/\1/p'); [ -n \"\$p\" ] && [ -f '$raiz/core/papeis/'\$p.md ]"
  tl_espera 0 "$e: contrato com caminho absoluto" linha $e '^Contrato: (/|[A-Za-z]:/)'
  tl_espera 0 "$e: perfil com caminho absoluto" linha $e '^Perfil: (/|[A-Za-z]:/)'
  tl_espera 0 "$e: cabeçalho ## Impacto" linha $e '^## Impacto$'
  for s in '## Escopo' '## O que fazer' '## Já decidido' '## Nunca faz' '## Leia só isto' '## Comandos' '## Teto' '## Entrega'; do
    tl_espera 0 "$e: seção $s" tem $e "$s"
  done
  tl_espera 0 "$e: teto com número" sh -c "tr -d '\r' < '$f' | sed -n '/^## Teto/,/^## /p' | grep -q '[0-9]'"
done
for e in docs/exemplos-brief/06-dev-brief.md docs/exemplos-brief/07-revisor-diff-brief.md; do
  tl_espera 0 "$e: correção traz Desde a rodada anterior" tem $e '## Desde a rodada anterior'
done
tl_espera 0 "parecer de confirmação: Rodada anterior" tem docs/exemplos-brief/07-revisor-diff-parecer.md '## Rodada anterior'
tl_espera 0 "exemplos sem nome de stack, de projeto de referência ou de ferramenta de orquestração" nenhum \
  'mocktail|worker_done|maestri|\borca\b|select-object|maven|\bmvn\b|flutter' docs/exemplos-brief

# --- Impacto no brief e rodada por artefato (avaliação dos templates, 2026-11-15)
# cab <arquivo> <cabeçalho>: número da primeira linha igual ao cabeçalho (linha inteira, sem \r).
cab() { tr -d '\r' < "$raiz/$1" | grep -nxF -- "$2" | head -n 1 | cut -d: -f1; }
# cab_entre <arquivo> <A> <B> <C>: os três cabeçalhos existem, nesta ordem.
cab_entre() {
  ce_a=$(cab "$1" "$2"); ce_b=$(cab "$1" "$3"); ce_c=$(cab "$1" "$4")
  [ -n "$ce_a" ] && [ -n "$ce_b" ] && [ -n "$ce_c" ] && [ "$ce_a" -lt "$ce_b" ] && [ "$ce_b" -lt "$ce_c" ]
}
tl_espera 0 "brief: cabeçalho ## Impacto entre Leia só isto e Comandos" cab_entre core/templates/brief.md '## Leia só isto' '## Impacto' '## Comandos'
for papel in dominio arquiteto testes dev revisor; do
  tl_espera 0 "$papel: consome o Impacto do brief" tem core/papeis/$papel.md '`## Impacto` do brief'
done
tl_espera 0 "parecer: rodada conta por artefato e nunca recomeça" tem core/templates/parecer.md 'nunca recomeça'
tl_espera 0 "ciclo: 3ª devolução contada em todos os pareceres do artefato" tem core/processo/ciclo.md 'a contagem nunca recomeça'
tl_espera 0 "ciclo: 3ª devolução é o 3º DEVOLVIDO" tem core/processo/ciclo.md 'o 3º parecer `DEVOLVIDO`'
tl_espera 0 "brief: revisor recebe rodada e parecer anterior em O que fazer" tem core/templates/brief.md 'No `revisor`, antes das entregas, uma linha a mais: `Rodada <k>'
for e in docs/exemplos-brief/05-revisor-diff-brief.md docs/exemplos-brief/07-revisor-diff-brief.md; do
  tl_espera 0 "$e: rodada e parecer anterior em O que fazer" linha $e '^- Rodada [0-9]+ do .*; parecer anterior: (não há|/)'
done
tl_espera 0 "ciclo: teste existente afetado sai depois do RED, por Emenda ou Ruling" tem core/processo/ciclo.md 'a asserção antiga sai depois dele'
tl_espera 0 "ciclo: verifica-red só confere arquivos tocados pelo RED" tem core/processo/ciclo.md 'só nos arquivos de teste tocados pelo RED'

# --- README acompanha o kit (conferência de 2026-11-15)
tl_espera 0 "README: padrão de stack repetido vira checagem, como no template de perfil" tem README.md 'sai do perfil e vira checagem no `CMD_VERIFY_STACK`'
tl_espera 1 "README: sem atualizar o perfil por devolução repetida" tem README.md 'Atualize o perfil quando o revisor devolver duas vezes'
for f in README.md site/index.html; do tl_espera 0 "$f: trilha padrão com uma revisão só" tem $f 'spec → design → revisão dos dois → Gate 1'; done
tl_espera 0 "README: limite do verifica-red (arquivos tocados pelo RED)" tem README.md 'num arquivo de teste que o RED tocou'
tl_espera 0 "README: Impacto do dominio só com specs" tem README.md 'para o `arquiteto`, também quem usa o que muda'
tl_espera 1 "README: a Ruling (feminino)" tem README.md 'o Ruling'

# --- Revisão final da branch (correções)
# Revisor: ao receber, HEAD igual ao SHA do brief no modo diff; estado igual ao anotado nos modos sem commit.
tl_espera 0 "brief: ao receber confere HEAD do revisor" tem core/templates/brief.md 'git rev-parse HEAD'
tl_espera 0 "brief: ao receber confere também os arquivos novos nos modos sem commit" tem core/templates/brief.md 'git ls-files -o --exclude-standard'
tl_espera 0 "revisor: Verificado por cita o HEAD" tem core/papeis/revisor.md 'git rev-parse HEAD'
tl_espera 0 "ciclo e modelos só apontam para a lista Ao receber do template" nenhum 'porcelain' core/processo
# Termos que não podem entrar no repositório versionado, mas que também não podem ser versionados
# (nomes do projeto de referência): lista local opcional, uma ERE por linha, em .superpowers/ (ignorado pelo git).
termos="$raiz/.superpowers/termos-locais.txt"
if [ -f "$termos" ]; then
  # git grep sai 1 quando não acha e >1 em erro: só o 1 passa (um erro não pode virar "sem ocorrências").
  tl_espera 1 "repositório versionado sem os termos locais" git -C "$raiz" grep -n -i -I -E -f "$termos"
fi
# Parecer copiado tem nome fixo por task, para não sobrescrever o de outra task da mesma spec.
tl_espera 0 "ciclo: nome fixo do parecer copiado" tem core/processo/ciclo.md 'pareceres/<NNN>-diff.md'
tl_espera 0 "nova-task: nome fixo do parecer copiado" tem adapters/claude-code/commands/nova-task.md 'pareceres/<NNN>-diff.md'
# Regras novas da Orquestração declaram Verificado por: (Princípio 1).
tl_espera 0 "ciclo: Verificado por depois das regras do brief" ordem core/processo/ciclo.md '- **parecer** —' '`Verificado por:` revisão (lista "Antes de enviar"'
tl_espera 0 "ciclo: Verificado por antes do item 3" ordem core/processo/ciclo.md '`Verificado por:` revisão (lista "Antes de enviar"' '3. despacha cada papel'
# No brief do testes mantém a ressalva do contrato (nenhuma regra nova).
tl_espera 0 "testes: No brief mantém a ressalva do símbolo ausente" sh -c \
  "tr -d '\r' < '$raiz/core/papeis/testes.md' | sed -n '/^## No brief/,/^## /p' | grep -q 'salvo quando a ausência do símbolo'"
# Exemplo de correção: o escopo cobre o arquivo que o parecer de confirmação aprova.
tl_espera 0 "06-dev: escopo inclui erros.*" sh -c \
  "tr -d '\r' < '$raiz/docs/exemplos-brief/06-dev-brief.md' | sed -n '/^## Escopo/,/^## /p' | grep -q 'src/pedidos/erros'"

# --- Revisão que converge, Task 1
tl_espera 0 "brief: lista Ao receber cita verifica-artefato.sh" tem core/templates/brief.md 'verifica-artefato.sh'
tl_espera 0 "ciclo: cita verifica-artefato.sh" tem core/processo/ciclo.md 'verifica-artefato.sh'
tl_espera 0 "config.padrao: CAMINHOS_N3" tem bootstrap/config.padrao 'CAMINHOS_N3='

# --- Revisão que converge, Task 2: impacto é entrega do arquiteto
for t in core/templates/design.md core/templates/mudanca.md; do
  tl_espera 0 "$t: seção ## Impacto" tem $t '## Impacto'
  tl_espera 0 "$t: colunas do Impacto" tem $t '| Alterado (símbolo, rota, schema, regra) | Quem usa hoje (arquivo:linha, medido) |'
done
tl_espera 0 "design: Impacto depois do contrato" ordem core/templates/design.md '## Contrato executável' '## Impacto'
tl_espera 0 "mudança: Impacto depois de Arquivos" ordem core/templates/mudanca.md '## Arquivos' '## Impacto'
tl_espera 0 "design: decisões sem prefixo D" tem core/templates/design.md 'sem o prefixo `D`'
tl_espera 0 "arquiteto consome o código e as specs afetadas, pelas buscas do brief" tem core/papeis/arquiteto.md 'as specs aprovadas que citam a regra'
tl_espera 0 "arquiteto produz o Impacto" tem core/papeis/arquiteto.md '## Impacto'
tl_espera 0 "dominio: estado atual com fonte" tem core/papeis/dominio.md 'estado atual'
tl_espera 0 "ciclo: emenda a outra spec" tem core/processo/ciclo.md 'Emenda a outra spec'
tl_espera 1 "arquiteto: Produz sem item com mais de 400 caracteres" sh -c \
  "tr -d '\r' < '$raiz/core/papeis/arquiteto.md' | sed -n '/^## Produz/,/^## /p' | awk 'length > 400' | grep -q ."

# --- Revisão que converge, Task 3: lista Pronto para revisão
for papel in dominio arquiteto testes dev; do
  c=core/papeis/$papel.md
  tl_espera 0 "$papel: tem Pronto para revisão" tem $c '## Pronto para revisão'
  tl_espera 0 "$papel: depois de No brief" ordem $c '## No brief' '## Pronto para revisão'
  tl_espera 0 "$papel: antes de Ao terminar" ordem $c '## Pronto para revisão' '## Ao terminar'
  tl_espera 0 "$papel: autoconferência no relatório" tem $c 'autoconferência'
done
tl_espera 0 "revisor: modos usam a lista do autor" tem core/papeis/revisor.md '"Pronto para revisão"'
tl_espera 0 "perfil: padrão do revisor espelhado no autor" tem core/templates/perfil-papel.md 'Pronto para revisão'

tl_espera 1 "revisor: modo mudanca não repete a lista do autor" tem core/papeis/revisor.md '"Questões em aberto", "Rulings" e a coluna "Decisão do humano" estão vazias'
tl_espera 1 "revisor: modo design não repete a lista do autor" tem core/papeis/revisor.md 'está em "Itens N3 (aprovação no Gate 1)", e cada task cita'
tl_espera 0 "revisor: mudanca mantém a classificação errada como Importante" tem core/papeis/revisor.md 'mais de uma task) é achado **Importante**'

tl_espera 0 "arquiteto: Pronto cobre acréscimo só acréscimo" tem core/papeis/arquiteto.md 'nada removido, renomeado ou com tipo ou semântica alterados'
tl_espera 0 "arquiteto: Pronto cobre decisões novas da mudança" tem core/papeis/arquiteto.md 'listadas em "Decisões novas"'

# --- Revisão que converge, Task 4: brief sem desenho, parecer sem prescrição, causa medida
tl_espera 0 "pr: resumo por rodada" tem core/templates/pr.md 'r<k> <modo>: <veredito> · C n I n M n · causas:'
b=core/templates/brief.md
tl_espera 0 "brief: seção Casos a cobrir" tem $b '## Casos a cobrir'
tl_espera 0 "brief: Casos a cobrir é condicional (depois de Entrega)" ordem $b '## Entrega' '## Casos a cobrir'
tl_espera 0 "brief: Já decidido só com origem citável" tem $b 'origem citável'
tl_espera 0 "brief: Antes de enviar confere decisão sem origem" tem $b 'nenhuma linha decide algo sem origem citável'
p=core/templates/parecer.md
tl_espera 0 "parecer: coluna Causa" tem $p '| ID | Classe | Causa | Onde | Problema | Evidência |'
tl_espera 0 "parecer: valores de Causa" tem $p 'defeito | contrato | não conferido | sem contrato | forma'
tl_espera 0 "parecer: marca já na rodada 1" tem $p 'já na rodada 1'
tl_espera 1 "parecer: não prescreve correção" tem $p 'o que outro papel deve fazer'
tl_espera 0 "revisor: rodada de correção" tem core/papeis/revisor.md '## Rodada de correção'
tl_espera 0 "ciclo: 3ª devolução vai ao humano" tem core/processo/ciclo.md '3ª devolução'
tl_espera 0 "kit: Menor não abre rodada" tem core/processo/ciclo.md 'Menor não abre rodada'
tl_espera 0 "kit sem Menor só na revisão final" nenhum 'Menor.{0,60}revisão final da branch' core adapters

# --- Revisão que converge, Task 7: verify em dois níveis
tl_espera 0 "coerência: Ao receber pede o rápido no laço" tem core/templates/brief.md 'verify.sh --rapido'
tl_espera 0 "coerência: Ao receber pede o completo uma vez antes do PR" tem core/templates/brief.md 'verify.sh` completo, uma vez'
tl_espera 1 "coerência: Ao receber não pede o completo antes de despachar o revisor diff" tem core/templates/brief.md 'antes de despachar o revisor `diff`'
tl_espera 0 "coerência: Ao receber manda verifica-red depois do RED" tem core/templates/brief.md 'depois do RED: `sh agentic/mecanismos/scripts/verifica-red.sh`'
tl_espera 0 "coerência: ciclo descreve os níveis (revisor diff usa verify.sh --revisor)" tem core/processo/ciclo.md 'o revisor `diff` roda `verify.sh --revisor`'
tl_espera 0 "coerência: revisor roda verify.sh --revisor" tem core/papeis/revisor.md 'Rode `verify.sh --revisor` você mesmo'
tl_espera 0 "coerência: config.padrao tem VERIFY_REVISOR" tem bootstrap/config.padrao 'VERIFY_REVISOR="completo"'
tl_espera 0 "coerência: entrevista pergunta o nível do revisor" tem bootstrap/entrevista.md 'VERIFY_REVISOR'
# VERIFY_REVISOR=rapido só com um rápido que recorta pelo diff (AGENTIC_ALTERADOS): o mesmo nome no verify, no ciclo,
# no config e na entrevista.
for f in mecanismos/scripts/verify.sh core/processo/ciclo.md bootstrap/config.padrao bootstrap/entrevista.md; do
  tl_espera 0 "coerência: $f cita AGENTIC_ALTERADOS" tem "$f" 'AGENTIC_ALTERADOS'
done
tl_espera 0 "coerência: ciclo diz que o revisor rápido exige recorte pelo diff" tem core/processo/ciclo.md 'só com um `CMD_VERIFY_RAPIDO` que recorta pelo diff'
# PR por intent: a falha do completo que vem de uma task anterior volta à última task (a branch dela leva a série ao PR),
# e o orquestrador confere o escopo da série inteira.
tl_espera 0 "coerência: ciclo diz para qual task volta a falha da série" tem core/processo/ciclo.md 'volta ao `dev` da última task'
tl_espera 0 "coerência: brief confere o escopo da série na correção" tem core/templates/brief.md 'verifica-escopo.sh <tasks da série, da primeira à última>'
tl_espera 0 "coerência: ninguém manda o revisor ao completo com nunca --rapido" nenhum 'nunca `--rapido`' core adapters bootstrap docs/exemplos-brief
tl_espera 0 "coerência: brief do revisor diff roda --revisor" tem core/templates/brief.md 'verify.sh --revisor'
tl_espera 0 "coerência: dev cita o nível do revisor" tem core/papeis/dev.md 'verify.sh --revisor'
tl_espera 0 "coerência: /verify do claude aceita --revisor" tem adapters/claude-code/commands/verify.md '--revisor'
tl_espera 0 "coerência: /verify do copilot aceita --revisor" tem adapters/copilot/prompts/verify.prompt.md '--revisor'
tl_espera 0 "coerência: exemplo 05-revisor-diff-brief roda --revisor" tem docs/exemplos-brief/05-revisor-diff-brief.md 'verify.sh --revisor'
tl_espera 0 "coerência: exemplo 07-revisor-diff-brief roda --revisor" tem docs/exemplos-brief/07-revisor-diff-brief.md 'verify.sh --revisor'
tl_espera 1 "coerência: dev não exige o completo antes de devolver" tem core/papeis/dev.md 'antes de devolver'
tl_espera 0 "coerência: testes prova o RED com verifica-red, sem verify completo" tem core/papeis/testes.md 'verifica-red.sh` verde; o verify completo não é exigido de você'
tl_espera 0 "coerência: verifica-artefato na árvore do autor (brief)" tem core/templates/brief.md '`cd <árvore> && sh agentic/mecanismos/scripts/verifica-artefato.sh'
tl_espera 0 "coerência: verifica-artefato na árvore do autor (ciclo)" tem core/processo/ciclo.md '`cd <árvore> && sh agentic/mecanismos/scripts/verifica-artefato.sh'
tl_espera 0 "coerência: /mudanca roda verifica-artefato no worktree do autor" tem adapters/claude-code/commands/mudanca.md 'cd <worktree> && sh agentic/mecanismos/scripts/verifica-artefato.sh mudanca'
tl_espera 0 "coerência: README esclarece Impacto só em artefatos novos" tem README.md 'exigida dos designs e documentos de mudança escritos depois da atualização'
tl_espera 0 "coerência: README põe Pronto para revisão no contrato, não no artefato" tem README.md '`## Pronto para revisão` é seção dos contratos dos papéis'
tl_espera 1 "coerência: verifica-red sem sed 's/; /\n/' (GNU-only)" tem mecanismos/scripts/verifica-red.sh "sed 's/; /\n/g'"
tl_espera 0 "coerência: config.padrao tem CMD_VERIFY_RAPIDO" tem bootstrap/config.padrao 'CMD_VERIFY_RAPIDO='
tl_espera 0 "coerência: entrevista pergunta o comando rápido" tem bootstrap/entrevista.md 'CMD_VERIFY_RAPIDO'
tl_espera 0 "coerência: dev usa o rápido no laço" tem core/papeis/dev.md 'verify.sh --rapido'
tl_espera 0 "coerência: /verify do claude aceita --rapido" tem adapters/claude-code/commands/verify.md '--rapido'
# O rápido confere os marcadores novos do skip (um marcador passou por três revisões diff no rápido e só o completo
# do fim da série o achou, numa instância, 2026-12-15).
tl_espera 0 "coerência: ciclo diz que o rápido confere os marcadores do skip" tem core/processo/ciclo.md 'do `skip`, só os marcadores novos'
tl_espera 0 "coerência: /verify do claude diz que o rápido confere os marcadores" tem adapters/claude-code/commands/verify.md 'do `skip`, só os marcadores novos'
tl_espera 0 "coerência: verify roda os marcadores no rápido" tem mecanismos/scripts/verify.sh 'etapa skip-marcadores sh "$dir/verifica-skip.sh" --marcadores'
tl_espera 0 "coerência: /verify do copilot aceita --rapido" tem adapters/copilot/prompts/verify.prompt.md '--rapido'

# --- Revisão que converge, Task 8: Ruling e em-andamento sem commit próprio; caracterização antes do RED
tl_espera 1 "nova-task não escreve em-andamento" tem adapters/claude-code/commands/nova-task.md 'Marque a task `**Status:** em-andamento`'
tl_espera 0 "ciclo: Ruling vai no próximo commit do papel seguinte, antes do revisor diff" tem core/processo/ciclo.md 'o brief do próximo papel manda incluir essa mudança no próximo commit dele'
tl_espera 0 "brief: Ruling vai no próximo commit do papel" tem core/templates/brief.md 'o brief do próximo papel manda incluir essa mudança no próximo commit dele'
tl_espera 0 "settings do claude nega Edit no cache da prova RED" tem adapters/claude-code/settings.json.tmpl '"Edit(**/.git/agentic/**)"'
tl_espera 1 "enxuta: sem commit de em-andamento" tem core/processo/ciclo.md '`docs(task): … em-andamento`'
tl_espera 0 "testes: caracterização antes do RED" tem core/papeis/testes.md 'caracterização'
tl_espera 1 "mudanca: sem em-andamento na lista do passo 6" tem adapters/claude-code/commands/mudanca.md '`em-andamento`, fases RED'

tl_espera 1 "README: sem commit docs(task) de em-andamento" tem README.md 'docs(task): ... em-andamento'


# --- Revisão que converge, Task 9: vínculo CA → teste no commit RED
tl_espera 0 "testes: CA anotado com → test: no RED" tem core/papeis/testes.md '→ test: <arquivo>::<nome>'
tl_espera 0 "template task: formato da anotação" tem core/templates/task.md '→ test: <arquivo>::<nome>'
tl_espera 0 "template mudanca: formato da anotação" tem core/templates/mudanca.md '→ test: <arquivo>::<nome>'
tl_espera 0 "verifica-red: mensagem de CA sem anotação" tem mecanismos/scripts/verifica-red.sh 'sem → test: na task'
# Issue #46, itens 1 e 2: CA sem teste automatizado e CA de não regressão, nas mesmas palavras em todo o kit.
for f in core/templates/task.md core/templates/mudanca.md core/papeis/testes.md core/processo/ciclo.md README.md mecanismos/scripts/verifica-red.sh; do
  tl_espera 0 "$f: forma → test (existente):" tem "$f" '→ test (existente): <arquivo>::<nome>'
done
for f in core/templates/task.md core/templates/mudanca.md core/papeis/testes.md core/processo/ciclo.md README.md; do
  tl_espera 0 "$f: forma → test: nenhum (humano)" tem "$f" 'nenhum (humano:<AAAA-MM-DD> N<n>)'
  tl_espera 0 "$f: forma nenhum (delegado)" tem "$f" '(delegado N<n>)'
done
tl_espera 0 "templates: separador ; sem exigir espaço" nenhum 'separe por `; `' core
tl_espera 0 "testes: caracterização liga o CA de não regressão" tem core/papeis/testes.md 'O CA de não regressão aponta para ele'
tl_espera 0 "ciclo: task só com existente e nenhum não exige RED" tem core/processo/ciclo.md 'task só com as duas últimas não exige RED'

# --- Revisão que converge, Task 10: nota de atualização
tl_espera 0 "README: nota de atualização" tem README.md '## O que muda ao atualizar o kit'

# --- Varredura de coerência (2026-11-15): cada contradição corrigida ganha uma checagem que impede a volta.
# Enumerações que precisam casar com os arquivos.
for c in "$raiz"/adapters/claude-code/commands/*.md; do
  n=$(basename "$c" .md)
  tl_espera 0 "CLAUDE.md lista o comando /$n" tem adapters/claude-code/CLAUDE.md "\`/$n\`"
done
for c in "$raiz"/adapters/copilot/prompts/*.prompt.md; do
  n=$(basename "$c" .prompt.md)
  tl_espera 0 "copilot-instructions lista o prompt $n" tem adapters/copilot/copilot-instructions.md "\`$n\`"
done
for a in "$raiz"/adapters/claude-code/agents/*.md; do
  n=$(basename "$a" .md)
  tl_espera 0 "agente $n existe nos dois adaptadores" test -f "$raiz/adapters/copilot/agents/$n.agent.md"
done
tl_espera 0 "oráculo: template de agente nos dois adaptadores" test -f "$raiz/adapters/copilot/agente-oraculo.tmpl.md"
tl_espera 0 "oráculo: instalado com o Copilot" tem bootstrap/instalar.sh 'adapters/copilot/agente-oraculo.tmpl.md'
tl_espera 0 "oráculo: consulta pelo orquestrador (ciclo)" tem core/processo/ciclo.md '**Oráculo:** um papel não consulta oráculo direto'
tl_espera 0 "oráculo: responde ao orquestrador" tem core/papeis/_oraculo.md 'Entregue a resposta ao orquestrador'
# Formatos e termos que não podem voltar.
tl_espera 0 "ID de critério é CA<n>, nunca CA-n" nenhum '<CA-|CA-[0-9n]' core adapters README.md
tl_espera 0 "sem referência a glossário inexistente" nenhum 'glossário' core adapters README.md bootstrap
tl_espera 0 "sem 'worktree do autor' (na trilha padrão não há worktree antes do Gate 1)" nenhum 'worktree do autor' core adapters README.md
tl_espera 0 "commits: test: e docs(mudanca): na lista do ciclo" linha core/processo/ciclo.md '^- \*\*Commits:\*\* .*`test:`.*`docs\(mudanca\):`'
# Níveis de verify: ninguém exige o completo de testes/dev.
tl_espera 0 "ciclo: fase 4 do dev é verify --rapido" linha core/processo/ciclo.md '^\| 4 \| GREEN.*`verify\.sh --rapido`'
tl_espera 1 "ciclo: enxuta sem verify completo entre GREEN e revisão" tem core/processo/ciclo.md 'GREEN/REFACTOR → `verify` →'
tl_espera 0 "copilot: verificação por nível" tem adapters/copilot/copilot-instructions.md 'VERIFY RÁPIDO: OK'
tl_espera 0 "brief: verify completo só no revisor diff" tem core/templates/brief.md 'nunca tira do `revisor` modo `diff`'
tl_espera 0 "AGENTS: verificação do passo, não só verify.sh" tem core/templates/AGENTS.md 'Nunca afirme sucesso sem ter visto a saída da verificação do seu passo'
# Regras com exceção declarada nos dois lados.
tl_espera 0 "AGENTS: exceção da remoção autorizada" tem core/templates/AGENTS.md 'Única exceção: a remoção autorizada de asserções'
tl_espera 0 "dev: dependência aprovada no Gate 1 não para" tem core/papeis/dev.md 'Dependência nova fora de "N3 aprovados no Gate 1"'
tl_espera 0 "dev: escopo ampliado pelo orquestrador" tem core/processo/ciclo.md 'Ampliar o escopo é decisão do orquestrador, nunca do papel'
tl_espera 0 "divergência spec × código vai em Divergências" tem core/processo/ciclo.md 'registre em "Divergências" da spec'
tl_espera 0 "empilhamento só com plataforma de PR" tem core/processo/ciclo.md '**Branches empilhadas:** só com plataforma de PR'
tl_espera 0 "README: delegação com enabled: true" tem README.md 'grava `enabled: true`, `gate1:` e `plano:`'
tl_espera 0 "spec: delegado coberto pelo plano usa plano:" tem core/templates/spec.md 'Fonte plano:<arquivo>:<linha>'
tl_espera 0 "/intent: dominio não conversa com o humano" tem adapters/claude-code/commands/intent.md 'o `dominio` nunca conversa direto com o humano'
tl_espera 0 "/nova-task: primeira task usa a branch do Gate 1" tem adapters/claude-code/commands/nova-task.md 'crie-o sem `-b`'
tl_espera 0 "copilot: status no início da sessão" tem adapters/copilot/copilot-instructions.md 'status-projeto.sh` antes de escolher a task'
tl_espera 0 "hook: barra o desvio dos githooks" tem adapters/claude-code/hooks/pre-tool-use.sh '--no-v|hookspath|config-env|GIT_CONFIG_'

tl_espera 0 "empilhamento só com plataforma de PR (README)" tem README.md 'Com plataforma de PR, quando a task anterior'
tl_espera 0 "empilhamento só com plataforma de PR (task)" tem core/templates/task.md 'só com plataforma de PR'
tl_espera 0 "PR por intent: projeto novo nasce com intent" linha bootstrap/config.padrao '^PR_POR="intent"'
tl_espera 0 "PR por intent: chave ausente continua task" linha mecanismos/scripts/lib-agentic.sh '^PR_POR="task"'
tl_espera 0 "PR por intent: regra no ciclo" tem core/processo/ciclo.md '**PR por intent:**'
tl_espera 0 "PR por intent: série contra a principal (ciclo)" tem core/processo/ciclo.md 'união dos `## Arquivos` da série'
tl_espera 0 "PR por intent: fase 6 da tabela" tem core/processo/ciclo.md 'com `PR_POR=intent`, um PR por série'
tl_espera 0 "PR por intent: task intermediária sem push (ciclo)" tem core/processo/ciclo.md 'fica `em-revisão`, sem push nem PR'
tl_espera 0 "PR por intent: task intermediária sem push (/nova-task)" tem adapters/claude-code/commands/nova-task.md 'fica `em-revisão`, sem push nem PR'
tl_espera 0 "PR por intent: push da série nenhum antes da última" nenhum 'em-revisão. e a branch vai por push' core adapters bootstrap
tl_espera 0 "PR por intent: só com plataforma (ciclo)" tem core/processo/ciclo.md '`PR_POR=intent` só com plataforma de PR'
tl_espera 0 "PR por intent: AGENTS.md" tem core/templates/AGENTS.md 'PR_POR'
tl_espera 0 "PR por intent: template de PR" tem core/templates/pr.md 'PR_POR=intent'
tl_espera 0 "PR por intent: Base na task" tem core/templates/task.md 'PR_POR=intent'
tl_espera 0 "PR por intent: entrevista pergunta" tem bootstrap/entrevista.md 'PR_POR'
tl_espera 0 "PR por intent: /nova-task" tem adapters/claude-code/commands/nova-task.md 'PR_POR=intent'
tl_espera 0 "PR por intent: README" tem README.md 'PR_POR=intent'
tl_espera 0 "PR por intent: checa-instancia avisa sem plataforma" tem bootstrap/checa-instancia.sh 'PR_POR=intent'
tl_espera 0 "PR por intent: Ao receber confere o escopo contra a **Base:**" tem core/templates/brief.md 'verifica-escopo.sh <task.md> <**Base:**>'
tl_espera 0 "PR por intent: escopo é a união da série (Escopo)" tem core/processo/ciclo.md 'fora da lista (no PR por intent: da lista da task, na prova dela; da união da série, no completo e na correção do fim da série)'
tl_espera 0 "PR por intent: base da Verificação é a principal no completo e a da task na prova dela" tem core/processo/ciclo.md 'com `PR_POR=intent`, a principal no completo e a base da task na prova dela'
tl_espera 0 "PR por intent: teste de task anterior da série é → test:" tem core/processo/ciclo.md 'teste criado pelo RED de uma task anterior da série é citado com `→ test:`'
tl_espera 0 "ampliação de escopo nunca é do papel (verifica-escopo)" tem mecanismos/scripts/verifica-escopo.sh 'decisão do orquestrador'
tl_espera 0 "Ruling depois do último commit de papel vai ao Gate 2" tem core/processo/ciclo.md 'quem a confere é o humano, no Gate 2'
tl_espera 0 "dominio não entrevista o humano" nenhum 'a partir da entrevista|conduz.{0,4} a entrevista' core adapters

# --- Site de divulgação (docs/specs/2026-11-16-site-divulgacao-design.md)
tl_espera 0 "LICENSE: MIT" tem LICENSE 'MIT License'
tl_espera 0 "LICENSE: titular" tem LICENSE 'Copyright (c) 2026 Paulo Ricardo Calazans'
tl_espera 0 "README: seção Licença" linha README.md '^## Licença$'
tl_espera 0 "sem nome de projeto de origem" sem_nomes_proibidos README.md LICENSE docs core adapters bootstrap mecanismos scripts

e=docs/evidencias.md
for a in e1 e2 e3 e4 e5 e6 e7 e8 e9 e10; do
  tl_espera 0 "evidências: âncora $a" tem $e "<a id=\"$a\"></a>"
done
tl_espera 0 "evidências: seção Limites" linha $e '^## Limites$'
tl_espera 0 "evidências: data de corte" tem $e '2026-11-15'
tl_espera 0 "evidências sem nome de projeto de origem" sem_nomes_proibidos $e
tl_espera 0 "README cita as evidências" tem README.md 'docs/evidencias.md'

s=site/index.html
tl_espera 0 "site: página existe" tem $s '<html lang="pt-BR"'
tl_espera 0 "site: og:image" tem $s 'property="og:image"'
tl_espera 0 "site: data de corte" tem $s '2026-11-22'
tl_espera 0 "site: licença no rodapé" tem $s 'MIT'
tl_espera 0 "site sem nome de projeto de origem" sem_nomes_proibidos site
sem_package() { ! [ -e "$raiz/package.json" ]; }
tl_espera 0 "site: sem build (sem package.json)" sem_package
# cada número marcado tem par, como palavra inteira, dentro da seção da sua âncora em docs/evidencias.md
secao_evid() { tr -d '\r' < "$raiz/docs/evidencias.md" | awk -v a="<a id=\"$1\"></a>" 'index($0,a){d=1;next} d&&(/^<a id="/||/^## Limites/){exit} d'; }
site_nums_ok() {
  [ -f "$raiz/$s" ] || return 1
  tl_n=$(tr -d '\r' < "$raiz/$s" | grep -o 'data-e="e[0-9]*">[^<]*<' | sed 's/data-e="\(e[0-9]*\)">\([^<]*\)</\1 \2/')
  [ -n "$tl_n" ] || { echo "nenhum número marcado"; return 1; }
  echo "$tl_n" | while read -r tl_a tl_v; do
    tem docs/evidencias.md "<a id=\"$tl_a\"></a>" || { echo "sem âncora $tl_a"; return 1; }
    secao_evid "$tl_a" | grep -qFw -- "$tl_v" || { echo "valor sem par na seção: $tl_a $tl_v"; return 1; }
  done
}
tl_espera 0 "site: todo número tem par em evidencias.md" site_nums_ok
# cada frase de mecanismo existe no README
site_mec_ok() {
  [ -f "$raiz/$s" ] || return 1
  tl_f=$(tr -d '\r' < "$raiz/$s" | grep -o '<p class="mecanismo">[^<]*</p>' | sed 's/<[^>]*>//g')
  [ -n "$tl_f" ] || { echo "nenhuma frase de mecanismo"; return 1; }
  echo "$tl_f" | while IFS= read -r tl_l; do tem README.md "$tl_l" || { echo "frase fora do README: $tl_l"; return 1; }; done
}
tl_espera 0 "site: frases de mecanismo iguais ao README" site_mec_ok

w=.github/workflows/pages.yml
tl_espera 0 "pages: publica só site/" linha $w 'path: *site$'
tl_espera 0 "pages: deploy oficial" tem $w 'actions/deploy-pages@v4'
tl_espera 0 "README: link do site" tem README.md 'paulocalazans.github.io/framework-sdlc-agentico'

# base teórica: cada citação da página existe literalmente no parecer normativo
site_cit_ok() {
  [ -f "$raiz/$s" ] || return 1
  tl_c=$(tr -d '\r' < "$raiz/$s" | grep -o '<blockquote class="citacao"><p>[^<]*</p>' | sed 's/<[^>]*>//g')
  [ -n "$tl_c" ] || { echo "nenhuma citação"; return 1; }
  echo "$tl_c" | while IFS= read -r tl_l; do tem docs/avaliacao-normativa-swebok-iso.md "$tl_l" || { echo "citação sem fonte: $tl_l"; return 1; }; done
}
tl_espera 0 "site: citações da base teórica existem no parecer normativo" site_cit_ok
tl_espera 0 "site: seção base teórica" tem $s 'id="base"'
tl_espera 0 "site: link para o parecer normativo" tem $s 'docs/avaliacao-normativa-swebok-iso.md'

# revisão final da branch (correções)
tl_espera 0 "evidências: soma por papel explicada" tem docs/evidencias.md 'A soma por papel dá 704'
tl_espera 0 "site: 36 execuções marcado" tem $s 'data-e="e1">36<'
tl_espera 0 "site: menos de 5% marcado" tem $s 'data-e="e4">5%<'
tl_espera 0 "site: 5 execuções de B marcado" tem $s 'data-e="e1">5<'
tl_espera 0 "site: verify garantido por regra + script, como no README" tem $s '<code>regra + verify.sh</code>'
tl_espera 0 "site: hook PreToolUse como no README" tem $s 'hook PreToolUse (Claude Code, Codex, Antigravity)'
tl_espera 0 "site: ressalva do merge fast-forward" tem $s 'merge fast-forward local não dispara hook'
tl_espera 0 "site: pre-merge-commit e deny de gh pr merge" tem $s 'pre-merge-commit · deny de gh pr merge'
tl_espera 1 "site: sem 'cada regra nasceu de medição' (contradiz a base teórica)" tem $s 'Cada regra do kit nasceu de uma medição'
tl_espera 1 "site: meta sem 'cada regra sustentada por medições'" tem $s 'Cada regra sustentada por medições'

# base teórica: pesquisa sobre agentes (notebook AI-native SDLC), registrada no parecer §2.5
tl_espera 0 "parecer: seção 2.5 de pesquisa sobre agentes" linha docs/avaliacao-normativa-swebok-iso.md '^### 2\.5 '
tl_espera 0 "site: bloco de pesquisa sobre agentes" tem $s 'id="pesquisa"'
site_cit_n() { [ "$(tr -d '\r' < "$raiz/$s" | grep -o '<blockquote class="citacao">' | wc -l)" -ge 10 ]; }
tl_espera 0 "site: ao menos 10 citações (normas + pesquisa)" site_cit_n

# --- Portabilidade Codex/Antigravity (docs/specs/2026-11-16-portabilidade-codex-antigravity-design.md)
st=adapters/claude-code/settings.json.tmpl
# util_lista <arquivo>: linhas úteis de uma lista de adapters/comum (sem #, sem vazias, sem \r).
util_lista() { tr -d '\r' < "$raiz/$1" | grep -v -e '^#' -e '^[[:space:]]*$'; }
deny_bash() { tr -d '\r' < "$raiz/$st" | grep -o '"Bash([^"]*:\*)"' | sed -n '/gh pr merge/,$p' | sed -E 's/^"Bash\((.*):\*\)"$/\1/'; }
deny_edit() { tr -d '\r' < "$raiz/$st" | grep -o '"Edit([^"]*)"' | sed -E 's/^"Edit\((.*)\)"$/\1/' | grep -v '^\*\*/'; }
# mesmas <A> <B>: as duas saídas (comandos) têm as mesmas linhas, em qualquer ordem; imprime a diferença.
mesmas() { tl_a=$(mktemp); tl_b=$(mktemp); $1 | sort > "$tl_a"; $2 | sort > "$tl_b"; diff "$tl_a" "$tl_b"; tl_r=$?; rm -f "$tl_a" "$tl_b"; return $tl_r; }
negados_txt() { util_lista adapters/comum/comandos-negados.txt; }
caminhos_txt() { util_lista adapters/comum/caminhos-protegidos.txt; }
tl_espera 0 "comandos-negados.txt = Bash(...) do deny do settings" mesmas deny_bash negados_txt
tl_espera 0 "caminhos-protegidos.txt = Edit(...) do deny do settings (sem **/)" mesmas deny_edit caminhos_txt
for x in '.codex/hooks.json' '.codex/hooks/**' '.codex/rules/**' '.codex/config.toml' '.agents/hooks.json' '.agents/hooks/**'; do
  tl_espera 0 "settings: deny de Edit(**/$x)" tem $st "\"Edit(**/$x)\""
done

# Codex: regras geradas das listas, agentes dos 5 papéis, hooks pelo lançador do Windows
ru=adapters/codex/rules/agentic.rules
# padrao_starlark <prefixo>: o pattern que a regra do Codex usa para o prefixo ("a b" vira ["a", "b"]).
padrao_starlark() { printf '%s\n' "$1" | awk '{ s = "pattern = ["; for (i = 1; i <= NF; i++) s = s (i > 1 ? ", " : "") "\"" $i "\""; print s "]," }'; }
# regra <prefixo> <decisão>: a regra existe, com a decisão na linha seguinte ao pattern.
regra() { tr -d '\r' < "$raiz/$ru" | grep -A1 -F -- "$(padrao_starlark "$1")" | grep -qF "decision = \"$2\""; }
allow_bash() { tr -d '\r' < "$raiz/$st" | sed -n '/"allow"/,/\]/p' | grep -o '"Bash([^"]*:\*)"' | sed -E 's/^"Bash\((.*):\*\)"$/\1/'; }
negados_txt > "$TL_SAIDA.neg"
while IFS= read -r n; do
  tl_espera 0 "codex: regra forbidden para $n" regra "$n" forbidden
done < "$TL_SAIDA.neg"
allow_bash > "$TL_SAIDA.alw"
while IFS= read -r a; do
  tl_espera 0 "codex: regra allow para $a" regra "$a" allow
done < "$TL_SAIDA.alw"
rm -f "$TL_SAIDA.neg" "$TL_SAIDA.alw"
tl_espera 0 "codex: allow do verify pelo lançador" regra 'git -c alias.agentic-sh=!sh agentic-sh agentic/mecanismos/scripts/verify.sh' allow
n_forb() { [ "$(tr -d '\r' < "$raiz/$ru" | grep -c 'decision = "forbidden"')" -eq "$(negados_txt | wc -l)" ]; }
tl_espera 0 "codex: nenhuma regra forbidden além da lista" n_forb
for pa in dominio arquiteto testes dev revisor; do
  tl_espera 0 "codex: agente $pa com name" linha adapters/codex/agents/$pa.toml "^name = \"$pa\"$"
  tl_espera 0 "codex: agente $pa aponta o contrato" tem adapters/codex/agents/$pa.toml "agentic/processo/papeis/$pa.md"
done
tl_espera 0 "codex: revisor declara o limite por revisão" tem adapters/codex/agents/revisor.toml 'por revisão'
tl_espera 0 "codex: hooks.json usa o lançador no PreToolUse" tem adapters/codex/hooks.json 'git -c alias.agentic-sh=!sh agentic-sh .codex/hooks/guarda.sh'
tl_espera 1 "codex: hooks.json sem \$( (não roda no PowerShell)" tem adapters/codex/hooks.json '$('

# Antigravity: agentes dos 5 papéis sem tools: (nome de ferramenta errado trava o subagente), hooks pelo lançador
for pa in dominio arquiteto testes dev revisor; do
  tl_espera 0 "antigravity: agente $pa com name" linha adapters/antigravity/agents/$pa.md "^name: $pa$"
  tl_espera 0 "antigravity: agente $pa aponta o contrato" tem adapters/antigravity/agents/$pa.md "agentic/processo/papeis/$pa.md"
done
tl_espera 0 "antigravity: nenhum agente com tools:" nenhum '^tools:' adapters/antigravity
tl_espera 0 "antigravity: revisor declara o limite por revisão" tem adapters/antigravity/agents/revisor.md 'por revisão'
tl_espera 0 "antigravity: hooks.json usa o lançador no guarda" tem adapters/antigravity/hooks.json 'git -c alias.agentic-sh=!sh agentic-sh .agents/hooks/guarda.sh'
tl_espera 0 "antigravity: hooks.json usa o lançador no início" tem adapters/antigravity/hooks.json 'git -c alias.agentic-sh=!sh agentic-sh .agents/hooks/inicio.sh'
tl_espera 1 "antigravity: hooks.json sem \$(" tem adapters/antigravity/hooks.json '$('

# Skills compartilhadas (.agents/skills): uma por comando do Claude, apontando para ele; instalador com as três opções
for c in "$raiz"/adapters/claude-code/commands/*.md; do
  c=$(basename "$c" .md)
  tl_espera 0 "skill $c com name" linha adapters/agents-skills/$c/SKILL.md "^name: $c$"
  tl_espera 0 "skill $c aponta para .claude/commands/$c.md" tem adapters/agents-skills/$c/SKILL.md ".claude/commands/$c.md"
done
n_skills() { [ "$(ls -d "$raiz"/adapters/agents-skills/*/ | wc -l)" -eq "$(ls "$raiz"/adapters/claude-code/commands/*.md | wc -l)" ]; }
tl_espera 0 "skills: nenhuma sem comando do Claude" n_skills
tl_espera 0 "instalar.sh: uso cita as três opções" tem bootstrap/instalar.sh 'uso: instalar.sh <projeto-alvo> [--copilot] [--codex] [--antigravity]'

# Documentação da portabilidade acompanha os adaptadores
pt=docs/portabilidade.md
for x in '--codex' '--antigravity' '.codex/agents/' '.agents/agents/' '.agents/skills/' '/hooks' 'por revisão' 'git -c alias.agentic-sh=!sh agentic-sh'; do
  tl_espera 0 "portabilidade cita $x" tem $pt "$x"
done
tl_espera 0 "portabilidade: seção do Codex" linha $pt '^## Codex'
tl_espera 0 "portabilidade: seção do Antigravity" linha $pt '^## Antigravity'
for x in '--codex' '--antigravity' 'adapters/codex/' 'adapters/antigravity/' 'adapters/agents-skills/' 'adapters/comum/'; do
  tl_espera 0 "README cita $x" tem README.md "$x"
done
for x in 'agente-oraculo-codex.toml' 'agente-oraculo-antigravity.md' 'protecoes-pendentes' 'Codex' 'Antigravity'; do
  tl_espera 0 "entrevista cita $x" tem bootstrap/entrevista.md "$x"
done
tl_espera 0 "AGENTS.md: lançador do Windows" tem core/templates/AGENTS.md 'git -c alias.agentic-sh=!sh agentic-sh'
tl_espera 1 "README: hook PreToolUse não é mais só do Claude Code" tem README.md '| hook `PreToolUse` do Claude Code |'

# --- Artefatos enxutos (docs/plans/2026-11-19-artefatos-enxutos.md)
tl_espera 0 "fala do humano: formato N<n> no ciclo" tem core/processo/ciclo.md 'N<n> (humano:<AAAA-MM-DD>)'
tl_espera 0 "fala do humano: delegado com N<n>" tem core/processo/ciclo.md 'N<n> (Gate 1 delegado)'
tl_espera 0 "fala do humano: Fonte com ID e trecho" tem core/templates/spec.md 'humano:<AAAA-MM-DD> N<n>'
tl_espera 0 "fala do humano: Fonte com ID e trecho (enxuta)" tem core/templates/mudanca.md 'humano:<AAAA-MM-DD> N<n>'
tl_espera 0 "Gate 1: corpo do commit lista as N<n>" tem core/processo/ciclo.md 'é o registro versionado da fala do humano'
tl_espera 0 "nenhuma resposta gravada no artefato" nenhum 'Resposta \((humano|Gate 1 delegado)' \
  core adapters docs/exemplos-brief README.md site

tl_espera 0 "dominio: spec sem histórico no Pronto" tem core/papeis/dominio.md 'a spec não tem histórico de rodadas, e o Questionário só tem perguntas em aberto'
tl_espera 0 "revisor design: confere N<n> no progress.md" tem core/papeis/revisor.md 'entrada `N<n>` do `progress.md`'
tl_espera 0 "revisor diff: N<n> no corpo do commit, nas duas trilhas" tem core/papeis/revisor.md 'que o corpo do commit do Gate 1 (ou o de uma Emenda) não registra, nas duas trilhas'
tl_espera 1 "revisor: fim do texto antigo" tem core/papeis/revisor.md 'resposta do questionário que o corpo desse commit não registra'
tl_espera 0 "README: nota sobre a fala do humano" tem README.md 'deixa de ser gravada no Questionário'

tl_espera 0 "Fonte do humano sempre com N<n>" nenhum 'humano:<data>' core adapters

tl_espera 0 "Gate 1: corpo lista toda N<n>, citada ou não" tem core/processo/ciclo.md 'citada ou não nos artefatos'
tl_espera 0 "Gate 1 padrão: quem grava as respostas dadas no gate" tem core/processo/ciclo.md 'As respostas dadas no próprio Gate 1 entram nos artefatos antes desse commit'
tl_espera 0 "brief: revisor recebe o progress.md com as N<n>" tem core/templates/brief.md 'o caminho do `progress.md` em "Leia só isto"'
tl_espera 0 "intent: resposta da Fase 0 vira N<n>" tem adapters/claude-code/commands/intent.md 'grava cada resposta como `N<n>` no `progress.md`'
tl_espera 0 "exemplos e README: Fonte do humano com N<n>" nenhum 'humano:[0-9]{4}-[0-9]{2}-[0-9]{2} *(\)|\||,)'   core adapters docs/exemplos-brief README.md site

# --- Rodadas que terminam (docs/plans/2026-11-19-artefatos-enxutos.md, PR 2)
c=core/processo/ciclo.md
tl_espera 0 "3ª devolução: parada gravada" tem $c 'Parada (3ª devolução): <artefato>'
tl_espera 0 "3ª devolução: vale com modo automático" tem $c 'Sem resposta, nada é despachado, também com o modo automático ligado'
tl_espera 0 "3ª devolução: não afrouxa o revisor" tem $c 'Nenhuma saída aceita o artefato com Crítico ou Importante pendente'
tl_espera 0 "oráculo antes do primeiro brief do dominio" tem $c 'antes do primeiro brief do `dominio`'
tl_espera 0 "kit sem aceite com achado pendente" nenhum 'aceitar .{0,40}(achados|Importantes?) .{0,30}(pendentes|em aberto)' core adapters README.md

tl_espera 0 "brief: delta do revisor nos modos sem commit" tem core/templates/brief.md 'diff -ruN <NN-revisado/ do despacho anterior> <NN-revisado/ deste despacho>'
tl_espera 0 "brief: delta do revisor no modo diff" tem core/templates/brief.md 'git diff <SHA final revisado no parecer anterior>..HEAD'
tl_espera 0 "ciclo: cópia do artefato revisado" tem core/processo/ciclo.md 'copia todo arquivo revisado para `NN-revisado/<caminho relativo>`'
tl_espera 0 "ciclo: cópia fora do que o hash confere" tem core/processo/ciclo.md 'a cópia não entra no que o hash confere'
tl_espera 0 "3ª devolução: saída do humano também com o Gate 1 delegado" tem core/processo/ciclo.md 'a saída é sempre do humano ou do representante dele (`humano:` ou `representante:`), nunca da delegação (`delegado N<n>`)'
tl_espera 0 "modo automático para na 3ª devolução" tem core/processo/ciclo.md 'Para na 3ª devolução até o humano escolher a saída'
tl_espera 0 "README: modo automático para na 3ª devolução" tem README.md 'para na 3ª devolução de um artefato até o humano escolher a saída'
tl_espera 0 "enxuta: DEVOLVIDO com a parada da 3ª devolução" tem core/processo/ciclo.md '`DEVOLVIDO` volta ao `arquiteto`, salvo na parada da 3ª devolução'
tl_espera 0 "/mudanca: DEVOLVIDO com a parada da 3ª devolução" tem adapters/claude-code/commands/mudanca.md '`DEVOLVIDO` volta ao `arquiteto`, salvo na parada da 3ª devolução'
tl_espera 0 "/intent: oráculo antes do dominio" tem adapters/claude-code/commands/intent.md 'consulte o oráculo antes deste despacho'
tl_espera 0 "brief: Impacto do dominio com a resposta do oráculo" tem core/templates/brief.md 'a resposta do oráculo consultado antes da spec'
tl_espera 0 "exemplos: Já decidido só por ID" nenhum 'R-1: o erro é código|Q1( do questionário)?: desconto não acumula' docs/exemplos-brief
tl_espera 0 "revisor: lê o delta primeiro" tem core/papeis/revisor.md 'leia o delta do brief'
tl_espera 0 "revisor: achado fora do delta continua bloqueando" tem core/papeis/revisor.md 'Achado novo fora do delta, Crítico ou Importante, entra e bloqueia'

b=core/templates/brief.md
tl_espera 0 "brief: Já decidido por ID" tem $b 'entra só pelo ID e a origem'
tl_espera 0 "brief: aviso acima de 60 linhas" tem $b 'mais de 60 linhas fora de ## Impacto'
tl_espera 0 "brief: correção continua copiando o anterior inteiro" tem $b 'copie para um arquivo novo o brief anterior do mesmo papel, inteiro'

# --- A atualização do kit chega ao orquestrador: o status aponta o que mudou no ciclo.md e o ciclo manda reler.
s=mecanismos/scripts/status-projeto.sh
tl_espera 0 "status: seção Kit" tem $s 'echo "### Kit"'
tl_espera 0 "status: manda reler o que mudou" tem $s 'Releia antes de orquestrar'
tl_espera 0 "ciclo: o orquestrador relê o que a seção Kit aponta" tem core/processo/ciclo.md 'relê no `ciclo.md` o que a seção "Kit" aponta'
tl_espera 0 "ciclo: nota de sessão anterior não vale contra o texto" tem core/processo/ciclo.md 'nota ou memória de sessão anterior não vale contra o texto atual'
tl_espera 0 "README: a atualização aponta o que reler" tem README.md 'a seção "Kit" do `status-projeto.sh`'
tl_espera 0 "README: verify interrompido não segue" tem README.md '`VERIFY: INTERROMPIDO`'
tl_espera 0 "verify: interrupção declarada" tem mecanismos/scripts/verify.sh 'INTERROMPIDO'

# --- Prova do completo, log e tempo por etapa (medido: em duas instâncias, o orquestrador rodou o completo no mesmo
# commit que o revisor diff tinha aprovado, 4 de 4; em outra, 21 de 61 completos do revisor foram para reler a saída).
for f in mecanismos/scripts/verify.sh core/processo/ciclo.md README.md; do
  tl_espera 0 "$f: prova do completo em verify-provados" tem $f 'agentic/verify-provados'
  tl_espera 0 "$f: como refazer a prova" tem $f 'AGENTIC_VERIFY_SEM_CACHE=1'
  tl_espera 0 "$f: log do verify" tem $f 'agentic/.estado/verify.log'
done
tl_espera 0 "verify: a linha da prova reaproveitada" tem mecanismos/scripts/verify.sh 'VERIFY: OK (já provado nesta árvore)'
tl_espera 0 "ciclo: a linha da prova reaproveitada" tem core/processo/ciclo.md '`VERIFY: OK (já provado nesta árvore)`'
tl_espera 0 "/verify: a prova reaproveitada é sucesso" tem adapters/claude-code/commands/verify.md '`VERIFY: OK (já provado nesta árvore)` é sucesso'
tl_espera 0 "ciclo: reler pelo log, não rodando de novo" tem core/processo/ciclo.md 'Para ler outra parte da saída, abra o log'
tl_espera 0 "escopo: o log do verify não conta como arquivo da branch" tem mecanismos/scripts/verifica-escopo.sh 'agentic/.estado/verify.log'
tl_espera 0 "a prova fica sob o deny de .git/agentic" tem adapters/comum/caminhos-protegidos.txt '.git/agentic/**'

# --- Contexto do orquestrador: a sessão compacta cedo e retoma pelo progress.md (medido: contexto médio de 378 mil
# tokens por requisição numa instância, com a compactação só perto do limite da janela de 1 milhão).
tl_espera 0 "settings do claude: compacta ao chegar a 200 mil tokens" linha adapters/claude-code/settings.json.tmpl '^  "autoCompactWindow": 200000,$'
tl_espera 0 "CLAUDE.md: instruções de compactação" linha adapters/claude-code/CLAUDE.md '^# Compact instructions$'
tl_espera 0 "CLAUDE.md: o resumo manda reler o progress.md" tem adapters/claude-code/CLAUDE.md 'reler o `progress.md`'
tl_espera 0 "ciclo: a sessão retoma pelo progress.md" tem core/processo/ciclo.md 'é por ele que a sessão retoma depois de compactada ou trocada'
tl_espera 0 "README: limite de compactação" tem README.md '"autoCompactWindow": 200000'
tl_espera 0 "README: caminho sem mexer em arquivo" tem README.md '`/autocompact 200k`'
tl_espera 0 "AGENTS: sessão longa retoma pelo progress.md em qualquer ferramenta" tem core/templates/AGENTS.md 'Quando a ferramenta compactar ou resumir a conversa'
tl_espera 0 "AGENTS: o estado não vive na conversa" tem core/templates/AGENTS.md 'o estado da execução vive no `progress.md`, não na conversa'

# Nas outras ferramentas: só o Codex documenta limite configurável; Antigravity e Copilot ficam com o /compact do humano.
tl_espera 0 "codex: limite de compactação no config de projeto" linha adapters/codex/config.toml '^model_auto_compact_token_limit = 200000$'
tl_espera 0 "instalador: config do Codex fica pendente (ação humana)" tem bootstrap/instalar.sh 'pendente "$fw/adapters/codex/config.toml" .codex/config.toml'
tl_espera 0 "portabilidade: Codex compacta aos 200 mil" tem docs/portabilidade.md '`model_auto_compact_token_limit = 200000`'
tl_espera 0 "portabilidade: Antigravity sem limite configurável" tem docs/portabilidade.md 'O Antigravity não documenta limite de compactação configurável'
tl_espera 0 "portabilidade: Copilot sem limite configurável" tem docs/portabilidade.md 'O Copilot não documenta limite de compactação configurável'
tl_espera 0 "README: Codex e as ferramentas sem limite" tem README.md '`model_auto_compact_token_limit = 200000`'
tl_espera 0 "README não diz mais que nada foi conferido" nenhum 'nenhum equivalente foi conferido' README.md

# Prova do RED por caminho: executores TESTE_<n>_*, migração das provas pela suíte e log do verifica-red.
tl_espera 0 "config.padrao: documenta TESTE_<n>_PADROES" tem bootstrap/config.padrao 'TESTE_1_PADROES'
tl_espera 0 "config.padrao: cita red-junit.sh" tem bootstrap/config.padrao 'red-junit.sh'
tl_espera 0 "config.padrao: cita {classe}" tem bootstrap/config.padrao '{classe}'
tl_espera 0 "red-junit: aceita --error-red" tem mecanismos/scripts/red-junit.sh '"--error-red"'
tl_espera 0 "config.padrao: Surefire com --error-red" tem bootstrap/config.padrao 'red-junit.sh --error-red'
tl_espera 0 "entrevista: Surefire com --error-red" tem bootstrap/entrevista.md 'red-junit.sh --error-red'
tl_espera 0 "spec do RED: Surefire medido" tem docs/specs/2026-11-21-red-por-caminho-design.md 'red-junit.sh --error-red'
tl_espera 0 "config.padrao: cita red-saida.sh" tem bootstrap/config.padrao 'red-saida.sh'
tl_espera 0 "entrevista: cita red-saida.sh" tem bootstrap/entrevista.md '`red-saida.sh`'
tl_espera 0 "spec do RED: documenta red-saida.sh" tem docs/specs/2026-11-21-red-por-caminho-design.md 'red-saida.sh'
tl_espera 0 "README: cita red-saida.sh" tem README.md 'red-saida.sh'
tl_espera 0 "lib-prova: copia as duas ajudas para o worktree" tem mecanismos/scripts/lib-prova.sh 'for pa_ajuda in red-junit.sh red-saida.sh'
tl_espera 0 "config.padrao: ERE do Karma medidas" tem bootstrap/config.padrao 'ERROR \[karma-server\]'
tl_espera 0 "config.padrao: exemplo do Karma não está mais a medir" nenhum 'a medir' bootstrap/config.padrao
tl_espera 0 "spec do RED: Karma medido" tem docs/specs/2026-11-21-red-por-caminho-design.md 'Karma medido (2026-11-28'
tl_espera 0 "spec do RED não generaliza o Gradle para todo JUnit" nenhum 'no JUnit, exceção lançada no corpo do teste também é' docs/specs/2026-11-21-red-por-caminho-design.md mecanismos/scripts/red-junit.sh
tl_espera 0 "ciclo: prova por executor do caminho" tem core/processo/ciclo.md 'TESTE_<n>_'
tl_espera 0 "ciclo: log do verifica-red" tem core/processo/ciclo.md 'verifica-red.log'
tl_espera 0 "lib: os quatro campos documentados existem" tem mecanismos/scripts/lib-agentic.sh 'PADROES PREPARO COMANDO RC_RED'
tl_espera 0 "entrevista: pergunta por executor" tem bootstrap/entrevista.md 'TESTE_<n>_'
tl_espera 0 "README: verifica-red prova pelo executor do caminho" tem README.md 'TESTE_<n>_'
tl_espera 0 "verifica-red: topo descreve executor, migração e log" sh -c "tr -d '\r' < '$raiz/mecanismos/scripts/verifica-red.sh' | head -n 40 | grep -qF 'TESTE_<n>_COMANDO' && tr -d '\r' < '$raiz/mecanismos/scripts/verifica-red.sh' | head -n 40 | grep -qF 'verifica-red.log'"
tl_espera 0 "config.padrao: exemplo do ng test não fica em modo watch" tem bootstrap/config.padrao '--watch=false'
tl_espera 0 "config.padrao: exemplo não junta cd com {} relativo à raiz" nenhum 'include=[{][}]' bootstrap/config.padrao docs/specs/2026-11-21-red-por-caminho-design.md
tl_espera 0 "config.padrao: {} é relativo à raiz do worktree" tem bootstrap/config.padrao '{} = caminho do arquivo, relativo à raiz'
tl_espera 0 "escopo ignora o log do verifica-red" tem mecanismos/scripts/verifica-escopo.sh 'agentic/.estado/verifica-red.log'

# Decisões por arquivo e delegação local do Gate 1 (docs/specs/2026-11-25-decisoes-por-arquivo-design.md).
tl_espera 0 "ciclo: decisão nova em arquivo" tem core/processo/ciclo.md 'agentic/projeto/decisoes/<slug>.md'
tl_espera 0 "ciclo: referência D:<slug>" tem core/processo/ciclo.md '`D:<slug>`'
tl_espera 0 "ciclo: auto-mode local" tem core/processo/ciclo.md '`agentic/auto-mode` é local'
tl_espera 0 "template de decisão com status" tem core/templates/decisao.md '**Status:** vigente'
tl_espera 0 "registro antigo congelado" tem core/templates/decisoes.md 'congelado'
tl_espera 0 "sem delegação por D<n>" nenhum 'gate1: D<n>|Gate 1 delegado, D<n>|D<n> — Delegação do Gate 1' \
  core adapters/claude-code/commands bootstrap README.md
tl_espera 0 "fonte da resposta delegada" tem core/processo/ciclo.md '`delegado N<n>`'
tl_espera 0 "princípios: decisão por arquivo nunca apagada, revogada pelo Status" tem core/principios.md 'nunca é apagado nem renomeado; revogar é trocar a linha por `**Status:** revogada em <AAAA-MM-DD>: <motivo>`'
tl_espera 0 "arquiteto: decisões na pasta" tem core/papeis/arquiteto.md 'agentic/projeto/decisoes/'
tl_espera 0 "bootstrap: decisões iniciais em arquivo" tem bootstrap/entrevista.md 'agentic/projeto/decisoes/<slug>.md'
tl_espera 0 "bootstrap: auto-mode local a partir do template" tem bootstrap/entrevista.md 'cp agentic/processo/templates/auto-mode agentic/auto-mode'
# Time local (docs/specs/2026-12-24-representante-e-time-local-design.md)
for f in bootstrap/entrevista.md core/processo/modelos.md core/processo/ciclo.md core/templates/AGENTS.md README.md; do
  tl_espera 0 "$f: composição do time em agentic/time.md" tem "$f" 'agentic/time.md'
done
tl_espera 0 "time não é mais decisão do projeto" nenhum 'D:composicao-do-time|decisão de composição' core adapters bootstrap
tl_espera 0 "time: histórico com 5" tem core/processo/modelos.md 'as 5 últimas'
tl_espera 0 "time: voltar ao anterior" tem core/processo/modelos.md 'Voltar ao time anterior'
tl_espera 0 "time: só composição" tem core/processo/modelos.md 'Regra de processo não entra'
tl_espera 0 "time: template com Atual" linha core/templates/time.md '^## Atual — '
tl_espera 0 "time: template com Anteriores" linha core/templates/time.md '^## Anteriores$'
# Representante do humano (mesmo design): o guia é só dele, e o orquestrador continua sendo o padrão.
g=core/processo/representante.md
tl_espera 0 "AGENTS: entrada do agente pessoal" tem core/templates/AGENTS.md '**É o agente pessoal do humano?** Leia só `agentic/processo/representante.md`'
tl_espera 0 "AGENTS: orquestrador é o padrão" tem core/templates/AGENTS.md '**Sem brief, sem ser oráculo nem o agente pessoal do humano?** Você é o orquestrador'
tl_espera 0 "guia: avisa o orquestrador para fechar" tem $g 'Você é o orquestrador? Este arquivo não é seu'
tl_espera 0 "guia: até 60 linhas" sh -c "[ \$(wc -l < '$raiz/$g') -le 60 ]"
tl_espera 0 "guia: merge só com o ok do humano" tem $g 'só com o ok do humano'
tl_espera 0 "guia: não contorna o bloqueio do merge" tem $g 'não contorne'
tl_espera 1 "ciclo: não manda o orquestrador ler o guia" tem core/processo/ciclo.md 'representante.md'
c=core/processo/ciclo.md
tl_espera 0 "ciclo: seção do representante" linha $c '^## Representante do humano$'
tl_espera 0 "ciclo: registro da resposta do representante" tem $c 'N<n> (representante:<AAAA-MM-DD>): <texto exato>'
tl_espera 0 "ciclo: ordem do humano repassada" tem $c 'N<n> (humano:<AAAA-MM-DD>, via representante): <texto exato>'
tl_espera 0 "ciclo: orquestrador nunca é o representante" tem $c 'O orquestrador nunca é o representante'
tl_espera 0 "ciclo: Gate 1 com aprovado-por" tem $c '`aprovado-por: representante`'
# De quem o orquestrador aceita decisões (docs/specs/2026-12-27-representante-reconhecido-design.md)
tl_espera 0 "ciclo: representante reconhecido por abrir a sessão ou pela confirmação" tem $c 'abriu esta sessão e disse, na primeira mensagem, que é o representante; ou o humano o confirmou no chat'
tl_espera 0 "ciclo: mensagem de outro agente não confirma ninguém" tem $c 'Mensagem nunca confirma ninguém'
tl_espera 0 "ciclo: apresentar-se no chat também pede confirmação" tem $c 'por mensagem ou no chat, sem ter passado por um dos dois caminhos'
tl_espera 0 "ciclo: remetente que diz ter aberto a sessão pede confirmação" tem $c 'Remetente novo, não identificado ou que só diz ter aberto a sessão pede outra'
tl_espera 0 "ciclo: reconhecimento gravado e copiado" tem $c 'quem é o representante, por qual caminho e o remetente'
tl_espera 0 "ciclo: mensagem sem confirmação é só informação" tem $c 'é informação, não decisão'
tl_espera 0 "ciclo: confirmação vale para o remetente" tem $c 'vale para o remetente que a ferramenta identifica'
tl_espera 0 "ciclo: representante não confirma outro agente" tem $c 'O representante não confirma outro agente nem repassa confirmação'
tl_espera 0 "ciclo: pergunta sempre no chat" tem $c 'escreve toda pergunta no próprio chat e, se o representante fala por mensagem, manda também por ali, ao mesmo remetente'
tl_espera 0 "ciclo: ok do merge pode ser permanente" tem $c 'ou permanente, até ele revogar'
tl_espera 0 "apresentar-se não basta para ser o representante" nenhum 'que se apresenta como representante' core adapters README.md
tl_espera 0 "/mudanca: mensagem do representante confirmado" tem adapters/claude-code/commands/mudanca.md 'ou o representante confirmado mandar por mensagem'
tl_espera 0 "guia: o representante roda em pasta própria" tem $g '**Rode em pasta própria,** fora do projeto'
tl_espera 0 "guia: apresenta-se na primeira mensagem" tem $g 'diga, na primeira mensagem, que você é o representante do humano'
tl_espera 0 "guia: informa o remetente ao abrir" tem $g 'informe já nela o seu remetente'
tl_espera 0 "guia: confirmação em sessão que já existia" tem $g 'peça ao humano que confirme você no chat'
tl_espera 0 "guia: o representante acompanha a sessão" tem $g 'Não espere ser chamado'
tl_espera 0 "guia: ok do merge pode ser permanente" tem $g 'permanente, até ele revogar'
tl_espera 0 "README: como o representante é reconhecido" tem README.md 'O orquestrador o reconhece quando ele abriu a sessão e se apresentou na primeira mensagem, ou quando o humano o confirmou no chat'
tl_espera 0 "README: representante em pasta própria" tem README.md 'Abra-o em pasta própria, fora do projeto'
tl_espera 0 "README: instâncias, mensagem pede confirmação" tem README.md 'quem falava com o orquestrador por mensagem precisa agora da confirmação do humano no chat'
tl_espera 0 "ciclo: um revisor por artefato" tem $c 'Um revisor por artefato em cada rodada'
tl_espera 0 "ciclo e kit: merge não é mais sempre humano" nenhum 'merge\)? é sempre humano|Gate 2, sempre humano|o merge continua com o humano' core adapters bootstrap README.md site
for f in core/templates/spec.md core/templates/mudanca.md core/papeis/dominio.md core/papeis/arquiteto.md; do
  tl_espera 0 "$f: Fonte do representante" tem "$f" 'representante:<AAAA-MM-DD> N<n>'
done
for f in core/templates/task.md core/templates/mudanca.md core/papeis/testes.md core/processo/ciclo.md README.md; do
  tl_espera 0 "$f: nenhum (representante)" tem "$f" '(representante:<AAAA-MM-DD> N<n>)'
done
tl_espera 0 "revisor: confere a Fonte do representante" tem core/papeis/revisor.md '`Fonte: representante:… N<n>`'
tl_espera 0 "/mudanca: resposta do representante" tem adapters/claude-code/commands/mudanca.md 'Representante do humano'
tl_espera 0 "/mudanca: grava a origem do representante" tem adapters/claude-code/commands/mudanca.md 'N<n> (representante:<AAAA-MM-DD>): <texto exato>'
tl_espera 0 "/mudanca: aprovado-por no registro" tem adapters/claude-code/commands/mudanca.md '`aprovado-por: representante`'
for f in core/processo/ciclo.md core/papeis/revisor.md; do
  tl_espera 0 "$f: N<n> posterior do representante" tem "$f" 'docs: N<n> (representante:<AAAA-MM-DD>)'
done
tl_espera 0 "copilot: agente pessoal não é o orquestrador" tem adapters/copilot/copilot-instructions.md 'sem ser oráculo nem o agente pessoal, você é o orquestrador'
tl_espera 0 "PR: quem aprovou o Gate 1" tem core/templates/pr.md 'Gate 1: <humano | representante | delegado>'
tl_espera 0 "exemplos de brief: decisão lida pelo arquivo, não pelo registro congelado" nenhum 'agentic/projeto/decisoes\.md:' docs/exemplos-brief
# Revisão final: auto-mode lido da árvore principal; corpo do commit delegado; limite do deny; Fonte delegado.
for f in core/processo/ciclo.md README.md; do
  tl_espera 0 "$f: auto-mode lido da árvore principal, também num worktree" tem $f 'lido da árvore principal do repositório, também quando o verify roda num worktree'
  tl_espera 0 "$f: commit delegado exige gate1:/plano: no corpo" tem $f 'exige no corpo `gate1:` cobrindo o `<nome>` e `plano:` com arquivo existente em HEAD'
  tl_espera 0 "$f: plano do auto-mode conferido em HEAD" tem $f '`plano:` com arquivo existente em HEAD'
done
# Issue #46, item 3: o auto-mode só é lido com registro de Gate 1 delegado na branch; o plano: dele não é julgado.
for f in core/processo/ciclo.md README.md; do
  tl_espera 0 "$f: auto-mode só com registro na branch" tem $f 'só é lido quando a branch tem commit de registro do Gate 1 delegado'
  tl_espera 0 "$f: cada branch pelo plano: do próprio registro" tem $f 'pelo `plano:` do próprio registro'
done
tl_espera 0 "verifica-decisoes: plano: do auto-mode não é julgado" tem mecanismos/scripts/verifica-decisoes.sh 'O plano: do auto-mode não é julgado'
tl_espera 0 "ciclo: status e verifica-decisoes leem o auto-mode da árvore principal" tem core/processo/ciclo.md 'o `status-projeto.sh` e o `verifica-decisoes.sh` o leem da árvore principal'
for f in status-projeto verifica-decisoes; do
  tl_espera 0 "$f: auto-mode pela lib" tem mecanismos/scripts/$f.sh 'agentic_auto_'
done
tl_espera 0 "scripts: task da branch num lugar só" nenhum 'grep -l .*Branch' mecanismos/scripts
tl_espera 0 "verify: prova leva mensagens e auto-mode" tem mecanismos/scripts/verify.sh '"msgs:$p_msgs" "auto-mode:$p_auto"'
tl_espera 0 "ciclo: prova do completo com mensagens e auto-mode" tem core/processo/ciclo.md 'mensagens dos commits da branch e `agentic/auto-mode` da árvore principal'
tl_espera 0 "verify: githooks exigem a pasta, como o status" tem mecanismos/scripts/verify.sh 'agentic/mecanismos/githooks não existe nesta árvore'
tl_espera 0 "ciclo: artefato registrado no Gate 1 não é verificado" tem core/processo/ciclo.md 'Artefato já registrado no Gate 1'
tl_espera 0 "brief: verifica-artefato antes do Gate 1" tem core/templates/brief.md 'antes do Gate 1 e do revisor de design ou mudanca'
tl_espera 0 "verifica-artefato: reconhece o registro" tem mecanismos/scripts/verifica-artefato.sh 'já registrado no Gate 1'
# Issue #46, item 6: N<n> posterior ao Gate 1, nas mesmas palavras no ciclo, no revisor e no README.
for f in core/processo/ciclo.md core/papeis/revisor.md README.md; do
  tl_espera 0 "$f: N<n> posterior ao Gate 1 em commit vazio" tem $f 'commit vazio `docs: N<n> (humano:<AAAA-MM-DD>)`'
done
tl_espera 0 "revisor: sem a regra antiga de toda N<n> no Gate 1" nenhum 'N<n>` citada nos artefatos que o corpo do commit do Gate 1 não registra' core adapters README.md
# Auditoria (média): bootstrap, core e adaptadores coerentes com o kit.
for c in "$raiz"/adapters/claude-code/commands/*.md; do
  n=$(basename "$c" .md)
  tl_espera 0 "copilot tem o prompt do comando /$n" test -f "$raiz/adapters/copilot/prompts/$n.prompt.md"
done
for p in '.git/agentic/**' '.codex/hooks.json' '.agents/hooks/**' 'agentic/mecanismos/**'; do
  tl_espera 0 "principios: caminho protegido $p" tem core/principios.md "\`$p\`"
  tl_espera 0 "entrevista: caminho protegido $p" tem bootstrap/entrevista.md "\`$p\`"
done
tl_espera 0 "entrevista: pergunta MARCADOR_ASSERCAO" tem bootstrap/entrevista.md '`MARCADOR_ASSERCAO`'
tl_espera 0 "entrevista: pergunta BRANCHES_PROTEGIDAS" tem bootstrap/entrevista.md '`BRANCHES_PROTEGIDAS`'
tl_espera 0 "entrevista: aprovar os hooks do Codex em /hooks" tem bootstrap/entrevista.md 'aprovar os hooks em `/hooks`'
tl_espera 0 "entrevista: commit das proteções do Codex e do Antigravity" tem bootstrap/entrevista.md '`.codex/hooks.json .codex/hooks .codex/rules .codex/config.toml`'
tl_espera 0 "entrevista: gh pr merge só no deny" nenhum 'gh pr view`/`gh pr merge` pelos equivalentes' bootstrap
tl_espera 0 "testes: arquivo de teste inclui TESTE_<n>_PADROES" tem core/papeis/testes.md 'casam um `TESTE_<n>_PADROES`'
tl_espera 0 "adaptadores: testes sem 'só em diretórios de teste'" nenhum 'código só em diretórios de teste' adapters core
tl_espera 0 "antigravity: inicio.sh sem \t de GNU sed" nenhum "s/.t/ /g" adapters/antigravity/hooks/inicio.sh
# Auditoria (docs): site, exemplos de brief e respostas dos exemplos no formato atual.
tl_espera 0 "site: decisão como D:<slug>" nenhum 'decisões <code>D&lt;n&gt;</code>' site
tl_espera 0 "site: verify da instância" nenhum '\$ sh scripts/verify\.sh' site
tl_espera 0 "exemplos de brief: CA<n> sem hífen" nenhum 'CA-[0-9]' docs/exemplos-brief
tl_espera 0 "exemplos de brief: o dev prova o RED (testes)" tem docs/exemplos-brief/03-testes-brief.md 'quem prova o RED é o `dev`, antes de codar'
tl_espera 0 "exemplos de brief: o dev prova o RED (dev)" tem docs/exemplos-brief/04-dev-brief.md 'verifica-red.sh --da-task'
tl_espera 0 "exemplos de brief: dev no laço usa --rapido" tem docs/exemplos-brief/04-dev-brief.md 'verify.sh --rapido'
tl_espera 0 "exemplos de brief: parecer com a coluna Causa" tem docs/exemplos-brief/07-revisor-diff-parecer.md '| ID | Classe | Causa | Onde | Problema | Evidência |'
for e in python-cli-novo node-servico-existente; do
  for k in CMD_TESTE_ARQUIVO CMD_VERIFY_RAPIDO VERIFY_REVISOR CMD_VALIDA_CONTRATO CAMINHOS_N3 'Time:'; do
    tl_espera 0 "exemplo $e: respostas com $k" tem exemplos/$e/agentic/projeto/bootstrap-respostas.md "$k"
  done
done
tl_espera 0 "evidências: isenção de agentic/projeto/" tem docs/evidencias.md 'isenta `docs/` e `agentic/projeto/`'
tl_espera 0 "avaliação normativa: registro de época" tem docs/avaliacao-normativa-swebok-iso.md 'registro de época'
tl_espera 0 "kit: auto-mode sem plano: julgado contra HEAD" nenhum 'preenchido com `plano:`|sem `plano:` com arquivo existente em HEAD' core README.md adapters bootstrap
tl_espera 0 "verifica-decisoes: mesma exigência do corpo que o ciclo" tem mecanismos/scripts/verifica-decisoes.sh 'sem gate1:/plano: no corpo (copie-os do agentic/auto-mode)'
tl_espera 0 "verifica-decisoes: auto-mode da árvore principal" tem mecanismos/scripts/verifica-decisoes.sh 'lido da árvore principal do'
tl_espera 0 "ciclo: commit delegado no formato antigo não exige o corpo" tem core/processo/ciclo.md 'o formato antigo, com `D<n>` no assunto, não exige o corpo'
for f in core/principios.md docs/specs/2026-11-25-decisoes-por-arquivo-design.md; do
  tl_espera 0 "$f: limite do deny declarado" tem $f 'escrita por shell no `agentic/auto-mode` não deixa rastro no git'
done
tl_espera 0 "spec: Fonte delegado N<n>" tem core/templates/spec.md '\| delegado N<n>'
tl_espera 0 "mudanca: Fonte delegado N<n>" tem core/templates/mudanca.md '\| delegado N<n>'
tl_espera 0 "promoção de Ruling não cita delegação" nenhum 'citando a delegação' core README.md
tl_espera 0 "ciclo: promoção com Gate 1 delegado leva o gate1:/plano: no corpo" tem core/processo/ciclo.md 'traz no corpo o `gate1:` e o `plano:` do Gate 1 delegado'
tl_espera 0 "README: branch antiga com ### D<n> nova converte para arquivo" tem README.md 'troque `D<n>` por `D:<slug>` nos artefatos da branch'
# Registro de execução na árvore principal (#38): todo texto que manda criá-lo diz a árvore.
tl_espera 0 "ciclo: registro de execução na árvore principal" tem core/processo/ciclo.md '`agentic/.estado/execucao/<AAAA-MM-DD>-<nome>/` **da árvore principal**'
tl_espera 0 "ciclo: confere o registro antes do git worktree remove" tem core/processo/ciclo.md 'antes, confere que não há `agentic/.estado/execucao` dentro dele'
tl_espera 0 "brief: pasta de execução na árvore principal" tem core/templates/brief.md '<árvore principal>/agentic/.estado/execucao/'
tl_espera 0 "parecer: pasta de execução na árvore principal" tem core/templates/parecer.md '<árvore principal>/agentic/.estado/execucao/'
for f in intent mudanca nova-task; do
  tl_espera 0 "comando $f: registro de execução na árvore principal" linha adapters/claude-code/commands/$f.md 'agentic/\.estado/execucao/<AAAA-MM-DD>-<nome>/.*árvore principal'
done
tl_espera 0 "nova-task: confere o registro antes do git worktree remove" tem adapters/claude-code/commands/nova-task.md 'confira que não há `agentic/.estado/execucao` dentro do worktree'
tl_espera 0 "ciclo: logs do verify saem do worktree antes do remove" tem core/processo/ciclo.md 'move os logs do worktree (`agentic/.estado/verify.log`, `verify-rapido.log`, `verifica-red.log`, `verifica-green.log` e `red-casos.txt`)'
tl_espera 0 "nova-task: logs do verify saem do worktree antes do remove" tem adapters/claude-code/commands/nova-task.md 'mova `agentic/.estado/verify.log`, `verify-rapido.log`, `verifica-red.log`, `verifica-green.log` e `red-casos.txt` do worktree'
tl_espera 0 "status-projeto: avisa registro dentro do worktree" tem mecanismos/scripts/status-projeto.sh 'registro de execução dentro do worktree'
# Githook desligado é bloqueio e falha do verify não é classificada no brief (#36).
tl_espera 0 "ciclo: BLOQUEIO no status para o despacho" tem core/processo/ciclo.md 'Com `BLOQUEIO:` no status (githooks desligados neste clone'
tl_espera 0 "status-projeto: githooks desligados são BLOQUEIO" tem mecanismos/scripts/status-projeto.sh 'BLOQUEIO: githooks desligados neste clone'
tl_espera 0 "ciclo: falha do verify classificada só com prova da base" tem core/processo/ciclo.md 'Falha do verify é falha até prova em contrário'
tl_espera 0 "brief: classifica falha do verify só com prova da base" tem core/templates/brief.md 'só com a saída da mesma etapa na base, colada'
tl_espera 0 "brief: Antes de enviar confere classificação e BLOQUEIO" tem core/templates/brief.md 'só com a saída da mesma etapa na base colada, e nenhum `BLOQUEIO:`'
# Configuração fora do git aparece no status e não entra no brief (#37).
tl_espera 0 "status-projeto: seção Fora do git" tem mecanismos/scripts/status-projeto.sh 'echo "### Fora do git"'
tl_espera 0 "verify: seção fora do git antes da linha final" tem mecanismos/scripts/verify.sh '== fora do git (configuração local que muda o processo do kit; não é etapa e não falha)'
tl_espera 0 "ciclo: verify lista a configuração fora do git" tem core/processo/ciclo.md 'o verify lista a configuração fora do git que muda o processo'
tl_espera 0 "pr: últimas linhas do verify com a seção fora do git" tem core/templates/pr.md 'a seção "fora do git" logo antes dela'
tl_espera 0 "lib: disableAllHooks entre as chaves listadas" tem mecanismos/scripts/lib-agentic.sh 'hooks disableAllHooks model'
tl_espera 0 "brief: só regra versionada" tem core/templates/brief.md 'Só regra versionada: instrução de configuração fora do git'
tl_espera 0 "brief: Antes de enviar confere configuração fora do git" tem core/templates/brief.md 'nenhuma instrução vinda de configuração fora do git'
tl_espera 0 "ciclo: brief sem instrução de configuração fora do git" tem core/processo/ciclo.md 'nenhuma instrução de configuração fora do git'

# Verify da série (docs/specs/2026-12-27-verify-da-serie-design.md): cada regra nos dois lados.
v=mecanismos/scripts/verify.sh; c=core/processo/ciclo.md
for m in 'VERIFY DA TASK' 'VERIFY DA CORREÇÃO' 'VERIFY DA SÉRIE'; do
  for f in $v $c adapters/claude-code/commands/verify.md adapters/copilot/copilot-instructions.md; do
    tl_espera 0 "verify da série: $f cita $m" tem $f "$m"
  done
done
tl_espera 0 "ciclo: prova da task no PR por intent" linha $c '^- \*\*Prova da task \(PR por intent\):\*\*'
tl_espera 0 "ciclo: fim da série" linha $c '^- \*\*Fim da série \(PR por intent\):\*\*'
tl_espera 0 "ciclo: o completo só no fim da série" tem $c 'só os testes dela, sem ler `VERIFY_REVISOR` nem `CMD_VERIFY_RAPIDO`; o completo roda no fim da série.'
tl_espera 0 "verify: a prova da task não lê VERIFY_REVISOR" tem $v 'sem ler VERIFY_REVISOR nem CMD_VERIFY_RAPIDO'
tl_espera 0 "ciclo: não manda mais a falha da série para o dev da última task sem lista" nenhum 'a falha que vem de uma task anterior da série volta ao `dev`' core adapters README.md
tl_espera 0 "ciclo: contagem própria da 3ª devolução da série" tem $c 'A série é um artefato próprio na contagem da 3ª devolução'
tl_espera 0 "ciclo: task reaberta antes do fim da série volta a pendente" tem $c 'com o `**Status:**` de volta a `pendente`'
for f in $c core/templates/brief.md core/papeis/revisor.md; do
  tl_espera 0 "lista de defeitos da série em $f" tem $f 'defeitos-da-serie.md'
done
for f in $c core/papeis/revisor.md core/templates/parecer.md; do
  tl_espera 0 "Menor vai para a lista da série em $f" linha $f 'Menor.*PR_POR=intent.*[Ff]im da série'
done
tl_espera 0 "dev: a prova da task é do commit" tem core/papeis/dev.md 'a prova é do commit'
tl_espera 0 "verifica-green: a prova é do commit" tem mecanismos/scripts/verifica-green.sh 'A prova é do commit'
tl_espera 0 "revisor: roda o que saiu degradado" tem core/papeis/revisor.md '`degradado:` não teve o GREEN provado'
tl_espera 0 "verifica-green: sem executor sai degradado" tem mecanismos/scripts/verifica-green.sh 'sem executor — GREEN não provado'
tl_espera 0 "revisor: julga o RED herdado" tem core/papeis/revisor.md '`RED herdado:`'
tl_espera 0 "verifica-red: avisa o RED herdado" tem mecanismos/scripts/verifica-red.sh 'RED herdado: $herdado'
tl_espera 0 "arquiteto: teste global citado na task que mexe no contrato" tem core/papeis/arquiteto.md 'teste global'
tl_espera 0 "task: critério com o verify do revisor" tem core/templates/task.md '`sh agentic/mecanismos/scripts/verify.sh --revisor` verde'
tl_espera 0 "brief: a correção procura o mesmo defeito em outros lugares" tem core/templates/brief.md 'procure o mesmo defeito nos outros lugares'
tl_espera 0 "pr: correção da série na evidência" tem core/templates/pr.md 'Correção da série'
for f in bootstrap/config.padrao bootstrap/entrevista.md; do
  tl_espera 0 "stack roda todas as partes em $f" tem $f 'todas as partes'
  tl_espera 0 "recorte pela lista, nunca pela **Base:** em $f" tem $f 'nunca pela'
done
tl_espera 0 "entrevista: não sugere mais encadear a stack com &&" nenhum 'pode encadear comandos com `&&`' bootstrap
tl_espera 0 "ciclo: falta no esqueleto depois do Gate 1" tem $c 'Falta no esqueleto achada depois do Gate 1: o `arquiteto` completa num `chore: contrato executável` antes do RED da task, com Ruling.'
tl_espera 0 "README: a prova da task" tem README.md 'VERIFY DA TASK'

# Fim da série com um completo (docs/specs/2026-12-28-fim-da-serie-design.md): cada regra nos dois lados.
tl_espera 0 "ciclo: Menores antes do completo" tem $c 'vêm **antes** do completo'
tl_espera 0 "brief: Menores antes do completo" tem core/templates/brief.md 'depois de corrigidos os Menores marcados `corrigir`'
tl_espera 0 "ciclo: não manda mais repetir o completo depois de toda correção" nenhum 'roda o completo de novo: verde, publica|o completo é a prova|não roda teste \(`VERIFY DA CORREÇÃO`\)' core adapters README.md mecanismos/scripts/verify.sh
for f in $c core/papeis/revisor.md core/templates/brief.md core/templates/task.md mecanismos/scripts/verify.sh mecanismos/scripts/verifica-red.sh; do
  tl_espera 0 "linha da correção da série em $f" tem $f 'Correção da série:'
done
for f in $c core/papeis/revisor.md; do
  tl_espera 0 "correção que pede o completo de novo em $f" tem $f 'dependência, build, migração ou configuração comum aos testes'
  tl_espera 0 "parte da stack que não é teste em $f" tem $f 'que não é teste (lint, tipos, build) que falhou ou que a correção toca'
done
tl_espera 0 "ciclo: linha nova a cada completo" tem $c 'a que já estava na task não prova a rodada seguinte'
tl_espera 0 "verify: linha nova a cada completo" tem $v 'Só contam as linhas escritas depois deste completo'
for f in $c core/papeis/revisor.md; do tl_espera 0 "falha que não é teste cita um teste, em $f" tem $f 'na que não é teste, um que alcança o código corrigido'; done
tl_espera 0 "Gate 2 sem CI aceita a série corrigida" tem $c 'no PR por intent, o `VERIFY DA SÉRIE: OK`)'
tl_espera 0 "README: a série para no red e na stack, como no ciclo" tem README.md 'Se ele falhar só nas etapas `red` e `stack`'
tl_espera 0 "ciclo: a série para no red e na stack" tem $c 'falhou só em `red`, em `stack` ou nos dois'
tl_espera 0 "ciclo: com o PR aberto, sempre o completo" tem $c 'sempre roda o completo de novo'
tl_espera 0 "verify: com o PR aberto, falta o completo" tem $v 'o PR já está aberto'
for f in $c $v; do tl_espera 0 "registro do completo em $f" tem $f 'completos-da-serie'; done
for f in core/templates/pr.md README.md; do tl_espera 0 "o PR diz como a série fechou, em $f" tem $f 'VERIFY DA SÉRIE: OK'; done
tl_espera 0 "pr: diz que a suíte não foi repetida" tem core/templates/pr.md 'suíte não repetida'
for f in $c bootstrap/config.padrao bootstrap/entrevista.md README.md mecanismos/scripts/verifica-green.sh mecanismos/scripts/verifica-red.sh; do
  tl_espera 0 "lote por executor em $f" tem $f 'TESTE_<n>_LOTE_RELATORIO'
done
tl_espera 0 "ciclo: quem não passa no lote roda sozinho" tem $c 'quem não passa no lote, ou não tem relatório, roda sozinho'
tl_espera 0 "ciclo: o RED usa o mesmo lote" tem $c 'usa o mesmo lote: ali vale quem tem falha própria no relatório'
for f in $c bootstrap/config.padrao; do tl_espera 1 "nada diz que o RED é sempre por arquivo, em $f" tem $f 'O RED segue'; done
tl_espera 0 "config: relatório único do lote" tem bootstrap/config.padrao 'um só'
tl_espera 0 "config: o conversor do lote é do projeto" tem bootstrap/config.padrao 'o kit não traz um por stack: o agente do projeto escreve o dele'
tl_espera 0 "README: aponta o conversor do lote" tem README.md '"Conversor do lote"'
tl_espera 0 "entrevista: aponta o conversor do lote" tem bootstrap/entrevista.md '"Conversor do lote"'

# Classe base no commit do RED (docs/specs/2026-12-28-fim-da-serie-design.md, §5.7): a mensagem e o contrato dizem o mesmo.
tl_espera 0 "verifica-red: diz para onde vai a classe base" tem mecanismos/scripts/verifica-red.sh 'classe base ou apoio, sem caso próprio, vai num commit test: antes do test(red):'
tl_espera 0 "testes: produz a classe base num commit test:" tem core/papeis/testes.md 'Classe base ou apoio de teste, sem caso próprio, também vai num commit `test:` antes do `test(red):`'
tl_espera 0 "testes: a regra da classe base chega ao brief" tem core/papeis/testes.md 'Classe base ou apoio, sem caso próprio: commit `test:` antes do `test(red):`'
tl_espera 0 "testes: a classe base está em Pronto para revisão" tem core/papeis/testes.md 'classe base ou apoio, sem caso próprio, não entra no RED'

tl_espera 1 "verify da série: spec de uma task só não fica de fora" tem core/processo/ciclo.md 'Spec de uma task e as trilhas enxuta e rápida não mudam'
tl_espera 0 "verify da série: spec de uma task só passa pela prova e pelo fim da série" tem core/processo/ciclo.md 'Spec de uma task só também passa pela "Prova da task" e pelo "Fim da série"; as trilhas enxuta e rápida não mudam.'

tl_espera 0 "verify da série: publicada também liga a correção no verify" tem $v 'em-revisão|publicada'
tl_espera 0 "verify da série: publicada também liga a correção no ciclo" tem $c 'em `em-revisão` (ou `publicada`, na correção pedida depois do PR aberto)'
tl_espera 0 "verify da série: o em-revisão é commitado" tem $c 'num commit `docs(task): <nome> em revisão`'
tl_espera 0 "verify da série: a principal entra em qualquer task" tem $c 'a prova da task desconta o que veio dela'
for f in $c mecanismos/scripts/verifica-escopo.sh; do
  tl_espera 0 "verify da série: onde se resolve o conflito com a principal, em $f" linha $f 'na branch da task dona do arquivo e des(ce|ça) por merge'
done
tl_espera 0 "verify da série: a principal não fica presa à primeira task" nenhum 'entra pela branch da primeira task' core mecanismos adapters README.md
tl_espera 0 "verify da série: código sem RED próprio nem herdado bloqueia" tem $c 'Código da task sem RED próprio nem herdado bloqueia'
for m in '- Tocar arquivo fora de `## Arquivos` da task (na correção do fim da série, da união dos `## Arquivos` da série)' '- Arquivo fora de `## Arquivos` (na correção do fim da série, da união da série)'; do
  tl_espera 0 "dev: escopo da correção da série: $m" tem core/papeis/dev.md "$m"
done
tl_espera 0 "brief: Ao receber com a linha da correção" tem core/templates/brief.md '`VERIFY DA TASK: OK`, e na correção do fim da série `VERIFY DA SÉRIE: OK`, que dispensa outro completo, ou `VERIFY DA CORREÇÃO: OK`, que não dispensa'
tl_espera 0 "README: logs a mover do worktree" tem README.md '`verify.log`, `verify-rapido.log`, `verifica-red.log`, `verifica-green.log` e `red-casos.txt`'
for f in bootstrap/config.padrao bootstrap/entrevista.md; do
  tl_espera 0 "stack entre aspas simples em $f" tem $f 'com aspas duplas, o $rc some e o completo sai sempre verde'
done
tl_espera 0 "entrevista: recorta pela lista" tem bootstrap/entrevista.md 'recorta pela lista `$AGENTIC_ALTERADOS`, nunca pela `**Base:**`'

# Execução sem repetição (docs/specs/2026-12-28-prova-sem-repeticao-design.md): cada regra nos dois lados.
for f in $c README.md core/papeis/testes.md core/templates/brief.md mecanismos/scripts/verifica-red.sh; do
  tl_espera 0 "casos e motivos do RED em $f" tem $f 'agentic/.estado/red-casos.txt'
done
tl_espera 0 "escopo ignora o red-casos" tem mecanismos/scripts/verifica-escopo.sh 'agentic/.estado/red-casos.txt'
tl_espera 0 "red-junit: imprime o que o verifica-red lê" tem mecanismos/scripts/red-junit.sh '"red-junit: " tipo " "'
for f in $c mecanismos/scripts/verifica-red.sh mecanismos/scripts/verifica-green.sh; do
  tl_espera 0 "prova por conteúdo em $f" tem $f 'noutro commit com o mesmo conteúdo'
done
tl_espera 0 "ciclo: o que fica fora da prova por conteúdo" tem $c 'nenhum arquivo o cita pelo nome; na dúvida, conta como usado'
tl_espera 0 "ciclo: primeiro arquivo sem caso é ambiente" tem $c 'Se o primeiro arquivo de um executor não roda caso nenhum'
tl_espera 0 "testes: à mão, só casos novos ou retocados" tem core/papeis/testes.md 'rode à mão só os casos novos ou retocados'
tl_espera 0 "testes: a lista vem antes do commit" tem core/papeis/testes.md 'Confira antes do commit do RED, e não depois da prova'
tl_espera 0 "testes: o existente afetado é lido" tem core/papeis/testes.md 'leia-o, sem rodar'
tl_espera 0 "ninguém manda rodar o existente antes do RED" nenhum 'rode-o antes do RED|rodado antes do RED|roda cada teste existente afetado' core adapters README.md docs/exemplos-brief
tl_espera 0 "dev: à mão, só os casos da vez" tem core/papeis/dev.md 'À mão, rode só os casos que está fazendo passar'
tl_espera 0 "revisor: já provado basta" tem core/papeis/revisor.md 'não roda de novo. À mão, só os seus ataques'
for f in $c core/papeis/revisor.md core/templates/brief.md; do
  tl_espera 0 "revisor: roda também o que o script não provou, em $f" linha $f 'ataques.*o que o script não provou'
done
tl_espera 0 "exemplos: nenhum manda rodar o arquivo inteiro" nenhum '<CMD_TESTE_ARQUIVO>' docs/exemplos-brief
tl_espera 0 "ciclo: a documentação que a produção cita entra na conta" tem $c 'na de todos quando a produção, a configuração ou um apoio a cita'
tl_espera 0 "README: a prova do RED não é só por SHA" nenhum 'cache por SHA' README.md core adapters
tl_espera 0 "ciclo: o que se roda à mão" tem $c '**O que se roda à mão:**'
tl_espera 0 "brief: teste à mão, só por caso" tem core/templates/brief.md 'Teste à mão, só por caso'
for f in $c core/templates/brief.md; do tl_espera 0 "prova longa sem timeout em $f" tem $f 'sem `timeout`'; done
tl_espera 0 "nada manda a prova em primeiro plano" nenhum 'em primeiro plano' core adapters README.md docs/exemplos-brief
tl_espera 0 "ciclo: correção só passa pelo testes se faltar teste" tem $c 'passa antes pelo `testes` só quando falta teste ou o teste está errado'
for f in $c core/templates/brief.md; do tl_espera 0 "correção volta à sessão aberta em $f" tem $f 'Se a sessão do autor ainda está aberta'; done
for f in README.md bootstrap/config.padrao bootstrap/entrevista.md; do tl_espera 0 "cobertura fora da prova em $f" linha $f 'cobertura.*(fica na stack|encarece)'; done

# Prova do agente (docs/specs/2026-12-29-prova-do-agente-design.md): cada regra nos dois lados.
for f in $c bootstrap/config.padrao bootstrap/entrevista.md README.md core/papeis/testes.md core/papeis/dev.md core/papeis/revisor.md \
  core/templates/brief.md adapters/claude-code/commands/verify.md adapters/copilot/copilot-instructions.md mecanismos/scripts/lib-agentic.sh; do
  tl_espera 0 "PROVA_DA_TASK em $f" tem $f 'PROVA_DA_TASK'
done
for f in $c core/papeis/dev.md core/papeis/revisor.md core/templates/brief.md README.md mecanismos/scripts/verifica-red.sh; do
  tl_espera 0 "primeiro ato do dev em $f" tem $f 'da-task'
done
tl_espera 0 "config: o padrão é o agente" linha bootstrap/config.padrao '^PROVA_DA_TASK="agente"'
for f in $c mecanismos/scripts/verify.sh core/papeis/revisor.md; do tl_espera 0 "a linha do verify da task em $f" tem $f '(testes não rodados: '; done
for f in $c core/papeis/revisor.md mecanismos/scripts/verifica-red.sh; do tl_espera 0 "RED-dispensado em $f" tem $f 'RED-dispensado:'; done
for f in core/templates/pr.md mecanismos/scripts/verify.sh; do tl_espera 0 "RED dispensado vai no PR, em $f" tem $f 'RED dispensado de prova'; done
for f in $c core/papeis/testes.md core/papeis/revisor.md mecanismos/scripts/verifica-red.sh; do tl_espera 0 "RED-corrigido em $f" tem $f 'RED-corrigido:'; done
for f in $c bootstrap/config.padrao mecanismos/scripts/verifica-red.sh; do tl_espera 0 "na própria árvore só com RC_RED, em $f" linha $f '(própria árvore|executor não tem|RC_RED).*(RC_RED|própria árvore)'; done
tl_espera 0 "ciclo: sem o completo, só por decisão registrada" tem $c 'Publicar sem o completo também: a decisão fica em `agentic/projeto/decisoes/<slug>.md`'

# O tl_espera trunca a saída antes de rodar o comando: asserção que lê a saída dentro dele passa sempre (use tl_nao_contem).
# (O [_] impede esta própria linha de casar.)
tl_espera 0 "testes: nenhum tl_espera lê a saída do comando anterior" \
  sh -c "cd '$raiz' && ! grep -rnE --include='*.Tests.sh' 'tl_espera.*TL[_]SAIDA' ."

# --- Mudança direta: sem documento, e a exceção do orquestrador dita nos dois lados
tl_espera 0 "direta: seção no ciclo" linha core/processo/ciclo.md '^## Mudança direta$'
tl_espera 0 "direta: a escolha da trilha aponta para ela" tem core/processo/ciclo.md 'sem documento ("Mudança direta", abaixo)'
tl_espera 0 "direta: nenhum documento" tem core/processo/ciclo.md '**Nenhum documento é escrito:**'
tl_espera 0 "direta: exceção na orquestração" tem core/processo/ciclo.md 'nunca implementa ele mesmo (exceções: "Mudança direta" e "Protótipo")'
tl_espera 0 "direta: orquestrador sugere, humano confirma" tem core/processo/ciclo.md 'só segue por aqui com o sim do humano'
tl_espera 0 "direta: fora de trilha em andamento" tem core/processo/ciclo.md '**Só pedido novo, fora de trilha em andamento.**'
tl_espera 0 "direta: Gate 2 no guia do representante" tem core/processo/representante.md 'na mudança direta não há revisor'
tl_espera 0 "direta: ok por PR no ciclo" tem core/processo/ciclo.md 'o ok permanente ou da intent não serve'
tl_espera 0 "direta: ok por PR no guia do representante" tem core/processo/representante.md 'nunca o permanente ou o da intent'
tl_espera 0 "direta: fim da série ressalva o retoque" tem core/processo/ciclo.md 'salvo o retoque de tela de "Mudança direta", segue'
tl_espera 0 "direta: githooks desligados também a param" tem core/processo/ciclo.md 'não despacha nenhum papel nem edita na mudança direta'
tl_espera 0 "direta: Gate 1 delegado não para para perguntar" tem adapters/claude-code/commands/mudanca.md 'com o Gate 1 delegado cobrindo a mudança, não pergunte'
tl_espera 0 "direta: Gate 2 do representante sem revisor" tem core/processo/ciclo.md 'na mudança direta não há `revisor`'
for f in core/templates/AGENTS.md adapters/copilot/copilot-instructions.md adapters/claude-code/commands/mudanca.md; do
  tl_espera 0 "direta: $f aponta para a seção" tem $f '`agentic/processo/ciclo.md`, "Mudança direta"'
done
for f in README.md core/processo/ciclo.md adapters/claude-code/commands/mudanca.md adapters/copilot/prompts/mudanca.prompt.md adapters/agents-skills/mudanca/SKILL.md; do
  tl_espera 0 "direta: $f cita --direta" tem $f '--direta'
done

# --- Uma spec, uma task (docs/specs/2027-01-01-tasks-e-planejamento-design.md): cada regra nos dois lados.
tl_espera 0 "uma task: seção no arquiteto" linha core/papeis/arquiteto.md '^## Uma spec, uma task$'
for f in core/papeis/arquiteto.md core/papeis/revisor.md core/templates/design.md core/processo/ciclo.md; do
  tl_espera 0 "uma task: $f aponta para a regra" tem $f '"Uma spec, uma task"'
done
for f in core/papeis/arquiteto.md core/templates/design.md mecanismos/scripts/verifica-artefato.sh; do
  tl_espera 0 "uma task: coluna em $f" tem $f 'Por que é separada'
  tl_espera 0 "uma task: os três motivos em $f" linha $f 'vai ao ar antes.*risco a provar.*tamanho'
done
tl_espera 0 "uma task: nada manda caber numa revisão" nenhum 'revisão atenta|largo demais|8 tasks|poucas tasks' core adapters bootstrap README.md
for f in core/papeis/arquiteto.md core/papeis/testes.md core/papeis/dev.md core/templates/task.md core/processo/ciclo.md mecanismos/scripts/verifica-red.sh; do
  tl_espera 0 "passos: $f" tem $f '## Passos'
done
for f in core/processo/ciclo.md core/papeis/arquiteto.md core/papeis/revisor.md README.md; do
  tl_espera 0 "enxuta: critério em $f" linha $f 'caminho claro e (as )?regras já ditas no pedido'
done

# --- Planejamento com uma revisão só (docs/specs/2027-01-01-tasks-e-planejamento-design.md, 5.3 a 5.6)
tl_espera 0 "uma revisão: o modo spec do revisor não volta" nenhum 'modo `spec`|direcao`?, `?spec|revisor (de )?`?spec|`spec` e `design`\)' core adapters README.md
tl_espera 1 "uma revisão: revisor sem item do modo spec" linha core/papeis/revisor.md '^- \*\*`spec`\*\*'
for f in core/processo/ciclo.md core/papeis/revisor.md; do tl_espera 0 "uma revisão: spec e design num parecer, em $f" tem $f 'spec e design num parecer só'; done
for f in core/processo/ciclo.md core/templates/parecer.md; do tl_espera 0 "uma revisão: contam juntos, em $f" tem $f 'spec e design contam como um artefato só'; done
for f in core/processo/ciclo.md core/papeis/arquiteto.md; do tl_espera 0 "uma revisão: o arquiteto lê a spec antes, em $f" tem $f 'primeiro leitor crítico da spec'; done
for s in Protótipo 'Spec e design' 'Depois de aprovado'; do tl_espera 0 "ciclo: seção $s" linha core/processo/ciclo.md "^## $s\$"; done
tl_espera 0 "protótipo: fora do git" tem core/processo/ciclo.md 'agentic/.estado/prototipos/<nome>/'
for f in core/processo/ciclo.md core/templates/AGENTS.md; do tl_espera 0 "protótipo: exceção do orquestrador em $f" linha $f 'exceções: .*[Pp]rotótipo'; done
for f in core/processo/ciclo.md core/papeis/arquiteto.md adapters/claude-code/commands/intent.md; do tl_espera 0 "caminho só com escolha real em $f" tem $f 'escolha real'; done
for f in core/processo/ciclo.md core/papeis/arquiteto.md core/templates/design.md; do tl_espera 0 "caminho: limite em KB em $f" tem $f '~8 KB'; done
for f in README.md site/index.html; do tl_espera 0 "uma revisão: o diagrama não revisa a spec sozinha, em $f" nenhum 'dominio → revisor' $f; done
tl_espera 0 "depois de aprovado: achado do revisor não espera o humano" tem core/processo/ciclo.md 'Achado do `revisor` não passa por aqui'
tl_espera 0 "caminho: limite em linhas não volta" nenhum '~150 linhas' core adapters
tl_espera 0 "caminho: sem documento nem parecer próprio" nenhum 'direcao|[Mm]odo direção' core adapters bootstrap mecanismos README.md site
tl_espera 1 "caminho: o template da direção não volta" test -e core/templates/direcao.md
for f in core/papeis/arquiteto.md core/papeis/revisor.md core/templates/brief.md; do tl_espera 0 "lista para o arquiteto: chega ao design e ao revisor, em $f" tem $f 'lista "Para o arquiteto"'; done
for f in core/templates/design.md core/templates/mudanca.md; do tl_espera 0 "padrões assumidos em $f" linha $f '^## Padrões assumidos'; done

tl_fim

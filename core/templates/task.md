# Task <NNN>: <nome>

**Spec:** agentic/projeto/specs/<nome>/spec.md
**Status:** pendente
<!-- pendente | em-revisão | publicada  (em-andamento e integrada não são escritos: derivam do git) -->
**Branch:** <spec>/<NNN>-<nome>
<!-- Branch empilhada (só com plataforma de PR: modo automático com a task anterior ainda não integrada, ou PR_POR=intent a partir da 2ª task da spec): acrescente a linha **Base:** <branch da task anterior>. -->

## Objetivo
<uma frase>
<!-- Trabalho grande, em passos (agentic/processo/ciclo.md, "Passos dentro da task"): acrescente a seção ## Passos aqui, uma linha por passo, em ordem: `1. <comportamento que passa a funcionar> — CA1, CA2`. Um passo só: sem a seção. -->

## Arquivos
- `<caminho/exato>`
- `<diretorio/*>`

## Interfaces
- Produz: <símbolos, assinaturas, rotas que outras tasks usam>
- Consome: <o que vem de tasks anteriores>

## N3 aprovados no Gate 1
<!-- Itens da seção "Itens N3 (aprovação no Gate 1)" do design que esta task usa. Mudança N3 fora desta lista exige parar e chamar o humano. -->
- N3-<n> (design): <item>
<!-- ou: - Nenhum. -->

## Critérios de pronto
- <critério de aceite da spec coberto por esta task>
<!-- Um CA por linha, abrindo a linha. Anote cada critério: `CA<n> (<R…>): <texto> → test: <arquivo>::<nome>` (mais de um teste: separe por `;`, cada um com `<arquivo>::<nome>`; `;` dentro do nome é aceito, se o que vem depois dele não parece arquivo). O arquivo anotado precisa ser tocado por um commit test(red):. Não regressão (teste que já existia, ou de caracterização num commit test:): `→ test (existente): <arquivo>::<nome>`. Sem CA da spec que a cubra, use uma linha sem CA, `Não regressão: <texto> → test (existente): <arquivo>::<nome>`: com PR_POR=intent, a prova da task a roda, inclusive com teste do RED de uma task anterior. No fim da série, depois de um completo vermelho, o orquestrador acrescenta à última task uma linha nova por falha, `- Correção da série: <o quê> → test (existente): <arquivo>::<nome>`. Critério sem teste automatizado, decidido como N<n>: `→ test: nenhum (humano:<AAAA-MM-DD> N<n>)`, `→ test: nenhum (representante:<AAAA-MM-DD> N<n>)` ou `→ test: nenhum (delegado N<n>)`. -->
- `sh agentic/mecanismos/scripts/verify.sh --revisor` verde

## Questões em aberto
- <…>

## Rulings
<!-- Decisões do orquestrador não previstas na spec, no design ou nesta task (agentic/processo/ciclo.md, "Rulings"). -->
- R-1 (<fase>): <o quê> — por quê: <…> — descartado: <alternativa>
<!-- ou: - Nenhuma. -->

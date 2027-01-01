# Design: <nome>

**Spec:** agentic/projeto/specs/<nome>/spec.md
**Status:** draft

## Resumo para o Gate 1
<!-- Até ~40 linhas. É o que o humano lê para aprovar; o resto do documento é anexo. -->
- **Entrega:** <o que passa a ser possível>
- **Caminho:** <a abordagem da direção, numa frase, e o que mudou desde ela, ou "nada"; sem direção, o caminho e por que não havia outro>
- **Muda ou para para quem já usa:** <…>
- **Riscos aceitos ao aprovar:** <…>
- **Padrões assumidos que você pode vetar:** <…>
- **Peço a você:** <itens N3 e perguntas, por ID>

## Visão geral
<diagrama em texto do fluxo principal, componentes com responsabilidade, exemplo concreto de uso; como cada meta da direção, quando há, é atendida>

## Decisões
<!-- numere 1, 2, 3… sem o prefixo `D`: o prefixo é das decisões do projeto (D:<slug> em agentic/projeto/decisoes/; D<n> no registro congelado decisoes.md) -->
1. <decisão> — **Por quê:** <…> — **Verificado por:** <mecanismo | por revisão>

## Contrato executável
- O que é: <interfaces/tipos/schemas/rotas criados>
- Como se valida: `<comando>`
- Saída da validação (medido):
```
<saída>
```
- Declaração de corpos: <!-- todo corpo do contrato que não é o stub da stack, com o porquê; esperado: vazia ou só acesso trivial a dado -->
  - Nenhum.

## Impacto
<!-- Toda linha `medido` (das buscas do `## Impacto` do brief, conferida no trecho, com arquivo:linha). Sem impacto fora dos arquivos novos: escreva `- Nenhum (só arquivos novos).` -->
| Alterado (símbolo, rota, schema, regra) | Quem usa hoje (arquivo:linha, medido) | Em ## Arquivos de | Teste existente afetado | Regra de outra spec → emenda |
|---|---|---|---|---|
| <símbolo alterado> | <arquivo:linha> | <task NNN> | <teste ou "nenhum"> | <spec e regra, ou "nenhuma"> |

## Tasks
<!-- Uma spec é uma task (agentic/processo/papeis/arquiteto.md, "Uma spec, uma task"). Da segunda linha em diante, a última coluna diz o motivo: vai ao ar antes, risco a provar ou tamanho, e o porquê; vazia, o verifica-artefato.sh bloqueia. -->
| Task | Objetivo | Branch | Por que é separada |
|---|---|---|---|
| tasks/001-<nome>.md | <…> | <spec>/001-<nome> | |

## Itens N3 (aprovação no Gate 1)
<!-- Todo gatilho N3 (agentic/processo/ciclo.md, "Escalonamento N3"; AGENTS.md, "Gatilhos de escalonamento") já visível neste design. Sem itens: deixe a tabela sem linhas. O humano aprova CADA item explicitamente no Gate 1; item aprovado aqui não exige nova parada durante a task — só N3 novo, fora desta lista, interrompe. -->
| # | Item | Gatilho | Decisão do humano |
|---|---|---|---|
| N3-1 | <o que muda> | <contrato público, segurança, migração destrutiva, dependência nova, caminho protegido ou gatilho da stack> | <aprovado em AAAA-MM-DD, ou recusado> |

## Como isso se prova
- <qual teste/verificação demonstra cada critério de aceite>

## Padrões assumidos
<!-- Decisão técnica do `arquiteto` que o humano notaria depois. Não é lista de tudo. -->
- <decisão> — porque <…>

## O que não muda
- <componentes e comportamentos preservados>

## O desconfortável, declarado
- <risco, limitação ou aposta que o leitor deve conhecer>

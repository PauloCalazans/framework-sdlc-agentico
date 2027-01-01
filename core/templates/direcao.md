# Direção: <nome>

**Intent:** agentic/projeto/intent/<NNN-nome>.md
**Status:** draft
<!-- Escrita pelo `arquiteto` em modo `direcao`, antes da spec (agentic/processo/ciclo.md, "Direção"). É o que o humano lê para escolher o caminho: até ~150 linhas. Detalhe de campo, classe, coluna e caso de borda é do design. -->

## Em uma frase
<o que se constrói e por qual caminho>

## Material recebido
<!-- Plano, desenho ou protótipo que veio com o pedido. Sem material: `- Nenhum.` -->
| Parte | Destino | Por quê |
|---|---|---|
| <seção ou decisão do material, arquivo:linha> | <aproveitada \| ajustada \| descartada> | <…> |

## Abordagens
<!-- 2 ou 3 caminhos para a solução inteira, viáveis de verdade; uma delas é a mais simples que atende. Construir ou usar o que já existe (no projeto ou pronto) entra aqui quando for uma escolha real. -->
| Abordagem | A favor | Contra | Decisão |
|---|---|---|---|
| A. <…> | <…> | <…> | **recomendada**, porque <…> |
| B. <…> | <…> | <…> | <descartada, porque …> |

## Visão geral
<diagrama em texto do fluxo principal, os componentes (novos e alterados) com a responsabilidade de cada um numa linha, e um exemplo concreto de uso: a configuração, a chamada ou a tela como o usuário a verá>

## Tamanho e metas
<!-- Uso, volume, duração, disponibilidade, operação: só as que influenciam a escolha. Número sem fonte é `estimado`. Meta sem jeito de medir não é meta. -->
| O quê | Hoje ou esperado (fonte) | Meta | Como se mede |
|---|---|---|---|
| <…> | <…> | <…> | <…> |

## Entregas
<!-- Cada entrega tem valor sozinha e até ~8 tasks. Mais de uma: só a primeira segue para a spec; as outras viram intents. -->
| # | Entrega | O que já dá para usar | Tasks (estimativa) |
|---|---|---|---|
| 1 | <…> | <…> | <n> |

## Riscos
- <risco> — <o que o reduz, ou por que se aceita>

## Padrões assumidos
<!-- Decisão técnica que o `arquiteto` tomou e que o humano pode vetar. Só as que ele notaria depois: não é lista de tudo. -->
- <decisão> — porque <…>

## Perguntas ao humano
<!-- Só o que muda negócio, risco, custo, prazo ou escopo (agentic/processo/ciclo.md, "Perguntas ao humano"). Sem perguntas: `- Nenhuma.` -->
1. <pergunta> — **Muda:** <negócio | risco | custo | prazo | escopo>: <o que muda conforme a resposta>. Opções: (a) <…> (b) <…>. Recomendação: <…>, porque <…>.

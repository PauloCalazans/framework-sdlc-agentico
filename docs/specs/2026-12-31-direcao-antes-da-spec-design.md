# Direção antes da spec, e dono para a decisão técnica

**Data:** 2026-12-31
**Status:** proposta, em discussão (issue #59). O `direcao.md` e o modo `direcao` do `revisor` saíram em 2027-01-01: a escolha do caminho é feita no próprio `design.md` (`2027-01-01-tasks-e-planejamento-design.md`, 5.9)

## Problema

Um projeto adotante entregou ao kit um plano técnico bom e recebeu um design mais de duas vezes maior, sem a comparação de abordagens nem a visão geral que o plano já tinha. As causas estão na issue #59. Em resumo: o material recebido não chega ao `arquiteto`; nenhum papel avalia a solução; ninguém tem mandato para a decisão técnica, que vira pergunta ao humano; a revisão multiplica regras; nada freia o escopo.

## Objetivos

1. O humano escolhe o caminho antes de alguém detalhar.
2. O que chega bom não sai pior.
3. Só vai ao humano a pergunta que muda negócio, risco, custo, prazo ou escopo.
4. O humano aprova o Gate 1 lendo cerca de uma página.

**Fora do objetivo:** mudar RED, GREEN, revisão de diff, trilha enxuta e mudança direta; medir por script a qualidade do julgamento.

**Seria fracasso mesmo funcionando:** a direção virar mais um documento longo com rodadas próprias; o `arquiteto` esconder decisão importante em "Padrões assumidos"; os papéis inventarem regra em nome da análise crítica.

## Abordagens

| Abordagem | A favor | Contra | Decisão |
|---|---|---|---|
| A. Só reforçar os contratos: leitura crítica no `dominio`, alternativas no `design.md` | Menor mudança; nenhuma fase nova | A comparação continua depois da spec fechada, quando mudar de caminho custa tudo de novo | descartada |
| B. **Direção curta entre a intent e a spec**, escrita pelo `arquiteto`, com o humano escolhendo | Ataca a ordem, que é a causa comum; reaproveita os papéis; descarte barato | Uma parada a mais para o humano e dois despachos a mais | **recomendada** |
| C. Fundir `dominio` e `arquiteto` num papel de planejamento | Acaba a lacuna de mandato | Perde a separação entre o que se quer e como se faz, e quem escreve a regra passa a ajustá-la ao desenho | descartada |

## Desenho

```
intent (dominio, com leitura crítica)
   └─► direção (arquiteto: abordagens, visão geral, metas, entregas)
          └─► revisor: a solução é a certa?
                 └─► humano escolhe caminho e primeira entrega
                        └─► spec só da entrega ─► design ─► Gate 1 (resumo + anexo)
```

| Peça | Muda |
|---|---|
| `dominio.md` | Leitura crítica na intent; lista o material recebido sem o julgar; regra é só comportamento observável; dúvida técnica vai para "Para o arquiteto" |
| `arquiteto.md` | Modo `direcao`; mandato explícito para a decisão técnica; resumo e visão geral no topo do design |
| `revisor.md` | Modo `direcao`; adequação antes de consistência; o que não é achado; teste da ambiguidade |
| `ciclo.md` | Fase 0b; seções "Direção" e "Perguntas ao humano"; freio de 8 tasks; pedido novo no meio do ciclo volta à direção |
| Templates | `direcao.md` novo; seções novas em `intent.md`, `spec.md`, `design.md`, `brief.md` |
| `/intent` | Encadeia intent, direção e revisão antes de falar com o humano |

A regra de não inventar continua. O que um papel acrescenta entra como `proposta` ou em "Padrões assumidos", e o humano pode vetar.

## O desconfortável, declarado

- Tudo aqui é verificado por revisão. Dá para conferir por script a presença de `**Muda:**`, o número de tasks e as seções; isso fica para depois da discussão.
- Dividir em entregas pode sair mais caro que fazer de uma vez: cada entrega passa pelo ciclo inteiro, e o total de tasks não cai. A regra de dividir acima de 8 tasks é o ponto mais incerto desta proposta.
- Os limites (~150 linhas, 7 perguntas, 8 tasks) são escolhas, não medições.
- O mandato técnico do `arquiteto` troca perguntas por confiança: um padrão assumido errado só aparece se o humano ler a lista ou o `revisor` o pegar.

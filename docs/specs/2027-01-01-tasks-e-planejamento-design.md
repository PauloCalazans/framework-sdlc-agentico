# Tasks maiores e planejamento curto

**Data:** 2027-01-01
**Status:** aprovado (2027-01-01)
**Emenda (2027-01-02, decisão do dono):** saem os passos (5.1) e o teto de linhas. Cada passo repetia despacho, prova e conferência, e três tasks com vinte passos custavam o que custavam vinte tasks. Fica uma task com um ciclo só: todos os testes, no nível que o perfil do projeto pede; todo o código; uma revisão. Só se divide a parte que vai ao ar antes, por escolha do humano.
**Autor:** mantenedor do framework (direção) · Claude (redação e análise)
**Origem:** pedido do dono em 2027-01-01: atacar a separação em tasks minúsculas e trazer agilidade, porque o kit não existe para criar atrito. Continua a issue #59 e muda partes de `2026-12-31-direcao-antes-da-spec-design.md`.

## 1. Intenção

Uma ideia chega rápido a algo que se vê, e o que foi aprovado chega à principal com código robusto. Hoje o kit entrega a segunda parte e atrasa a primeira: divide demais, revisa em filas e escreve antes de saber se a ideia serve.

## 2. O que foi medido

Duas instâncias, 46 specs, 111 tasks. Tempo de agente, do brief ao relatório, sem a espera pelo humano. Linhas de produção alteradas.

| | 2 ou mais tasks, menos de 500 linhas cada (média 322) | Task única, 800 linhas ou mais (média 1.248) |
|---|---|---|
| Amostra | 11 specs, 43 tasks | 8 specs, 8 tasks |
| Execução, por mil linhas | 183 min | 68 min |
| Despachos de execução, por mil linhas | 21,5 | 9,3 |
| Devoluções, por mil linhas (com as do planejamento) | 6,1 | 4,8 |

- **Custo fixo:** num ajuste linear, cada task custa cerca de 43 min e 5 despachos, seja qual for o tamanho.
- **Planejamento:** 31% do tempo de agente. Nas specs com 2 ou mais tasks, 123 min e 21 despachos por spec.
- **Vários ciclos na mesma task já funcionam:** das 8 tasks grandes, 6 tiveram de 2 a 4 commits `test(red):` na mesma branch.

**De onde vem a divisão:** o contrato do `arquiteto` proíbe "task cujo escopo não cabe numa revisão atenta", e o `revisor` procura task "larga demais". As duas regras são da época de um PR por task. O PR por intent tirou o motivo delas e deixou a regra de divisão como item separado (`2026-12-01-pr-por-intent-design.md`, não-objetivos). O desenho de 31/12 acrescentou outra, o limite de 8 tasks por entrega.

## 3. Objetivos, não-objetivos e anti-objetivos

**Objetivos**
1. Uma spec vira uma task, salvo motivo escrito.
2. O humano vê a ideia funcionando antes da spec, quando a dúvida é se ela serve.
3. O planejamento tem uma fila de revisão, e não duas ou três.
4. O que já foi aprovado só reabre por defeito, ou por escolha do humano com o custo à vista.

**Não-objetivos:** mudar a prova do RED, o verify, o revisor de `diff`, a mudança direta ou os dois gates; trocar modelo de papel.

**Anti-objetivos** (falha mesmo que funcione)
- Afrouxar o `revisor` ou limitar rodadas por cota.
- Código de protótipo chegar à principal.
- Exigir documento novo. O saldo desta mudança tem de ser de menos texto e menos despacho.

## 4. Abordagens

| | O que faz | Troca | Decisão |
|---|---|---|---|
| A. Só as tasks | Troca a regra de tamanho | Rápido e seguro; o planejamento continua igual | entra como primeira parte da B |
| **B. Tasks e planejamento** | A, mais protótipo, revisão única e freio depois de aprovado | Mexe em mais contratos; erro de spec pode aparecer com o design pronto | **escolhida pelo dono** |
| C. Construir primeiro, documentar depois | Código validado vira spec e testes | O mais ágil; perde a prova de que o teste falhava antes do código | descartada |

## 5. Desenho

```
intent ─► há dúvida se a ideia serve? ─► protótipo descartável ─► humano vê
   └─► há escolha real de caminho? ─► direção ─► humano escolhe
          └─► spec ─► design ─► uma revisão dos dois ─► Gate 1 ─► 1 task ─► PR
```

### 5.1 Uma spec, uma task

O `arquiteto` só separa por um destes motivos, escrito na tabela "Tasks" do design, na coluna nova "Por que é separada":
- **vai ao ar antes:** a parte precisa estar na principal ou no ambiente antes do resto;
- **risco a provar:** uma incerteza técnica que, se falhar, muda o desenho;
- **tamanho:** a estimativa passa muito de 1.500 linhas de produção. O corte é por comportamento que funciona sozinho, nunca por camada.

Camada, tela, arquivo, número de regras e "facilitar a revisão" não são motivos.

**Dentro da task**, trabalho grande anda em passos: o `arquiteto` ordena os critérios, e cada passo tem o seu `test(red):` e `feat(green):` na mesma branch. O `revisor` `diff` entra uma vez, no fim. Para isso o `verifica-red.sh` muda um pouco: critério de passo seguinte vira aviso durante a task, e o `verify.sh` completo continua exigindo todos no fim. (Emenda da implementação, 2027-01-01: o texto aprovado dizia que nenhum script mudaria; o teste mostrou que o primeiro passo ficava bloqueado.)

O `revisor` passa a apontar o contrário de hoje: task separada sem motivo válido é achado Importante. O `verifica-artefato.sh design` bloqueia design com 2 ou mais tasks e coluna vazia; a primeira linha da tabela não precisa de motivo.

### 5.2 Uma intent, uma entrega

Saem o limite de 8 tasks e a divisão obrigatória. O `arquiteto` pode sugerir dividir quando uma parte tem uso real sozinha, e diz o custo: cada entrega repete o ciclo. Quem decide é o humano; sem a escolha dele, é uma entrega só.

### 5.3 Ver antes de escrever

Quando a dúvida é se a ideia serve (tela, fluxo, formato, integração), o orquestrador propõe um protótipo numa frase, e faz com o sim do humano.
- Fica em `agentic/.estado/prototipos/<nome>/`, fora do git. Sem RED, sem revisor, sem documento.
- Não usa dado nem credencial de produção, e gatilho N3 continua parando.
- O que o humano concluiu vira `N<n>` e alimenta a spec. O código não entra na branch, e o RED é escrito sem ele.

### 5.4 Direção só com escolha real

Há direção quando o pedido trouxe material técnico ou quando há dois caminhos viáveis que mudam negócio, risco, custo, prazo ou escopo. Sem isso, a fase não existe: o `arquiteto` escreve o caminho numa linha do "Resumo para o Gate 1" do design. Não vai na intent, porque o `dominio` não trata de arquitetura. O orquestrador decide pela intent; na dúvida, pergunta ao humano.

O limite da direção passa de ~150 linhas para ~8 KB: linhas não seguram tamanho.

### 5.5 Spec e design numa revisão só

1. O `dominio` escreve a spec, e o `verifica-artefato.sh spec` roda como hoje.
2. Pergunta cuja resposta mudaria o design vai ao humano antes do design. As outras esperam o Gate 1.
3. O `arquiteto` é o primeiro leitor crítico da spec: o que não dá para construir volta ao `dominio` antes de ele desenhar.
4. O `revisor`, no modo `design`, revisa os dois num parecer, com a adequação primeiro. O modo `spec` deixa de existir.
5. Cada achado volta ao autor do artefato. Spec corrigida só volta ao `arquiteto` se a correção alcança o design.

A contagem da 3ª devolução passa a ser do conjunto. Com o Gate 1 delegado, vale o mesmo parecer único.

### 5.6 Depois de aprovado

Vale a partir do parecer `APROVADO` de spec e design, também para análise externa que o humano trouxer. O orquestrador separa o que chegou em três listas e as mostra antes de despachar:

| Chegou | O que acontece |
|---|---|
| **Defeito:** construído como está, sai errado, inseguro ou impossível | corrige, com revisão do delta |
| **Texto:** clareza, divisão de regra, formato | entra com a próxima correção, sem rodada; sem ela, não entra |
| **Funcionalidade nova** | próxima intent. O humano pode incluir agora, com o custo dito antes: regras, tasks e rodadas a mais |

### 5.7 Trilha enxuta

"Cabe numa task" deixa de separar as trilhas, porque quase toda spec passa a caber. O critério vira: **uma task, caminho claro e regras já ditas no pedido**, sem gatilho N3 além do acréscimo a contrato público. Se é preciso levantar regra de negócio ou escolher caminho, é trilha padrão.

### 5.8 PR por intent como padrão

O `bootstrap/config.padrao` passa a `PR_POR="intent"`, e a entrevista o recomenda quando há plataforma de PR; sem ela, grava `task`. Chave ausente continua valendo `task`, então nenhuma instância existente muda sozinha.

### 5.9 Emenda de 2027-01-01: a direção deixa de ser documento

Pedido do dono: o objetivo é remover atrito, e o `arquiteto` já tem documento para escrever. Substitui 5.4 no que conflita.
- Havendo escolha real, o `arquiteto` abre o próprio `design.md` só com "Caminho" e "Visão geral"; o humano escolhe; depois da spec, ele completa o mesmo arquivo.
- Saem o `direcao.md`, o modo `direcao` do `revisor` e o campo `**Direção:**` da spec. A adequação é conferida uma vez, no modo `design`.
- **Custo aceito:** ninguém revisa a recomendação antes de o humano escolher.

A revisão da branch trouxe mais estes ajustes:
- cada item da lista "Para o arquiteto" tem destino no design, e o `revisor` recebe a lista. O `arquiteto` tenta derrubar o próprio desenho antes de entregar. Não há lista fixa de casos: o kit serve a qualquer projeto, e caso típico vai no perfil;
- na trilha enxuta, o `revisor` também pergunta primeiro pela adequação, o documento ganha "Padrões assumidos", e mudança com `## Passos` tem revisão obrigatória;
- a spec devolvida pela segunda vez pelo `arquiteto` vai ao humano, e funcionalidade incluída depois do Gate 1 entra como Emenda, com revisão do delta e aprovação;
- `RED-corrigido:` de um passo continua valendo quando o RED do passo seguinte toca o mesmo arquivo.

## 6. O que muda em cada arquivo

| Arquivo | Muda |
|---|---|
| `core/papeis/arquiteto.md` | regra de separar; passos dentro da task; leitura da spec; sai o limite de 8 tasks |
| `core/papeis/revisor.md` | modo `design` cobre a spec; separação sem motivo é achado; sai "largo demais" |
| `core/papeis/dominio.md` | próximo passo depois da spec é o `arquiteto` |
| `core/processo/ciclo.md` | tabela de fases; "Direção"; "Protótipo" e "Depois de aprovado" (novas); trilha enxuta; 3ª devolução |
| Templates | coluna em `design.md`; entregas em `direcao.md`; modos em `brief.md` e `parecer.md` |
| `mecanismos/scripts/verifica-artefato.sh` | coluna vazia com 2 ou mais tasks bloqueia; tabela sem a coluna só avisa |
| `mecanismos/scripts/verifica-red.sh`, `verify.sh` | critério de passo seguinte só avisa durante a task; o completo exige todos |
| `bootstrap/` | padrão e entrevista do `PR_POR` |
| Adaptadores, README, site, `coerencia-kit.Tests.sh` | acompanham |

## 7. Ordem e validação

1. **Tasks** (5.1, 5.2, 5.7 e 5.8), num commit que já vale sozinho.
2. **Planejamento** (5.3 a 5.6).
3. **Prova:** numa cópia isolada, repetir até o Gate 1 a intent que motivou a issue #59. Comparar com a primeira aprovação do kit: 15 tasks, 22 despachos, 5 devoluções.
4. **Uso real:** nas 3 specs seguintes, medir como na seção 2. Referência das specs com 2 ou mais tasks: 4,4 tasks por spec, 143 min de execução e 4,4 devoluções por mil linhas. Se as devoluções subirem, ou o verify completo passar a achar defeito que o `revisor` `diff` deixou, rever o teto de 1.500 linhas.

## 8. O desconfortável, declarado

- A comparação não é controlada. As tasks grandes eram de specs com uma task só, que podiam ser mais simples.
- O teto de 1.500 linhas é o que já se viu: a maior task medida teve 1.630 linhas de produção. Acima disso não há dado.
- Revisão de um diff grande pode deixar passar mais. As devoluções medidas não mostram isso, mas elas contam o que foi achado, não o que escapou.
- Revisar spec e design juntos troca duas esperas por um risco: erro na spec descoberto com o design pronto. A direção, a leitura do `arquiteto` e as perguntas antes do design reduzem esse risco, não o eliminam.
- Protótipo bom convida a aproveitar o código. Só a revisão impede; nenhum script confere.
- Quase tudo aqui é verificado por revisão. Mecanismo só há em dois pontos: a coluna da tabela de tasks e a conferência dos passos.

## 9. Fica para quem implementa

A redação das regras, as mensagens do script e a divisão em commits dentro de cada parte.

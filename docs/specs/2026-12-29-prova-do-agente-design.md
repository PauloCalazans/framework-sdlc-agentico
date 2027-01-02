# A prova da task é a do agente, e o verify final confere — Design

**Data:** 2026-12-29
**Status:** aprovado (2026-12-29: prova por task configurável; dispensar o completo, só por decisão registrada)
**Emenda (2027-01-02, decisão do dono):** com `PROVA_DA_TASK=agente`, nenhum papel roda a prova por script dentro da task. Cai o primeiro ato do `dev` (5.1); os testes que ele roda à mão ficam, e a prova por script é uma, a do completo, antes do PR. O texto mandava o papel rodar o script que a configuração dispensava, e a suíte de coerência só conferia se a chave era citada. `verifica-red.sh --da-task`, a prova na própria árvore (5.2), saiu do script.
**Autor:** mantenedor do framework (decisões) · Claude (redação e análise)
**Origem:** pedido do dono em 2026-12-29: parar de cobrar a prova por script em cada task, ficar com a do agente, rodar o completo no fim, e o verify do fim conferir que os testes falhavam antes do código. Sem que o pré-PR vire o novo gargalo. Continua `2026-12-28-fim-da-serie-design.md` e `2026-12-28-prova-sem-repeticao-design.md`.

## 1. Intenção

Dentro da task, ninguém espera um script provar o que o agente acabou de ver. No fim da série, antes do PR, uma checagem só garante as duas coisas que importam: tudo passa agora, e cada teste novo falhava antes do código.

## 2. O que foi medido

O que a prova por task barrou, em todas as sessões de duas instâncias (uma Python com banco, outra Java com Flutter) guardadas na máquina do dono:

| Prova | Confirmou | Barrou |
|---|---|---|
| GREEN | 191 arquivos | 5, todos por faltar a variável do banco de testes; nenhum teste falhando |
| RED | 516 arquivos | 31: 21 pela mesma variável, 2 classes base sem caso próprio, 8 em que nada foi provado (4 com erro nos testes ou na migração; dos outros não se achou o motivo) |

Nenhum teste comum foi pego passando no RED. Limite: saber da conferência pode ter feito os agentes caprichar.

O que o fim da série teria de provar se nenhuma task provasse nada, numa série real de 10 tasks (22 commits RED, 49 arquivos Dart e 63 Java):

| Como | Tempo a mais no pré-PR (estimativa) |
|---|---|
| Um arquivo por vez | cerca de 2h30 (45 s por arquivo Dart e 104 s por Java, medidos noutras tasks) |
| Em lote | cerca de 1h30 (10 s e 69 s, mais a cópia isolada de cada commit) |

O completo, sem isso, leva 1h17 numa instância e cerca de 35 min na outra. Na primeira, 96% dele é a suíte do backend, um teste por vez.

## 3. Objetivos, não-objetivos e anti-objetivos

**Objetivos**
1. Nenhum papel espera uma prova que repita a rodada que ele mesmo precisa fazer.
2. O verify final bloqueia o PR se algum teste do RED não falhava antes do código.
3. O pré-PR não ganha tempo por causa do objetivo 2, quando o fluxo foi seguido.
4. O teste malfeito é pego pelo `dev`, na task, e não no fim.

**Não-objetivos**
- Juntar papéis; meta de tempo; mudar gates ou escopo; deixar mais rápida a suíte de um projeto; levar o completo para a CI (decisão do dono, à parte).

**Anti-objetivos**
- Aceitar a palavra do agente como prova do RED: quem registra é sempre o script, a partir de uma execução.
- Segundo completo por causa de um RED reprovado.

## 4. Abordagens

| | O que muda | Troca | Escolha |
|---|---|---|---|
| A | o fim da série prova todos os RED | a espera sai das tasks e vai inteira para o pré-PR: de 1h30 a 2h30 na série medida | Descartada |
| B | a primeira rodada do `dev`, que ele precisa fazer para ver os testes falharem, é feita pelo script e fica guardada; o fim só prova o que faltar | o `dev` roda um comando definido, e não um dele | **Recomendada** |
| C | os RED são provados em segundo plano durante a série | dois testes ao mesmo tempo no mesmo banco se atrapalham (há instância em que o comando apaga o banco), e a máquina fica lenta para todos | Descartada |

## 5. Desenho

### 5.1 Quem roda o quê
| Papel | Roda |
|---|---|
| `testes` | os casos novos ou retocados, antes do commit, e vê cada um falhar pelo motivo certo. Não roda mais o `verifica-red.sh` |
| `dev` | **primeiro ato:** `verifica-red.sh --da-task`, sobre o commit RED, antes de tocar no código. Depois, os casos que está fazendo passar; na entrega, os arquivos de teste da task e, uma vez, os do `## Impacto` que ela não cita, com a saída no relatório |
| `revisor` | os ataques dele; lê a saída do `dev`, sem repetir |
| Verify final | o completo: os RED que ainda não têm prova e a stack |

- Se um teste passa no primeiro ato do `dev`, ele não codifica: devolve `BLOQUEADO` com o arquivo, e o `testes` corrige. É o isolamento dos papéis fazendo o trabalho dele.
- `verify.sh --rapido` e `--revisor`, na task, não rodam teste: `hooks`, `escopo`, `decisoes`, `red` sem execução (RED sem código de produção, vínculo CA → teste, asserção removida) e `skip-marcadores`. Segundos, e não minutos. A última linha diz isso: `VERIFY DA TASK: OK (testes não rodados: a prova é a do dev; <n> arquivo(s) do RED sem prova guardada)`.

### 5.2 A prova no lugar
- Quando o HEAD é o commit RED (ou só mudou `agentic/projeto/` desde ele) e a árvore está limpa, o `verifica-red.sh --da-task` roda na própria árvore de trabalho, sem criar a cópia isolada nem repetir o preparo. O ambiente já está pronto. A árvore de trabalho nunca é removida, e relatório versionado não é apagado (nesse caso, sem lote).
- Vale o mesmo critério de hoje: falha própria no relatório ou no código de saída, em lote quando `TESTE_<n>_LOTE` está configurado, com o motivo em `red-casos.txt`.
- A prova é guardada como hoje (por commit e por conteúdo), então o verify final a encontra e não roda de novo.
- No lugar, só vale resultado que conclui: passou, ou falhou com o `TESTE_<n>_RC_RED` e o resumo de uma ajuda que separa falha de ambiente (`red-<nome>: … -> <código>`), com a árvore ainda no RED depois da execução. Falha só com `<error>` (`--error-red`) não conclui quando o executor tem preparo. O resto é refeito na cópia, com o preparo.
- Fora dessa condição, a cópia isolada continua sendo usada.
- Ganho a medir antes de integrar: os mesmos arquivos, no lugar e na cópia.

### 5.3 O verify final
- A etapa `red` do completo já percorre a série inteira. Ela passa a ser a única que bloqueia por falta de prova: o que o `dev` provou sai `já provado`; o que falta roda ali, em lote quando houver.
- Em cada RED, diz antes quantos arquivos vai provar; a última linha do verify da task já dava o total.
- A `stack` roda mesmo com o `red` vermelho, como hoje: uma passada mostra tudo.

### 5.4 RED reprovado no fim
Nesse ponto o commit RED já tem código em cima, e a história não é reescrita. Duas saídas:
- **Teste malfeito:** o `testes` o corrige num commit `test:` com o trailer `RED-corrigido: <arquivo> em <sha>`; só vale em executor que separa "o teste falhou" de "não rodou", como na prova no lugar. O verify põe a versão corrigida no commit RED e roda: ela tem de falhar ali e passar no HEAD. Não vale se outro RED mudou o mesmo arquivo depois: a falha pode ser dos casos dele.
- **Não havia o que falhar** (classe base, caracterização no commit errado) ou a versão corrigida não compila no commit antigo: o trailer `RED-dispensado: <arquivo> em <sha> (<R-n | D<n> | D:<slug> | Emenda n>)`, com a referência registrada antes, como no `Assercoes-removidas:`. O PR lista cada dispensa.

O completo que falhou só em `red`, em `stack` ou nos dois aceita a correção sem repetir a suíte: a etapa `red` roda de novo só o que faltou, e o resto segue a regra do fim da série (`VERIFY DA SÉRIE: OK`).

### 5.5 Configuração
- `PROVA_DA_TASK` no `agentic/config`: `agente` (também quando ausente) ou `script`, que mantém a prova por script em cada task, como está hoje nesta branch.
- Vale com qualquer `PR_POR`. Com `PR_POR=task`, o completo já roda antes do PR de cada task.
- Publicar sem o completo segue possível, por decisão do humano em `agentic/projeto/decisoes/<slug>.md`, citada no PR. Sem script novo.
- O lote e a prova por conteúdo continuam: encurtam o primeiro ato do `dev` e o que sobrar para o fim.

### 5.6 O pré-PR
Com 5.2, o pré-PR passa a custar a suíte do projeto. O que cabe ao kit:
- a entrevista pergunta se a suíte roda em paralelo, com um banco por processo, e o `config.padrao` explica como dizer isso no `CMD_VERIFY_STACK`;
- um completo só por série, como já está.

**Adiantar o completo para durante a última revisão: fora.** Pouparia o tempo da revisão, mas qualquer correção pedida nela obrigaria a repetir o completo, e os dois disputariam o mesmo banco de testes.

## 6. Como isso se prova
- Testes antes do código: árvore limpa no commit RED roda no lugar e guarda a prova; com mudança de código, usa a cópia; árvore suja não vale; `--rapido` e `--revisor` não executam teste; o completo roda só o que falta; RED que passa bloqueia no fim; versão corrigida que falha no commit RED é aceita, e a que passa não; dispensa sem referência registrada bloqueia; completo vermelho só em `red` não pede outro; `PROVA_DA_TASK=script` igual a hoje.
- Medido em 2026-12-29 num clone, com um RED real de 17 arquivos Flutter, uma rodada de cada, 17 de 17 provados nas três:

| Como | Tempo |
|---|---|
| Na cópia isolada, um arquivo por vez | 699 s |
| No lugar, um arquivo por vez | 646 s |
| No lugar, com `TESTE_<n>_LOTE` (conversor de teste, JSON para JUnit) | 109 s |

  A cópia pesa pouco: o custo é subir o executor uma vez por arquivo. Sem o lote, o primeiro ato do `dev` continua caro nesse tipo de executor. O ganho da prova do agente é rodar uma vez só; o do lote é essa vez ser curta.
- Coerência: contratos, ciclo, brief, exemplos, adaptadores e README dizem o mesmo.

## 7. Limites aceitos
- Código editado e desfeito enquanto a prova no lugar roda não é percebido.
- A prova é por arquivo: caso que já passava, ao lado de outro que falha, só a revisão pega.
- Task com mais de um commit RED: só o último é provado no lugar; os anteriores, na cópia.
- Com `PR_POR=task`, completo vermelho só em `red` roda a stack de novo na vez seguinte: a correção sem repetir a suíte é da série.
- Quebra fora da área da task aparece só no fim da série.
- O GREEN da task é a palavra do `dev`, com a saída no relatório, até o completo.
- Se o `dev` pular o primeiro ato, nada bloqueia na task: o fim da série prova, e a espera aparece lá. A linha do `verify.sh --rapido` mostra quantos arquivos faltam.
- A prova no lugar usa o ambiente do agente: sobra local (banco velho, `.env`, compilação antiga) pode fazer um teste falhar por outro motivo, e o preparo não roda: com o ambiente fora do ar, a exceção gravada como `<failure>` (Gradle, ou conexão aberta no corpo do teste) conta como RED. O motivo fica no `red-casos.txt`, que o `dev` e o revisor leem.

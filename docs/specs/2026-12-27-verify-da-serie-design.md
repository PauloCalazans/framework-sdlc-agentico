# Verify da série — Design

**Data:** 2026-12-27
**Status:** aprovado (2026-12-27)
**Autor:** mantenedor do framework (decisões) · Claude (redação e análise)
**Origem:** pedido do dono em 2026-12-27: "tratar o ciclo inteiro como alvo da verificação, dessa forma as tasks seguiriam o ciclo deixando o verify apenas para o full, as correções seriam uma rodada extra pegando todos os defeitos da série".

## 1. Intenção

Numa série longa, o tempo vai para a suíte, não para o trabalho. O que se quer: **cada task anda com RED, GREEN e revisão, e a suíte inteira roda no fim, sobre a série pronta**. O que a suíte achar é corrigido de uma vez.

## 2. O que foi medido (duas instâncias, 26 e 27/12)

| Fato | Dado |
|---|---|
| Suíte rodada dentro das tasks, numa série de 11 tasks aprovadas | pelo menos 11 h, contando só o último log de cada task |
| Devoluções do revisor `diff` nessa série que vieram do verify | 0 de 8; todas saíram da leitura do código |
| Defeitos reais que só o verify pegou na outra instância | pelo menos 4 no histórico: 3 em teste global de contrato OpenAPI, 1 por esgotamento de conexões com a suíte inteira |
| Verify no meio da série reprovando o que ainda não era para estar pronto | 1 vez: cobertura abaixo do mínimo por causa dos stubs das tasks seguintes |
| Verify completo que para na primeira falha | nas duas instâncias (`&&` no comando; `set -e` no script) |
| Decisão do humano de deixar o completo para o fim da trilha | em duas instâncias, aplicada por fora do kit |

## 3. Objetivos, não-objetivos e anti-objetivos

**Objetivos**
1. Com `PR_POR=intent`, na trilha padrão, nenhuma task roda a suíte (nem `CMD_VERIFY_STACK`, nem `CMD_VERIFY_RAPIDO`).
2. Cada task prova por mecanismo que os testes dela falhavam no RED e **passam no GREEN**.
3. O completo roda no fim da série, sobre a branch da última task.
4. Os defeitos do completo e os Menores guardados das tasks saem numa lista única e são corrigidos numa rodada só.

**Não-objetivos**
- `PR_POR=task`, trilha enxuta e trilha rápida: nada muda, inclusive `VERIFY_REVISOR` e `CMD_VERIFY_RAPIDO`. Cada PR delas vai direto para a principal.
- Tirar a revisão por task ou adiar Crítico e Importante para o fim (§4, B e C).
- Deixar a suíte de um projeto mais rápida; mexer nas instâncias.
- Trava do verify por máquina e prova por etapa.

**Anti-objetivos** (falha mesmo que funcione)
- Task dada como verde sem que os testes dela tenham rodado, ou sem dizer isso na última linha.
- Série chegando ao PR sem um `VERIFY: OK` do completo.
- Papel precisando saber qual é o modo do projeto para escolher o comando.
- Regra nova contradizendo regra antiga em qualquer arquivo do kit.

## 4. Abordagens

| | Na task | No fim da série | Troca | Escolha |
|---|---|---|---|---|
| A | revisão; Crítico e Importante corrigidos na hora | completo; falhas dele + Menores | o defeito que só a suíte pega aparece tarde | **Escolhida pelo dono** (2026-12-27) |
| B | revisão; só Crítico corrigido na hora | completo; Importantes, Menores e falhas | as tasks seguintes são construídas sobre o defeito | Descartada |
| C | sem revisão | revisão e completo | uma revisão da série inteira (88 arquivos na série medida) | Descartada |

## 5. Desenho

```
cada task:   RED → GREEN → revisão → (corrige Crítico/Importante) → próxima
fim:         completo → lista única → correção → revisor confere → completo → PR
             (completo verde e nada a corrigir: direto para o PR)
```

### 5.1 A prova da task

Com `PR_POR=intent` e task da trilha padrão (sem `**Trilha:** enxuta`), `verify.sh --rapido` e `verify.sh --revisor` rodam a **prova da task**. Os papéis continuam chamando o mesmo comando de hoje; quem escolhe é o mecanismo. `verify.sh` sem opção é sempre o completo. Vale também para a primeira task e para spec de uma task só. `VERIFY_REVISOR` e `CMD_VERIFY_RAPIDO` não são lidos nesse caso.

**Base da task:** o ponto de divergência com a `**Base:**` (local ou `origin/`) ou, sem `**Base:**`, com a principal. `**Base:**` declarada e ausente nos dois lugares bloqueia, com o nome da branch. A prova é local: a CI roda o completo, que segue sem depender dessa ref.

| Etapa | O que confere |
|---|---|
| `hooks`, `decisoes` | como hoje |
| `escopo` | só o `## Arquivos` **desta** task, contra a base da task (hoje é a união da série) |
| `red` | roda a prova do RED só dos commits `test(red):` desta task. O que não roda teste continua conferido na série inteira, como hoje: vínculo CA → teste, "código sem RED", contagem de asserções e busca da referência que autoriza remoção |
| `skip-marcadores` | contra a base da task |
| `green` (nova) | os testes da task passam em HEAD (§5.2) |

- **Por que a série na parte barata:** uma task pode citar com `→ test:` o teste do RED de uma anterior, não pode tirar asserção dele, e a decisão que autoriza uma remoção está no registro do Gate 1, na branch da primeira task.
- **Task sem `test(red):` próprio**, só com testes herdados da série: passa, como hoje, com o aviso `RED herdado: <arquivos>`, e o revisor julga se faltou RED.
- **Contagem de asserções em lote:** uma leitura do git por revisão, em vez de vários processos por arquivo. Sem isso, a etapa volta a crescer com a série: passou de 100 s com 12 tasks e tudo em cache (máquina carregada); no protótipo, a contagem inteira levou 6,7 s.
- Última linha: `VERIFY DA TASK: OK` ou `VERIFY DA TASK: FALHOU em: <etapas>`. Não substitui o `VERIFY: OK`.
- O log é o `verify-rapido.log`, para não criar mais um arquivo a isentar e a guardar. *(decisão minha)*

### 5.2 A etapa `green`

- **Que arquivos:** a união, sem repetir, dos arquivos de teste com asserção tocados pelos `test(red):` da task e dos citados nela com `→ test:` e `→ test (existente):`. `→ test: nenhum` não entra.
- **Como roda:** pelo mesmo caminho da prova do RED (`TESTE_<n>_COMANDO`; sem executor, `CMD_TESTE_ARQUIVO`), com o mesmo preparo, num worktree isolado em HEAD. RED e GREEN ficam com a mesma condição: só o código mudou. Também evita que o Gradle, sem nada a refazer, não regrave o relatório e a ajuda `red-junit.sh` acuse que nada rodou. *(decisão minha; custo: preparo e compilação do zero a cada prova)*
- **Resultado:** só código 0 é GREEN. O 126 das ajudas (nada rodou, zero casos) bloqueia com mensagem própria. Todos os arquivos rodam, mesmo depois de uma falha.
- **Sem executor e sem `CMD_TESTE_ARQUIVO`:** não cai na suíte inteira. O arquivo sai como `degradado: <arquivo> sem executor`, e a última linha vira `VERIFY DA TASK: OK (degradado: <n> arquivo(s) sem prova do GREEN)`. O revisor roda esses arquivos à mão. *(decisão minha)*
- **Árvore suja:** mudança não commitada fora de `agentic/.estado/` e `agentic/projeto/` bloqueia, porque a prova é do commit.
- **Task sem teste a provar** (só `nenhum`, ou remoção de comportamento): a etapa diz isso e passa.
- **Reaproveitamento:** cada arquivo provado fica guardado junto das outras provas (`<git-common-dir>/agentic/`), com a árvore do HEAD, o arquivo e a assinatura do caminho de prova. O revisor, no mesmo commit, vê `já provado` e não roda de novo; quem escreveu a prova foi o mecanismo, não o relatório do autor. `AGENTIC_VERIFY_SEM_CACHE=1` refaz. *(decisão minha)*
- No laço, o `dev` roda direto os testes que está fazendo passar e usa a prova da task antes de entregar.

### 5.3 O fim da série

Com o revisor `diff` aprovado na última task, o orquestrador:

1. **Roda o completo** na branch da última task. Ele confere a série inteira contra a principal, como hoje.
2. **Monta a lista** `NN-defeitos-da-serie.md` no registro de execução. Cada linha: ID, origem (`completo` ou task e ID do Menor), evidência, o que precisa passar a ser verdade.
   - Antes de fechar a lista, confere no log que todas as partes da stack rodaram. A que ficou de fora porque uma anterior falhou é rodada à parte.
   - Para achar a task de origem de uma falha, roda só aquele teste no worktree de cada task. É opcional.
   - Cada Menor leva `corrigir` ou `PR`, com o motivo. É escolha do orquestrador.
3. **Lista vazia** (completo verde e nenhum Menor a corrigir): publica.
4. **Rodada de correção:** na branch da última task, com o escopo da série. O que é defeito de teste vai antes ao `testes`; o resto, ao `dev`, com a lista inteira no brief e o comando de cada teste dela.
5. **O revisor confere a correção:** só o delta e a lista, item por item, rodando os testes da lista.
6. **Completo de novo.** Verde: commit `docs(task): <spec> publicada`, push e PR, como hoje. Vermelho: volta ao passo 2.

**O comando na correção continua o mesmo.** Com a task da branch em `**Status:** em-revisão`, `--rapido` e `--revisor` conferem a série em vez da task: `hooks`, `decisoes`, `escopo` pela união, `red` e `skip-marcadores` contra a principal, sem `green`. A última linha é `VERIFY DA CORREÇÃO: OK (testes não rodados; o completo é a prova)`. O modo sai do Status, que o orquestrador já grava quando a revisão aprova a task. *(decisão minha)*

**Ordem dos passos 5 e 6:** o revisor vem antes do segundo completo porque é ele quem mais devolve (8 devoluções em 21 pareceres na série medida); o contrário gastaria um completo a cada devolução. *(decisão minha)*

**3ª devolução:** a série é um artefato próprio, com contagem do zero. Contam o completo vermelho por defeito da série e o parecer `DEVOLVIDO` da correção. Na 3ª, para e pergunta ao humano, como já é regra. Completo interrompido ou vermelho por ambiente, com a prova que o ciclo já exige, não conta.

**Menor na task:** continua sem abrir rodada. Se a task tiver outra correção, vai com ela; senão, vai para a lista da série, e não mais direto para o PR.

### 5.4 O que o projeto precisa garantir

Entra no comentário do `bootstrap/config.padrao` e na entrevista. `Verificado por:` revisão, com a conferência do log no passo 2.
- `CMD_VERIFY_STACK` roda todas as partes mesmo quando uma falha, e sai diferente de zero no fim.
- Se ele recorta pelo diff, recorta pela lista `AGENTIC_ALTERADOS` (a série contra a principal), nunca pela `**Base:**` da task. Pela base, o completo final só testaria o que a última task tocou.

### 5.5 Textos que mudam

- **`ciclo.md`:** fases 4 a 6, "PR por intent", "Verificação", a regra do Menor e a da 3ª devolução.
- **Papéis:** `dev.md` e `revisor.md` descrevem o que o comando roda em cada modo. `arquiteto.md`: task que mexe em contrato com teste global (OpenAPI, arquitetura) cita esse teste num CA de não regressão, `→ test (existente):`, e ele entra na prova da task. É o que pode trazer de volta para a task 3 dos 4 defeitos medidos. Só cita a partir da task em que o teste já pode passar: o `green` roda o arquivo inteiro, e stub de task futura o reprovaria. Citado cedo demais, o orquestrador move a citação por Ruling.
- **Templates:** `task.md` (o critério passa a `verify.sh --revisor` verde), `brief.md` ("Ao receber", correção da série), `pr.md` (a rodada da série na evidência), `parecer.md`.
- **Adaptadores, `config.padrao`, `entrevista.md`, `README.md`:** onde citam os níveis do verify.
- **Dois acréscimos no mesmo passe:**
  - no brief de correção, uma linha: além do caso citado, procurar o mesmo defeito nos outros lugares e listar os conferidos (numa task, três devoluções vieram do mesmo padrão);
  - no `ciclo.md`, junto do "Registro do Gate 1", a frase já aprovada pelo dono em 26/12: "Falta no esqueleto achada depois do Gate 1: o `arquiteto` completa num `chore: contrato executável` antes do RED da task, com Ruling."

## 6. Como isso se prova

Testes em sh, no padrão `tl_espera`, com o repositório de teste em série de duas tasks:
- `--rapido` e `--revisor` com `PR_POR=intent` não chamam nenhum dos dois comandos de stack; sem opção, chama o completo.
- A task 2 que toca arquivo só da task 1 falha no `escopo`; no completo, passa pela união.
- `green`: teste que passa; que falha; dois arquivos com o primeiro falhando (os dois rodam); 126; sem executor (degradado na última linha); árvore suja; só `nenhum`; `→ test (existente)`; `→ test:` de task anterior da série.
- `green` reaproveitada no mesmo commit; refeita com commit novo, com executor mudado e com `AGENTIC_VERIFY_SEM_CACHE=1`.
- `red`: a task 2 que tira asserção de teste da task 1 falha; a remoção autorizada por decisão registrada na task 1 passa; a task sem RED próprio passa com o aviso; o RED da task 1 não é rodado de novo.
- Correção: com a task em `em-revisão`, arquivo de outra task da série passa no escopo, nenhum teste roda e a última linha diz isso.
- `**Base:**` ausente: a prova da task bloqueia; o completo roda.
- `PR_POR=task`, trilha enxuta e trilha rápida: os testes atuais passam sem alteração.
- `coerencia-kit.Tests.sh`: um caso por regra nova, dos dois lados. `sh scripts/verify.sh` → `verify: OK`.

## 7. O desconfortável, declarado

- **Regressão fora dos testes citados só aparece no fim.** É a troca aceita. Dos 4 defeitos medidos, o esgotamento de conexões continuaria chegando tarde.
- **"Uma rodada" é a meta, não garantia.** Um defeito pode esconder outro, e o segundo completo pode falhar.
- **Lint, tipos e cobertura também ficam para o fim.** Projeto que os quer por task põe o comando no perfil do `dev`.
- **Um arquivo de teste muito grande pesa na prova.** O maior da série medida levou cerca de 10 min.
- **Projeto sem executor nem `CMD_TESTE_ARQUIVO` ainda roda a suíte no RED**, uma vez por commit RED, como hoje. A entrevista avisa ao escolher `PR_POR=intent`.
- **O ganho total não foi medido.** A conta de 11 h é o que deixa de rodar nas tasks; falta descontar as provas da task e os completos do fim. Só a etapa `red` foi medida (27/12, clones descartáveis da série de 12 tasks, 60 pares RED × arquivo em cache, os dois lados ao mesmo tempo numa máquina carregada, uma execução): 217 s antes, 78 s depois; na prova só da última task, rodada em seguida, 57 s.
- **O completo final continua longo.** Se a ferramenta o interromper, ele recomeça.
- **Muda instância que já usa `PR_POR=intent`** na próxima atualização do kit, sem chave para voltar ao fluxo antigo.

## 8. Deixado ao construtor

- Como passar aos scripts a base da task junto com a da série, e onde mora a etapa `green` (script próprio ou parte do `verifica-red.sh`), sem duplicar a execução por executor.
- O nome do arquivo das provas do GREEN e a redação das mensagens.
- A redação final do `ciclo.md`, curta, sem repetir regra.
- A divisão em tasks do plano.

## 9. Ajustes depois da implementação

- **Task reaberta antes do fim da série** volta a `pendente`: em `em-revisão`, a prova não rodaria os testes dela.
- **Correção com o PR aberto:** `publicada` liga a conferência da correção, como `em-revisão`.
- **Principal no meio da série:** pode entrar direto em qualquer task (aconteceu duas vezes numa instância); a prova desconta o que veio dela, pela árvore da base já mesclada com a principal (`git merge-tree`). Conflito com arquivo de outra task se resolve na branch da task dona.
- **Task sem RED próprio nem herdado:** código nela bloqueia, com a mesma regra do GREEN sem RED.
- **Limite aceito:** teste existente que se pula sozinho no ambiente conta como GREEN na prova da task.

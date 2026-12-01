# PR por intent — Design

**Data:** 2026-12-01
**Status:** aprovado (2026-12-01)
**Autor:** mantenedor do framework (decisões) · Claude (redação e análise)
**Origem:** pedido do dono em 2026-12-01: "Ajustar formato de PR do framework para ser configurável permitindo ser por intent ou por task, hoje está apenas por tasks."

## 1. Intenção

Muitas vezes uma task não se sustenta sozinha, e o PR dela também não. O humano acaba validando no Gate 2 vários PRs complementares e precisa montar o conjunto na cabeça. O que se quer: **o humano integra uma entrega completa**. Com a opção ligada, um intent (na prática, uma spec) chega como um PR só. O modo por task continua sendo o padrão.

## 2. Como é hoje (medido em `origin/main`, e274f4d)

| Fato | Fonte |
|---|---|
| Uma branch por task, com o nome do `**Branch:**` da task | `core/processo/ciclo.md:90` |
| O template de PR descreve uma task: uma task de origem, um RED/GREEN, as Rulings dela | `core/templates/pr.md` |
| A task seguinte sai da principal depois que a anterior é integrada; só no modo automático **e** com plataforma de PR pode sair da branch da anterior (`**Base:**`), e ainda assim cada task tem o seu PR (`Empilhado sobre:`) | `ciclo.md:30`, `ciclo.md:91`, `ciclo.md:99` |
| Cada branch está ligada a **uma** task: `agentic_task_da_branch` devolve a primeira task cujo `**Branch:**` casa | `mecanismos/scripts/lib-agentic.sh:45` |
| Enquanto a `**Base:**` não está na principal, o verify compara com ela; se a ref não existe (local nem `origin/`), compara com a principal | `lib-agentic.sh:83`, `verify.sh:97-111` |
| `verifica-escopo.sh` recebe uma task e confere o `## Arquivos` só dela; a pasta da spec é isenta | `verifica-escopo.sh:2-19` |
| O vínculo critério → teste do `verifica-red.sh` lê os critérios de uma task (`AGENTIC_TASK` ou `agentic_task_da_branch`) | `verifica-red.sh:27`, `:57` |
| Não existe regra de divisão de tasks por assunto, só um teto de tamanho ("Nunca faz: task cujo escopo não cabe numa revisão atenta") | `core/papeis/arquiteto.md:44`; hipótese H3 no vault, aberta |

O que o modo por intent quebra se só mudarmos o texto: no PR único, da última branch contra a principal, a CI conferiria escopo, RED e vínculo **só da última task**. As tasks anteriores chegariam à principal sem CI. Pior: uma CI sem a ref da branch anterior compararia com a principal e acusaria os arquivos das outras tasks como fora do escopo.

## 3. Objetivos, não-objetivos e anti-objetivos

**Objetivos**
1. Chave `PR_POR` no `agentic/config`: `task` (padrão; ausente vale `task`) ou `intent`.
2. Com `intent`, as tasks de uma spec formam uma série de branches empilhadas, e o orquestrador abre **um PR** só, da branch da última task contra a principal, quando o revisor `diff` aprova a última task.
3. Cada task da série mantém o que tem hoje: branch, worktree, RED/GREEN, verify, revisor `diff` e Rulings.
4. O verify da branch de uma série confere **a série inteira até ali contra a principal** (escopo, RED e vínculo critério → teste de todas as tasks), com o mesmo resultado local e na CI e sem depender de ref remota das branches anteriores.
5. O template de PR comporta várias tasks.

**Não-objetivos**
- Projeto sem plataforma de PR (decisão do dono, 2026-12-01). Lá a integração é `--ff-only` de branch rebaseada, e rebasear a última branch reescreve os commits das anteriores, que o `git branch -d` depois recusa.
- Regra de divisão de tasks por assunto no contrato do arquiteto (H3). É um item separado.
- Revisor final sobre a série inteira.
- Sobrescrever a chave por spec, no design.
- Trilhas enxuta e rápida: têm uma task por mudança, e a chave não muda nada nelas.
- Um PR com mais de uma spec.

**Anti-objetivos** (falha mesmo que funcione)
- Verify verde sem conferir alguma task da série.
- Task chegando à principal sem verify que a cubra no PR.
- Instância sem a chave mudando de comportamento.
- Regra nova contradizendo regra antiga em qualquer arquivo do kit (coerência do kit).

## 4. Abordagens

| | Como | Troca | Escolha |
|---|---|---|---|
| A | Só regra do arquiteto: cada task precisa se sustentar sozinha | Sem configuração nova; não resolve specs que precisam de várias tasks dependentes | Fora desta entrega (H3) |
| B | Uma branch só por intent, com todas as tasks nela | Refaz a ligação branch ↔ task em `lib-agentic`, escopo, vínculo, status, cache do verify e nomes de parecer; risco de verify verde sem conferir uma task | Descartada |
| C | Série de branches empilhadas, com o PR único só no fim | Reaproveita `**Base:**`, a regra de correção por `git merge <anterior>` e "Rulings das anteriores no último PR"; a mudança de mecanismo é só a conferência da série no verify | **Escolhida pelo dono** (2026-12-01) |

## 5. Desenho

### 5.1 Configuração

- `bootstrap/config.padrao` ganha `PR_POR="task"`, com um comentário: `task` = um PR por task; `intent` = um PR por spec, com as tasks em branches empilhadas e só com plataforma de PR (`ciclo.md`, "PR por intent").
- `lib-agentic.sh` ganha `agentic_pr_por`, que imprime `task` ou `intent`. Ausente ou vazio vale `task`. Qualquer outro valor bloqueia (`agentic_falha`) com a lista dos valores aceitos. *(decisão minha: valor errado numa superfície de política não deve degradar em silêncio)*
- `bootstrap/entrevista.md`: a pergunta de Operação passa a incluir "PR por task ou por intent?". O passo que preenche o config grava `PR_POR` e só aceita `intent` com plataforma diferente de `nenhuma`.
- **`intent` com `{{PLATAFORMA_PR}}` = `nenhuma`:** a plataforma está em prosa no `AGENTS.md`, e nenhum script a lê hoje. Fica `Verificado por:` revisão (bootstrap e Gate 2). O construtor confere se `bootstrap/checa-instancia.sh` consegue checar isso barato; se conseguir, entra como aviso, não como bloqueio.

### 5.2 Processo (`core/processo/ciclo.md`, seção nova "PR por intent", e ajustes)

- **Série:** com `PR_POR=intent`, a 2ª task da spec em diante sai da branch da task anterior (`git worktree add … -b <branch> <branch anterior>`) e declara `**Base:** <branch anterior>`, **com ou sem modo automático**.
  - Sem modo automático, o orquestrador pede ao humano antes de começar cada task, como hoje, mas não abre PR entre elas.
  - Com modo automático, encadeia sem pedir.
- **Task intermediária:** com o revisor `diff` aprovado, a task vai a `em-revisão`, e o orquestrador faz o push da branch, sem PR. *(decisão minha: o push é cópia de segurança; a CI não depende dele, §5.3)*
- **Última task:** com o revisor `diff` aprovado, o orquestrador roda o verify completo (que confere a série), faz um commit `docs(task): <spec> publicada` que põe `**Status:** publicada` em **todas** as tasks da série, faz o push e abre **um** PR contra a principal pelo template.
  - Como saber que é a última: é a última task da tabela "Tasks" do design da spec.
  - Se o design ganhar task nova depois disso, é Ruling ou Emenda, como hoje.
- **Gate 2:** um merge, sem squash. Depois dele, o orquestrador remove os worktrees e as branches de **todas** as tasks da série (`git branch -d`). Todas viram ancestrais da principal, porque a série só anda por merge, nunca por rebase.
- **Correção:** se o revisor da série (ou o humano no Gate 2) apontar defeito numa task anterior:
  - a correção vai na branch dessa task, com nova rodada do revisor `diff` dela;
  - ela chega às branches seguintes por `git merge <anterior>` (regra existente, `ciclo.md:91`);
  - nunca vai direto na última branch quando o arquivo é de outra task.
- **Texto que muda junto:**
  - "Branches empilhadas" e "Modo automático" passam a citar o modo por intent como o segundo caso de empilhamento;
  - na fase 6 da tabela da trilha padrão, publicação por task ou por série;
  - em "Status dos artefatos", a série publicada num commit só;
  - "Rulings" → "PR": a regra "no último PR de uma série empilhada" já cobre o caso, e só é preciso conferir a redação.
- Trilhas enxuta e rápida: uma frase dizendo que a chave não as afeta. Spec de uma task só, na trilha padrão, também não muda: a série tem uma task, sem `**Base:**`, e o verify segue o caminho de hoje.

### 5.3 Mecanismo

- **`agentic_serie <task>`** (lib): a partir da task, segue `**Base:**` até a task cujo `**Branch:**` casa com ela, e repete até uma task sem `**Base:**`. Imprime os caminhos da primeira à atual. Bloqueia quando:
  - uma `**Base:**` não casa com nenhuma task;
  - uma `**Base:**` aponta para uma task de outra spec;
  - há ciclo.

  A série é **a task atual e as anteriores**, nunca as seguintes. Ela sai só dos arquivos de task, que entram todos no commit do Gate 1, e não depende de ref no remoto.
- **`verify.sh` com `PR_POR=intent` e task com `**Base:**`:**
  - a base é sempre a principal (`agentic_base` sem `AGENTIC_BASE` vindo da `**Base:**`);
  - o escopo é a **união** dos `## Arquivos` da série;
  - o vínculo critério → teste vale para os critérios de todas as tasks da série;
  - os commits RED conferidos são os de `principal..HEAD`;
  - linha de saída: `série: <n> tasks (<primeira> … <atual>), base: principal`.
- **Troca declarada:** nesse modo, o escopo **por task** deixa de ser conferido por mecanismo. Uma task posterior que toque um arquivo listado só numa anterior passa no verify. Isso fica `Verificado por:` revisão (o revisor `diff` de cada task revisa o intervalo `<Base>..HEAD` dela). O ganho é que o resultado é **o mesmo local e na CI**. *(decisão minha; alternativa descartada: conferir os dois, por task quando a ref da Base existe e a série sempre, o que dá resultados diferentes local e na CI)*
- **`verifica-escopo.sh`:** aceita mais de uma task (`verifica-escopo.sh <task.md>… [base]`). O padrão permitido é a união e a isenção é a pasta da spec (a mesma para a série inteira). A forma do argumento de base fica para o construtor, desde que a chamada atual com uma task continue igual.
- **`verifica-red.sh`:** o vínculo lê os critérios de uma lista de tasks. A forma (`AGENTIC_TASK` com vários caminhos, ou variável nova) fica para o construtor. O cache da prova do RED por SHA não muda.
- **Cache do `VERIFY: OK`:** a chave inclui `PR_POR` e o conteúdo de todas as tasks da série (hoje inclui a task e a config efetiva; conferir se `PR_POR` já entra pela config).
- **`status-projeto.sh`:** a derivação de `em-andamento` ("à frente da `**Base:**`") e de `integrada` (task `publicada` na principal) já serve à série. Nenhuma mudança é esperada; o construtor confirma com um teste.

### 5.4 Template de PR (`core/templates/pr.md`)

- "Origem": `Task:` vira uma lista, com uma linha por task da série, na ordem. `Empilhado sobre:` fica para o modo por task.
- "Evidência": RED/GREEN **por task** (`<task>: RED <sha> · GREEN <sha>`), mais uma saída do `verify.sh`, a da série.
- "Decisões do orquestrador": as Rulings de todas as tasks (a regra atual da série empilhada).
- "Parecer do revisor": `Rodadas:` por task.
- Comentário no topo: quando usar cada forma (`PR_POR`).

### 5.5 Coerência do kit (os dois lados de cada regra)

Arquivos que citam empilhamento ou PR por task (grep de `empilhad|Empilhado sobre|uma branch por task|PR por task|publica os PRs`):
- `core/processo/ciclo.md`, `core/templates/AGENTS.md` (Integração e regra inviolável de branch), `core/templates/task.md` (comentário da `**Base:**`), `core/templates/pr.md`;
- `adapters/claude-code/commands/nova-task.md`, `README.md`;
- `bootstrap/config.padrao`, `bootstrap/entrevista.md`;
- `mecanismos/scripts/lib-agentic.sh`, `verify.sh`, `status-projeto.sh`;
- os testes: `verify.Tests.sh`, `verifica-red.Tests.sh`, `status-projeto.Tests.sh`, `lib-agentic.Tests.sh` e `scripts/coerencia-kit.Tests.sh`.

Antes de fechar, o construtor repete o grep, também em `site/` e `exemplos/` e nos prompts do Copilot, Codex e Antigravity, e cada regra nova ganha um caso em `coerencia-kit.Tests.sh` (`tem <arquivo> '<trecho>'`) dos dois lados. Nenhum nome de projeto de origem em arquivo, commit ou PR.

## 6. Como isso se prova (testes, em sh, no padrão `tl_espera` dos `*.Tests.sh`)

- `agentic_pr_por`: ausente → `task`; `intent` → `intent`; `outro` → bloqueia.
- `agentic_serie`:
  - três tasks encadeadas → as três, em ordem;
  - task sem `**Base:**` → só ela;
  - `**Base:**` sem task → bloqueia;
  - `**Base:**` de outra spec → bloqueia;
  - ciclo → bloqueia;
  - `**Base:**` com crases e espaço no fim → acha (o mesmo cuidado da auditoria A6).
- `verify.sh` com `PR_POR=intent`, série de duas tasks, **sem** a branch da task 1 no repositório (simula a CI):
  - verde quando cada task toca só o seu `## Arquivos`;
  - bloqueia quando a task 2 toca um arquivo fora da união;
  - bloqueia quando um critério da task 1 aponta para um teste que nenhum RED tocou.
- O mesmo cenário **com** a branch da task 1 dá o mesmo resultado (determinismo local × CI).
- `verify.sh` com `PR_POR=task` (e sem a chave): os testes de branch empilhada que já existem passam sem alteração.
- `verifica-escopo.sh` com duas tasks: união; com uma task, a saída de hoje.
- `status-projeto.sh`: série com o commit `docs(task): <spec> publicada` na principal → todas as tasks `integrada (derivado do git)`.
- `coerencia-kit.Tests.sh`: um caso por regra nova (§5.5).
- `sh scripts/verify.sh` do repositório → `verify: OK`.

## 7. O desconfortável, declarado

- **PR grande:** é o contra-argumento registrado na H3 (diff grande, revisão humana menos atenta). O modo é opcional e o padrão continua `task`. Cada task ainda passa pelo seu revisor `diff`.
- **Escopo por task vira revisão** no modo por intent (§5.3).
- **Tasks intermediárias sem CI própria:** a CI só roda no PR final, mas cobre a série inteira (§5.3). Até lá, a evidência é o verify local de cada task e o parecer do revisor.

## 8. Deixado ao construtor

- A forma dos argumentos de `verifica-escopo.sh` com várias tasks e a forma de passar a lista ao `verifica-red.sh`.
- Se `checa-instancia.sh` avisa `intent` com plataforma `nenhuma` (§5.1).
- A redação final do `ciclo.md`, na voz do kit, curta, sem repetir o que "Branches empilhadas" já diz.
- A ordem dos commits e a divisão em tasks do plano.

# PR por intent — Plano

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** chave `PR_POR` (`task` | `intent`) no `agentic/config`. Com `intent`, as tasks de uma spec formam uma série de branches empilhadas, com um PR só, e o verify confere a série inteira contra a principal, com o mesmo resultado local e na CI.

**Architecture:** a série é refeita a partir dos arquivos de task (`**Base:**` → `**Branch:**`), sem refs. No modo `intent`, `agentic_base_task` deixa de devolver a `**Base:**`, e todas as etapas comparam com a principal. `verifica-escopo` usa a união dos `## Arquivos`, e `verifica-red` confere o vínculo de cada task da série. O resto é texto do kit.

**Tech Stack:** POSIX sh, testes `*.Tests.sh` com `testlib.sh` (`tl_espera`, `tl_contem`, `tl_repo`, `tl_fim`).

**Spec:** `docs/specs/2026-12-01-pr-por-intent-design.md` (aprovado pelo dono em 2026-12-01).

## Global Constraints

- Uma branch (`pr-por-intent`, já criada a partir de `origin/main` e274f4d) e um PR no fim. Antes do push: `git fetch` e `git merge origin/main`, e o verify de novo. O push e o PR só com o OK do dono.
- Sem a chave, nada muda: `PR_POR` ausente ou vazio vale `task`, e todos os testes atuais de branch empilhada passam sem edição.
- `intent` só com plataforma de PR. Nenhum script lê a plataforma; o `checa-instancia.sh` só avisa.
- Nenhum nome de projeto de origem em arquivo, commit ou PR.
- Coerência: cada regra nova é conferida por grep dos dois lados e ganha um caso em `scripts/coerencia-kit.Tests.sh`.
- Commits terminam com `Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>`.
- Entre commits, roda só a suíte do script tocado (`sh mecanismos/scripts/<x>.Tests.sh`). No fim, `sh scripts/verify.sh` → `verify: OK`.

## Review Focus

1. **`**Base:**` com crases, `\r` ou espaço no fim** (task editada no Windows): a série precisa achar a anterior, como o `agentic_task_da_branch` já faz (auditoria A6). Teste na Task 1.
2. **`PR_POR="intent"` com CRLF no `agentic/config`:** o `\r` não pode fazer o valor ser recusado como inválido. Teste na Task 1.
3. **Primeira task da série (sem `**Base:**`) com `PR_POR=intent`:** o verify segue o caminho de hoje, sem linha `série:`. Teste na Task 4.
4. **Branch sem task (trilha rápida) com `PR_POR=intent`:** o mesmo aviso e o mesmo pulo de escopo de hoje. Teste na Task 4.
5. **Correção na task anterior trazida por `git merge <anterior>`:** escopo e RED continuam verdes, porque o merge não é rebase e a base é a principal. Teste na Task 4.

---

### Task 1: lib — `PR_POR`, série e base no modo intent

**Files:**
- Modify: `mecanismos/scripts/lib-agentic.sh` (padrões no topo; funções novas depois de `agentic_task_da_branch`; `agentic_base_task`)
- Test: `mecanismos/scripts/lib-agentic.Tests.sh`

**Interfaces:**
- Produces:
  - `PR_POR="task"` entre os padrões, antes de ler o config.
  - `agentic_pr_por`: imprime `task` ou `intent`. Tira `\r` e espaço nas pontas, e vazio vale `task`. Outro valor: imprime em stderr `agentic: BLOQUEADO — PR_POR inválido: '<valor>' (aceitos: task, intent)` e retorna 1, sem `exit`, para quem chama em `$(…)` decidir.
  - `agentic_serie <task.md>`: imprime os caminhos da série, um por linha, da primeira task até a dada. A partir da task, lê a `**Base:**` (normalizada como em `agentic_base_task`) e acha a anterior por `agentic_task_da_branch <base>`; repete até uma task sem `**Base:**`. Retorna 1 com `agentic: BLOQUEADO — …` em stderr quando:
    - a `**Base:**` não casa com nenhuma task: `série: **Base:** <b> de <task> sem task com esse **Branch:**`;
    - a anterior é de outra spec (o `dirname` do `dirname` é diferente): `série: <task> e <anterior> são de specs diferentes`;
    - há ciclo (caminho repetido): `série: ciclo em **Base:** a partir de <task>`.
  - `agentic_base_task`: com `agentic_pr_por` igual a `intent`, não imprime nada (quem chama cai na principal). No resto, igual a hoje.

- [ ] **Step 1: Escrever os testes** em `lib-agentic.Tests.sh`, depois do bloco de `agentic_base_task` (por volta da linha 55), com as funções `cfg` e `lib` do arquivo:
  - `pr_por: sem chave = task` → `[ "$(agentic_pr_por)" = task ]`
  - `pr_por: intent` com `PR_POR="intent"` → `intent`
  - `pr_por: intent com CRLF` com `printf 'PR_POR="intent"\r\n'` no config → `intent`
  - `pr_por: valor inválido bloqueia` com `PR_POR="pr"` → `tl_espera 1`, e `tl_contem "PR_POR inválido: 'pr'"`
  - `serie: três tasks encadeadas` (001 sem Base, 002 `**Base:** x/001`, 003 `**Base:** \`x/002\` ` com espaço no fim) → a saída de `agentic_serie agentic/projeto/specs/x/tasks/003-c.md`, juntada por espaço, é igual a `…/001-a.md …/002-b.md …/003-c.md`
  - `serie: task sem Base = só ela`
  - `serie: Base sem task bloqueia` → 1, com `sem task com esse **Branch:**`
  - `serie: Base de outra spec bloqueia` (002 em `specs/y/tasks/` com `**Base:** x/001`) → 1, com `specs diferentes`
  - `serie: ciclo bloqueia` (001 `**Base:** x/002`, 002 `**Base:** x/001`) → 1, com `ciclo`
  - `base_task: intent ignora a Base` (task da branch com `**Base:** x/001` e a branch `x/001` existente, não integrada, com `PR_POR="intent"`) → `[ -z "$(agentic_base_task)" ]`. O teste existente da linha 55 (`base_task: **Branch:** e **Base:** entre crases`), sem a chave, continua passando.

- [ ] **Step 2: Rodar e ver falhar:** `sh mecanismos/scripts/lib-agentic.Tests.sh` → as asserções novas falham (função inexistente).

- [ ] **Step 3: Implementar** as três funções e o padrão em `lib-agentic.sh`, com um comentário de cabeçalho por função, no estilo do arquivo.

- [ ] **Step 4: Rodar e ver passar:** `sh mecanismos/scripts/lib-agentic.Tests.sh` → todos `ok`.

- [ ] **Step 5: Commit**
```bash
git add mecanismos/scripts/lib-agentic.sh mecanismos/scripts/lib-agentic.Tests.sh
git commit -m "feat(lib): PR_POR, agentic_serie e base da principal no modo intent"
```

### Task 2: `verifica-escopo.sh` com várias tasks

**Files:**
- Modify: `mecanismos/scripts/verifica-escopo.sh`
- Test: `mecanismos/scripts/verifica-escopo.Tests.sh`

**Interfaces:**
- Consumes: nada da Task 1.
- Produces: `verifica-escopo.sh <task.md>… [base]`.
  - Todo argumento que é arquivo existente terminado em `.md` é task. No máximo um argumento a mais, o último, é a base. Sem nenhuma task: `uso:` e saída 2, como hoje.
  - Os padrões permitidos são a união dos `## Arquivos`. A isenção da pasta da spec e do intent referenciado vem da primeira task; tasks de specs diferentes dão saída 2, com `uso: as tasks precisam ser da mesma spec`.
  - Com uma task, a saída é a de hoje (`escopo: OK (<task>)`). Com várias: `escopo: OK (série: <t1> <t2> …)`, e o bloqueio diz `arquivos fora do escopo da série <t1> <t2> …:`.

- [ ] **Step 1: Escrever os testes** em `verifica-escopo.Tests.sh`:
  - `escopo: duas tasks, arquivo de cada uma` (001 `tests/*`, 002 `src/*`, alterações em `tests/a.txt` e `src/b.txt`) → 0, com `escopo: OK (série:`
  - `escopo: duas tasks, arquivo fora da união` (+ `outro/c.txt`) → 1, com `outro/c.txt`
  - `escopo: duas tasks com base explícita` (`… 001.md 002.md main`) → 0
  - `escopo: tasks de specs diferentes` → 2
  - Os testes atuais, com uma task, ficam sem edição.

- [ ] **Step 2: Rodar e ver falhar:** `sh mecanismos/scripts/verifica-escopo.Tests.sh`.

- [ ] **Step 3: Implementar** o laço de argumentos e a união em `verifica-escopo.sh`; atualizar o comentário de uso na linha 2.

- [ ] **Step 4: Rodar e ver passar.**

- [ ] **Step 5: Commit** `feat(verifica-escopo): união dos ## Arquivos de várias tasks (série do PR por intent)`.

### Task 3: `verifica-red.sh` — vínculo critério → teste da série

**Files:**
- Modify: `mecanismos/scripts/verifica-red.sh` (bloco "CAs da task", por volta das linhas 87-120; "GREEN sem RED", por volta de 176; "Vínculo CA -> teste", por volta de 590-606; comentário (5) do cabeçalho)
- Test: `mecanismos/scripts/verifica-red.Tests.sh`

**Interfaces:**
- Produces: variável de ambiente `AGENTIC_SERIE`, com os caminhos das tasks separados por quebra de linha, da primeira à atual.
  - Presente e não vazia: o vínculo roda **por task**, cada uma com os seus CA, e o `BLOQUEADO` cita a task (o `$vinc_task` da mensagem é a task da vez). Assim `CA1` da task 001 não colide com `CA1` da 002.
  - O "GREEN sem RED" considera a série: algum CA de alguma task que precisa de RED.
  - `vinc_tocados` são os arquivos de todos os commits RED do intervalo, que no modo intent é `principal..HEAD`, porque a base vem da Task 1.
  - Ausente: comportamento de hoje (`AGENTIC_TASK` ou `agentic_task_da_branch`).

- [ ] **Step 1: Escrever os testes** em `verifica-red.Tests.sh`, com `PR_POR="intent"` no config, branch `x/001` com o RED que toca `tests/a.sh`, branch `x/002` (Base `x/001`) com o RED que toca `tests/b.sh` e `AGENTIC_SERIE` com as duas tasks:
  - `série: CA1 de cada task anotado no próprio teste` (001 `CA1 … → test: tests/a.sh::a`, 002 `CA1 … → test: tests/b.sh::b`) → 0
  - `série: CA da task 1 aponta teste que nenhum RED tocou` (001 `→ test: tests/z.sh::z`) → 1, com `001` e `tests/z.sh` na saída
  - `sem AGENTIC_SERIE: só a task da branch` (o mesmo cenário sem a variável não acusa `tests/z.sh` da 001)

- [ ] **Step 2: Rodar e ver falhar:** `sh mecanismos/scripts/verifica-red.Tests.sh`.

- [ ] **Step 3: Implementar.** Extraia o carregamento dos CA (seção, `vinc_ca`, `vinc_precisa_red`) para uma função que recebe a task e roda o vínculo num laço sobre a lista: `AGENTIC_SERIE`, ou a task única de hoje.

- [ ] **Step 4: Rodar e ver passar** (a suíte inteira do arquivo, que é longa: rode uma vez).

- [ ] **Step 5: Commit** `feat(verifica-red): vínculo CA → teste de cada task da série (AGENTIC_SERIE)`.

### Task 4: `verify.sh` — a série no modo intent

**Files:**
- Modify: `mecanismos/scripts/verify.sh` (bloco "Base única", linhas 97-114; assinatura da prova, linha 141; etapa escopo, linha 172)
- Test: `mecanismos/scripts/verify.Tests.sh` (depois do bloco "Branches empilhadas", linha 133), `mecanismos/scripts/status-projeto.Tests.sh`

**Interfaces:**
- Consumes: `agentic_pr_por`, `agentic_serie` (Task 1); `verifica-escopo.sh <task.md>…` (Task 2); `AGENTIC_SERIE` (Task 3).
- Produces, quando há task:
  - `pr_por=$(agentic_pr_por)`; se falhar, a mensagem do stderr sai no log e o verify termina com falha antes das etapas, como as outras recusas de configuração do arquivo.
  - Com `intent` e task com `**Base:**`: `serie=$(agentic_serie "$task")` (falhou, termina com falha), `diz "série: <n> tasks (<primeira> … <atual>), base: principal"`, `AGENTIC_SERIE` exportada e a etapa escopo com todas as tasks da série. A mensagem `base: … (branch empilhada …)` e a de `já integrada ou ausente` não saem nesse modo.
  - Com `intent` e task sem `**Base:**`: o caminho de hoje.
  - `p_sig` ganha `"pr-por:$PR_POR"`. O conteúdo das tasks da série (design §5.3) já entra pela árvore do HEAD, que é a chave da prova, porque as tasks são versionadas. Só `PR_POR` é novo.

- [ ] **Step 1: Escrever os testes** em `verify.Tests.sh`, a partir do `prepara` com `PR_POR="intent"` acrescentado ao config, a task 002 (`**Base:** x/001`, `## Arquivos` `- src/*`), o commit da task 1 (`tests/a.txt`) em `x/001`, e `x/002` com `src/b.txt`:
  - `intent: série com a branch anterior presente` → 0, com `série: 2 tasks` e `escopo: OK (série:`
  - `intent: série sem a branch anterior (CI)` (`git -C "$r" branch -D x/001`, que é ok no fixture) → 0, com a mesma saída (determinismo)
  - `intent: arquivo fora da união` (+ `outro/c.txt`) → 1, com `outro/c.txt`
  - `intent: correção da anterior por merge` (antes do `-D`: um commit em `x/001` tocando `tests/a2.txt` e depois `git merge --no-edit x/001` em `x/002`) → 0
  - `intent: primeira task sem Base` (em `x/001`) → 0, e `tl_espera 1` de `grep -q "série:"` sobre o log (use o padrão dos testes do arquivo que leem `agentic/.estado/verify.log`, nunca `$TL_SAIDA` em `tl_espera`)
  - `intent: branch sem task` → 0, com `escopo: nenhuma task associada`
  - `PR_POR inválido bloqueia` (`PR_POR="pr"`) → 1, com `PR_POR inválido`
  - Os testes atuais de "Branches empilhadas", sem a chave, ficam sem edição.

  Em `status-projeto.Tests.sh`, junto do bloco de empilhada (linha 130): `intent: série publicada num commit é integrada`. As duas tasks ficam `**Status:** publicada` na principal depois do merge `--no-ff` de `x/002` → `tl_contem` de `001-a.md: integrada (derivado do git)` e de `002-b.md: integrada (derivado do git)`.

- [ ] **Step 2: Rodar e ver falhar:** `sh mecanismos/scripts/verify.Tests.sh` (o de status deve passar já: é confirmação; se falhar, pare e reporte, porque o design assume que não muda).

- [ ] **Step 3: Implementar** em `verify.sh`.

- [ ] **Step 4: Rodar e ver passar:** `sh mecanismos/scripts/verify.Tests.sh` e `sh mecanismos/scripts/status-projeto.Tests.sh`.

- [ ] **Step 5: Commit** `feat(verify): série do PR por intent conferida contra a principal`.

### Task 5: texto do kit, bootstrap e coerência

**Files:**
- Modify:
  - `bootstrap/config.padrao`, `bootstrap/entrevista.md`, `bootstrap/checa-instancia.sh` (+ `checa-instancia.Tests.sh`, se existir; senão, um caso no teste que cobre o `checa-instancia`)
  - `core/processo/ciclo.md`, `core/templates/AGENTS.md`, `core/templates/task.md`, `core/templates/pr.md`
  - `adapters/claude-code/commands/nova-task.md`, `README.md`, `scripts/coerencia-kit.Tests.sh`
  - e o que o grep do Step 1 achar em `site/`, `exemplos/` e nos adaptadores do Copilot, Codex e Antigravity

**Interfaces:**
- Consumes: os nomes `PR_POR`, `agentic_serie`, `AGENTIC_SERIE` e a linha `série: <n> tasks` (Tasks 1-4).

- [ ] **Step 1: Mapear.** Rode `grep -rnE "empilhad|Empilhado sobre|uma branch por task|PR por task|publica os PRs|um PR" core adapters bootstrap README.md site exemplos` e anote cada ocorrência: muda ou não, e por quê.

- [ ] **Step 2: Escrever os casos de coerência** em `scripts/coerencia-kit.Tests.sh`, no bloco da linha 315:
  - `tem bootstrap/config.padrao 'PR_POR="task"'`
  - `tem core/processo/ciclo.md '**PR por intent:**'`
  - `tem core/processo/ciclo.md 'PR_POR=intent'` (fase 6 e "Branches empilhadas")
  - `tem core/templates/AGENTS.md 'PR_POR'`
  - `tem core/templates/pr.md 'PR_POR'`
  - `tem core/templates/task.md 'PR_POR=intent'`
  - `tem bootstrap/entrevista.md 'PR_POR'`
  - `tem README.md 'PR_POR'`
  - Os casos atuais `empilhamento só com plataforma de PR` (README e task) continuam valendo: os textos novos mantêm `Com plataforma de PR, quando a task anterior` e `só com plataforma de PR`.

  Rode `sh scripts/coerencia-kit.Tests.sh` → os casos novos falham.

- [ ] **Step 3: Escrever o texto**, na voz do kit, curto e sem repetir o que "Branches empilhadas" já diz:
  - **`config.padrao`:** `PR_POR="task"`, com comentário: `task` = um PR por task; `intent` = um PR por spec, tasks em branches empilhadas, só com plataforma de PR (`agentic/processo/ciclo.md`, "PR por intent").
  - **`ciclo.md`:**
    - bullet novo **`**PR por intent:**`** em "Regras de fluxo", logo depois de "Branches empilhadas", com:
      - a série (a 2ª task em diante sai da anterior com `**Base:**`, com ou sem modo automático; sem ele, o orquestrador pergunta antes de cada task);
      - a task intermediária (revisor `diff` aprovado → `em-revisão` e push, sem PR);
      - a última (é a última da tabela "Tasks" do design: verify completo, `docs(task): <spec> publicada` em todas as tasks, um PR);
      - o Gate 2 (um merge; worktrees e branches da série removidos com `-d`);
      - a correção (na branch da task dona, chegando às seguintes por `git merge <anterior>`);
      - o verify (série contra a principal, escopo pela união; o escopo por task é `Verificado por:` revisão, no revisor `diff` de cada task);
      - "só com plataforma de PR; não afeta as trilhas enxuta e rápida";
    - fase 6 da tabela: `push + PR (com PR_POR=intent, um PR por série, na última task)`;
    - linha 30 ("Registro do Gate 1"), "Branches empilhadas", "Modo automático" e "Status dos artefatos": o caso `PR_POR=intent`, citando o bullet.
  - **`AGENTS.md` (template), "Integração":** uma linha `PR por task ou por intent: `PR_POR` em `agentic/config` (`intent` só com plataforma de PR; veja `agentic/processo/ciclo.md`, "PR por intent").`
  - **`task.md`:** o comentário da `**Base:**` passa a cobrir `PR_POR=intent`, mantendo `só com plataforma de PR`.
  - **`pr.md`:**
    - comentário no topo: forma por task e por série (`PR_POR`);
    - "Origem": `Task:` vira uma lista;
    - "Evidência": uma linha `<task>: RED <sha> · GREEN <sha>` por task e uma saída do verify;
    - "Parecer do revisor": `Rodadas:` por task.
  - **`entrevista.md`:** a pergunta de Operação inclui `PR por task ou por intent (PR_POR; intent só com plataforma de PR)?`, e o passo que grava o config grava `PR_POR`.
  - **`checa-instancia.sh`:** `aviso` quando `PR_POR` é `intent` e o `AGENTS.md` tem `Plataforma de PR: nenhuma`.
  - **`nova-task.md`:** a "Task seguinte" cobre a saída da branch anterior com `PR_POR=intent`.
  - **`README.md`:** o parágrafo da linha 75 ganha a frase do modo por intent.
  - **Site e exemplos:** só o que o Step 1 apontou como contraditório. Número ou citação no site seguem a regra do site (número ↔ `evidencias.md`).

- [ ] **Step 4: Rodar:** `sh scripts/coerencia-kit.Tests.sh` → todos `ok`. Rodar o grep do Step 1 de novo e conferir que nenhuma ocorrência contradiz o bullet novo.

- [ ] **Step 5: Commit** `docs(ciclo, templates, bootstrap): PR por intent`.

### Fechamento

- [ ] `git fetch && git merge origin/main`; resolva conflito se houver.
- [ ] `sh scripts/verify.sh` → `verify: OK`. Cole as últimas linhas.
- [ ] Peça o OK do dono. Com ele: `git push -u origin pr-por-intent` e um PR para `main` com o resumo por task, a saída do verify e a troca declarada do escopo por task (design §5.3), terminando com `🤖 Generated with [Claude Code](https://claude.com/claude-code)`. O merge é do dono.

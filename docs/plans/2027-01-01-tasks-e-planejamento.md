# Tasks maiores e planejamento curto — Plano de implementação

**Objetivo:** uma spec vira uma task, e o planejamento passa a ter uma fila de revisão só.
**Desenho:** `docs/specs/2027-01-01-tasks-e-planejamento-design.md` (aprovado em 2027-01-01). Branch: `papeis-planejadores`.
**Stack:** Markdown e POSIX sh, testes com `testlib.sh`. Execução na própria sessão (superpowers:executing-plans), com uma revisão independente no fim.

## Regras para todas as partes
- Caso em `scripts/coerencia-kit.Tests.sh` ou na suíte do script antes do texto ou do código; visto falhar.
- O saldo é de menos processo: regra nova só entra no lugar de outra ou por estar no desenho.
- Nenhum nome, caminho ou regra de projeto de origem. `.sh` com LF. Instância sem a chave `PR_POR` continua em `task`.
- Sem push nem PR até o dono pedir.

## Parte 1: tasks (5.1, 5.2, 5.7, 5.8)
- [x] **Teste do mecanismo:** em `verifica-artefato.Tests.sh`, design com 2 tasks: motivo na segunda linha passa; célula vazia, `—` ou `<placeholder>` bloqueia e nomeia a task; task fora da tabela bloqueia; tabela sem a coluna passa com `aviso:`; uma task só não pede motivo.
- [x] **`ck_separacao`** em `verifica-artefato.sh` (modo `design`), lendo a coluna `Por que é separada` da seção `## Tasks`.
- [x] **Teste dos passos:** em `prova-agente.Tests.sh`, dois ciclos RED/GREEN na mesma task: `verifica-red.sh --da-task` verde no 2º RED e `verify.sh --rapido` verde no fim. É caracterização. **Falhou:** o primeiro passo ficava bloqueado; `verifica-red.sh` e `verify.sh` mudaram, e o desenho levou a emenda (5.1), informada ao dono.
- [x] **Contratos e textos:** `arquiteto.md` ("Uma spec, uma task"), `revisor.md`, `ciclo.md`, templates `design.md`, `task.md` e `direcao.md`, `config.padrao`, `entrevista.md`, `AGENTS.md`, README e site.
- [x] Commit `feat(processo): uma spec, uma task`.

## Parte 2: planejamento (5.3 a 5.6)
- [x] **`ciclo.md`:** seções "Protótipo" e "Depois de aprovado"; fases 1 e 2 com um parecer só; direção só com escolha real; 3ª devolução conta spec e design juntos.
- [x] **Papéis e templates:** `revisor.md` (sai o modo `spec`), `arquiteto.md` (lê a spec antes de desenhar), `dominio.md`, `brief.md`, `parecer.md`, `direcao.md` (~8 KB), `modelos.md`, adaptadores, comandos, README e site.
- [x] **Coerência:** nenhum texto de `core/` e `adapters/` cita o modo `spec` do revisor.
- [x] Commit `feat(processo): planejamento com uma revisão só`.

## Parte 3: conferência e prova
- [ ] Todas as suítes verdes e uma revisão independente do intervalo, com o desenho como referência.
- [x] Repetir numa cópia isolada, até o Gate 1, a intent que motivou a issue #59, e comparar com 15 tasks, 22 despachos e 5 devoluções.
- [ ] Relatar ao dono. Push, PR e issue ficam para a decisão dele.

## O que pode dar errado e precisa de caso
1. Design antigo, sem a coluna: só avisa.
2. Célula com `|` escapado ou arquivo com CRLF: lê igual.
3. Primeira linha da tabela vazia na coluna: passa.
4. Projeto sem plataforma de PR com o padrão novo: a entrevista grava `task`, e o `checa-instancia.sh` avisa.
5. Segundo RED numa task que já tem código: não refaz nem reprova o primeiro.

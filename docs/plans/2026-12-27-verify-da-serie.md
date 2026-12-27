# Verify da série — Plano de implementação

**Objetivo:** com `PR_POR=intent`, cada task roda só os testes dela (RED e GREEN), e o verify completo roda uma vez no fim da série, com uma rodada única de correção.
**Desenho:** `docs/specs/2026-12-27-verify-da-serie-design.md` (aprovado em 27/12). Branch: `verify-da-serie`.
**Stack:** POSIX sh, testes com `testlib.sh`. Para quem executar: superpowers:executing-plans ou superpowers:subagent-driven-development.

## Regras para todas as tasks
- Teste antes do código; um commit por task; durante a task, roda só a suíte do script tocado.
- `PR_POR=task`, trilha enxuta e trilha rápida: os testes atuais passam sem edição.
- Nenhum nome de projeto de origem em arquivo, commit ou PR. Nada é feito nas instâncias. `.sh` com fim de linha LF.
- Sem push nem PR até você pedir.

## Task 1: Base comum da prova e contagem em lote
- [ ] Commit do desenho com `**Status:** aprovado (2026-12-27)` e deste plano em `docs/plans/2026-12-27-verify-da-serie.md`.
- [ ] Criar `mecanismos/scripts/lib-prova.sh` com o que hoje está no `verifica-red.sh` e o GREEN vai usar: montar o comando do arquivo, assinatura, preparo, worktree isolado, execução e log. Sem mudar comportamento.
- [ ] Contar asserções com um `git grep` por revisão e calcular a assinatura uma vez por executor.
- [ ] Teste novo: caminho com espaço e acento conta igual. Pronto quando `verifica-red.Tests.sh` passa inteiro, sem editar teste antigo.

## Task 2: RED só da task, conferência barata na série
- [ ] `lib-agentic.sh`: `agentic_base_da_task <task>` imprime o SHA de divergência com a `**Base:**` (local ou `origin/`) ou com a principal. `**Base:**` ausente nos dois lugares: `BLOQUEADO`, com o nome da branch.
- [ ] `verifica-red.sh` lê `AGENTIC_BASE_TASK=<sha>`: só roda a prova dos `test(red):` depois dele. Vínculo, código sem RED, asserções e referência de remoção seguem na série.
- [ ] Modo `verifica-red.sh --testes <task>`: imprime os arquivos de `→ test:` e `→ test (existente):`, um por linha.
- [ ] Testes: RED da task 1 não roda de novo na 2; task 2 que tira asserção da 1 falha; remoção autorizada na task 1 passa; task sem RED próprio passa com `RED herdado: <arquivos>`.

## Task 3: Etapa `green`
- [ ] Criar `mecanismos/scripts/verifica-green.sh <task.md>` e a suíte dele. Usa `lib-prova.sh`, num worktree isolado em HEAD.
- [ ] Arquivos: os tocados pelos RED da task, com asserção, mais os do modo `--testes`, sem repetir. Só código 0 é GREEN; todos rodam, mesmo depois de uma falha.
- [ ] Provas em `<git-common-dir>/agentic/green-provados`: árvore do HEAD, assinatura e arquivo. `AGENTIC_VERIFY_SEM_CACHE=1` refaz.
- [ ] Testes: passa; falha; o primeiro de dois falha e o segundo roda; 126 com mensagem própria; sem executor sai `degradado:` e não chama `CMD_TESTE`; árvore suja bloqueia; só `nenhum` passa; existente; herdado; reaproveitada; refeita com commit novo ou executor mudado.

## Task 4: `verify.sh` escolhe o modo
- [ ] `--rapido` e `--revisor`, com `PR_POR=intent` e task sem `**Trilha:** enxuta`, viram prova da task: `hooks`, `escopo` (só a task), `decisoes`, `red`, `skip-marcadores`, `green`. Última linha: `VERIFY DA TASK: OK`.
- [ ] Com a task em `em-revisão`, viram conferência da correção: escopo e base da série, sem `green`. Última linha: `VERIFY DA CORREÇÃO: OK (testes não rodados; o completo é a prova)`.
- [ ] Sem opção: sempre o completo, como hoje.
- [ ] Testes: nenhum dos dois comandos de stack é chamado na task; arquivo da task 1 mexido na 2 falha na prova e passa no completo; `**Base:**` ausente bloqueia a prova e não o completo; `VERIFY_REVISOR` é ignorado; a contagem de degradados sai na última linha.

## Task 5: Processo, papéis e templates
- [ ] `ciclo.md`: fases 4 a 6, "PR por intent" (fim da série, lista `NN-defeitos-da-serie.md`, 3ª devolução contada na série), "Verificação", destino do Menor e a frase do esqueleto.
- [ ] `dev.md`, `revisor.md`, `arquiteto.md` (teste global citado como existente, só quando já pode passar), `task.md`, `brief.md` (procurar o mesmo defeito em outros lugares), `pr.md`, `parecer.md`.
- [ ] Um caso em `coerencia-kit.Tests.sh` por regra nova, dos dois lados, escrito antes do texto.

## Task 6: Configuração, adaptadores e README
- [ ] `config.padrao` e `entrevista.md`: a stack roda todas as partes mesmo com falha, e recorte só por `AGENTIC_ALTERADOS`; aviso de quem não tem comando por arquivo.
- [ ] Comandos `verify` e `nova-task`, Copilot, `README.md`, exemplos de brief, e o site se citar os níveis. Fecha com um grep de `--rapido`, `--revisor` e `VERIFY_REVISOR` no kit.

## Task 7: Fechamento
- [ ] Suítes em grupos paralelos e, no fim, `sh scripts/verify.sh` com `verify: OK`.
- [ ] Medir a etapa `red` antes e depois, num clone descartável da série de 12 tasks, e registrar o número no desenho.
- [ ] Revisão independente da branch inteira; corrigir; te mostrar o resultado antes de push e PR.

## Foco da revisão (cada item com teste)
- Teste citado que foi apagado ou renomeado: bloqueia com o nome do arquivo (Task 3).
- Interromper o `green`: não deixa worktree órfão (Task 3).
- `**Status:** em-revisão` com CRLF ou espaço no fim: reconhece a correção (Task 4).
- `**Base:**` só em `origin/`: a prova da task funciona (Task 2).
- Caminho de teste com espaço ou acento: conta e roda certo (Tasks 1 e 3).

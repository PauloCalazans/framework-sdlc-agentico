---
description: Roda a verificação completa do projeto e reporta. Nunca conserta.
---
Siga `.claude/commands/verify.md` como orquestrador. O comando aceita `--rapido` (nível do laço) ou `--revisor` (nível do revisor `diff`, de `VERIFY_REVISOR`; numa task, os dois não rodam teste, salvo com `PROVA_DA_TASK=script`), além de `--task <task.md>`. Nele, `$ARGUMENTS` é o texto que o humano escreveu junto com este comando, e despachar um papel é invocar o agente personalizado de mesmo nome (`.github/agents/<papel>.agent.md`).

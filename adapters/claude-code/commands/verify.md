---
description: Roda a verificação completa do projeto e reporta. Nunca conserta.
---
Rode `sh agentic/mecanismos/scripts/verify.sh $ARGUMENTS` e reporte a saída: etapas que passaram, etapas que falharam e as mensagens relevantes.

Não conserte nada neste comando — reportar é o trabalho. Aceita `--rapido` (nível do laço: stack rápida e, do `skip`, só os marcadores novos); sem ele, é o completo. Aceita `--revisor` (o revisor `diff`): o nível vem de `VERIFY_REVISOR` no `agentic/config`, e a linha final é a do nível que rodou. Com `PR_POR=intent`, na trilha padrão, `--rapido` e `--revisor` rodam só os testes da task (`VERIFY DA TASK: OK`) ou, com a task em `em-revisão`, a conferência da correção da série, sem testes (`VERIFY DA CORREÇÃO: OK`); nenhuma das duas substitui o `VERIFY: OK` do fim da série. Nunca afirme sucesso sem ter visto `VERIFY: OK` (completo), `VERIFY RÁPIDO: OK` (`--rapido`) ou a linha do modo que rodou na saída. `VERIFY: OK (já provado nesta árvore)` é sucesso: a mesma árvore já passou pelo completo. Para ler uma etapa que a saída não mostrou, abra o log que ela aponta (`agentic/.estado/verify.log`) em vez de rodar o verify de novo.

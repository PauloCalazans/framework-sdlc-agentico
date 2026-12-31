# Instruções para o GitHub Copilot

Leia `AGENTS.md`, na raiz, antes de qualquer trabalho: é a fonte de verdade deste repositório. O processo está em `agentic/processo/ciclo.md`, o contrato de cada papel em `agentic/processo/papeis/` e o perfil do papel neste projeto em `agentic/projeto/papeis/`.

Regras que valem sempre:
- Nunca faça merge na branch principal nem altere permissões do agente, `agentic/config`, `agentic/auto-mode` ou `agentic/mecanismos/`. Única exceção: o agente pessoal do humano faz o merge com o ok dele (`agentic/processo/representante.md`).
- Só o orquestrador cria branch: uma por task, com o nome exato do `**Branch:**` da task (trilha rápida e mudança direta: uma por mudança). Nenhum papel cria branch, faz push ou abre PR.
- Nunca afirme sucesso sem ter visto a saída da verificação do seu passo: `VERIFY: OK` do `sh agentic/mecanismos/scripts/verify.sh` (orquestrador antes do PR, salvo na mudança direta com CI, em que ele vê o `VERIFY RÁPIDO: OK` e o completo é o da CI; o revisor `diff` roda `verify.sh --revisor` e vê a linha do nível que rodou), `VERIFY DA TASK: OK` do `verify.sh --rapido` (`dev`, na entrega; `VERIFY RÁPIDO: OK` com `PROVA_DA_TASK=script` e um PR por task; com `PR_POR=intent`, `VERIFY DA SÉRIE: OK` ou `VERIFY DA CORREÇÃO: OK` na correção do fim da série) ou o `verifica-red.sh` verde (`dev`, com `--da-task`, antes de codar; `testes`, depois do RED, com `PROVA_DA_TASK=script`) — `agentic/processo/ciclo.md`, "Verificação". Numa branch com nome imposto pela ferramenta (ex.: `copilot/…`), rode `sh agentic/mecanismos/scripts/verify.sh --task <caminho da task>`.
- Nunca altere nem desabilite testes de um commit `test(red):` (única exceção: a remoção autorizada pelo `testes`, `agentic/processo/ciclo.md`, "Remoção de comportamento").

Início da sessão do orquestrador: rode `sh agentic/mecanismos/scripts/status-projeto.sh` antes de escolher a task (no Copilot nenhum hook o injeta).

Quem é você: com um brief que começa com `Papel: <papel>`, você é esse papel; sendo o agente pessoal do humano, leia só `agentic/processo/representante.md`; sem brief, sem ser oráculo nem o agente pessoal, você é o orquestrador e nunca faz o trabalho dos papéis, salvo na mudança direta (`agentic/processo/ciclo.md`, "Mudança direta"; detalhes em `AGENTS.md`, "Quem é você neste repositório"). Despachar um papel é invocar o agente personalizado de mesmo nome (`.github/agents/<papel>.agent.md`). Se a ferramenta não deixar invocar outro agente, grave o brief e peça ao humano que o abra numa sessão nova com esse agente.

Comandos do ciclo: os prompts de `.github/prompts/` (`bootstrap`, `nova-task`, `mudanca`, `intent`, `verify`, `status`).

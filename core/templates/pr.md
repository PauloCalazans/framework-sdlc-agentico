<!-- Um PR por task (PR_POR=task, o padrão) ou um PR por série (PR_POR=intent: todas as tasks da spec, aberto na
     última; agentic/processo/ciclo.md, "PR por intent"). Na série, as linhas marcadas "por task" se repetem, uma
     por task, na ordem da série. -->
## Origem
- Intent: <agentic/projeto/intent/NNN-nome.md>
- Task: <agentic/projeto/specs/<nome>/tasks/NNN-nome.md> <!-- por task -->
- Gate 1: <humano | representante | delegado>
- Empilhado sobre: <nenhum | PR anterior — integre nesta ordem> <!-- só com PR_POR=task -->

## Evidência
- <task NNN>: RED <sha> — saída mostrando a falha (resumo) · GREEN <sha> <!-- por task -->
- Correção da série: <nenhuma | n defeitos, commits <sha>…> <!-- só com PR_POR=intent: a rodada do fim da série -->
- Completo da série: <verde em <sha> | vermelho em <sha> (<testes que falharam>), corrigido em <sha>; suíte não repetida> <!-- só com PR_POR=intent; no segundo caso, cole abaixo a saída que termina em VERIFY DA SÉRIE: OK -->
- `verify.sh` (com PR_POR=intent, o da última branch, que confere a série inteira):
```
<últimas linhas da saída, incluindo VERIFY: OK (ou, na série corrigida, VERIFY DA SÉRIE: OK) e, se houver, a seção "fora do git" logo antes dela>
```

## Tamanho e sensibilidade
- RED dispensado de prova: <nenhum | arquivo, RED e referência, da seção "RED dispensado de prova" do verify>
- Arquivos alterados: <n> · Linhas: +<a> −<r>
- Caminhos sensíveis tocados: <nenhum | lista>
- Supressões novas (`agentic:permitir-segredo`, skips no baseline…): <nenhuma | lista com justificativa>

## Decisões do orquestrador
<!-- Rulings da seção "## Rulings" da task. No último PR de uma série empilhada (e no PR da série, com PR_POR=intent), inclua as das tasks anteriores da mesma spec. -->
- R-<n> (<fase>): <o quê> — por quê: <…> — descartado: <…> <!-- promovida: D:<slug> -->
<!-- ou: - Nenhuma. -->

## Parecer do revisor
- Veredito: <APROVADO>
- Rodadas: <task NNN: uma por rodada de todos os modos da task: r<k> <modo>: <veredito> · C n I n M n · causas: <valor>=<n> …> <!-- por task -->
- Achados menores registrados: <lista ou nenhum> <!-- com PR_POR=intent, os marcados `PR` na lista do fim da série, com o motivo -->
- Parecer: <local, em agentic/.estado/execucao/ | sem plataforma de PR: agentic/projeto/specs/<nome>/pareceres/<NNN>-diff.md>

## O que ficou desconfortável
- <…>

> Merge sem squash (preserva a evidência RED/GREEN). O merge é do humano, ou do representante dele com o ok do humano.

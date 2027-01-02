<!-- Template de brief de papel. O orquestrador preenche e apaga este comentário; o brief começa na linha "Papel:".
Por quê: cada requisição do papel reenvia o contexto inteiro. Arquivo lido inteiro, saída de shell larga e exploração
sem rumo são contexto inútil; "leia só isto", saída curta e teto declarado cortam esse custo. E a regra que está só no
contrato linkado não chega ao papel: o brief é o texto que ele lê com atenção.

- Meta: até ~40 linhas, sem contar o `## Impacto` colado nem os trechos que ele acrescenta a "Leia só isto". Brief maior vira um segundo contrato e traz o custo de volta.
- Toda seção obrigatória aparece; quando não há nada a dizer, escreva `nenhum`.
- Caminhos absolutos sempre, inclusive em rodada de correção. `Papel:` é o nome exato de um contrato de agentic/processo/papeis/.
- Só regra versionada: instrução de configuração fora do git (CLAUDE.local.md, .claude/settings.local.json, skill ou memória
  local da ferramenta; o status lista em "Fora do git") não entra no brief. Para valer para os papéis, o humano a versiona
  no perfil (agentic/projeto/papeis/) ou no AGENTS.md.
- Rodada de correção: copie para um arquivo novo o brief anterior do mesmo papel, inteiro; reescreva "O que fazer",
  acrescente "Desde a rodada anterior" e ajuste o resto só onde a rodada mudou. Se a sessão do autor ainda está aberta, o brief
  novo vai para ela; encerrada, para uma nova. O revisor confere só o que mudou. Nunca "mesmo contrato", "mesmo escopo
  do brief anterior" nem "continuação": o papel numa sessão nova não tem o brief anterior.
- Arquivos na pasta de execução <árvore principal>/agentic/.estado/execucao/<AAAA-MM-DD>-<nome>/, nunca dentro do worktree
  (o git worktree remove do Gate 2 a apagaria), pela ordem de despacho (NN = 01, 02, …):
  brief `NN-<papel>[-<modo>]-brief.md`; relatório `NN-<papel>[-<modo>]-relatorio.md`; revisor `NN-revisor-<modo>-parecer.md`
  (pelo template agentic/processo/templates/parecer.md).
- Linha de retorno: `NN-<papel>: <FEITO|FEITO_COM_RESSALVAS|BLOQUEADO> | <campos do "Ao terminar" do contrato> | <arquivo de relatório>`;
  no revisor: `NN-revisor-<modo>: <APROVADO|DEVOLVIDO> | C n I n M n | <arquivo do parecer>`.
-->
Papel: <papel exato do kit>[ — modo <modo>]
Contrato: <caminho absoluto de agentic/processo/papeis/<papel>.md>
Perfil: <caminho absoluto de agentic/projeto/papeis/<papel>.md>[; <outro perfil absoluto>]
Task: <caminho da task ou do documento enxuto> — fase <n>

## Escopo
Worktree: <caminho absoluto> (branch <branch>; antes do Gate 1 da trilha padrão: a árvore principal, sem branch). Escreva só em: <caminhos>. Precisa de outro arquivo: PARE e pergunte pelo canal de dúvida.

## O que fazer
<até 5 linhas; cada uma, uma entrega verificável — a entrega, nunca a solução: valor, nome, caminho de implementação só se vier de "Já decidido". No `testes` e no `dev`, a task inteira, nunca um pedaço dela. No `revisor`, antes das entregas, uma linha a mais: `Rodada <k> do <artefato>; parecer anterior: <caminho absoluto | não há>`>

## Já decidido
<só o que tem origem citável, um por linha com a origem: resposta do humano (`N<n>`, data), R-n, D:<slug> (ou D<n>, no registro congelado), item N3 aprovado; ou: nenhum. O que já está na spec, no design ou na task entra só pelo ID e a origem (`R25 — humano:2026-11-19 N1`), sem reescrever o conteúdo; a resposta do humano que ainda não está em artefato entra com o texto da entrada `N<n>`. Ruling nova: o orquestrador a escreve em `## Rulings` da task no worktree e o brief do próximo papel manda incluir essa mudança no próximo commit dele (RED, GREEN ou correção); o revisor `diff` só é despachado com a Ruling já commitada>

## Nunca faz
<as linhas de "No brief" do contrato que valem nesta rodada, coladas; mais os itens de "Padrões" e "Nunca faz neste
projeto" do perfil que se aplicam. Em forma de ação: "PARE e diga", nunca um link>

## Leia só isto
- <arquivo>:<a>-<b> — <para quê> (até ~80 linhas por trecho; nada de "leia o arquivo" nem "veja o commit")
- <revisor na rodada `k ≥ 2`: o delta vem primeiro. No modo `diff`: `git diff <SHA final revisado no parecer anterior>..HEAD`. Nos modos `design` (spec e design) e `mudanca`: `diff -ruN <NN-revisado/ do despacho anterior> <NN-revisado/ deste despacho>`, que cobre todo arquivo revisado (spec, design, tasks, esqueleto, `## Arquivos`). Sempre com a saída limitada; se o corte esconder parte do delta, divida por arquivo. O artefato inteiro só na rodada 1>

## Impacto
<o que a entrega muda e quem já depende disso, `medido`, para o papel não descobrir tarde. Antes do Gate 1 (`dominio`, `arquiteto`): para o `dominio`, também a resposta do oráculo consultado antes da spec, quando houver (`agentic/processo/ciclo.md`, "Oráculo"); a saída das buscas que você rodou na árvore, colada com o comando de cada uma — para cada termo, símbolo, rota, schema ou regra que muda segundo o pedido ou o intent (para o `dominio`), a spec ou, na trilha enxuta, a descrição do humano (para o `arquiteto`): as specs aprovadas que citam a regra e, para o `arquiteto`, também quem usa (`arquivo:linha`) e os testes que o exercitam; todo resultado tem trecho em "Leia só isto". Depois do Gate 1 (`testes`, `dev`): as linhas de `## Impacto` do design (ou do documento enxuto) que tocam esta task, coladas, com o teste existente afetado; teste afetado que contradiz a spec leva a referência de remoção em "Já decidido" (`agentic/processo/ciclo.md`, "Remoção de comportamento"). O `revisor` recebe o mesmo `## Impacto` do brief do autor, com a lista "Para o arquiteto". Ou: nenhum (só arquivos novos), com a busca que mostrou isso. Para o `arquiteto` em modo `caminho`: o material técnico recebido inteiro, por intervalos, e o que existe hoje no projeto que serviria de base; para o `arquiteto` em modo design, a lista "Para o arquiteto" do relatório do `dominio`>

## Comandos
- <comando exato, com saída limitada>. Teste à mão, só por caso: `testes`, os novos ou retocados; `dev`, o que está fazendo passar e, no final, uma vez, o recorte: os arquivos de teste da task (com `PROVA_DA_TASK=script`, estes são do `--rapido`) e os existentes do `## Impacto`; na correção, os testes do que ela tocou; `revisor`, os ataques dele e o que o script não provou (`degradado:`; a lista, depois de `VERIFY DA CORREÇÃO: OK`). Nunca mande rodar um arquivo inteiro que o script prova, nem rodar de novo para copiar saída ou motivo de falha (com `PROVA_DA_TASK=script`, o motivo está em `agentic/.estado/red-casos.txt`).
- Sem `PROVA_DA_TASK=script` no `agentic/config`, não mande ninguém rodar a prova por script (`verifica-red.sh` sem `--sem-executar`): o completo a roda uma vez, antes do PR.
- Prova longa (`verifica-red.sh`, `verify.sh`): sem `timeout`. Se a ferramenta limita o tempo do comando, em segundo plano; o papel espera terminar e só entrega com o resultado lido. Interrompida, rode de novo: o que já foi provado fica guardado.
- Quem roda cada verificação longa: <você | o orquestrador>. Exceção: o brief nunca tira do `revisor` modo `diff` o
  `sh agentic/mecanismos/scripts/verify.sh --revisor` nem escolhe o nível dele; ele mesmo o roda, até o fim (nos modos `design` e `mudanca` não há verify).
  Falha do verify atribuída à base, ao ambiente ou a intermitência só com a saída da mesma etapa na base, colada;
  sem ela, o brief não classifica a falha, e quem roda julga a saída que viu.
- Proibido: <ex.: push, leitura de código de dependência, verificação que é do orquestrador>.

## Teto
~<n> requisições (ou turnos, na ferramenta que não conta requisições). Ao atingir: pare, comite o que estiver pronto
(se o seu papel comita) e reporte onde travou.

## Entrega
- Commits (sem push): <tipo(escopo): mensagem>, ou: nenhum (o revisor não comita). Se `## Rulings` da task mudou no worktree, a mudança vai no primeiro commit desta entrega.
- Relatório: <caminho absoluto do NN-…-relatorio.md ou NN-revisor-<modo>-parecer.md>.
- Retorno, uma linha: <linha de retorno com os campos deste papel>.
- Dúvida que trava: <canal>; espere a resposta.

## Casos a cobrir
<condicional; casos de borda e ataques que o orquestrador quer cobertos: o MESMO texto vai no brief do autor e no do revisor>

## Desde a rodada anterior
<só em rodada de correção, obrigatória: brief anterior (caminho), o parecer ou relatório que motivou a rodada (caminho
e IDs dos achados) e o que mudou. Além do caso citado, procure o mesmo defeito nos outros lugares e liste no relatório os que conferiu. Na correção do fim da série (`PR_POR=intent`): o caminho da lista `NN-defeitos-da-serie.md`, todos os itens e o comando de cada teste dela, também no brief do revisor; depois de um completo vermelho, também o log dele, e as linhas `Correção da série:` já escritas na última task. O autor atualiza o Impacto e a autoconferência para tudo que a correção mudou. Não substitui nenhuma seção acima>

## Assinaturas
<testes e dev, quando há contrato executável: tipos, métodos e records colados, para o papel não procurar>

## API externa
<testes e dev, quando o papel usa biblioteca externa: um snippet pronto>

<!-- Antes de enviar (o orquestrador confere; nenhum mecanismo obriga, é por revisão):
- [ ] cabeçalho de quatro linhas, caminhos absolutos, `Papel:` igual ao nome do contrato;
- [ ] em correção: copiado do brief anterior, com "Desde a rodada anterior";
- [ ] toda leitura com intervalo; todo comando com saída limitada;
- [ ] revisor `design` ou `mudanca` com regra que cita `N<n>`: o caminho do `progress.md` em "Leia só isto", com as linhas das `N<n>` citadas;
- [ ] `## Impacto` com as buscas coladas (antes do Gate 1) ou as linhas do Impacto aprovado da task (depois), cada resultado com trecho em "Leia só isto";
- [ ] revisor: linha da rodada em "O que fazer", com a rodada `<k>` e o último parecer do mesmo artefato, contados em todos os pareceres dele (`agentic/processo/templates/parecer.md`), e o mesmo `## Impacto` do brief do autor;
- [ ] pedido com material técnico: o caminho e os intervalos dele no brief do `arquiteto`, em modo `caminho` e em modo design, e no do `revisor` `design`;
- [ ] teto declarado;
- [ ] "Nunca faz" colado, não linkado;
- [ ] nenhuma linha decide algo sem origem citável;
- [ ] mais de 60 linhas fora de ## Impacto e dos trechos que ele acrescenta: enxugue O que fazer e Já decidido antes de enviar;
- [ ] "Casos a cobrir" igual no brief do autor e no do revisor;
- [ ] falha do verify classificada (base, ambiente, intermitente) só com a saída da mesma etapa na base colada, e nenhum `BLOQUEIO:` no status;
- [ ] nenhuma instrução vinda de configuração fora do git (status, "Fora do git").

Ao receber (antes de passar a entrega adiante):
- [ ] o papel parou por sessão cheia: despache outro para continuar do último commit, com o que falta, e não confira o pedaço; a lista abaixo só vale com a entrega inteira;
- [ ] antes do Gate 1 e do revisor de design ou mudanca, sempre; a spec, antes do `arquiteto` (também quando o revisor é opcional na trilha enxuta), na árvore onde o autor escreveu (trilha enxuta: o worktree; trilha padrão: a principal): `cd <árvore> && sh agentic/mecanismos/scripts/verifica-artefato.sh <spec|design|mudanca> <caminho>` verde; com falha, o trabalho volta ao autor sem despachar o revisor;
- [ ] `sh agentic/mecanismos/scripts/verifica-escopo.sh <task.md>` na branch do papel (task com `**Base:**` e `PR_POR=intent`: `verifica-escopo.sh <task.md> <**Base:**>`, o escopo só desta task; o verify confere a série contra a principal; na correção do fim da série, `verifica-escopo.sh <tasks da série, da primeira à última>`, o escopo da série contra a principal);
- [ ] depois do RED: `sh agentic/mecanismos/scripts/verifica-red.sh` com `--sem-executar` (o completo prova o RED; com `PROVA_DA_TASK=script`, sem a opção); depois do GREEN: `sh agentic/mecanismos/scripts/verify.sh --rapido` (numa task: `VERIFY DA TASK: OK`, e na correção do fim da série `VERIFY DA SÉRIE: OK`, que dispensa outro completo, ou `VERIFY DA CORREÇÃO: OK`, que não dispensa);
- [ ] antes do PR: `sh agentic/mecanismos/scripts/verify.sh` completo, uma vez (com `VERIFY_REVISOR=rapido` é o único completo e roda as etapas; com `PR_POR=intent`, no fim da série, depois de corrigidos os Menores marcados `corrigir`);
- [ ] revisor, modo diff: `git rev-parse HEAD` no worktree igual ao SHA final do intervalo do brief (o revisor não
  comita) e `git status --porcelain` vazio;
- [ ] revisor, modos design e mudanca (nada commitado): `git status --porcelain` e
  `{ git diff; git ls-files -o --exclude-standard | xargs cat; } | sha256sum` iguais aos que você anotou no
  progress.md antes do despacho. O parecer fica fora do que é conferido;
- [ ] a linha de retorno confere com o arquivo de relatório.
Desvio que é da stack não entra aqui: pelo Princípio 2, vai para o CMD_VERIFY_STACK do projeto.
-->

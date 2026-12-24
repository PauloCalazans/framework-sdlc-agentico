# Escolha de modelo por papel

Lido pelo orquestrador e pelo `/bootstrap`. Os papéis não precisam deste arquivo.

**Regra-mãe:** otimize o custo da task **aprovada**, não o da chamada: rodada extra de revisão, retrabalho e conferência pelo orquestrador entram na conta.

## Níveis
Por capacidade, não por nome:
- **forte** — o modelo de raciocínio de topo disponível;
- **médio** — o modelo de código de uso geral;
- **leve** — o rápido e barato.

O mapeamento produto/modelo → nível fica na composição do time, em `agentic/time.md` ("Onde fica o time").

## Onde fica o time
`agentic/time.md` é local: fora do git, permanente e um só por clone. Fica na árvore principal e é lido de lá também quando a sessão está num worktree; cópia dentro de worktree não vale. Sem ele, ou por preencher, valem os modelos dos adaptadores. O template é `agentic/processo/templates/time.md`.
- **Trocar:** o humano decide, direto ou pelo representante dele; o orquestrador escreve. A composição que estava em "Atual" vai para o topo de "Anteriores", que guarda as 5 últimas (a mais antiga sai), e a nova entra em "Atual" com a data e o motivo. Troca de time não gera commit.
- **"Voltar ao time anterior":** a primeira de "Anteriores" sai de lá e vira a "Atual", com a data de hoje; a que estava em "Atual" vai para o topo de "Anteriores". Pedido de uma data específica: a composição daquela data.
- **Só composição:** papel, produto, modelo, nível e ferramentas. Regra de processo não entra (quantos revisores, que etapa pular): o processo é o do `ciclo.md`.
- **Instância com `agentic/projeto/decisoes/composicao-do-time.md`** (ou uma `D<n>` de time no registro congelado): copie para `agentic/time.md` só a composição em vigor e proponha ao humano revogar a decisão (`**Status:** revogada em <AAAA-MM-DD>: o time agora é local, em agentic/time.md`), num commit. O arquivo da decisão não é apagado (princípio 6). Regra de processo que estava nela não é copiada: mostre-a ao humano. Nos outros clones, que recebem a decisão já revogada, copie dela a composição para o `agentic/time.md` local.

## Nível de partida por papel
O nível acompanha o custo do erro que escapa e a existência de um mecanismo que o pegue.

| Papel | Nível |
|---|---|
| `arquiteto` | forte |
| `revisor` | forte |
| `dominio` | médio |
| `testes` | médio |
| `dev` | médio; o primeiro a rebaixar |
| transcrição (o brief já traz o código completo) | leve |
| orquestrador | médio; forte só se o `revisor` não for forte |

## Ajuste por dado
A medição são as devoluções e rodadas dos pareceres (coluna Causa, em `agentic/.estado/execucao/`) e a linha "Rodadas" dos PRs.
- **Subir um nível:** o papel teve Crítico ou Importante em duas rodadas da mesma task, ou em duas tasks seguidas.
- **Descer um nível, como experimento:** o papel foi aprovado na primeira rodada em três tasks seguidas. Volte se a regra de subir disparar.
- **Antes de trocar o modelo, baixe o esforço de raciocínio,** quando o produto permitir.
- **Nunca rebaixe o `revisor`.** Com o Gate 1 delegado, ele fica no nível forte também em time misto.
- Toda troca é decisão humana: registre-a em `agentic/time.md`, com o dado que a motivou no "Motivo".

## Orquestrador externo ou mais de um produto
Quando os papéis rodam em produtos diferentes (por exemplo, um canvas que orquestra várias CLIs de agente), o orquestrador propõe a composição do time no `/bootstrap` e sempre que o humano mudar os produtos disponíveis:
1. **Inventário.** Para cada produto: modelos e o nível de cada um; cota ou limite da licença; se permite negar escrita a um papel; se aplica `deny` e hooks como o adaptador do Claude Code. Marque cada item `confirmado` ou `inferido`.
2. **Nível.** Atribua pela tabela acima. Na falta do nível pedido, use o mais próximo acima no `arquiteto` e no `revisor`, e o mais próximo abaixo nos demais.
3. **Cota.** Estime os despachos por papel: por spec, `dominio`, `arquiteto` e `revisor` (`spec` e `design`); por mudança enxuta, `arquiteto` e `revisor` (`mudanca`, quando obrigatório); por task, `testes`, `dev` e `revisor` (`diff`), mais as devoluções. Ponha os papéis frequentes no produto com mais cota.
4. **Ferramentas.** O `revisor` vai para um produto que restrinja a escrita ao parecer; sem isso, "escreve só o parecer" fica por revisão e pela conferência ao receber (lista "Ao receber" do template de brief), e a coluna "Ferramentas" diz isso. Os papéis que escrevem (`testes`, `dev`) vão de preferência para um produto que aplique `deny`; nos outros, só os githooks protegem, e a coluna também diz isso.
5. **Independência.** Com mais de uma família de modelos, prefira o `revisor` numa família diferente da do autor do que ele revisa: do `arquiteto` no modo `design` e `mudanca`, do `dev` no modo `diff` (preferência, não exigência). Autor e revisor no mesmo modelo erram juntos: o ponto cego é correlacionado.
6. **Proposta.** Apresente uma composição recomendada e uma alternativa mais barata, com o que cada uma sacrifica. O humano escolhe. Grave a escolhida em `agentic/time.md`, com a tabela papel | produto | modelo | nível | ferramentas, incluindo a linha do orquestrador.

**Verificado por:** revisão. Nenhum mecanismo confere qual modelo de fato rodou.

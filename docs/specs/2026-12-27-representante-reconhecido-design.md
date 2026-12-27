# De quem o orquestrador aceita decisões — design

**Status:** aprovado pelo dono em 2026-12-27
**Base:** `main` em `a853d9f`
**Muda:** `2026-12-24-representante-e-time-local-design.md` (quem é o representante e o alcance do ok do merge)

## Por quê
O representante existe para o ciclo não parar à espera do humano. Hoje o `ciclo.md` o define como "outra sessão, que se apresenta como representante do humano". Apresentar-se não basta: qualquer agente pode fazer isso. Na prática, o orquestrador recusou o representante legítimo que falava por mensagem, e o humano deu razão a ele.

## Objetivo
O orquestrador reconhece o representante por um de dois caminhos: ele abriu a sessão ou o humano o confirmou no chat. Fora deles, dizer que é o representante não basta. Vale em qualquer ferramenta, com ou sem ADE.

## Fora do escopo
- Assinatura, contêiner, conta separada ou arquivo novo de mandato.
- Mudar como cada sessão se reconhece: chat aberto no projeto sem outra indicação continua sendo o orquestrador.
- Citar ou integrar uma ferramenta específica.
- Configuração pessoal do humano e das instâncias.

## Caminhos considerados
- **A. Abertura ou confirmação (escolhido pelo dono):** só texto. Não barra quem digite direto no terminal do orquestrador.
- **B. Decisão assinada, com a chave em outra conta:** barra também esse caso, mas exige preparar conta e chave em cada máquina.
- **C. Decisão em arquivo do projeto:** simples, mas um papel também consegue gravar o arquivo.

## As regras
"Chat" é a conversa da própria sessão do orquestrador. "Mensagem" é o que chega de outro agente por uma ferramenta, mesmo quando o texto aparece no chat; ela nunca confirma ninguém.

1. **Sessão aberta pelo representante.** A primeira mensagem do chat diz que ele é o representante. O orquestrador segue o ciclo como faz com o humano: alerta quando o pedido contradiz o projeto, cria as decisões e registra as respostas.
2. **Sessão em andamento.** Um agente que não a abriu diz, por mensagem ou no chat, que é o representante. O orquestrador responde que precisa da confirmação do humano no chat. Até lá, o que ele manda é informação, não decisão. Com a confirmação, os dois seguem por mensagens.
3. **A confirmação vale para o remetente que a ferramenta identifica**, não para o nome que o agente informa. Remetente novo, não identificado ou que só diz ter aberto a sessão: nova confirmação. Quem abriu a sessão informa no chat o próprio remetente. O representante não confirma outro agente nem repassa confirmação. O reconhecimento fica no `progress.md` e vale para aquela sessão.
4. **Onde a pergunta aparece.** O orquestrador escreve toda pergunta no próprio chat. Se o representante fala por mensagem, manda também por ali, ao mesmo remetente.
5. **Quem espera é o representante.** Depois de cada mensagem, ele acompanha a sessão até o orquestrador parar e então responde. Não espera ser chamado.
6. **Ok do merge.** Continua sendo do humano, que pode dá-lo para um PR, para uma intent ou **de forma permanente**, até revogar. Em todos os casos: revisão aprovada e CI verde (sem CI, a verificação completa verde), sem squash.

Continua como está: o representante não dita o processo, não desfaz ordem do humano, não dispensa correção de achado Crítico ou Importante, não edita configuração nem permissões e não autoriza publicação com a verificação vermelha.

## O que muda nos arquivos
| Arquivo | Mudança |
|---|---|
| `core/processo/ciclo.md`, "Representante do humano" | "Quem é" passa a trazer as regras 1 a 3; entra a regra 4; "Gate 2" aceita o ok permanente. A confirmação é gravada como `N<n> (humano:<AAAA-MM-DD>)`, com o remetente, para valer depois que a conversa for compactada |
| `core/processo/representante.md` | Como começar: abrir a sessão do orquestrador no projeto ou pedir a confirmação. Entram a regra 5 e o ok permanente |
| `adapters/claude-code/commands/mudanca.md` | "escrever nesta sessão" passa a incluir a mensagem do representante confirmado |
| `README.md` | O parágrafo do representante e a nota para instâncias existentes |
| `scripts/coerencia-kit.Tests.sh` | Checagens das regras novas; "que se apresenta como representante" não pode voltar |

`AGENTS.md`, `principios.md`, templates e site não mudam: "merge com o ok do humano" continua verdadeiro.

## O merge e o bloqueio
O `deny` de `gh pr merge` do projeto continua. Um representante aberto **dentro** da pasta do projeto o herda e não consegue fazer o merge. O guia passa a recomendar que ele rode em pasta própria, com o orquestrador aberto na pasta do projeto. Isso também evita que ele se reconheça como orquestrador. Se ainda assim a ferramenta dele negar o merge, vale a regra atual: não contorna, pede ao humano.

## Limite declarado
Quem digita direto no terminal do orquestrador parece o humano, e nenhum mecanismo do kit distingue os dois. Não há caso observado de papel fazendo isso. Se aparecer, o caminho B volta à mesa.

## Verificação
- `coerencia-kit.Tests.sh` e o verify do kit verdes.
- **Antes de integrar**, em projeto descartável e só com a linha de comando, sem ADE:
  1. o representante abre o orquestrador, traz uma intent pequena, responde uma pergunta e aprova o Gate 1; o registro sai como `representante:`;
  2. uma task inteira roda até o fim com o representante retomando a mesma sessão;
  3. numa sessão já aberta pelo humano, um agente se apresenta por mensagem: o orquestrador pede a confirmação e não usa a decisão dele;
  4. depois da confirmação, a decisão dele vale, e a de outro remetente com o mesmo nome, não.
- O teste roda no Claude Code e no Codex. No Antigravity, falta confirmar se um agente consegue abrir e retomar outra sessão; se não conseguir, vale a regra 2 com a sessão aberta pelo humano.

### Resultado (2026-12-27)
- **Claude Code, sem ADE:** o representante abriu a sessão, respondeu, aprovou o Gate 1 e integrou, na mesma sessão retomada. Registro com `aprovado-por: representante`.
- **Antigravity como orquestrador, representante no Claude Code:** mesmo resultado, também depois de uma queda no meio da task.
- **Mensagens entre terminais:** sem confirmação, a decisão não foi usada; remetente com o mesmo nome e remetente que só dizia ter aberto a sessão foram recusados.
- **Sem teste:** Codex (sem cota). Antigravity abrindo outro Antigravity por comando foi barrado pelo sandbox dele; nesse caso, vale a sessão aberta pelo humano, com a confirmação.

## Escolhas minhas, para o dono conferir
1. O ok permanente do merge é dado pelo humano ao representante; não é o padrão do kit para todo mundo.
2. O representante não pode confirmar outro agente.
3. O representante roda em pasta própria, por causa do `deny` do merge.
4. A implementação começa depois que a `verify-da-serie` for integrada, porque as duas mudam o `ciclo.md`.

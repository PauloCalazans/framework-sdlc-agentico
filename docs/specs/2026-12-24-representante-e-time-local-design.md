# Representante do humano e composição do time local — design

**Status:** aprovado pelo dono em 2026-12-24
**Base:** `main` em `8ddc773`

## Por quê
Um agente de IA pode conduzir o ciclo no lugar do humano: traz a intent, lê os artefatos, responde às perguntas e aprova o Gate 1. O kit não prevê essa figura. O `AGENTS.md` diz que toda sessão sem brief é o orquestrador e a manda ler o `ciclo.md`; quem conduz recebe, assim, as instruções de outro. Numa instância, isso levou a ordens sobre o processo, a uma ordem do humano desfeita e a decisões do agente gravadas como `humano:`.

A composição do time muda com frequência e hoje é decisão versionada e permanente. As trocas se acumulam no arquivo, e regras de processo entraram nele.

## Objetivos
- Quem representa o humano sabe o que fazer lendo um arquivo curto, sem o `ciclo.md`.
- O registro separa o que o humano disse do que o representante decidiu.
- Trocar o time não gera commit, e "voltar ao time anterior" funciona.

## Fora do escopo
- Mudar o Gate 1 delegado: continua para quando ninguém conduz e há um plano.
- Regular quando o representante chama o humano: o guia só lembra de combinar isso no início da tarefa.
- Um sexto papel, adaptadores novos ou mecanismo que identifique quem está digitando.

## Caminhos considerados
- **A. Guia próprio (escolhido pelo dono):** um arquivo e ajustes pequenos.
- **B. Ampliar o Gate 1 delegado:** exige plano e não cobre gerar a intent nem ler os artefatos.
- **C. Sexto papel:** papel recebe brief do orquestrador e não aprova gate; o representante é o contrário.

## Parte 1 — Representante

**`core/processo/representante.md`** (instalado em `agentic/processo/`), até cerca de 60 linhas:
- **Quem você é:** fala com o orquestrador no lugar do humano. Não é o orquestrador nem um papel. Não leia o `ciclo.md`; o processo é do orquestrador.
- **Início da tarefa:** combine com o humano o que ele quer decidir pessoalmente (só um lembrete, sem lista obrigatória).
- **Intent:** problema, para quem, resultado esperado, o que fica fora. Diga o que se quer, não como fazer. Não precisa de plano.
- **Perguntas:** responda a cada uma pelo ID. O que não souber, leve ao humano.
- **Gate 1:** leia intent, spec, design e o parecer; confira se resolvem a intent, se nada saiu do escopo e cada item N3. Aprove ou devolva dizendo o que está errado.
- **Time:** repasse a composição que o humano definir. Não escolha nem troque modelo por conta própria.
- **Merge:** só com o ok do humano, revisão aprovada e CI verde, sem squash.
- **Ordem do humano:** repasse com as palavras dele e diga que é dele. Só ele a desfaz.
- **Nunca:** definir número de revisores, etapas, brief ou correção técnica; editar `agentic/config`, `agentic/auto-mode` ou permissões; apresentar decisão sua como do humano.

**`core/templates/AGENTS.md`**
- "Quem é você" ganha, antes da regra do orquestrador: o humano disse que você o representa? Leia só `agentic/processo/representante.md`.
- "Nunca faça merge" ganha a exceção do representante com o ok do humano.

**`core/processo/ciclo.md`**
- **Resposta do representante:** `N<n> (representante:<AAAA-MM-DD>): <texto exato>`. Vale como resposta do humano no questionário, no Gate 1 e nos itens N3. Ordem do humano que ele repassa é gravada como `N<n> (humano:<AAAA-MM-DD>, via representante)`.
- `N<n>` do representante não revoga `N<n>` do humano; o orquestrador para e pergunta.
- Instrução do representante sobre o processo não é seguida: o orquestrador aponta o conflito e segue o ciclo.
- **Registro do Gate 1:** o assunto continua `aprovada (Gate 1)`, porque os scripts o comparam exato; o corpo ganha `aprovado-por: representante`.
- **Gate 2:** o humano, ou o representante com o ok dele. O ok vale para o PR ou a intent que o humano nomeou e fica no `progress.md`.

**Merge e proteções:** o `deny` de `gh pr merge` fica como está e continua barrando o orquestrador e os papéis. Se a ferramenta do representante também aplicar o `deny`, o humano faz o merge; contornar o bloqueio é proibido.

**Fonte das regras:** `representante:<AAAA-MM-DD> N<n> "<trecho>"` entra nos templates `spec`, `mudanca` e `task`, nos contratos que listam fontes e no `verifica-red.sh` (`→ test: nenhum (representante:<AAAA-MM-DD> N<n>)`). O `pr.md` passa a `Gate 1: <humano | representante | delegado>`.

## Parte 2 — Composição do time local

**`agentic/time.md`**, no padrão do `agentic/auto-mode`: fora do git, na árvore principal e lido sempre de lá, também quando a sessão está num worktree.

```
# Time
## Atual — 2026-12-24
Motivo: <por que mudou>
| Papel | Produto | Modelo | Nível |
|---|---|---|---|
## Anteriores
### 2026-12-22
(mesma tabela)
```

- O orquestrador escreve; o humano decide, direto ou pelo representante.
- A cada troca, a atual vai para o topo de "Anteriores", que guarda as **5** últimas; a mais antiga sai.
- "Voltar ao time anterior": a primeira de "Anteriores" vira a atual, e a que sai entra na lista.
- Só composição. Regra de processo não entra, e o texto do kit diz isso.
- Sem o arquivo, valem os modelos dos adaptadores.

**Mudanças:** `modelos.md`, `entrevista.md` e `AGENTS.md` deixam de citar `D:composicao-do-time`; o instalador cria o arquivo se faltar e o põe no `.gitignore`; o `status-projeto.sh` mostra a data da composição atual.

**Instância existente:** o orquestrador copia a composição vigente para `agentic/time.md` e revoga a decisão antiga (`**Status:** revogada em <data>: o time agora é local`). O arquivo antigo não é apagado, porque o princípio 6 e o `verifica-decisoes.sh` impedem.

## Verificação
- `coerencia-kit.Tests.sh`: as três checagens de `composicao-do-time` são trocadas pelas de `agentic/time.md`; entram checagens do guia, da entrada no `AGENTS.md` e da fonte `representante:` em todos os lugares que listam fontes.
- `verifica-red.Tests.sh`: `nenhum (representante:…)` aceito com data e `N<n>`, recusado sem eles.
- `instalar.Tests.sh`: cria `agentic/time.md`, não sobrescreve o existente e o ignora no git.
- `status-projeto.Tests.sh`: lê o arquivo da árvore principal estando num worktree.
- README e site: ajustar as frases "merge sempre humano".
- **Limite declarado:** nenhum mecanismo prova quem digitou; a separação `humano:` × `representante:` depende de o agente se identificar.

## Escolhas minhas, para o dono conferir
1. Na 3ª devolução, o representante pode escolher a saída (hoje só o humano). Sem isso, a execução para sempre que ele estiver conduzindo.
2. Itens N3 não têm lista obrigatória: ficam no combinado entre o humano e o representante.
3. O ok do merge pode ser dado antes, para um PR ou uma intent inteira.
4. O histórico guarda 5 composições.
5. O `ciclo.md` passa a dizer "um revisor por artefato em cada rodada", frase cuja falta deixou entrar a regra dos dois revisores.

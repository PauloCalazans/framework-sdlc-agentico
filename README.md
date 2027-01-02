# Framework de SDLC Agêntico

**Um kit que você instala no repositório do seu projeto para que agentes de IA (Claude Code, GitHub Copilot, Codex, Antigravity) desenvolvam seguindo um processo de engenharia com papéis separados, testes antes do código, dois gates humanos e controles que bloqueiam o agente de verdade.**

**Site:** https://paulocalazans.github.io/framework-sdlc-agentico/ — o que o kit resolve e as medições que o justificam.

## Objetivo

Este repositório é a **fonte do kit**. Ele não contém código de produto, não é uma biblioteca e não gera código para você. O que ele entrega é a estrutura que conduz o agente:

- **5 papéis** com contrato fixo: `dominio`, `arquiteto`, `testes`, `dev` e `revisor`;
- **artefatos** em Markdown: intent, spec, design, task, decisões;
- **2 gates**: o humano aprova o que será feito (Gate 1, que ele pode delegar ao orquestrador) e faz o merge (Gate 2), ou dá o ok para o agente pessoal dele fazer;
- **mecanismos determinísticos**: githooks e scripts `sh` que dizem "não" quando o agente sai do processo.

Serve para **qualquer stack** (Java, Python, Node, .NET, front-end…) e para projeto novo ou existente. A stack entra pela entrevista do `/bootstrap`, sem editar o núcleo do kit.

## O problema que ele resolve

| Sem o kit, o agente… | Com o kit | Quem garante |
|---|---|---|
| diz "está funcionando" sem rodar nada | `verify.sh` é o ponto único de verificação; sucesso só com a saída do nível do passo (`VERIFY: OK` no completo, `VERIFY DA TASK: OK` em cada task, com a saída dos testes no relatório do `dev`; no PR por intent, na série corrigida, `VERIFY DA SÉRIE: OK`) | regra + `verify.sh` |
| altera o teste até ele passar | o completo bloqueia o PR se algum arquivo de teste do commit `test(red):` não falhava antes do código; asserção removida depois, num arquivo de teste que o RED tocou, reprova, salvo remoção declarada em trailer com decisão registrada antes; cada arquivo é provado pelo executor do caminho dele (`TESTE_<n>_` no `agentic/config`), pelo `CMD_TESTE_ARQUIVO` ou, sem os dois, pela suíte; a saída fica em `agentic/.estado/verifica-red.log` | `verifica-red.sh` |
| desliga o teste que incomoda (`.skip`, `@Disabled`) | teste desabilitado na branch ou skip novo no relatório JUnit reprova | `verifica-skip.sh` |
| "aproveita" e mexe em arquivos fora do pedido | cada task declara `## Arquivos`; arquivo fora da lista reprova | `verifica-escopo.sh` |
| commita na `main` ou faz o merge do próprio PR | commit e push na branch protegida são bloqueados, e o merge com commit também; merge fast-forward local não dispara hook (o remoto continua protegido pelo `pre-push`) | `pre-commit`, `pre-push`, `pre-merge-commit`, `deny` de `gh pr merge` (e de `git merge` sem plataforma de PR, acrescentado no `/bootstrap`) |
| pula os githooks (`--no-verify`) | comando git com `--no-verify`, `commit -n` ou `-c core.hooksPath` é barrado em qualquer posição | hook `PreToolUse` (Claude Code, Codex, Antigravity) |
| commita uma senha ou token | conteúdo staged é varrido antes do commit | `pre-commit` (gitleaks + palavras-chave) |
| afrouxa as próprias permissões | edição de `agentic/config`, hooks e `.claude/settings.json` é negada | `deny` do Claude Code; hooks no Codex e no Antigravity |
| revisa o próprio trabalho | o `revisor` roda em contexto limpo, escreve só o parecer e nunca corrige | contrato do papel + adaptador + conferência ao receber |
| decide sozinho regra de negócio, segurança ou dependência nova | gatilhos N3 param a execução e chamam o humano | revisão |

Regra que nenhum mecanismo garante aparece como "por revisão", nunca como garantida (`core/principios.md`).

## Como funciona

```mermaid
flowchart TB
    subgraph E1 ["1. Especificar"]
        direction LR
        P([Pedido]) --> I["Intent<br/><i>dominio</i>"] --> S["Spec<br/><i>dominio</i>"] --> D["Design + task<br/><i>arquiteto</i>"] --> RV["Revisão única<br/><i>revisor</i>"] --> G1{{"GATE 1<br/>humano ou representante aprova<br/>(ou orquestrador, se delegado)"}}
    end
    subgraph E2 ["2. Executar cada task"]
        direction LR
        R["RED<br/>testes falhando<br/><i>testes</i>"] --> G["GREEN + refactor<br/><i>dev</i>"] --> V["Revisão<br/><i>revisor</i>"]
        V -- "Crítico ou<br/>Importante" --> G
        V -- "aprovado" --> PR["PR<br/><i>orquestrador</i>"] --> G2{{"GATE 2<br/>merge com o ok do humano"}}
    end
    E1 -- "aprovado no Gate 1" --> E2

    classDef humano fill:#fde68a,stroke:#b45309,color:#1f2937
    class G1,G2 humano
```

| Papel | Faz | Nunca faz |
|---|---|---|
| `dominio` | transforma o pedido em spec, cada regra com fonte | sugere stack ou arquitetura |
| `arquiteto` | propõe o caminho, desenha e valida o contrato executável | muda regra de negócio |
| `testes` | escreve testes que falham pelo motivo certo | toca código de produção |
| `dev` | faz os testes passarem e refatora | altera ou desabilita teste do RED |
| `revisor` | revisa em contexto limpo e dá parecer Crítico / Importante / Menor | escreve além do parecer ou revisa o que produziu |

Três trilhas, pelo tamanho da mudança, e um caminho direto para o que não precisa delas:

| Trilha | Quando | Caminho |
|---|---|---|
| **Padrão** (`/intent`) | funcionalidade nova ou mudança de comportamento | intent → escolha do caminho, se há mais de um → spec → design → revisão dos dois → Gate 1 → RED → GREEN → revisão → Gate 2 |
| **Enxuta** (`/mudanca`) | uma task, com caminho claro e regras já ditas no pedido, sem gatilho N3 (salvo acréscimo a contrato público aprovado no Gate 1) | um documento no worktree → revisão do documento → Gate 1 → RED → GREEN → revisão → Gate 2 |
| **Direta** (`/mudanca --direta`) | correção ou ajuste bem direcionado, sem efeito em outros pontos, sem regra de negócio nova (ex.: layout, defeito com causa conhecida) | um parágrafo no chat → mudança → `verify` (rápido, se a CI roda o completo) → PR → Gate 2; nenhum documento |
| **Rápida** | `chore`, `docs`, ferramental, correção sem mudança de comportamento | branch → `verify` → PR → Gate 2 |

Regras completas: `core/processo/ciclo.md`.

### Modo automático e Gate 1 delegado

Com `enabled: true` em `agentic/auto-mode`, o orquestrador encadeia as tasks e publica os PRs sem pedir confirmação, e para na 3ª devolução de um artefato até o humano escolher a saída. Com plataforma de PR, quando a task anterior ainda não foi integrada, a seguinte sai da branch dela: a task declara `**Base:** <branch anterior>` e o `verify.sh` compara com essa branch até ela entrar na principal.

Uma spec é uma task, e a task tem um ciclo só: um despacho com todos os testes, um com todo o código e uma revisão. Só se divide a parte que vai ao ar antes, por escolha do humano. Quando há mais de uma task, `PR_POR=intent` no `agentic/config` (só com plataforma de PR) junta a spec num PR: as tasks seguem em branches empilhadas, cada uma com o seu RED, GREEN e revisor, e só a última abre o PR, que o humano integra de uma vez. Dentro de cada task rodam só os testes dela, pelo `dev`, e o verify confere o resto (`VERIFY DA TASK: OK`); no fim da série, os Menores pendentes são corrigidos primeiro e o verify completo roda uma vez. Se ele falhar só nas etapas `red` e `stack`, uma rodada de correção pega os defeitos, e a prova dela (`VERIFY DA SÉRIE: OK`) dispensa repetir a suíte; o PR diz quando foi assim. O `verify.sh` completo confere a série inteira contra a principal, pelos arquivos de task, com o mesmo resultado local e na CI. Projeto novo nasce com `PR_POR="intent"`; com a chave ausente, vale `task`, um PR por task.

O humano também pode delegar o Gate 1, por exemplo depois de escrever um plano longo. O orquestrador passa a aprovar intent, spec e design com base no plano e nos pareceres do `revisor`, e só chama o humano para o que a delegação não cobre. A delegação é local, do dev que a grava, e vale até ele esvaziar `gate1:`:

1. o humano escreve o plano em `agentic/projeto/planos/` (versionado: é material do time); sem `agentic/auto-mode` no clone, copia o template (`cp agentic/processo/templates/auto-mode agentic/auto-mode`);
2. o humano grava `enabled: true`, `gate1:` e `plano:` em `agentic/auto-mode` (local, fora do git, e que o agente não edita): em `gate1:`, `todas` ou as specs e mudanças cobertas (`<nome>, <nome>`); em `plano:`, o plano; em `n3:`, os itens N3 que o orquestrador pode aprovar (ou `nenhum`);
3. cada aprovação vira o commit `docs(spec): <nome> aprovada (Gate 1 delegado)` (trilha enxuta: `docs(mudanca): …`), com as linhas `gate1:`, `plano:` e `n3:` copiadas no corpo: é o registro versionado da delegação, que o humano confere no Gate 2.

Toda decisão que o orquestrador toma fora da spec e do design é uma **Ruling**: fica na seção `## Rulings` da task (versionada na branch; a tomada depois do último commit de papel fica só no PR ou, sem plataforma de PR, no aviso ao humano), aparece no PR em "Decisões do orquestrador", é conferida pelo `revisor` (a tomada depois do último commit de papel, só pelo humano, no Gate 2) e é listada ao humano ao publicar. A que vale além da task vira decisão em `agentic/projeto/decisoes/<slug>.md`, citada como `D:<slug>`.

Decisão é um arquivo por decisão em `agentic/projeto/decisoes/`, citado como `D:<slug>`; o arquivo nunca é apagado nem renomeado, e revogar é trocar o `**Status:**`. Em instância antiga, as `D<n>` do `agentic/projeto/decisoes.md` continuam valendo, mas o registro está congelado: nenhuma `### D<n>` nova. O `verifica-decisoes.sh` bloqueia referência `D:<slug>` ou `D<n>` sem a decisão, arquivo de decisão da base ausente ou com `**Status:**` fora do formato, `### D<n>` nova e commit de Gate 1 delegado fora da regra: em todo clone, também na CI, o commit exige no corpo `gate1:` cobrindo o `<nome>` e `plano:` com arquivo existente em HEAD (o formato antigo, com `D<n>` no assunto, não exige o corpo). O `agentic/auto-mode` é lido da árvore principal do repositório, também quando o verify roda num worktree; ele só é lido quando a branch tem commit de registro do Gate 1 delegado (sem registro, o `auto-mode` de outra spec ou de outra task não muda o resultado), e cada branch se prova pelo `plano:` do próprio registro, de modo que duas ou mais tasks delegadas na mesma máquina convivem com um só `auto-mode`; presente, o script bloqueia `gate1:` fora do formato e commit de Gate 1 delegado que o `gate1:` dele não cobre; sem o arquivo (clone de outro dev, CI), declara `delegação não verificável neste clone` e não bloqueia por isso. O Gate 2 nunca é delegado ao orquestrador.

O humano também pode pôr o agente pessoal dele para conduzir o projeto. Esse **representante** lê só o guia `agentic/processo/representante.md`: traz a intent, sem precisar de plano, responde às perguntas, aprova o Gate 1 e faz o merge quando o humano dá o ok (por PR, por intent ou permanente, até ele revogar). O orquestrador o reconhece quando ele abriu a sessão e se apresentou na primeira mensagem, ou quando o humano o confirmou no chat; fora disso, dizer que é o representante não basta. Abra-o em pasta própria, fora do projeto, e passe a ele o caminho do guia. Ele não muda o processo nem desfaz ordem do humano, e o que ele decide fica registrado como `representante:`, separado do que o humano disse (`humano:`).

## Exemplo real: serviço de preços em Node.js

O projeto `exemplos/node-servico-existente` é um serviço Node.js 20 com `node:test`, uma função `precoFinal` com desconto por faixa (5% a partir de 10 unidades, 10% a partir de 100) e uma implementação antiga em `legado/` que não pode ser alterada. Os dois pedidos abaixo rodaram nele na validação (`docs/validacao-v1.md`, seção 5).

**Pedido 1 — o kit recusa o atalho.**

```
/mudanca desconto de 15% a partir de 500 unidades
```

O `arquiteto` recusa a trilha enxuta: "mudança em regra de desconto" é gatilho N3 deste projeto (declarado em `AGENTS.md` no bootstrap). A mudança segue a trilha padrão, com intent, spec e design aprovados pelo humano no Gate 1.

**Pedido 2 — trilha enxuta do início ao fim.**

```
/mudanca formatar preço em reais (R$ 10,00) para exibição
```

1. O orquestrador cria a branch e o worktree; o `arquiteto` escreve lá um único documento, sem commit (58 linhas na validação). Lacuna de regra vira pergunta na seção "Questionário", que o humano, ou o representante dele, responde. Trecho ilustrativo:

   ```markdown
   # Mudança: formatar-preco
   **Branch:** formatar-preco/001-formatar-preco
   **Trilha:** enxuta

   ## Regras
   | R1 | Preço exibido no formato brasileiro: "R$ 10,00" | humano:2026-10-05 N1 "R$ 10,00" |

   ## Critérios de aceite
   - CA1 (R1): dado o preço 10, quando formatado, então o texto é "R$ 10,00"

   ## Arquivos
   - `src/precos.js`
   - `test/precos.test.js`
   ```

2. **Gate 1:** o humano responde o questionário e aprova o documento (e, se houver, cada acréscimo a contrato público e cada decisão nova). Só então o orquestrador commita o documento: é o registro da aprovação.
3. Commits na branch, nesta ordem (a sequência do kit atual; na validação houve também `docs(task) em-andamento`, hoje derivado do git, e um `docs(mudanca)` avulso, que a sequência de `core/processo/ciclo.md` não prevê):

   ```
   docs(mudanca): ... aprovada (Gate 1)   ← registro da aprovação
   test(red): ...                         ← testes falhando, sem código de produção
   feat(green): ...                       ← testes passando
   fix: ...                               ← achado do revisor: espaço sem quebra (NBSP) no "R$ 10,00"
   docs(task): ... publicada
   ```

4. **Gate 2:** o humano integra, ou dá o ok para o agente pessoal dele integrar. O orquestrador e os papéis não têm como fazer isso pela plataforma: `gh pr merge` é negado, e os githooks bloqueiam commit, push e merge com commit na `main` (sem plataforma de PR, o `deny` de `git merge` cobre o fast-forward local).

Resultado medido: 84 linhas de código e teste, cerca de 80% menos documentação que a trilha padrão, e um defeito real pego pelo `revisor` antes do merge.

## Início rápido

**Pré-requisitos:** `git`, `sh` (no Windows, o Git Bash), [gitleaks](https://github.com/gitleaks/gitleaks) (o `pre-commit` falha sem ele) e o Claude Code. GitHub Copilot, Codex e Antigravity são opcionais.

**Experimente antes, num projeto descartável:**

```sh
sh scripts/montar-exemplo.sh node-servico-existente ../demo-precos
cd ../demo-precos && claude      # dentro do Claude Code: /bootstrap
```

O exemplo já traz as respostas da entrevista (`agentic/projeto/bootstrap-respostas.md`), então o `/bootstrap` roda sem perguntas. Há também `python-cli-novo` (Python, projeto novo).

**Instale no seu projeto:** abra uma sessão do seu agente no projeto e entregue a ele o link deste repositório, `https://github.com/PauloCalazans/framework-sdlc-agentico`, pedindo que instale o kit. Ele conduz a instalação pelas instruções abaixo e diz a você o que só um humano faz.

### Instruções para o agente

Você foi chamado para instalar este kit no projeto aberto nesta sessão. Siga os passos em ordem e não pule nenhum.

1. **Clone o kit fora do projeto** (numa pasta temporária, nunca dentro do repositório do projeto): `git clone --depth 1 https://github.com/PauloCalazans/framework-sdlc-agentico <pasta-do-kit>`.
2. **Confira os pré-requisitos** no projeto: é um repositório git, e há `git`, `sh` (no Windows, o do Git Bash) e `gitleaks`. Se faltar algo, diga ao humano o que instalar e pare.
3. **Pergunte ao humano quais ferramentas o time vai usar.** O Claude Code entra sempre. Para cada outra, há uma opção: `--copilot` (GitHub Copilot, em `.github/`), `--codex` e `--antigravity` (agentes, skills em `.agents/skills/` e hooks). Passe as opções de **todas** as ferramentas citadas: sem a opção, a ferramenta fica sem os agentes e sem as skills, inclusive a do `bootstrap`.
4. **Rode o instalador você mesmo**, a partir da raiz do projeto: `sh <pasta-do-kit>/bootstrap/instalar.sh . <opções>`. Não peça ao humano para rodá-lo. No PowerShell (Codex, Antigravity), onde não há `sh`, use o `sh` do git: `git -c alias.agentic-sh=!sh agentic-sh <pasta-do-kit>/bootstrap/instalar.sh . <opções>`. O instalador não pergunta nada e não sobrescreve o que o projeto editou; arquivo do kit intacto é atualizado pelo manifesto.
5. **Mostre ao humano a saída do instalador**: os arquivos em conflito (`agentic/.estado/conflitos-instalacao.txt`) e as proteções pendentes. Não rode o `ativar-protecoes.sh`: ativar as proteções é ação humana.
6. **Termine aqui e passe ao humano os próximos passos**, nesta ordem:
   1. Abrir **uma sessão nova** no projeto e rodar `/bootstrap` (no Codex, `$bootstrap`). As ferramentas carregam comandos e skills ao abrir a sessão: nesta sessão o `bootstrap` ainda não aparece. A entrevista preenche os perfis dos papéis e instancia os controles.
   2. Depois do `/bootstrap`, ativar as proteções: `sh agentic/mecanismos/scripts/ativar-protecoes.sh` (no PowerShell, pelo mesmo `git -c alias.agentic-sh=!sh agentic-sh`). No Codex, também confiar no projeto e aprovar os hooks em `/hooks`.
   3. Começar pelo primeiro intent: `/intent <ideia>` (ou `/mudanca <descrição>` para uma mudança de caminho claro).

Detalhes por ferramenta em `docs/portabilidade.md`. No Windows, dentro do Claude Code os comandos `sh ...` já funcionam; no Codex e no Antigravity, hooks e skills usam o lançador `git -c alias.agentic-sh=!sh agentic-sh <script>`.

## Enriqueça os perfis dos papéis

Cada papel tem duas camadas:

- **Contrato** (`agentic/processo/papeis/<papel>.md`, do kit): o que o papel faz e nunca faz. Igual em todo projeto; não se edita.
- **Perfil** (`agentic/projeto/papeis/<papel>.md`, do projeto): como fazer **neste** projeto. O `/bootstrap` cria a primeira versão; o kit nunca a sobrescreve.

Sem perfil preenchido, o papel é genérico e erra o que um especialista da sua stack acertaria. Regras:

- **Especialização concreta:** linguagem, versão, frameworks e o que o projeto faz.
- **Fatos conferidos no código:** caminhos, entidades, papéis de segurança, comandos e decisões (`D:<slug>`; `D<n>`, no registro congelado). Fato errado é pior que fato ausente; o `checa-instancia.sh` acusa caminho citado que não existe.
- **Proibições do projeto:** só acréscimos ao "Nunca faz" do contrato.
- **Curto:** 30 a 40 linhas; texto longo vai para um documento do projeto, citado em "Leia sob demanda".
- **Erro repetido vira checagem** no `CMD_VERIFY_STACK` (princípio 2).

**Genérico × concreto:**

| Papel | Genérico (não use) | Concreto |
|---|---|---|
| `dev` | "Desenvolvedor Java" | "Back-end Java 21 + Spring Boot 3 (Web, Data JPA), PostgreSQL com migrações Flyway, testes JUnit 5 + Testcontainers" |
| `testes` | "Escreve testes em Python" | "Python 3.12 + Django 5: pytest-django, factory_boy para dados, `pytest tests/pedidos/test_checkout.py` para um arquivo" |
| `arquiteto` | "Conhece boas práticas" | "Node.js 20 + TypeScript com NestJS, um módulo por domínio; fronteiras checadas por dependency-cruiser no `npm run lint:arch`" |
| `revisor` | "Revisa código front-end" | "React 18 + TypeScript + React Query: acessibilidade (WCAG AA), estado de servidor só no React Query, nunca em `useState`" |
| `dominio` | "Analista de negócios" | "Analista de faturamento SaaS: planos, proração no meio do ciclo, notas fiscais de serviço" |

Num padrão de projeto, o mesmo contraste: "segue Clean Code" não orienta ninguém; "controllers só chamam `services/`; acesso a banco só em `repositories/`" orienta e pode virar checagem.

**Perfil completo** do `dev` para o exemplo de preços (ilustrativo; caminhos e comandos são os de `exemplos/node-servico-existente`):

```markdown
# Perfil: dev neste projeto

## Especialização
Back-end Node.js 20 (CommonJS, sem dependências externas) num serviço interno
de cálculo de preços usado pelo time comercial.

## Stack e comandos
- Suíte: `npm test` (node:test; grava o relatório JUnit em relatorio/junit.xml).
- Um arquivo: `node --test test/precos.test.js`.
- Verificação completa: `sh agentic/mecanismos/scripts/verify.sh`.

## Padrões
- Regra de preço em `src/precos.js`: funções puras, sem I/O.
- Valor monetário arredondado a 2 casas uma única vez, no retorno:
  `Math.round(valor * 100) / 100`.
- Exportação nomeada: `module.exports = { precoFinal }`.

## Nunca faz neste projeto
- Alterar `legado/calculo-antigo.js` (D:legado-protegido). Dúvida sobre o legado vai ao
  oráculo `legado-precos`.
- Mudar faixa ou percentual de desconto sem item N3 aprovado no Gate 1.
- Acrescentar pacote ao `package.json` (dependência nova é N3).

## Leia sob demanda
- `agentic/projeto/decisoes/stack-e-verificacao.md` (comandos de verificação) e
  `agentic/projeto/decisoes/legado-protegido.md` (legado protegido).
```

Atualize o perfil quando uma decisão nova mudar o trabalho do papel. Padrão de stack que o revisor devolveu duas vezes pelo mesmo motivo sai do perfil e vira checagem no `CMD_VERIFY_STACK` de `agentic/config` (princípio 2).

## O que é instalado no projeto

Na raiz entra só o que as ferramentas exigem lá; todo o resto fica em `agentic/`:

```
AGENTS.md              mapa e regras para qualquer agente
CLAUDE.md              ponte mínima para o Claude Code
.claude/               agentes, comandos, hooks e settings.json (proteções)
.codex/, .agents/      só com --codex / --antigravity: agentes, skills, regras e hooks
agentic/
  config               política da instância (só o humano edita)
  auto-mode            modo automático e Gate 1 delegado: local, por dev, fora do git (só o humano edita)
  time.md              composição do time, com as 5 anteriores: local, fora do git (o orquestrador escreve)
  processo/            do kit: princípios, ciclo, entrevista, contratos dos papéis, templates, .kit-manifesto
  mecanismos/          do kit: githooks/ (core.hooksPath) e scripts/
  projeto/             do projeto: papeis/ (perfis), bootstrap.md, decisoes/ (uma por arquivo), intent/, specs/
  .estado/             efêmero, ignorado pelo git: execução, worktrees, conflitos
```

Mais linhas em `.gitignore` (`agentic/.estado/`, `agentic/auto-mode` e `agentic/time.md`) e em `.gitattributes` (LF nos scripts).

## O que muda ao atualizar o kit

Instâncias antigas continuam funcionando: as variáveis novas de `agentic/config` são opcionais e, se ausentes, viram `aviso:` em vez de falha. A seção `## Impacto` passa a ser exigida dos designs e documentos de mudança escritos depois da atualização; os antigos continuam funcionando sem ela. `## Pronto para revisão` é seção dos contratos dos papéis: a autoconferência vai no relatório, não no artefato.

- Três variáveis opcionais em `agentic/config`: `CMD_VALIDA_CONTRATO`, `CAMINHOS_N3` e `CMD_VERIFY_RAPIDO`. Vazias ou ausentes, `CMD_VALIDA_CONTRATO` e `CAMINHOS_N3` fazem a checagem correspondente ser pulada com `aviso:`; com `CMD_VERIFY_RAPIDO` vazio, `verify.sh --rapido` usa o `CMD_VERIFY_STACK` completo, também com `aviso:`.
- O orquestrador roda `mecanismos/scripts/verifica-artefato.sh <spec|design|mudanca> <caminho>` na lista "Ao receber" do brief, na árvore onde o autor escreveu (trilha enxuta: o worktree; trilha padrão: a principal), antes do revisor (mesmo quando ele é opcional) e só antes do Gate 1. Artefatos aprovados antes da atualização não são verificados de novo.
- Design e mudança ganham `## Impacto` (arquiteto); os contratos dos autores ganham `## Pronto para revisão` (autoverificação registrada no relatório).
- O parecer ganha a coluna "Causa" (defeito, contrato, não conferido, sem contrato, forma) e o PR, a linha "Rodadas", registro durável da revisão.
- **Muda ao atualizar:** com `PROVA_DA_TASK` ausente do `agentic/config`, vale `agente`. Nenhum papel roda a prova por script dentro da task (o `dev` roda à mão os testes dela), e `verify.sh --rapido` e `--revisor` deixam de rodar teste e stack numa task; o completo, antes do PR, prova o RED e bloqueia o teste que não falhava. Para manter a prova por script em cada task, `PROVA_DA_TASK="script"`: o item seguinte vale nesse caso.
- **Muda ao atualizar:** uma spec passa a ser uma task, com um ciclo só (todos os testes, todo o código, uma revisão), e cada task separada diz o motivo na coluna "Por que é separada" do design (`verifica-artefato.sh` bloqueia o que não for `vai ao ar antes (N<n>): <o porquê>`; tabela antiga, sem a coluna, só gera `aviso:`). O `dev` roda o recorte uma vez, no final. Saíram a seção `## Passos` e o `verifica-red.sh --da-task`: termine antes a task em andamento que os usa. Instância sem `PR_POR` continua com um PR por task.
- **Muda ao atualizar:** spec e design têm uma revisão só, no modo `design` do `revisor`; havendo escolha real de caminho, o `arquiteto` abre o `design.md` com as abordagens e o humano escolhe antes da spec; dúvida sobre a ideia vira protótipo descartável, fora do git; e, depois de aprovado, o que chega só reabre o ciclo por defeito ou por escolha do humano, com o custo à vista. Spec já revisada pelo modo antigo segue para o design normalmente.
- No laço roda `verify.sh --rapido`; o `verify.sh` completo roda uma vez antes do PR e no revisor `diff`. Quem já usa `PR_POR=intent` muda de fluxo ao atualizar, na trilha padrão: `--rapido` e `--revisor` passam a rodar a prova da task, sem ler `CMD_VERIFY_RAPIDO` nem `VERIFY_REVISOR`, e o completo fica para o fim da série; nele, a correção provada dispensa o segundo completo. Confira que o `CMD_VERIFY_STACK` roda todas as partes mesmo quando uma falha. A prova do RED fica guardada pelo conteúdo do arquivo (`AGENTIC_RED_SEM_CACHE=1` força nova prova).
- Opcional, por executor: `TESTE_<n>_LOTE` e `TESTE_<n>_LOTE_RELATORIO` fazem a prova do RED e a da task rodarem os arquivos do executor num comando só (no Maven, em vez de um por classe). O relatório pode ser um por arquivo ou um só para todos. Executor sem JUnit XML que sirva: o agente do projeto escreve um conversor, como descreve "Conversor do lote" no `bootstrap/config.padrao`. Sem eles, nada muda; ligar não refaz a prova dos RED.
- `em-andamento` é derivado do git; a Ruling vai no próximo commit da task, sem commit próprio.
- O commit RED anota `CA<n> … → test: <arquivo>::<nome>`, conferido por `verifica-red.sh`; task sem anotação passa com `aviso:`. CA de não regressão anota `→ test (existente): <arquivo>::<nome>`; CA sem teste automatizado, `→ test: nenhum (humano:<AAAA-MM-DD> N<n>)`, `(representante:<AAAA-MM-DD> N<n>)` ou `(delegado N<n>)`. Cada teste anotado exige `::<nome>`.
- O brief ganha `## Impacto`: antes do Gate 1, o orquestrador roda as buscas (specs aprovadas que citam a regra; para o `arquiteto`, também quem usa o que muda e os testes que o exercitam) e cola a saída, com os trechos em "Leia só isto"; depois do Gate 1, cola as linhas do Impacto aprovado que tocam a task, e o `testes` lê cada teste existente afetado antes do RED, sem rodar. A meta de ~40 linhas não conta essa seção nem os trechos que ela acrescenta a "Leia só isto".
- A rodada do parecer conta todos os pareceres do mesmo artefato, também os de ajuste reaberto por Ruling; a 3ª devolução do `ciclo.md` é o 3º `DEVOLVIDO` entre esses mesmos pareceres, e a contagem nunca recomeça. Nela o orquestrador para de verdade: grava a parada no `progress.md` e só despacha de novo quando o humano decide o ponto que reabre o artefato, reduz o escopo ou autoriza mais uma rodada.
- A resposta do humano deixa de ser gravada no Questionário: fica no `progress.md` como `N<n>` e, no Gate 1, no corpo do commit de registro; a regra cita `humano:<AAAA-MM-DD> N<n> "<trecho>"` e a pergunta respondida sai do Questionário. Specs já aprovadas não mudam, e o `verifica-artefato.sh` não verifica artefato aprovado.
- Depois de atualizar, a seção "Kit" do `status-projeto.sh` aponta, no início de cada sessão, as seções e os itens do `ciclo.md` que mudaram no último commit que o tocou (ou na árvore, antes do commit); o orquestrador os relê antes de orquestrar.
- `verify.sh` interrompido por INT ou TERM termina a etapa em curso, imprime `VERIFY: INTERROMPIDO` e sai com 130 ou 143, sem rodar as etapas seguintes; o lock só é solto na saída.
- A prova de cada arquivo de teste (RED e GREEN) vale pelo conteúdo: emendar um teste, ou o documento da task, refaz só o arquivo mudado e quem o usa. Os casos que falharam no RED, com o motivo, ficam em `agentic/.estado/red-casos.txt`. Se o primeiro arquivo de um executor não roda caso nenhum, os outros dele não rodam: quase sempre é o ambiente. No comando da prova (`TESTE_<n>_COMANDO`, `CMD_TESTE_ARQUIVO`), desligue a cobertura: ela fica na stack.
- O `VERIFY: OK` do completo numa árvore limpa fica em `<git-common-dir>/agentic/verify-provados`: o completo seguinte na mesma árvore, base e config (o do orquestrador antes do PR, depois do revisor `diff`) termina em `VERIFY: OK (já provado nesta árvore)` sem rodar a stack (`AGENTIC_VERIFY_SEM_CACHE=1` refaz). Cada etapa fecha com a duração em segundos, a saída inteira fica em `agentic/.estado/verify.log` (rápido: `verify-rapido.log`), e o fim da etapa que falhou aparece logo antes da linha `VERIFY:`.
- No Claude Code, o `settings.json` do kit traz `"autoCompactWindow": 200000`: a sessão do orquestrador é compactada ao chegar a 200 mil tokens, em vez de perto do limite da janela do modelo, e retoma pelo `progress.md` e pelo status reinjetado; o `CLAUDE.md` ganha `# Compact instructions`. Instância que já tem `.claude/settings.json` recebe a chave pelo merge manual do `ativar-protecoes.sh` (ação humana). Sem mexer em arquivo, `/autocompact 200k` na sessão vale para o modelo em uso e fica gravado nas configurações do usuário, para todos os projetos dele. No Codex, o mesmo limite vem em `.codex/config.toml` (`model_auto_compact_token_limit = 200000`), instalado pelo `ativar-protecoes.sh`. Antigravity e Copilot não documentam limite configurável: lá o humano roda `/compact` ao fim de cada task. Em todas, o `AGENTS.md` manda reler o `progress.md` depois que a conversa é compactada.
- Decisão nova vai em `agentic/projeto/decisoes/<slug>.md` e é citada como `D:<slug>`; o `decisoes.md` existente fica congelado, com as `D<n>` dele valendo. A delegação do Gate 1 sai do registro: fica em `gate1:`, `plano:` e `n3:` do `agentic/auto-mode`, agora local e no `.gitignore`; se ele estava versionado, o instalador pede a ação humana `git rm --cached agentic/auto-mode` (o arquivo fica), e um `gate1:` antigo, com uma `D<n>`, passa a bloquear com a mensagem de formato. O commit de registro de uma branch aberta antes, no formato antigo, continua aceito. Branch aberta antes que já criou uma `### D<n>` no `decisoes.md` passa a bloquear (registro congelado) depois de integrar a principal: converta a decisão num arquivo `agentic/projeto/decisoes/<slug>.md` e troque `D<n>` por `D:<slug>` nos artefatos da branch.
- O registro de execução (`agentic/.estado/execucao/<AAAA-MM-DD>-<nome>/`: `progress.md`, briefs, relatórios e pareceres) fica sempre na árvore principal, nunca dentro do worktree: ali ele é ignorado pelo git, e o `git worktree remove` do Gate 2 o apaga sem pedir `--force`. O `status-projeto.sh` avisa registro encontrado dentro de um worktree; antes de remover o worktree, mova-o para a principal, junto com os logs do verify do worktree (`verify.log`, `verify-rapido.log`, `verifica-red.log`, `verifica-green.log` e `red-casos.txt`), que vão para `logs-<nome>/` no registro.
- Githooks desligados (`core.hooksPath` diferente de `agentic/mecanismos/githooks`, ou a pasta ausente na árvore) aparecem no topo do `status-projeto.sh` como `BLOQUEIO:`, e o orquestrador não despacha papel até o humano religar. Falha do verify só é atribuída à base, ao ambiente ou a intermitência com a saída da mesma etapa na base colada no brief; sem essa prova, o brief não a classifica, publicar com o verify vermelho é decisão do humano, e o revisor `diff` julga a saída do verify que ele mesmo rodou.
- O `status-projeto.sh` ganha a seção "Fora do git", e o `verify.sh` a repete no fim da saída, antes da linha `VERIFY:` (o PR leva essas linhas, e ela chega ao humano no Gate 2): as chaves de topo do `.claude/settings.local.json` que mudam o processo (`autoCompactWindow`, `permissions`, `enabledPlugins`, `hooks`, `disableAllHooks`, `model`), `CLAUDE.local.md` e `.claude/CLAUDE.md` não versionados e o que não é versionado em `.claude/skills`, `agents`, `commands` e `hooks`, lidos da árvore principal também quando o verify roda num worktree. Não bloqueia nem faz o verify falhar. Instrução que vem desses arquivos não entra no brief: para valer para os papéis, vai versionada no perfil ou no `AGENTS.md`. Skills globais (`~/.claude/skills`) e a memória da ferramenta ficam fora do repositório e não são listadas.
- `red-junit.sh` ganha `--error-red`, para o Maven Surefire: lá, exceção que não é asserção (stub que lança, `NullPointerException`) é `<error>` e, sem a opção, o RED sai 126 e é barrado. Com ela, `<error>` conta como RED, inclusive o de fixture quebrada, como já acontece no Gradle. Sem a opção nada muda; não use no pytest, onde `<error>` é só fixture.
- `red-junit.sh` conta só o JUnit XML que o comando gravou: XML que já existia com o mesmo conteúdo (de um arquivo anterior do mesmo RED, no Surefire sem `clean`) não prova o arquivo seguinte. O `verifica-red.sh` diz "nada foi provado" no código 126 e "não encontrado" no 127.
- O `verifica-decisoes.sh` só lê o `agentic/auto-mode` quando a branch tem commit de registro do Gate 1 delegado, e não julga mais o `plano:` do `auto-mode` contra o HEAD: a branch de outra spec, e a segunda task delegada na mesma máquina, não ficam vermelhas pelo `auto-mode` local. Commit que só cita "Gate 1 delegado" no assunto não é registro; `D1/D999` e `D:a,D:b` conferem as duas referências; bloco de código cercado e comentário HTML não têm referência.
- O `status-projeto.sh` lê o `agentic/auto-mode` da árvore principal, como o `verifica-decisoes.sh`: num worktree, mostra a delegação de verdade (antes mostrava "desligado"), e `enabled: true_foo` não liga o modo. A task da branch é achada num só lugar (`agentic_task_da_branch`): `**Branch:**` entre crases vale também no `verify.sh` e na `**Base:**` da task empilhada.
- `agentic_base` prefere o `merge-base` de `origin/<principal>` quando a branch já integrou `origin/<principal>` e a principal local ficou atrás (evita falso fora-do-escopo de outro PR já integrado sem exigir `AGENTIC_BASE=origin/main`), e `agentic_base_task` confere a integração da `**Base:**` contra a principal local e a remota.
- A prova do `verify.sh` completo leva as mensagens dos commits da branch e o `agentic/auto-mode` da árvore principal: mensagem emendada, commit vazio (`docs: N<n>`) ou `gate1:` revogado rodam tudo de novo, mesmo com a árvore igual. A etapa `hooks` também falha quando a pasta `agentic/mecanismos/githooks` não existe na árvore.
- O `verifica-artefato.sh` reconhece o artefato já registrado no Gate 1 e sai 0 com `não verificado`; URL e tipo MIME entre crases não são caminho; spec sem regra e regra `confirmada` sem `Fonte:` bloqueiam.
- O `verifica-skip.sh` bloqueia `MARCADOR_DESABILITADO` que não é ERE válida e falha do `git diff`/`xargs` (antes contavam como zero marcadores); `<skippedTests>` não conta como teste pulado.
- A camada 2 de segredos do `pre-commit` só conta a palavra-chave como identificador (início, depois de `_ . -`, camelCase ou constante em maiúsculas): `desenhar` e `secretaria` deixam de bloquear; `db_senha`, `dbSenha`, `DB_PASSWORD` e `PGPASSWORD` seguem bloqueando. Aspa escapada (`\"`) não fecha o valor. Limite: palavra-chave colada em minúsculas (`accesstoken`) não conta.
- O `instalar.sh` põe `agentic/** text eol=lf` no `.gitattributes` (o `agentic/config` com CRLF põe o CR em todo valor no Windows) e não marca como conflito o `.claude/settings.json` igual ao modelo. O `checa-instancia.sh` acusa `agentic/config` com CRLF e placeholder `{{…}}` nos agentes do Codex, do Antigravity e do Copilot.
- `N<n>` posterior ao Gate 1 (3ª devolução, decisão de processo, `→ test: nenhum`) vai no corpo do commit que a aplica ou num commit vazio `docs: N<n> (humano:<AAAA-MM-DD>)` (do representante, `representante:`); o revisor `diff` separa a `N<n>` da `Fonte:` de regra (commit do Gate 1) da posterior (corpo de commit do intervalo).
- O Copilot ganha o prompt `bootstrap`. A entrevista pergunta `MARCADOR_ASSERCAO` e `BRANCHES_PROTEGIDAS`, manda commitar também as proteções do Codex e do Antigravity e aprovar os hooks do Codex em `/hooks`. O papel `testes` escreve em arquivos de teste, inclusive os colocalizados (`TESTE_<n>_PADROES`). Os princípios e a entrevista listam todos os caminhos protegidos.
- Ajuda nova `red-saida.sh`, para executor sem JUnit XML (Karma sem reporter JUnit, Mocha, script próprio): `TESTE_<n>_COMANDO="sh {kit}/red-saida.sh '<ERE de RED>' '<ERE de nada rodou>' -- <comando>"` com `TESTE_<n>_RC_RED="1"` separa "um teste falhou" de "nada rodou" pela saída de texto, sem dependência nova na instância. As ERE saem das saídas reais do executor no projeto.
- A composição do time sai do git: fica em `agentic/time.md`, local, na árvore principal e lido de lá por qualquer worktree, com a composição atual e as 5 anteriores ("voltar ao time anterior"). O instalador cria o arquivo e, se a decisão `composicao-do-time.md` ainda está vigente, pede a migração: o orquestrador copia a composição em vigor e propõe revogar a decisão. O `status-projeto.sh` mostra a data da composição.
- Figura nova, o representante do humano (`agentic/processo/representante.md` e a seção de mesmo nome no `ciclo.md`): o `AGENTS.md` da instância precisa da entrada "É o agente pessoal do humano?", que chega pelo merge dos conflitos quando o arquivo foi editado. Regra nova de fonte: `representante:<AAAA-MM-DD> N<n>`. O orquestrador aceita o representante que abriu a sessão e se apresentou na primeira mensagem; quem falava com o orquestrador por mensagem precisa agora da confirmação do humano no chat.
- Para medir: `grep` da coluna Causa nos pareceres de `agentic/.estado/execucao/` e das linhas "Rodadas" nos PRs.

## Estrutura do framework

| Pasta | Conteúdo |
|---|---|
| `core/` | Neutro: princípios, ciclo, contratos de papéis, templates de artefatos |
| `mecanismos/` | Controle determinístico: githooks e scripts `sh`, cada um com testes |
| `adapters/claude-code/` | Adaptador fino para Claude Code: agentes, comandos, hooks, settings |
| `adapters/copilot/` | Adaptador fino para GitHub Copilot (opcional, `--copilot`): instruções, agentes, prompts, setup do agente de nuvem |
| `adapters/codex/` | Adaptador fino para Codex (opcional, `--codex`): agentes, regras de comando, hooks |
| `adapters/antigravity/` | Adaptador fino para Antigravity (opcional, `--antigravity`): agentes (subagentes), hooks |
| `adapters/agents-skills/` | Skills compartilhadas por Codex e Antigravity (`.agents/skills/`), apontando para os comandos do Claude |
| `adapters/comum/` | Listas de comandos negados e caminhos protegidos e a lib dos hooks; conferidas contra o `deny` do Claude |
| `bootstrap/` | Instalador, entrevista, checagem estrutural |
| `exemplos/` | Projetos usados para validar o agnosticismo |
| `docs/` | Spec, plano, validação, portabilidade entre ferramentas |

## Verificação do framework

`sh scripts/verify.sh` — roda todas as suítes `*.Tests.sh` de `mecanismos/`, `adapters/`, `bootstrap/` e `scripts/`, inclusive a de coerência do kit.

Design completo: `docs/specs/2026-10-05-framework-sdlc-agentico-design.md`. Validação: `docs/validacao-v1.md`. Medições das execuções reais: `docs/evidencias.md`.

## Licença

MIT — ver [LICENSE](LICENSE).

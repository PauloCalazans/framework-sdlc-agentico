# Lacunas da revisão diff (issue #46) e auditoria de 2026-11-30 — Plano

> Uma branch (`issue-46-lacunas`), um PR (`Closes #46`), um `verify` completo no fim. Teste antes do código em cada commit de script; entre commits roda só a suíte do script tocado.

**Goal:** dar ao kit forma para as três situações que a trilha padrão produz sozinha e hoje só se contornam (CA sem teste automatizado, CA de não regressão, decisão do humano depois do Gate 1); tirar do `verify` o julgamento do `auto-mode` local quando a branch não registrou delegação; parar de rodar o `verifica-artefato` sobre artefato já registrado; corrigir a mensagem do código 126. Na mesma rodada, fechar os achados da auditoria de 2026-11-30 que procedem.

**Fonte:** issue #46 (itens 1 a 6), conferida contra a `main` em `85501d1`; vault, `Evidências/2026-11-30 Revisão diff e rodada de menores (…)` e `Evidências/2026-11-30 Vínculo CA-teste bloqueia CA de não regressão (…)`; parecer de auditoria de 2026-11-30 (fora do repo), achados A1–A12 (alta), B (média) e C (docs).

## Vereditos — issue #46

| # | Veredito | Base |
|---|---|---|
| 1 | procede | `verifica-red.sh:498-515`; `core/templates/task.md:27` só prevê `<arquivo>::<nome>` |
| 2 | procede, sem saída | `core/papeis/testes.md:16,43`: caracterização não entra no RED, e o vínculo exige arquivo tocado por RED |
| 3 | procede | `verifica-decisoes.sh:181` julga o `plano:` local contra o HEAD de qualquer branch |
| 4 | recurso, não defeito | o script já diz "só antes do Gate 1", mas não reconhece o registro; `brief.md:94` não diz "antes do Gate 1" |
| 5 | metade | zero casos já bloqueia (126), mas a mensagem diz "comando não encontrado/não executável" |
| 6 | contradição | `revisor.md:13` exige toda `N<n>` no commit do Gate 1; `ciclo.md:27` cria `N<n>` depois dele |

## Vereditos — auditoria (alta)

| # | Veredito | Base |
|---|---|---|
| A1 | procede, com limite | `red-junit.sh` não separa XML do comando de XML anterior; o worktree é novo por commit, então só contamina entre arquivos do mesmo RED. Certo no Surefire (um XML por classe); Gradle não medido |
| A2 | procede | `verify.sh:122-131`: chave = `HEAD^{tree}` + assinatura; mensagens do intervalo e `auto-mode` fora. Agrava com o item 6 (commit vazio `docs: N<n>` não muda a árvore) |
| A3 | procede | `status-projeto.sh:5` faz `cd` para `--show-toplevel` (o worktree) e lê `agentic/auto-mode` dali; `grep '^enabled:…true'` aceita `true_foo` |
| A4 | procede | 7 asserções `tl_espera 1 … grep … "$TL_SAIDA"` (checa-instancia 41, 70; status-projeto 28, 220, 242, 257; verify 355) |
| A5 | procede | `verifica_hooks` só compara a string do `core.hooksPath` |
| A6 | procede | `lib-agentic.sh:53` e `verify.sh:92` não tiram crases e interpolam a branch em BRE |
| A7 | procede | `Assercoes-removidas` com `(.*)` vira regex em `ref_registrada` (libera a branch); `for gr_ref in $(…)` divide por espaço; sem `trap`; vínculo divide só por `"; "` e não exige `::`. Isenção de `docs/` sobreposta pelo `agentic_e_teste`: só com padrão que casa `docs/` (baixo) |
| A8 | procede | `grep -o` consome o delimitador (`D1/D999` não confere `D999`); `index(c, "Gate 1 delegado")` pega qualquer assunto e cai em N/F |
| A9 | procede em parte | ramo com executores não confere falha de `git diff`/`xargs`; `grep` com regex inválida (código 2) vira contagem vazia — conferir no teste; `<skipped` sem fronteira |
| A10 | procede | `instalar.sh:174-177` marca conflito sem `cmp -s` |
| A11 | procede | `desenhar = "retangulo"` casa `senha`; `\"` encerra o valor |
| A12 | procede (medir aqui) | `instalar.sh` só põe `eol=lf` em `*.sh` e githooks; `agentic/config` é lido com `.` (CR entra no valor); esta máquina tem `core.autocrlf=true` |

Média (B) e docs (C): incoerência de texto; cada uma é conferida com grep dos dois lados no próprio commit, e a que não proceder sai com a razão no PR.

## Decisões

- **Itens 1 e 2 — gramática do vínculo:** `→ test: <arq>::<nome>[; …]` (como hoje) | `→ test: nenhum (<fonte>)`, fonte `(humano:AAAA-MM-DD|delegado) N<n>`; Ruling não serve, porque não contradiz task aprovada | `→ test (existente): <arq>::<nome>[; …]`, arquivo em HEAD e na base ou criado por commit `test:` de caracterização (dono, 2026-11-30); que passa, a etapa `stack` prova. `nenhum` aceita o trecho entre aspas depois da `N<n>`; as duas formas na mesma linha bloqueiam; task só com `nenhum`/`existente` não exige RED. `nenhum` misturado a arquivo bloqueia. O separador aceita `;` com ou sem espaço e cada item exige `::<nome>` (A7).
- **Item 3 — o `verify` julga a branch:** o `auto-mode` só é lido quando a branch tem commit de Gate 1 delegado, reconhecido pelo assunto exato `docs(spec|mudanca): <nome> aprovada (Gate 1 delegado[, D<n>])` (A8). A checagem global do `plano:` sai: o grupo C (corpo do registro com `plano:` em HEAD) já cobre a delegação onde ela existe, versionada, em todo clone. O formato do `gate1:` continua bloqueando, mas só quando há delegação a julgar.
- **Item 4:** sem modo pós-Gate 1 nem alvo `task`. O script acha `docs(spec|mudanca): <nome> aprovada (Gate 1[ delegado])` em HEAD e sai 0 dizendo que não verificou; o `brief.md:94` ganha "antes do Gate 1".
- **Item 5:** 127 = não encontrado; 126 = nada foi provado.
- **Item 6:** `N<n>` posterior ao Gate 1 vai, com o texto exato, no corpo do commit que a aplica (ou num commit vazio `docs: N<n> (humano:<data>)`). O revisor separa `N<n>` na `Fonte:` de regra (commit do Gate 1) de `N<n>` posterior (corpo de commit do intervalo).
- **A1:** o `red-junit.sh` cria um marcador antes do comando e conta só XML mais novo que ele (`find -newer`); não apaga nada.
- **A2 (padrão, a confirmar):** a assinatura da prova ganha o hash das mensagens de `base..HEAD` e o conteúdo do `auto-mode` da árvore principal; a chave continua sendo a árvore.
- **A3 e A6:** um leitor só do `auto-mode` (árvore principal, `enabled: true` exato) e um só localizador de task da branch (aceita crases, branch comparada como texto) em `lib-agentic.sh`, usados por `verify`, `verifica-decisoes`, `verifica-red`, `verifica-artefato` e `status-projeto`.
- **A11 (padrão, a confirmar):** a chave só casa no início do identificador, depois de `_ . -` ou numa maiúscula de camelCase (testada antes do `tolower`); `\"` não encerra o valor.
- **A12 (padrão, a confirmar):** o instalador acrescenta `agentic/** text eol=lf`; o `checa-instancia` acusa CR no `agentic/config`. Medido nesta máquina antes e depois.
- **B, política (padrão, a confirmar):** allowlists continuam sem `verifica-*` (o agente chama o `verify`); `agentic_fora_do_git` dos outros adaptadores fica fora (pendência da #37 adiada pelo dono); `bootstrap.prompt.md` do Copilot entra se os outros adaptadores todos têm o comando.
- **C, histórico (padrão, a confirmar):** `avaliacao-normativa-swebok-iso.md` ganha nota de registro datado, sem reescrever; `docs/exemplos-brief/` e `site/` são atualizados (servem de referência).

## Cenário de worktree com Gate 1 delegado

Fixture compartilhada pelos commits 4, 5 e 6: repo com `agentic/auto-mode` na árvore principal (`enabled: true`, `gate1: <nome>`, `plano:` em HEAD) e um worktree ligado numa branch com `docs(spec): <nome> aprovada (Gate 1 delegado)` e corpo `gate1:`/`plano:`. Rodando dentro do worktree:

- `verifica-decisoes`: verde; com `gate1:` revogado na principal, bloqueia (F).
- `status-projeto`: "Gate 1: delegado ao orquestrador (<nome>)".
- `verify` completo: prova reaproveitada; depois de revogar o `gate1:` ou de um commit vazio `docs: N<n>`, roda de novo.
- Mesmo layout, branch sem delegação e `auto-mode` de outra spec sem plano em HEAD: verde.

**Duas ou mais tasks delegadas na mesma máquina:** dois worktrees ligados (`a/001` e `b/001`), cada um com o Gate 1 delegado da sua spec e o `plano:` dela no corpo do registro; um só `auto-mode` na principal com `gate1: a, b`.

- Os dois verdes no `verifica-decisoes`, no `status-projeto` e no `verify`. O `plano:` do `auto-mode` (um só) não é julgado contra o HEAD de nenhum dos dois: cada branch se prova pelo `plano:` do próprio registro (item 3; hoje a segunda task delegada bloqueia).
- `gate1: a` (revoga `b`): `b/001` bloqueia (F) e `a/001` segue verde.
- Prova do `verify`: mudar o `auto-mode` invalida a prova dos dois worktrees (a assinatura leva o conteúdo inteiro); `a/001` roda de novo e segue verde.
- `status-projeto` em cada worktree mostra "delegado ao orquestrador (a, b)".
- Duas tasks da mesma spec (`a/001` e `a/002`) sob o mesmo Gate 1 delegado: as duas verdes.

## Commits

0. `test(testlib): tl_nao_contem e as 7 asserções que passavam sempre` — `testlib.sh`, as 7 asserções, checagem em `coerencia-kit.Tests.sh` contra o padrão. Asserção que passar a falhar por defeito real: o defeito entra no commit do script dele.
1. `feat(verifica-red): vínculo CA sem teste automatizado e CA de não regressão (#46)` — `verifica-red.sh` (cabeçalho e bloco do vínculo, separador e `::`), testes (`prepara [arquivo-na-base]`), `templates/task.md`, `papeis/testes.md`, `ciclo.md:96`.
2. `fix(verifica-red): 126 diz que nada foi provado; Assercoes-removidas literal; trap do worktree (#46)` — `avalia_rc`, `ref_registrada` com `grep -F`/leitura por linha, `trap` em INT/TERM, isenção de `docs/` antes do `agentic_e_teste`.
3. `fix(red-junit): conta só o XML gerado pelo comando` — A1.
4. `fix(verifica-decisoes): auto-mode só é lido quando a branch registra Gate 1 delegado (#46)` — script (assunto exato; tokens `D` sem consumir o delimitador, fora de bloco de código e comentário HTML), testes com o cenário de worktree e o de duas ou mais tasks delegadas, `ciclo.md:67`.
5. `fix(lib-agentic): auto-mode da árvore principal e task da branch num lugar só` — A3, A6; `status-projeto` (`principal` inicializada), `verify`, `verifica-red`, `verifica-artefato` passam a usar os helpers; cenário de worktree e de duas ou mais tasks delegadas no `status-projeto.Tests.sh`.
6. `fix(verify): prova reconhece mensagens e auto-mode; githooks exigem a pasta` — A2, A5; cenário de worktree e de duas ou mais tasks delegadas no `verify.Tests.sh`.
7. `fix(verifica-artefato): artefato registrado no Gate 1 não é verificado (#46)` — script, testes, `brief.md:94`, `ciclo.md:32`; `cita_caminhos` ignora URL e tipo MIME; `spec` sem regra e regra `confirmada` sem `Fonte:` bloqueiam.
8. `fix(verifica-skip): falha de git, xargs ou regex bloqueia; <skipped com fronteira` — A9.
9. `fix(pre-commit): segredo com fronteira de identificador e aspa escapada` — A11.
10. `fix(instalar): settings igual ao modelo não é conflito; agentic/ com eol=lf` — A10, A12, `checa-instancia` (CR, placeholders fora de `.claude/agents`, adaptador Copilot).
11. `docs(revisor): N<n> depois do Gate 1 e formas novas do vínculo (#46)` — `revisor.md:13`, `ciclo.md:27,117`.
12. `docs(bootstrap, core, adapters): coerência com o kit` — B: `entrevista.md` (proteções `.codex`/`.agents`, `/hooks` do Codex, `gh pr merge`, `MARCADOR_ASSERCAO`, `BRANCHES_PROTEGIDAS`), `papeis/testes.md` (colocalizados), `principios.md` e `entrevista.md` (caminhos protegidos), Copilot `bootstrap.prompt.md`, `antigravity/hooks/inicio.sh` (sem `\t` do GNU sed).
13. `docs(site, exemplos): kit atual` — C: `site/index.html` (`D:<slug>`, hero), `docs/exemplos-brief/`, nota de registro datado na avaliação normativa, `exemplos/*/bootstrap-respostas.md`, `docs/evidencias.md:108`.

Depois: grep dos dois lados de cada regra, `git fetch && git merge origin/main`, um `sh scripts/verify.sh` → `verify: OK`, PR com `Closes #46` e a tabela da auditoria (o que entrou, o que não procedeu e por quê).

## Casos de borda cobertos por teste

- `nenhum` sem fonte, com `(R-2)`, com espaço extra, misturado a arquivo; task só com `nenhum` ou só com `existente` não cai no aviso "sem anotação".
- `existente` com arquivo criado na branch por `test(red):` ou produção bloqueia; criado por `test:` passa.
- Vínculo com `;` sem espaço; item sem `::<nome>` bloqueia.
- `auto-mode` de outra spec sem plano em HEAD, branch sem delegação: verde.
- Gate 1 de spec com nome prefixo (`pedidos-v2`) não libera `pedidos`.
- `docs: documenta Gate 1 delegado` não conta como registro de delegação.
- `Assercoes-removidas: x (.*)` não libera a branch.
- Dois arquivos no mesmo RED, o primeiro vermelho e o segundo verde: o segundo não é provado.
- `**Branch:** \`<branch>\`` acha a task no `verify` e no `status-projeto`.

## Fora do escopo

- Alvo `task` no `verifica-artefato`.
- Arquiteto marcar a natureza do CA já no design (vault, nota do vínculo, achado 3).
- Menor corrigido antes do PR exige levantamento de impacto (vault, achado 7; candidato a regra em "Menor não abre rodada").
- Executor sem ajuda (sem `RC_RED`): compilação quebrada com código 1 conta como RED; limitação documentada, resolvida pelas ajudas.
- `agentic_fora_do_git` para Codex, Antigravity e Copilot (pendência da #37).
- Medir o Gradle no A1.

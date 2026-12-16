# Nível do verify do revisor pela config (`VERIFY_REVISOR`) — Plano

> Uma branch (`verify-do-revisor`), sem push e sem PR: o dono valida a branch numa instância antes. Teste antes do código em cada commit de script; entre commits roda só a suíte do script tocado; `sh scripts/verify.sh` inteiro no fim. Siga as tasks na ordem e marque os checkboxes.

**Goal:** o revisor `diff` passa a rodar `verify.sh --revisor`, e o nível (completo ou rápido) vem da chave `VERIFY_REVISOR` do `agentic/config`, não do brief nem da memória do orquestrador. Sem a chave, nada muda.

**Arquitetura:** a `lib-agentic.sh` ganha um leitor da chave no molde do `agentic_pr_por`; o `verify.sh` ganha a opção `--revisor`, que só escolhe o `modo` (completo ou rápido) e imprime o nível. Os textos normativos trocam "o revisor roda o completo, nunca `--rapido`" por "o revisor roda `verify.sh --revisor`", e o completo antes do PR continua obrigatório.

**Stack:** POSIX sh; testes com `mecanismos/scripts/testlib.sh` (`tl_repo`, `tl_espera <rc> <nome> <cmd…>`, `tl_contem <texto> <nome>`, `tl_nao_contem`); coerência textual em `scripts/coerencia-kit.Tests.sh` (`tem <arquivo> <texto>`, `nenhum <ERE> <caminhos…>`).

**Fonte:** evidência de uma instância (vault do dono, 2026-12-11; regra local do humano de 2026-11-21): o revisor `diff` rodou o completo em toda task de uma série com PR por intent, mais de 50 min por rodada, com 3 falhas fora do diff; quatro textos versionados mandam o completo no revisor e a exceção vivia só na memória do orquestrador. Proposta A4 (adiada em 2026-11-15), repetida duas vezes.

## Decisões (do dono, 2026-12-15)

- **Padrão `completo`:** chave ausente, vazia ou `completo` = completo (comportamento de hoje). `rapido` = o nível rápido. Outro valor = BLOQUEADO (fail-closed), inclusive `rápido` com acento.
- **O nível vem só da config:** o revisor roda sempre `verify.sh --revisor`; o brief não escolhe nível.
- **Completo antes do PR continua:** uma vez, pelo orquestrador (com `PR_POR=intent`, só na última task). Com `VERIFY_REVISOR=rapido` ele é o único completo e roda as etapas (o rápido não grava prova).
- **Completo vermelho antes do PR conta como devolução do `diff`** (entra na contagem da 3ª devolução); o revisor confere a correção no nível dele.
- **README fica fora:** as linhas que citam o verify estão na seção "O que muda ao atualizar o kit", que o dono vai tirar.

## Restrições globais

- Nenhum nome de projeto de origem em arquivo, commit ou mensagem: o `scripts/coerencia-kit.Tests.sh` confere contra o `.nomes-proibidos` local (já copiado para este worktree; ele é ignorado pelo git). Fale em "uma instância".
- Português do resto do kit: frases curtas, crases em comando, chave e caminho.
- Não mexa em `site/`, `design/`, `README.md` nem `docs/plans/` antigos.
- Commits com `git commit -F <arquivo>`; mensagem termina com a linha `Co-Authored-By: Gemini 4 Hydrogen <noreply@google.com>`. Sem push.
- Fim de linha LF nos `.sh` (o repo roda em Windows com Git Bash).

## Foco da revisão

1. `VERIFY_REVISOR="rápido"` (acento): bloqueia nomeando o valor, nunca cai no completo nem no rápido em silêncio. Teste na Task 1.
2. `agentic/config` com CRLF (`VERIFY_REVISOR="rapido"\r`): lê `rapido`. Teste na Task 1.
3. `--revisor` junto com `--rapido`: erro de uso (código 2), não um nível escolhido pela ordem. Teste na Task 1.
4. `--revisor` com `--task` em qualquer ordem: funciona como o `--rapido`. Teste na Task 1.
5. Revisor no rápido não deixa prova: o completo seguinte na mesma árvore roda as etapas, sem "já provado". Teste na Task 1.

---

### Task 1: leitor da chave, opção `--revisor` e padrão no config

**Arquivos:**
- Modificar: `mecanismos/scripts/lib-agentic.sh` (logo depois de `agentic_pr_por`, l. 64-71)
- Modificar: `mecanismos/scripts/verify.sh` (cabeçalho l. 1-12, laço de opções l. 17-24, depois do `: > "$log"` da l. 44)
- Modificar: `bootstrap/config.padrao` (depois do `CMD_VERIFY_RAPIDO`, l. 10-11)
- Testes: `mecanismos/scripts/lib-agentic.Tests.sh` (depois dos testes de `pr_por`, l. 59-68), `mecanismos/scripts/verify.Tests.sh` (seção "Nível rápido", l. 204-236, e seção da prova, l. 318-345)

**Interfaces:**
- Produz: `agentic_verify_revisor` — sem argumentos; lê `$VERIFY_REVISOR` (já carregado do `agentic/config` pela lib); tira `\r` e espaços das pontas; imprime `completo` (vazio ou `completo`) ou `rapido`; senão escreve em stderr `agentic: BLOQUEADO — VERIFY_REVISOR inválido: '<valor>' (aceitos: completo, rapido)` e retorna 1.
- Produz: `verify.sh --revisor` — escolhe `modo` por `agentic_verify_revisor`; o resto do fluxo é o do completo ou do `--rapido`, sem diferença.

- [ ] **Passo 1: testes da lib (falham).** Em `lib-agentic.Tests.sh`, depois do bloco `pr_por`, no mesmo estilo (`cfg`, `lib`):

```sh
# VERIFY_REVISOR (nível do revisor diff): ausente = completo; CRLF tolerado; valor fora da lista bloqueia.
cfg 'DIRS_TESTE="tests/"'
tl_espera 0 "verify_revisor: sem chave = completo" lib '[ "$(agentic_verify_revisor)" = completo ]'
cfg 'VERIFY_REVISOR="completo"'
tl_espera 0 "verify_revisor: completo" lib '[ "$(agentic_verify_revisor)" = completo ]'
cfg 'VERIFY_REVISOR="rapido"'
tl_espera 0 "verify_revisor: rapido" lib '[ "$(agentic_verify_revisor)" = rapido ]'
r=$(tl_repo); mkdir -p "$r/agentic"; printf 'VERIFY_REVISOR="rapido"\r\n' > "$r/agentic/config"
tl_espera 0 "verify_revisor: rapido com CRLF no config" lib '[ "$(agentic_verify_revisor)" = rapido ]'
cfg 'VERIFY_REVISOR="rápido"'
tl_espera 1 "verify_revisor: valor com acento bloqueia" lib 'agentic_verify_revisor'
tl_contem "VERIFY_REVISOR inválido: 'rápido'" "verify_revisor: nomeia o valor inválido"
```

- [ ] **Passo 2:** `sh mecanismos/scripts/lib-agentic.Tests.sh` — esperado: as 6 novas falham (função inexistente), as outras passam.
- [ ] **Passo 3:** implementar `agentic_verify_revisor` em `lib-agentic.sh`, com um comentário de uma linha como o do `agentic_pr_por`.
- [ ] **Passo 4:** `sh mecanismos/scripts/lib-agentic.Tests.sh` — esperado: 0 falhas.
- [ ] **Passo 5: testes do verify (falham).** Em `verify.Tests.sh`, no fim da seção "Nível rápido" (antes do teste "opção desconhecida é erro de uso"), reusando o `$r` dessa seção (o `agentic/config` já está no escopo da task):

```sh
# --- Nível do revisor: --revisor lê VERIFY_REVISOR; ausente = completo.
printf 'CMD_VERIFY_STACK="echo STACK_COMPLETA"\nCMD_VERIFY_RAPIDO="echo STACK_RAPIDA"\nCMD_TESTE="sh tests/stack.sh"\nDIRS_TESTE="tests/"\n' > "$r/agentic/config"
tl_espera 0 "revisor sem a chave roda o completo" sh -c "cd '$r' && sh '$dir/verify.sh' --revisor"
tl_contem "nível do revisor: completo" "revisor: imprime o nível completo"
tl_contem "STACK_COMPLETA" "revisor sem a chave: stack completa"
tl_contem "VERIFY: OK" "revisor sem a chave: VERIFY: OK"
printf 'CMD_VERIFY_STACK="echo STACK_COMPLETA"\nCMD_VERIFY_RAPIDO="echo STACK_RAPIDA"\nCMD_TESTE="sh tests/stack.sh"\nDIRS_TESTE="tests/"\nVERIFY_REVISOR="rapido"\n' > "$r/agentic/config"
tl_espera 0 "revisor com VERIFY_REVISOR=rapido roda o rápido" sh -c "cd '$r' && sh '$dir/verify.sh' --revisor"
tl_contem "nível do revisor: rápido (VERIFY_REVISOR=rapido); o completo roda uma vez antes do PR" "revisor: imprime o nível rápido"
tl_contem "STACK_RAPIDA" "revisor rápido: comando rápido"
tl_contem "VERIFY RÁPIDO: OK" "revisor rápido: rótulo rápido"
tl_nao_contem "STACK_COMPLETA" "revisor rápido: sem a stack completa"
tl_espera 0 "--revisor e --task em qualquer ordem" sh -c "cd '$r' && sh '$dir/verify.sh' --task agentic/projeto/specs/x/tasks/001-t.md --revisor"
tl_contem "VERIFY RÁPIDO: OK" "--task --revisor: nível da config"
printf 'CMD_VERIFY_STACK="echo STACK_COMPLETA"\nCMD_TESTE="sh tests/stack.sh"\nDIRS_TESTE="tests/"\nVERIFY_REVISOR="rápido"\n' > "$r/agentic/config"
tl_espera 1 "revisor com valor inválido bloqueia" sh -c "cd '$r' && sh '$dir/verify.sh' --revisor"
tl_contem "VERIFY_REVISOR inválido: 'rápido'" "revisor: nomeia o valor inválido"
tl_nao_contem "STACK_COMPLETA" "revisor inválido: nenhuma etapa roda"
tl_espera 2 "--revisor com --rapido é erro de uso" sh -c "cd '$r' && sh '$dir/verify.sh' --revisor --rapido"
tl_contem "uso: verify.sh [--rapido | --revisor] [--task <task.md>]" "--revisor --rapido: mostra o uso"
printf 'CMD_VERIFY_STACK="echo STACK_COMPLETA"\nCMD_VERIFY_RAPIDO="echo STACK_RAPIDA"\nCMD_TESTE="sh tests/stack.sh"\nDIRS_TESTE="tests/"\n' > "$r/agentic/config"
```

  No teste "opção desconhecida é erro de uso", troque o texto esperado para `uso: verify.sh [--rapido | --revisor] [--task <task.md>]`.

  Na seção da prova, logo depois de "rápido: a stack rodou" (`contagem "$r" 3`), com a prova ligada:

```sh
printf 'VERIFY_REVISOR="rapido"\n' >> "$r/agentic/config"; git -C "$r" add -A; git -C "$r" commit -q -m "revisor rápido"
tl_espera 0 "revisor rápido roda" sh -c "cd '$r' && sh '$dir/verify.sh' --revisor"
tl_espera 0 "completo depois do revisor rápido" sh -c "cd '$r' && sh '$dir/verify.sh'"
tl_nao_contem "já provado nesta árvore" "revisor rápido não deixa prova para o completo"
```

  A contagem de execuções da stack sobe nesses dois passos: ajuste os `contagem "$r" <n>` seguintes da seção (worktree e "árvore nova") para os valores novos, conferindo cada um.

- [ ] **Passo 6:** `sh mecanismos/scripts/verify.Tests.sh` — esperado: os testes novos falham (opção desconhecida, código 2), os antigos passam.
- [ ] **Passo 7: `verify.sh`.**
  - Opção `--revisor` no laço; `--revisor` com `--rapido` (em qualquer ordem) sai 2 com o uso novo. Uso: `uso: verify.sh [--rapido | --revisor] [--task <task.md>]`.
  - Depois de `pr_por=$(agentic_pr_por) || exit 1`: com `--revisor`, `modo=$(agentic_verify_revisor) || exit 1`.
  - Depois do `: > "$log"`, com `--revisor`: `diz "nível do revisor: completo (VERIFY_REVISOR)"` ou `diz "nível do revisor: rápido (VERIFY_REVISOR=rapido); o completo roda uma vez antes do PR"`.
  - Cabeçalho: linha 1 com `[--rapido | --revisor]`; trocar "O completo roda antes do PR e no revisor diff." por "--revisor (o revisor diff): o nível vem de VERIFY_REVISOR no agentic/config (ausente = completo). O completo roda uma vez antes do PR."
- [ ] **Passo 8: `bootstrap/config.padrao`**, depois do `CMD_VERIFY_RAPIDO`:

```sh
# Nível do verify do revisor diff (verify.sh --revisor): completo ou rapido. Ausente ou vazio = completo.
# rapido só quando o CMD_VERIFY_RAPIDO roda os testes da área tocada; o completo continua uma vez antes do PR
# (agentic/processo/ciclo.md, "Verificação").
VERIFY_REVISOR="completo"
```

- [ ] **Passo 9:** `sh mecanismos/scripts/verify.Tests.sh && sh mecanismos/scripts/lib-agentic.Tests.sh && sh bootstrap/checa-instancia.Tests.sh` — esperado: 0 falhas nas três.
- [ ] **Passo 10: commit.**
  `git add mecanismos/scripts/lib-agentic.sh mecanismos/scripts/lib-agentic.Tests.sh mecanismos/scripts/verify.sh mecanismos/scripts/verify.Tests.sh bootstrap/config.padrao`
  Assunto: `feat(verify): nível do revisor pela config (--revisor)`. Corpo: uma frase com o porquê (o nível vinha do brief; agora vem da config versionada).

### Task 2: textos normativos, adaptadores, exemplos e coerência

**Arquivos:**
- Testes: `scripts/coerencia-kit.Tests.sh` (l. 221-228, 235-239, 297-300, 690-695)
- Modificar: `core/processo/ciclo.md` (l. 22 e 97), `core/papeis/revisor.md` (l. 13), `core/templates/brief.md` (l. 49-50 e 97), `core/papeis/dev.md` (l. 36), `bootstrap/entrevista.md` (linha "Stack" da tabela, l. 22, e o passo 1 da l. 33)
- Modificar: `adapters/claude-code/commands/verify.md` (l. 6), `adapters/copilot/prompts/verify.prompt.md` (l. 4), `adapters/copilot/copilot-instructions.md` (l. 8)
- Modificar: `docs/exemplos-brief/05-revisor-diff-brief.md` e `07-revisor-diff-brief.md` (l. 31), `docs/exemplos-brief/07-revisor-diff-parecer.md` (l. 31), `exemplos/python-cli-novo/agentic/projeto/bootstrap-respostas.md` e `exemplos/node-servico-existente/agentic/projeto/bootstrap-respostas.md` (depois do `CMD_VERIFY_RAPIDO`, l. 14)

**Interfaces:**
- Consome: `verify.sh --revisor` e a chave `VERIFY_REVISOR` da Task 1 (os textos citam exatamente esses nomes).

- [ ] **Passo 1: coerência (falha).** Em `scripts/coerencia-kit.Tests.sh`:
  - l. 225: trocar o texto conferido por `o revisor `diff` roda `verify.sh --revisor`` (no ciclo).
  - l. 226: trocar por `revisor.md` contém `Rode `verify.sh --revisor` você mesmo`.
  - novos, junto da l. 226:
    - `tl_espera 0 "coerência: config.padrao tem VERIFY_REVISOR" tem bootstrap/config.padrao 'VERIFY_REVISOR="completo"'`
    - `tl_espera 0 "coerência: entrevista pergunta o nível do revisor" tem bootstrap/entrevista.md 'VERIFY_REVISOR'`
    - `tl_espera 0 "coerência: ninguém manda o revisor ao completo com nunca --rapido" nenhum 'nunca `--rapido`' core adapters bootstrap docs/exemplos-brief`
    - `tl_espera 0 "coerência: brief do revisor diff roda --revisor" tem core/templates/brief.md 'verify.sh --revisor'`
    - `tl_espera 0 "coerência: dev cita o nível do revisor" tem core/papeis/dev.md 'verify.sh --revisor'`
    - `tl_espera 0 "coerência: /verify do claude aceita --revisor" tem adapters/claude-code/commands/verify.md '--revisor'`
    - `tl_espera 0 "coerência: /verify do copilot aceita --revisor" tem adapters/copilot/prompts/verify.prompt.md '--revisor'`
    - para `05-revisor-diff-brief.md` e `07-revisor-diff-brief.md`: `tem docs/exemplos-brief/<arquivo> 'verify.sh --revisor'`
  - l. 693: acrescentar `VERIFY_REVISOR` à lista `for k in …`.
  - Mantêm-se: l. 222 (`verify.sh` completo, uma vez), l. 297 (fase 4 com `verify.sh --rapido`), l. 300 (`nunca tira do `revisor` modo `diff``).
- [ ] **Passo 2:** `sh scripts/coerencia-kit.Tests.sh` — esperado: os novos e os trocados falham, o resto passa.
- [ ] **Passo 3: `ciclo.md:97`.** Trocar "o completo roda só no revisor `diff` (ele mesmo, nunca `--rapido`) e uma vez, pelo orquestrador, antes do PR;" por:

  > o revisor `diff` roda `verify.sh --revisor`, que lê o nível de `VERIFY_REVISOR` no `agentic/config` (ausente ou `completo`: o completo; `rapido`: o rápido), e o orquestrador roda o completo uma vez antes do PR (com `PR_POR=intent`, só na última task); com `VERIFY_REVISOR=rapido`, esse é o único completo e roda as etapas, e a falha dele que é da task volta ao `dev` como devolução do `diff` (conta para a 3ª devolução), com o revisor conferindo a correção;

  Na mesma linha, trocar "o verify do orquestrador antes do PR, sobre o commit que o revisor `diff` aprovou, não refaz a stack" por "o verify do orquestrador antes do PR, sobre o commit que o revisor `diff` aprovou no completo, não refaz a stack".
- [ ] **Passo 4: `ciclo.md:22`.** Trocar "(o completo roda na fase 5 e antes do PR — "Verificação")" por "(na fase 5 o revisor roda `verify.sh --revisor`, e o completo roda antes do PR — "Verificação")".
- [ ] **Passo 5: `revisor.md:13`.** Trocar "Rode o `verify.sh` completo você mesmo — nunca `--rapido` — e não confie no relatório do autor." por "Rode `verify.sh --revisor` você mesmo — o nível vem de `VERIFY_REVISOR` no `agentic/config`, nunca do brief — e não confie no relatório do autor."
- [ ] **Passo 6: `brief.md`.**
  - l. 49-50: "o brief nunca tira do `revisor` modo `diff` o `sh agentic/mecanismos/scripts/verify.sh` completo; ele o roda" passa a "o brief nunca tira do `revisor` modo `diff` o `sh agentic/mecanismos/scripts/verify.sh --revisor` nem escolhe o nível dele; ele o roda".
  - l. 97: "antes do PR (o revisor `diff` roda o seu próprio): `sh agentic/mecanismos/scripts/verify.sh` completo, uma vez;" passa a "antes do PR: `sh agentic/mecanismos/scripts/verify.sh` completo, uma vez (com `VERIFY_REVISOR=rapido` é o único completo e roda as etapas);".
- [ ] **Passo 7: `dev.md:36`.** "o verify completo roda no revisor `diff` e uma vez antes do PR, não aqui;" passa a "o revisor `diff` roda o nível dele (`verify.sh --revisor`) e o completo roda uma vez antes do PR, não aqui;".
- [ ] **Passo 8: `entrevista.md`.**
  - Linha "Stack" (l. 22), no fim da célula de perguntas: "Quanto tempo leva o comando de verificação completo? O comando rápido roda os testes da área tocada? (`VERIFY_REVISOR`: `rapido` só com o completo demorado e um rápido que testa a área tocada; senão, `completo`)".
  - Passo 1 (l. 33): ao lado de "grave `PR_POR`…", "e `VERIFY_REVISOR` com a resposta da Stack (`completo` na dúvida)".
- [ ] **Passo 9: adaptadores.**
  - `claude-code/commands/verify.md:6`: depois da frase do `--rapido`, "Aceita `--revisor` (o revisor `diff`): o nível vem de `VERIFY_REVISOR` no `agentic/config`, e a linha final é a do nível que rodou."
  - `copilot/prompts/verify.prompt.md:4`: "aceita `--rapido` (nível do laço)" passa a "aceita `--rapido` (nível do laço) ou `--revisor` (nível do revisor `diff`, de `VERIFY_REVISOR`)".
  - `copilot/copilot-instructions.md:8`: "`VERIFY: OK` do `sh agentic/mecanismos/scripts/verify.sh` (revisor `diff` e orquestrador antes do PR)" passa a "`VERIFY: OK` do `sh agentic/mecanismos/scripts/verify.sh` (orquestrador antes do PR; o revisor `diff` roda `verify.sh --revisor` e vê a linha do nível que rodou)".
  - `agents-skills/verify/SKILL.md` fica como está: só remete ao `.claude/commands/verify.md`.
- [ ] **Passo 10: exemplos.**
  - `05-` e `07-revisor-diff-brief.md:31`: `sh agentic/mecanismos/scripts/verify.sh 2>&1 | tail -20` passa a `sh agentic/mecanismos/scripts/verify.sh --revisor 2>&1 | tail -20`.
  - `07-revisor-diff-parecer.md:31`: o comando ganha `--revisor`; a saída mostrada continua `VERIFY: OK` (o exemplo usa o padrão `completo`).
  - Os dois `bootstrap-respostas.md`, depois da linha do `CMD_VERIFY_RAPIDO`: `- VERIFY_REVISOR = `completo` (o completo do exemplo leva poucos segundos).`
- [ ] **Passo 11:** `grep -rn "nunca \`--rapido\`" core adapters bootstrap docs/exemplos-brief` — esperado: nada. `sh scripts/coerencia-kit.Tests.sh` — esperado: 0 falhas.
- [ ] **Passo 12: commit.** `git add` dos arquivos desta task. Assunto: `docs: revisor roda verify --revisor; o nível vem de VERIFY_REVISOR`.

### Task 3: verificação final

- [ ] **Passo 1:** `git fetch origin` e `git log --oneline HEAD..origin/main` — se houver commit novo, `git merge origin/main` (sem rebase) e repetir os testes das tasks 1 e 2.
- [ ] **Passo 2:** `sh scripts/verify.sh > /tmp/verify-final.txt 2>&1; tail -5 /tmp/verify-final.txt` (leva mais de 10 min; rode em primeiro plano, com tempo limite de 30 min) — esperado: última linha `verify: OK`.
- [ ] **Passo 3:** relatório final ao coordenador: SHAs dos commits, `git diff --stat origin/main...HEAD`, as últimas 5 linhas do `scripts/verify.sh` e qualquer passo deste plano que não deu como esperado (com a saída).

---

## Ajustes da revisão de 2026-12-16 (mesma branch)

**Fonte:** duas notas do vault vindas da instância que vai validar a branch: o completo antes do PR da série (2026-12-15, 125 min, um defeito da série achado só no fim) e a revisão desta branch contra a mesma série (2026-12-16).

1. **O rápido confere os marcadores novos do `skip`.** `verifica-skip.sh --marcadores` roda só a varredura de marcadores; o relatório JUnit, que só a stack completa produz, fica para o completo. O `--rapido` (laço do `dev` e revisor no rápido) ganha a etapa `skip-marcadores`.
   *Por quê:* o único defeito da série era uma linha nova de teste desabilitado. Ela passou por três revisões `diff` no rápido e só o completo do fim a achou, 3 dias depois.
2. **`VERIFY_REVISOR=rapido` exige recorte pelo diff.** O verify exporta `AGENTIC_ALTERADOS` para os comandos da stack: um arquivo com os caminhos alterados contra a base (commits, árvore e não rastreados), um por linha. Com `rapido`, o `verify.sh --revisor` bloqueia se o `CMD_VERIFY_RAPIDO` não cita `AGENTIC_ALTERADOS`.
   *Por quê:* a condição estava só num comentário, e na instância o rápido é fixo (`--only=contratos,scripts`): o revisor aprovaria sem testar a mudança.
3. **PR por intent: a falha do completo que vem de uma task anterior volta à última task.** A correção entra na branch da última task, que leva a série ao PR, e conta para a 3ª devolução dela. O escopo é a união dos `## Arquivos` da série, e o orquestrador confere com `verifica-escopo.sh` sobre as tasks da série.
   *Por quê:* o texto não dizia qual task recebe a devolução, em que branch entra a correção nem em que contagem.
4. **Fora do kit:** acrescentar a chave ao `agentic/config` da instância é ação humana (o agente não grava o arquivo).

### Reteste da instância (2026-12-16, sobre `bd2d086`)

As suítes passaram, e o `verifica-skip.sh --marcadores` barrou a linha da task 004 em 2,5 s, contra 125 min no completo. Dos dois pontos menores:

5. **No rápido, `skip-marcadores` roda antes de `stack-rapido`.** As etapas rodam todas mesmo depois de uma falha, então o veredito não muda. Muda o que já rodou quando o rápido é cortado no meio da stack, e o orquestrador da instância cortou uma rodada no limite de 10 min.
6. **Sem mudança: a trava confere só que o comando cita `AGENTIC_ALTERADOS`.** O `agentic/config` é arquivo de proteção (os hooks de guarda negam a escrita ao agente). Um comando que cita a lista e a ignora só pode vir do humano, e a trava cobre o esquecimento.

Os avisos `agentic/auto-mode: No such file or directory` (`lib-agentic.Tests.sh`) e `error: branch 'main' not found` (`verify.Tests.sh`) já existiam na principal e não derrubam caso: ficam fora desta branch.

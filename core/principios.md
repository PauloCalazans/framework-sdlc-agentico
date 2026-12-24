# Princípios do SDLC agêntico

Estes princípios regem todo papel, artefato e mecanismo. Cada um diz como é verificado. Regra sem verificação mecânica é declarada "por revisão", nunca descrita como garantida.

## 1. Prompt orienta, mecanismo controla
Instrução escrita é orientação; só um mecanismo determinístico consegue dizer "não". Toda regra do processo declara `Verificado por:` com o mecanismo que a garante ou com "por revisão".
**Verificado por:** revisão (o `revisor` rejeita regra nova sem `Verificado por:`).

## 2. Erro repetido duas vezes vira mecanismo
Quando o mesmo erro acontece pela segunda vez, a correção é um controle mecânico (hook, script, teste, permissão) — não uma terceira instrução em prosa. Controle que nunca pega nada é candidato a remoção.
**Verificado por:** revisão.

## 3. Estado é derivado, nunca escrito à mão
O estado do projeto (o que está em andamento, o que foi aprovado) vem do git e dos campos `**Status:**` dos artefatos. É exibido no início de cada sessão por `agentic/mecanismos/scripts/status-projeto.sh`. Números (contagens, totais) são gerados por script.
**Verificado por:** `status-projeto.sh` (hook de início de sessão); `verifica-decisoes.sh` (toda referência `D:<slug>` tem o arquivo em `agentic/projeto/decisoes/`, e toda `D<n>`, o `### D<n>` no registro congelado `decisoes.md`; nenhuma decisão da base some).

## 4. Afirmações técnicas são medidas ou inferidas
Toda afirmação sobre comportamento do sistema é marcada `medido` (há saída/execução que comprova) ou `inferido` (dedução ainda não comprovada). Nada é declarado funcionando sem a saída vista.
**Verificado por:** `verify.sh` para o que é testável; revisão para o resto.

## 5. O agente nunca integra e nunca altera as próprias permissões
Merge na branch principal e permissões do agente pertencem ao humano. O agente pessoal dele, o representante, pode fazer o merge com o ok dele; orquestrador e papéis, nunca.
**Verificado por:** `deny` de `gh pr merge` e de edição de `.claude/settings*.json`, `.claude/hooks/**`, `agentic/config`, `agentic/auto-mode`, `agentic/baseline-skips`, `agentic/mecanismos/**`, `.git/agentic/**`, `.gitleaksignore` e, com o Codex ou o Antigravity, `.codex/hooks.json`, `.codex/hooks/**`, `.codex/rules/**`, `.codex/config.toml`, `.agents/hooks.json` e `.agents/hooks/**` (os hooks deles leem `caminhos-protegidos.txt`) (o `deny` cobre a edição; escrita por shell no `agentic/auto-mode` não deixa rastro no git, porque o arquivo é local: o rastro conferido da delegação é o corpo do commit "Gate 1 delegado", com `gate1:` e `plano:`, que o `verifica-decisoes.sh` confere e o humano vê no Gate 2); `pre-push` e `pre-merge-commit` bloqueiam a branch protegida; `verify.sh` falha se os githooks estiverem desligados no clone (`core.hooksPath`).

## 6. Memória enxuta
`AGENTS.md` e `CLAUDE.md` são mapa e regras. Narrativa de ciclo vai para documentos datados; decisões vão para `agentic/projeto/decisoes/`, um arquivo por decisão. O arquivo de uma decisão nunca é apagado nem renomeado; revogar é trocar a linha por `**Status:** revogada em <AAAA-MM-DD>: <motivo>`, e as referências a ela continuam válidas.
**Verificado por:** `verifica-decisoes.sh` (arquivo de decisão da base ausente em HEAD, inclusive por renomeação, e `**Status:**` fora de `vigente` ou `revogada em <AAAA-MM-DD>: <motivo>` bloqueiam); revisão para o resto.

## 7. Erros pequenos, visíveis e reversíveis
Cada task ou mudança é executada num worktree isolado (antes do Gate 1 da trilha padrão, intent, spec, design, tasks, decisões novas e o esqueleto do contrato executável são escritos na árvore principal, sem commit); tasks têm escopo declarado; descartar uma execução ruim deve ser barato.
**Verificado por:** `verifica-escopo.sh` (escopo); revisão (isolamento por worktree).

#!/bin/sh
# Testes do instalar.sh.
dir=$(cd "$(dirname "$0")" && pwd)
. "$dir/../mecanismos/scripts/testlib.sh"

r=$(tl_repo)
tl_espera 0 "instala num repositório git" sh "$dir/instalar.sh" "$r"
for f in AGENTS.md CLAUDE.md agentic/processo/ciclo.md agentic/processo/modelos.md agentic/processo/representante.md agentic/processo/principios.md agentic/processo/entrevista.md \
         agentic/processo/papeis/dev.md agentic/processo/templates/task.md agentic/processo/templates/mudanca.md agentic/processo/templates/brief.md agentic/processo/templates/parecer.md .claude/commands/mudanca.md agentic/mecanismos/githooks/pre-commit agentic/mecanismos/githooks/pre-push \
         agentic/mecanismos/scripts/verify.sh agentic/mecanismos/scripts/lib-agentic.sh .claude/agents/revisor.md \
         .claude/commands/bootstrap.md .claude/hooks/pre-tool-use.sh agentic/config agentic/auto-mode \
         agentic/.estado/settings.pendente.json; do
  tl_espera 0 "copiou $f" test -f "$r/$f"
done
# Na raiz só entra o que as ferramentas exigem lá; o resto do kit vive em agentic/.
tl_espera 0 "raiz recebe só AGENTS.md, CLAUDE.md, .claude/, agentic/, .gitignore e .gitattributes" sh -c \
  "[ \"\$(ls -A '$r' | grep -vx '.git' | LC_ALL=C sort | tr '\n' ' ')\" = '.claude .gitattributes .gitignore AGENTS.md CLAUDE.md agentic ' ]"
tl_espera 0 "revisor do Claude Code com Write (só o parecer)" grep -qE '^tools: .*Write' "$r/.claude/agents/revisor.md"
tl_espera 1 "revisor do Claude Code sem Edit" grep -qE '^tools: .*Edit' "$r/.claude/agents/revisor.md"
tl_espera 1 "não instala settings.json direto (ação humana)" test -f "$r/.claude/settings.json"
tl_espera 1 "não copia suítes *.Tests.sh do kit" sh -c "find '$r' -name '*.Tests.sh' | grep -q ."
tl_espera 1 "não copia testlib.sh" sh -c "find '$r' -name 'testlib.sh' | grep -q ."
set -f # os padrões abaixo são literais
for p in .claude/settings.json .claude/hooks/** agentic/config agentic/auto-mode agentic/mecanismos/** \
         agentic/baseline-skips .git/agentic/** .gitleaksignore; do
  tl_espera 0 "settings pendente nega Edit (cobre escrita) em $p" sh -c "grep -qF '\"Edit($p)\"' '$r/agentic/.estado/settings.pendente.json'"
done
set +f
for c in "git add" "git commit" "git checkout" "git rebase"; do
  tl_espera 0 "settings pendente permite Bash($c:*)" grep -qF "\"Bash($c:*)\"" "$r/agentic/.estado/settings.pendente.json"
done
if command -v node >/dev/null 2>&1; then
  tl_espera 0 "settings pendente é JSON válido" node -e "JSON.parse(require('fs').readFileSync(process.argv[1],'utf8'))" "$r/agentic/.estado/settings.pendente.json"
fi
tl_espera 0 "configura core.hooksPath" sh -c "[ \"\$(git -C '$r' config core.hooksPath)\" = agentic/mecanismos/githooks ]"
tl_espera 0 ".gitignore ignora agentic/.estado/ (uma linha)" grep -qxF "agentic/.estado/" "$r/.gitignore"
set -f
for p in .claude/settings.json .claude/settings.local.json .claude/hooks/** agentic/config agentic/auto-mode agentic/mecanismos/** \
         agentic/baseline-skips .git/agentic/** .gitleaksignore; do
  tl_espera 0 "settings pendente nega Edit (cobre escrita) em **/$p (worktree aninhado)" sh -c "grep -qF '\"Edit(**/$p)\"' '$r/agentic/.estado/settings.pendente.json'"
done
set +f
tl_espera 0 ".gitattributes força LF em sh (Review Focus 1)" grep -qF "*.sh text eol=lf" "$r/.gitattributes"
tl_espera 0 ".gitattributes força LF nos githooks" grep -qF "agentic/mecanismos/githooks/* text eol=lf" "$r/.gitattributes"

tl_espera 0 "reinstalar é idempotente" sh "$dir/instalar.sh" "$r"
tl_espera 1 "sem conflitos na reinstalação" test -f "$r/agentic/.estado/conflitos-instalacao.txt"
tl_espera 0 ".gitignore sem linhas duplicadas" sh -c "[ \$(grep -cxF 'agentic/.estado/' '$r/.gitignore') -eq 1 ]"

# auto-mode: o template é do kit; agentic/auto-mode é local, por dev, fora do manifesto e do git.
tl_espera 0 "instalação cria o template do auto-mode" test -f "$r/agentic/processo/templates/auto-mode"
tl_espera 0 "instalação cria o auto-mode local" test -f "$r/agentic/auto-mode"
tl_espera 0 ".gitignore ignora agentic/auto-mode" grep -qxF "agentic/auto-mode" "$r/.gitignore"
tl_espera 0 "manifesto lista o template do auto-mode" grep -q "  agentic/processo/templates/auto-mode$" "$r/agentic/processo/.kit-manifesto"
tl_espera 1 "manifesto não lista o auto-mode local" grep -q "  agentic/auto-mode$" "$r/agentic/processo/.kit-manifesto"
tl_espera 0 "cria a pasta de decisões" test -d "$r/agentic/projeto/decisoes"
printf 'enabled: true\n' > "$r/agentic/auto-mode"
printf '\n# edição do dev\n' >> "$r/agentic/processo/ciclo.md" # conflito real, para a lista existir
tl_espera 0 "reinstala sobre auto-mode editado" sh "$dir/instalar.sh" "$r"
tl_espera 0 "reinstalação não toca no auto-mode do dev" sh -c "[ \"\$(cat '$r/agentic/auto-mode')\" = 'enabled: true' ]"
tl_espera 0 "lista de conflitos existe e cita o arquivo do kit editado" grep -qx "agentic/processo/ciclo.md" "$r/agentic/.estado/conflitos-instalacao.txt"
tl_espera 1 "reinstalação não cita o auto-mode em conflitos" grep -q "agentic/auto-mode" "$r/agentic/.estado/conflitos-instalacao.txt"

r2=$(tl_repo)
sh "$dir/instalar.sh" "$r2" >/dev/null
git -C "$r2" add -f agentic/auto-mode && git -C "$r2" -c core.hooksPath=/dev/null commit -q -m "auto-mode versionado"
tl_espera 0 "reinstala com auto-mode versionado" sh "$dir/instalar.sh" "$r2"
tl_contem "git rm --cached agentic/auto-mode" "auto-mode versionado pede ação humana"
tl_contem "cp agentic/processo/templates/auto-mode agentic/auto-mode" "auto-mode versionado: os outros devs recriam o seu do template"

# time.md: a composição do time é local, na árvore principal, fora do manifesto e do git.
r3=$(tl_repo)
tl_espera 0 "instala para conferir o time.md" sh "$dir/instalar.sh" "$r3"
tl_nao_contem "composicao-do-time" "sem decisão antiga de time, não pede migração"
tl_espera 0 "instalação cria o template do time" test -f "$r3/agentic/processo/templates/time.md"
tl_espera 0 "instalação cria o time.md local" test -f "$r3/agentic/time.md"
tl_espera 0 "git ignora agentic/time.md" git -C "$r3" check-ignore -q agentic/time.md
tl_espera 1 "manifesto não lista o time.md local" grep -q "  agentic/time.md$" "$r3/agentic/processo/.kit-manifesto"
printf '# Time\n\n## Atual — 2026-12-24\n' > "$r3/agentic/time.md"
printf '# Time\n\n**Status:** vigente\n' > "$r3/agentic/projeto/decisoes/composicao-do-time.md"
tl_espera 0 "reinstala sobre time.md preenchido" sh "$dir/instalar.sh" "$r3"
tl_contem "agentic/projeto/decisoes/composicao-do-time.md" "decisão antiga vigente: pede a migração para o time.md"
tl_espera 0 "reinstalação não toca no time.md" grep -q "^## Atual — 2026-12-24" "$r3/agentic/time.md"
printf '# Time\n\n**Status:** revogada em 2026-12-24: o time agora é local\n' > "$r3/agentic/projeto/decisoes/composicao-do-time.md"
tl_espera 0 "reinstala com a decisão antiga revogada" sh "$dir/instalar.sh" "$r3"
tl_nao_contem "composicao-do-time" "decisão antiga revogada não pede migração"
rm -f "$r3/agentic/projeto/decisoes/composicao-do-time.md" "$r3/agentic/time.md"
printf '# Decisões\n\n### D7 — Composição do time\n' > "$r3/agentic/projeto/decisoes.md"
tl_espera 0 "reinstala com o time numa D<n> do registro congelado" sh "$dir/instalar.sh" "$r3"
tl_contem "decisão de time em agentic/projeto/decisoes.md" "time numa D<n>: avisa da mudança"

r=$(tl_repo); echo "meu claude" > "$r/CLAUDE.md"
tl_espera 0 "instala com arquivo pré-existente" sh "$dir/instalar.sh" "$r"
tl_espera 0 "preserva o CLAUDE.md existente" grep -qx "meu claude" "$r/CLAUDE.md"
tl_espera 0 "registra o conflito" grep -qx "CLAUDE.md" "$r/agentic/.estado/conflitos-instalacao.txt"

r=$(tl_repo); printf 'node_modules/' > "$r/.gitignore"; printf '*.png binary' > "$r/.gitattributes"
tl_espera 0 "instala com .gitignore/.gitattributes sem quebra final" sh "$dir/instalar.sh" "$r"
tl_espera 0 ".gitignore preserva linha original" grep -qxF "node_modules/" "$r/.gitignore"
tl_espera 0 ".gitignore: nova linha isolada" grep -qxF "agentic/.estado/" "$r/.gitignore"
tl_espera 0 ".gitattributes preserva linha original" grep -qxF "*.png binary" "$r/.gitattributes"
tl_espera 0 ".gitattributes: nova linha isolada" grep -qxF "*.sh text eol=lf" "$r/.gitattributes"
sh "$dir/instalar.sh" "$r" >/dev/null
tl_espera 0 "reinstalação sem duplicar" sh -c "[ \$(wc -l < '$r/.gitignore') -eq 4 ] && [ \$(wc -l < '$r/.gitattributes') -eq 4 ]"

r=$(tl_repo); mkdir -p "$r/agentic/.estado"; echo "velho" > "$r/agentic/.estado/conflitos-instalacao.txt"
tl_espera 0 "instala com conflitos-instalacao.txt obsoleto" sh "$dir/instalar.sh" "$r"
tl_espera 1 "remove arquivo de conflitos obsoleto" test -f "$r/agentic/.estado/conflitos-instalacao.txt"

tl_espera 1 "agente-template não vive em .claude/agents" test -e "$r/.claude/agents/_oraculo.md"
tl_espera 0 "template do agente oráculo vai para agentic/processo/templates" test -f "$r/agentic/processo/templates/agente-oraculo.md"

r=$(tl_repo); mkdir -p "$r/.claude"; echo '{"meu":1}' > "$r/.claude/settings.json"; echo "meu claude" > "$r/CLAUDE.md"
tl_espera 0 "instala com settings.json pré-existente" sh "$dir/instalar.sh" "$r"
tl_espera 0 "settings.json existente entra nos conflitos" grep -qx ".claude/settings.json" "$r/agentic/.estado/conflitos-instalacao.txt"
tl_espera 0 "settings.json existente preservado" grep -qF '"meu":1' "$r/.claude/settings.json"
tl_espera 0 "guarda a versão do kit do CLAUDE.md" cmp -s "$dir/../adapters/claude-code/CLAUDE.md" "$r/agentic/.estado/kit-conflitos/CLAUDE.md"
tl_espera 0 "guarda o template de settings do kit" test -f "$r/agentic/.estado/kit-conflitos/.claude/settings.json"
rm "$r/CLAUDE.md"; rm "$r/.claude/settings.json"
tl_espera 0 "reinstala sem conflitos" sh "$dir/instalar.sh" "$r"
tl_espera 1 "kit-conflitos removido no início da execução" test -e "$r/agentic/.estado/kit-conflitos"

# Perfis dos papéis: da instância, criados só se ausentes; o kit nunca os sobrescreve.
r=$(tl_repo)
sh "$dir/instalar.sh" "$r" >/dev/null
tl_espera 0 "copia o template de perfil" test -f "$r/agentic/processo/templates/perfil-papel.md"
for p in dominio arquiteto testes dev revisor; do
  tl_espera 0 "cria o perfil do papel $p" test -f "$r/agentic/projeto/papeis/$p.md"
  tl_espera 0 "perfil $p aponta para o próprio contrato" grep -qF "agentic/processo/papeis/$p.md" "$r/agentic/projeto/papeis/$p.md"
  tl_espera 1 "contrato $p sem {{CONTEXTO_STACK}}" grep -qF "{{CONTEXTO_STACK}}" "$r/agentic/processo/papeis/$p.md"
  tl_espera 0 "contrato $p manda ler o perfil" grep -qF "agentic/projeto/papeis/$p.md" "$r/agentic/processo/papeis/$p.md"
done
echo "perfil do projeto" > "$r/agentic/projeto/papeis/dev.md"
tl_espera 0 "reinstala com perfil preenchido" sh "$dir/instalar.sh" "$r"
tl_espera 0 "nunca sobrescreve o perfil" grep -qx "perfil do projeto" "$r/agentic/projeto/papeis/dev.md"
tl_espera 1 "perfil preenchido não é conflito" test -f "$r/agentic/.estado/conflitos-instalacao.txt"

# Manifesto: hash (sha256 do conteúdo sem \r) de cada arquivo do kit, para detectar edição na instância.
r=$(tl_repo)
sh "$dir/instalar.sh" "$r" >/dev/null
m="$r/agentic/processo/.kit-manifesto"
tl_espera 0 "grava o manifesto do kit" test -f "$m"
tl_espera 0 "manifesto tem o contrato do dev" grep -q "^[0-9a-f]\{64\}  agentic/processo/papeis/dev.md$" "$m"
tl_espera 0 "manifesto tem os mecanismos" grep -q "  agentic/mecanismos/scripts/verify.sh$" "$m"
tl_espera 1 "manifesto não lista perfis da instância" grep -q "agentic/projeto/" "$m"
tl_espera 1 "manifesto não lista agentic/.estado" grep -q "agentic/.estado/" "$m"
tl_espera 0 "hash do manifesto confere com o arquivo instalado" sh -c ". '$dir/lib-kit.sh'; [ \"\$(sed -n 's|^\([0-9a-f]*\)  agentic/processo/ciclo.md\$|\1|p' '$m')\" = \"\$(kit_hash '$r/agentic/processo/ciclo.md')\" ]"
cp "$m" "$r/.manifesto-antes"
sh "$dir/instalar.sh" "$r" >/dev/null
tl_espera 0 "reinstalar não muda o manifesto" cmp -s "$m" "$r/.manifesto-antes"

# Atualização sem merge: arquivo intacto desde a instalação anterior (hash = manifesto) recebe a versão nova do kit.
printf 'versão antiga do kit\n' > "$r/agentic/processo/ciclo.md"
h=$(sha256sum < "$r/agentic/processo/ciclo.md" | cut -d' ' -f1)
sed -i "s|^[0-9a-f]*  agentic/processo/ciclo.md\$|$h  agentic/processo/ciclo.md|" "$m"
printf 'editado na instância\n' > "$r/agentic/processo/papeis/dev.md"
tl_espera 0 "reinstala sobre versão antiga" sh "$dir/instalar.sh" "$r"
tl_contem "agentic/processo/ciclo.md" "lista o arquivo atualizado"
tl_espera 0 "arquivo intacto recebe a versão nova" cmp -s "$dir/../core/processo/ciclo.md" "$r/agentic/processo/ciclo.md"
tl_espera 0 "arquivo editado na instância é preservado" grep -qx "editado na instância" "$r/agentic/processo/papeis/dev.md"
tl_espera 0 "arquivo editado vira conflito" grep -qx "agentic/processo/papeis/dev.md" "$r/agentic/.estado/conflitos-instalacao.txt"
tl_espera 1 "arquivo atualizado não é conflito" grep -qx "agentic/processo/ciclo.md" "$r/agentic/.estado/conflitos-instalacao.txt"

r=$(tl_repo); printf 'a\r\nb\r\n' > "$r/x"; printf 'a\nb\n' > "$r/y"
tl_espera 0 "hash ignora CRLF (checkout no Windows)" sh -c ". '$dir/lib-kit.sh'; [ \"\$(kit_hash '$r/x')\" = \"\$(kit_hash '$r/y')\" ]"

tl_espera 2 "recusa alvo que não é git" sh "$dir/instalar.sh" "$(mktemp -d)"
tl_espera 2 "recusa sem argumento" sh "$dir/instalar.sh"

# Adaptador do Copilot: só com --copilot (sem ele, o teste da raiz acima garante que .github/ não é criado).
r=$(tl_repo)
tl_espera 2 "recusa segundo argumento desconhecido" sh "$dir/instalar.sh" "$r" --outro
tl_espera 0 "instala com --copilot" sh "$dir/instalar.sh" "$r" --copilot
for f in .github/copilot-instructions.md .github/prompts/nova-task.prompt.md .github/workflows/copilot-setup-steps.yml .claude/agents/revisor.md; do
  tl_espera 0 "--copilot: copiou $f" test -f "$r/$f"
done
for p in dominio arquiteto testes dev revisor; do
  tl_espera 0 "--copilot: agente do papel $p" test -f "$r/.github/agents/$p.agent.md"
done
tl_espera 0 "--copilot: revisor com a ferramenta edit (só o parecer)" grep -qF "'edit'" "$r/.github/agents/revisor.agent.md"
cat > "$r/.ponteiros.sh" <<'EOS'
# todo agente e prompt do Copilot aponta (primeiro caminho .md entre crases) para um arquivo instalado
for f in .github/agents/*.agent.md .github/prompts/*.prompt.md; do
  alvo=$(grep -o '`[^`]*[.]md`' "$f" | head -n 1 | tr -d '`')
  [ -f "$alvo" ] || { echo "$f aponta para $alvo, que não existe"; exit 1; }
done
EOS
tl_espera 0 "--copilot: ponteiros dos agentes e prompts levam a arquivos instalados" sh -c "cd '$r' && sh .ponteiros.sh"
# Adaptadores do Codex e do Antigravity: só com --codex / --antigravity; as proteções ficam pendentes.
pend=agentic/.estado/protecoes-pendentes
r=$(tl_repo)
tl_espera 0 "instala com --codex" sh "$dir/instalar.sh" "$r" --codex
for p in dominio arquiteto testes dev revisor; do
  tl_espera 0 "--codex: agente do papel $p" test -f "$r/.codex/agents/$p.toml"
done
tl_espera 0 "--codex: skills compartilhadas" test -f "$r/.agents/skills/intent/SKILL.md"
tl_espera 0 "--codex: template do oráculo" test -f "$r/agentic/processo/templates/agente-oraculo-codex.toml"
tl_espera 1 "--codex: hooks.json não vai direto (ação humana)" test -e "$r/.codex/hooks.json"
tl_espera 1 "--codex: regras não vão direto (ação humana)" test -e "$r/.codex/rules"
for f in .codex/hooks.json .codex/rules/agentic.rules .codex/hooks/guarda.sh .codex/hooks/lib-guarda.sh \
         .codex/hooks/caminhos-protegidos.txt .codex/hooks/comandos-negados.txt; do
  tl_espera 0 "--codex: pendente $f" test -f "$r/$pend/$f"
done
tl_espera 0 "--codex: pendente .codex/config.toml" test -f "$r/$pend/.codex/config.toml"
tl_espera 0 "--codex: config pendente compacta a sessão aos 200 mil tokens" grep -qx "model_auto_compact_token_limit = 200000" "$r/$pend/.codex/config.toml"
tl_espera 1 "--codex: config.toml não vai direto (ação humana)" test -e "$r/.codex/config.toml"
tl_espera 1 "--codex: sem agentes do Antigravity" test -e "$r/.agents/agents"
tl_espera 1 "--codex: pendentes fora do manifesto" grep -q "protecoes-pendentes" "$r/agentic/processo/.kit-manifesto"
tl_espera 0 "reinstala sem opção" sh "$dir/instalar.sh" "$r"
tl_contem "mantendo o adaptador codex" "reinstalação avisa que mantém o Codex"
tl_espera 0 "reinstalação mantém o Codex no manifesto" grep -q "  .codex/agents/dev.toml$" "$r/agentic/processo/.kit-manifesto"
tl_espera 1 "reinstalação sem edição: pendentes sem conflito" sh -c "cat '$r/agentic/.estado/conflitos-instalacao.txt' 2>/dev/null | grep -q protecoes-pendentes"
# Acréscimo do /bootstrap (passo 6) num pendente não se perde na reinstalação: vira conflito, como no resto do kit.
neg=$pend/.codex/hooks/comandos-negados.txt
echo "git merge" >> "$r/$neg"
tl_espera 0 "reinstala com pendente editado" sh "$dir/instalar.sh" "$r"
tl_espera 0 "pendente editado é mantido" grep -qx "git merge" "$r/$neg"
tl_espera 0 "pendente editado vira conflito" grep -qx "$neg" "$r/agentic/.estado/conflitos-instalacao.txt"
tl_espera 0 "versão do kit do pendente guardada para o /bootstrap" cmp -s "$dir/../adapters/comum/comandos-negados.txt" "$r/agentic/.estado/kit-conflitos/$neg"
# Pendente intacto desde a instalação anterior recebe a versão nova do kit sem conflito.
r=$(tl_repo)
sh "$dir/instalar.sh" "$r" --codex >/dev/null 2>&1
echo "# versão antiga" > "$r/$neg"
h=$(sha256sum "$r/$neg" | cut -d' ' -f1)
sed -i "s#^[0-9a-f]*  $neg\$#$h  $neg#" "$r/$pend/.kit-manifesto"
tl_espera 0 "reinstala com pendente intacto de versão antiga" sh "$dir/instalar.sh" "$r"
tl_espera 0 "pendente intacto atualizado para o kit" cmp -s "$dir/../adapters/comum/comandos-negados.txt" "$r/$neg"
tl_espera 1 "pendente intacto não vira conflito" sh -c "cat '$r/agentic/.estado/conflitos-instalacao.txt' 2>/dev/null | grep -q protecoes-pendentes"

r=$(tl_repo)
tl_espera 0 "instala com --antigravity" sh "$dir/instalar.sh" "$r" --antigravity
for p in dominio arquiteto testes dev revisor; do
  tl_espera 0 "--antigravity: agente do papel $p" test -f "$r/.agents/agents/$p.md"
done
tl_espera 1 "--antigravity: agente sem tools:" grep -q '^tools:' "$r/.agents/agents/revisor.md"
tl_espera 0 "--antigravity: template do oráculo" test -f "$r/agentic/processo/templates/agente-oraculo-antigravity.md"
for f in .agents/hooks.json .agents/hooks/guarda.sh .agents/hooks/inicio.sh .agents/hooks/lib-guarda.sh \
         .agents/hooks/caminhos-protegidos.txt .agents/hooks/comandos-negados.txt; do
  tl_espera 0 "--antigravity: pendente $f" test -f "$r/$pend/$f"
done
tl_espera 1 "--antigravity: hooks.json não vai direto" test -e "$r/.agents/hooks.json"
tl_espera 1 "--antigravity: sem .codex" test -e "$r/.codex"

r=$(tl_repo)
tl_espera 0 "instala com --antigravity --codex --copilot" sh "$dir/instalar.sh" "$r" --antigravity --codex --copilot
for f in .agents/agents/dev.md .codex/agents/dev.toml .github/agents/dev.agent.md .agents/skills/bootstrap/SKILL.md; do
  tl_espera 0 "três opções: $f" test -f "$r/$f"
done
tl_espera 2 "recusa opção desconhecida depois de uma válida" sh "$dir/instalar.sh" "$r" --codex --outro
tl_espera 0 "reinstala sem opção (três adaptadores)" sh "$dir/instalar.sh" "$r"
tl_contem "mantendo o adaptador copilot" "reinstalação avisa que mantém o Copilot"
tl_contem "mantendo o adaptador antigravity" "reinstalação avisa que mantém o Antigravity"
tl_espera 0 "reinstalação mantém o Copilot" grep -q "  .github/agents/dev.agent.md$" "$r/agentic/processo/.kit-manifesto"
cat > "$r/.ponteiros2.sh" <<'EOS'
# toda skill e todo agente do Codex/Antigravity aponta (primeiro caminho .md entre crases) para um arquivo instalado
for f in .agents/skills/*/SKILL.md .agents/agents/*.md .codex/agents/*.toml; do
  alvo=$(grep -o '`[^`]*[.]md`' "$f" | head -n 1 | tr -d '`')
  [ -f "$alvo" ] || { echo "$f aponta para $alvo, que não existe"; exit 1; }
done
EOS
tl_espera 0 "ponteiros das skills e dos agentes novos levam a arquivos instalados" sh -c "cd '$r' && sh .ponteiros2.sh"



# Auditoria A12: agentic/ inteiro com eol=lf (agentic/config e *.md com CRLF quebram os scripts no Windows).
r=$(tl_repo); sh "$dir/instalar.sh" "$r" >/dev/null 2>&1
tl_espera 0 ".gitattributes força LF em agentic/**" grep -qxF "agentic/** text eol=lf" "$r/.gitattributes"
# Auditoria A10: settings.json igual ao modelo não é conflito na reinstalação; diferente continua sendo.
cp "$dir/../adapters/claude-code/settings.json.tmpl" "$r/.claude/settings.json"
tl_espera 0 "reinstala com settings.json igual ao modelo" sh "$dir/instalar.sh" "$r"
tl_espera 1 "settings.json igual ao modelo não é conflito" test -f "$r/agentic/.estado/conflitos-instalacao.txt"
printf '\n' >> "$r/.claude/settings.json"; printf '{"x":1}\n' > "$r/.claude/settings.json"
tl_espera 0 "reinstala com settings.json próprio" sh "$dir/instalar.sh" "$r"
tl_espera 0 "settings.json diferente do modelo é conflito" grep -qx ".claude/settings.json" "$r/agentic/.estado/conflitos-instalacao.txt"
tl_fim

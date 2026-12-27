#!/bin/sh
# Testes do checa-instancia.sh.
dir=$(cd "$(dirname "$0")" && pwd)
. "$dir/../mecanismos/scripts/testlib.sh"

r=$(tl_repo)
sh "$dir/instalar.sh" "$r" >/dev/null
tl_espera 1 "instalação crua não passa (placeholders e settings inativos)" sh "$dir/checa-instancia.sh" "$r"
tl_contem "{{" "aponta placeholders restantes"
tl_contem "settings.json" "aponta settings não ativado"
tl_contem "agentic/projeto/papeis" "aponta perfis com placeholders"

# Simula um bootstrap completo: preenche placeholders, configura comandos e ativa as proteções.
find "$r/AGENTS.md" "$r/agentic/processo/papeis" "$r/agentic/projeto/papeis" "$r/.claude/agents" -type f ! -name '_oraculo.md' \
  -exec sed -i 's/{{[A-Z0-9_]*}}/preenchido/g' {} +
cat > "$r/agentic/config" <<'EOF'
BRANCH_PRINCIPAL="main"
BRANCHES_PROTEGIDAS="main master"
CMD_VERIFY_STACK="true"
CMD_TESTE="true"
CMD_PREPARAR_TESTE=""
DIRS_TESTE="tests/"
MARCADOR_DESABILITADO=""
MARCADOR_ASSERCAO="assert"
RELATORIO_TESTES=""
GITLEAKS_BIN="gitleaks"
EOF
mkdir -p "$r/agentic/projeto"
printf '# Bootstrap\n' > "$r/agentic/projeto/bootstrap.md"
printf '# Registro de decisões\n' > "$r/agentic/projeto/decisoes.md"
( cd "$r" && sh agentic/mecanismos/scripts/ativar-protecoes.sh >/dev/null )
# Passo 8.1 da entrevista: stageia o kit com os hooks executáveis no índice.
git -C "$r" add -A
git -C "$r" add --chmod=+x agentic/mecanismos/githooks/pre-commit agentic/mecanismos/githooks/pre-merge-commit agentic/mecanismos/githooks/pre-push
tl_espera 0 "instância completa passa" sh "$dir/checa-instancia.sh" "$r"
# PR por intent só com plataforma de PR: sem plataforma, avisa (não bloqueia).
cp "$r/agentic/config" "$r/.config"; cp "$r/AGENTS.md" "$r/.agents-md"
printf 'PR_POR="intent"\n' >> "$r/agentic/config"
sed -i 's/^- Plataforma de PR: .*/- Plataforma de PR: nenhuma/' "$r/AGENTS.md"
tl_espera 0 "PR_POR=intent sem plataforma de PR: só aviso" sh "$dir/checa-instancia.sh" "$r"
tl_contem "AVISO: PR_POR=intent" "PR_POR=intent sem plataforma: avisa"
sed -i 's/^- Plataforma de PR: .*/- Plataforma de PR: GitHub/' "$r/AGENTS.md"
tl_espera 0 "PR_POR=intent com plataforma de PR" sh "$dir/checa-instancia.sh" "$r"
tl_nao_contem "AVISO: PR_POR=intent" "PR_POR=intent com plataforma: sem aviso"
cp "$r/.config" "$r/agentic/config"; cp "$r/.agents-md" "$r/AGENTS.md"; rm "$r/.config" "$r/.agents-md"
# Auditoria A12: agentic/config com CRLF põe \r nos valores (BRANCH_PRINCIPAL="main\r").
cp "$r/agentic/config" "$r/.config"; sed -i 's/$/\r/' "$r/agentic/config"
tl_espera 1 "agentic/config com CRLF é problema" sh "$dir/checa-instancia.sh" "$r"
tl_contem "agentic/config com fim de linha CRLF" "CRLF: explica"
cp "$r/.config" "$r/agentic/config"; rm "$r/.config"
# exit sem código no fim da stack: o $rc entre aspas duplas some na carga do config, e o completo sai sempre verde.
cp "$r/agentic/config" "$r/.config"
printf 'CMD_VERIFY_STACK="rc=0; true || rc=1; exit $rc"\n' >> "$r/agentic/config"
tl_espera 1 "stack com \$rc entre aspas duplas é problema" sh "$dir/checa-instancia.sh" "$r"
tl_contem "CMD_VERIFY_STACK termina em exit sem código" "stack com exit vazio: explica"
cp "$r/.config" "$r/agentic/config"
printf "CMD_VERIFY_STACK='rc=0; true || rc=1; exit \$rc'\n" >> "$r/agentic/config"
tl_espera 0 "stack com \$rc entre aspas simples passa" sh "$dir/checa-instancia.sh" "$r"
cp "$r/.config" "$r/agentic/config"; rm "$r/.config"
# Auditoria (média): placeholder nos agentes de outro adaptador (.github/agents, .codex/agents, .agents/agents).
mkdir -p "$r/.github/agents"; printf 'Stack: {{STACK}}\n' > "$r/.github/agents/dev.agent.md"
tl_espera 1 "placeholder em .github/agents é problema" sh "$dir/checa-instancia.sh" "$r"
tl_contem ".github/agents/dev.agent.md" "placeholder: nomeia o agente do Copilot"
rm -rf "$r/.github"
mkdir -p "$r/.codex/agents"; printf 'x = "{{STACK}}"\n' > "$r/.codex/agents/dev.toml"
tl_espera 1 "placeholder em .codex/agents é problema" sh "$dir/checa-instancia.sh" "$r"
rm -rf "$r/.codex"
tl_espera 0 "de volta: instância completa passa" sh "$dir/checa-instancia.sh" "$r"

# Decisões: a pasta decisoes/ substitui o decisoes.md (instâncias antigas ainda o têm); auto-mode ausente só avisa.
mkdir -p "$r/agentic/projeto/decisoes"
mv "$r/agentic/projeto/decisoes.md" "$r/.decisoes.md"
tl_espera 0 "pasta de decisões sem decisoes.md é aceita" sh "$dir/checa-instancia.sh" "$r"
tl_nao_contem "PROBLEMA: decisões ausentes" "pasta de decisões aceita não gera problema de decisões"
rmdir "$r/agentic/projeto/decisoes"
tl_espera 1 "sem pasta e sem decisoes.md é problema" sh "$dir/checa-instancia.sh" "$r"
tl_contem "agentic/projeto/decisoes/" "aponta a pasta de decisões ausente"
mv "$r/.decisoes.md" "$r/agentic/projeto/decisoes.md"
mv "$r/agentic/auto-mode" "$r/.auto-mode"
tl_espera 0 "auto-mode ausente não é problema" sh "$dir/checa-instancia.sh" "$r"
tl_contem "AVISO" "auto-mode ausente é aviso"
tl_contem "cp agentic/processo/templates/auto-mode agentic/auto-mode" "aviso traz o comando de restauração"
mv "$r/.auto-mode" "$r/agentic/auto-mode"
rm -f "$r/agentic/time.md"
tl_espera 0 "time.md ausente não é problema" sh "$dir/checa-instancia.sh" "$r"
tl_contem "cp agentic/processo/templates/time.md agentic/time.md" "time.md ausente é aviso com o comando"

# Perfis dos papéis: obrigatórios, sem placeholder, e todo caminho citado entre crases existe.
mv "$r/agentic/projeto/papeis/testes.md" "$r/.testes.md"
tl_espera 1 "detecta perfil ausente" sh "$dir/checa-instancia.sh" "$r"
tl_contem "perfil ausente: agentic/projeto/papeis/testes.md" "aponta o perfil ausente"
mv "$r/.testes.md" "$r/agentic/projeto/papeis/testes.md"

cp "$r/agentic/projeto/papeis/dev.md" "$r/.dev.md"
mkdir -p "$r/docs" && printf 'x\n' > "$r/docs/existe.md" && printf 'x\n' > "$r/package.json"
cat >> "$r/agentic/projeto/papeis/dev.md" <<'EOF'
- Leia `docs/existe.md`, `package.json` e `docs/` antes; contrato em `agentic/processo/papeis/dev.md`.
- Comandos e nomes, não caminhos: `npm test`, `npx jest test/a.test.js`, `CMD_VERIFY_STACK`, `org.junit.Test`, `@sap/cds`, `https://exemplo.invalid/a.md`.
- Globs e placeholders: `src/**/*.js`, `agentic/projeto/specs/<nome>/spec.md`, `$HOME/x.md`.
EOF
git -C "$r" add -A
tl_espera 0 "perfil com caminhos existentes, comandos, globs e placeholders passa" sh "$dir/checa-instancia.sh" "$r"
printf -- '- Estrutura em `docs/architecture/ui5-cap-structure.md` e em `docs/existe.md:12`.\n' >> "$r/agentic/projeto/papeis/dev.md"
tl_espera 1 "detecta caminho inexistente citado no perfil" sh "$dir/checa-instancia.sh" "$r"
tl_contem "agentic/projeto/papeis/dev.md cita docs/architecture/ui5-cap-structure.md, que não existe" "aponta perfil e caminho"
tl_nao_contem "existe.md:12" "caminho com :linha é conferido sem a linha"
cp "$r/.dev.md" "$r/agentic/projeto/papeis/dev.md"; rm "$r/.dev.md"
git -C "$r" add -A

# Contrato do kit editado na instância: a personalização vai para o perfil.
cp "$r/agentic/processo/papeis/revisor.md" "$r/.revisor.md"
printf '\n## Contexto da stack\nUI5 + CAP.\n' >> "$r/agentic/processo/papeis/revisor.md"
tl_espera 1 "detecta contrato editado na instância" sh "$dir/checa-instancia.sh" "$r"
tl_contem "contrato editado na instância: mova a personalização para agentic/projeto/papeis/revisor.md" "aponta o contrato e o perfil"
cp "$r/.revisor.md" "$r/agentic/processo/papeis/revisor.md"; rm "$r/.revisor.md"
cr=$(printf '\r'); sed -i "s/\$/$cr/" "$r/agentic/processo/papeis/dev.md"
tl_espera 0 "contrato com CRLF (checkout no Windows) não é edição" sh "$dir/checa-instancia.sh" "$r"
sed -i "s/$cr\$//" "$r/agentic/processo/papeis/dev.md"
mv "$r/agentic/processo/.kit-manifesto" "$r/.manifesto"
tl_espera 0 "instância sem manifesto (antiga) só recebe aviso" sh "$dir/checa-instancia.sh" "$r"
tl_contem "AVISO: sem agentic/processo/.kit-manifesto" "avisa a falta do manifesto"
mv "$r/.manifesto" "$r/agentic/processo/.kit-manifesto"

git -C "$r" rm -q --cached .claude/settings.json
tl_espera 1 "detecta settings.json não rastreado" sh "$dir/checa-instancia.sh" "$r"
tl_contem "não rastreado" "aponta o settings não rastreado"
git -C "$r" add .claude/settings.json

git -C "$r" update-index --chmod=-x agentic/mecanismos/githooks/pre-push
tl_espera 1 "detecta hook 100644 no índice" sh "$dir/checa-instancia.sh" "$r"
tl_contem "agentic/mecanismos/githooks/pre-push" "aponta o hook sem bit executável"
git -C "$r" update-index --chmod=+x agentic/mecanismos/githooks/pre-push
tl_espera 0 "hooks 100755 no índice passam" sh "$dir/checa-instancia.sh" "$r"

# Adaptadores Codex/Antigravity: proteção pendente não ativada e proteção não versionada são problema.
mkdir -p "$r/.codex/agents" && printf 'name = "dev"\n' > "$r/.codex/agents/dev.toml" && git -C "$r" add .codex
tl_espera 1 "Codex instalado sem .codex/hooks.json" sh "$dir/checa-instancia.sh" "$r"
tl_contem "ativar-protecoes.sh" "orienta a ativação das proteções do Codex"
printf '{}\n' > "$r/.codex/hooks.json"
tl_espera 1 "proteção do Codex não rastreada" sh "$dir/checa-instancia.sh" "$r"
tl_contem ".codex/hooks.json não rastreado" "aponta o hooks.json não rastreado"
git -C "$r" add .codex/hooks.json
tl_espera 0 "Codex com proteção ativada e versionada passa" sh "$dir/checa-instancia.sh" "$r"
mkdir -p "$r/.agents/agents" && printf -- '---\nname: dev\n---\n' > "$r/.agents/agents/dev.md" && git -C "$r" add .agents
tl_espera 1 "Antigravity instalado sem .agents/hooks.json" sh "$dir/checa-instancia.sh" "$r"
tl_contem ".agents/hooks.json" "aponta a proteção do Antigravity"
git -C "$r" rm -rq --cached .codex .agents && rm -rf "$r/.codex" "$r/.agents"

sed -i 's/^CMD_VERIFY_STACK="true"$/CMD_VERIFY_STACK="false"/' "$r/agentic/config"
tl_espera 1 "verify vermelho na instância é problema" sh "$dir/checa-instancia.sh" "$r"
tl_contem "VERIFY: FALHOU" "mostra a saída do verify (arquivo temporário via mktemp)"
sed -i 's/^CMD_VERIFY_STACK="false"$/CMD_VERIFY_STACK="true"/' "$r/agentic/config"

git -C "$r" config core.hooksPath .outro
tl_espera 1 "detecta hooksPath errado" sh "$dir/checa-instancia.sh" "$r"
tl_contem "core.hooksPath" "aponta o hooksPath"

tl_fim

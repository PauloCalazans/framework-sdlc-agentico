#!/bin/sh
# Testes do verifica-artefato.sh.
dir=$(cd "$(dirname "$0")" && pwd)
. "$dir/testlib.sh"
blocos="spec design linhas branch n3 contrato separadas vazias tabela mudanca citacoes revisao registro auditoria"
if [ $# -eq 0 ]; then
  saidas=$(mktemp -d); rc=0
  for b in $blocos; do ( sh "$dir/verifica-artefato.Tests.sh" "$b" > "$saidas/$b" 2>&1; echo $? > "$saidas/$b.rc" ) & done
  wait
  for b in $blocos; do
    echo "-- bloco $b"; cat "$saidas/$b"
    [ "$(cat "$saidas/$b.rc" 2>/dev/null)" = 0 ] || rc=1
  done
  rm -rf "$saidas"; exit $rc
fi

S=agentic/projeto/specs/pedidos
M=agentic/projeto/specs/ajuste/tasks/001-ajuste.md

# prepara_spec: spec mínima válida num repositório novo; imprime o caminho.
prepara_spec() {
  r=$(tl_repo)
  mkdir -p "$r/$S/tasks" "$r/src/pedidos"
  cat > "$r/$S/spec.md" <<'EOT'
# Spec: pedidos

**Intent:** agentic/projeto/intent/001-pedidos.md
**Status:** draft

## Regras
| # | Regra | Fonte | Estado |
|---|---|---|---|
| R1 | Pedido nasce aberto | humano:2026-11-15 | confirmada |
| R2 | Pedido tem dono | humano:2026-11-15 | confirmada |

## Critérios de aceite
- CA1 (R1): dado um pedido novo, quando criado, então está aberto
- CA2 (R2): dado um pedido, quando criado, então tem dono

## Questionário de decisão
<!-- Resposta (Gate 1 delegado, D1): a — motivo -->
EOT
  cat > "$r/$S/design.md" <<'EOT'
# Design: pedidos

**Spec:** agentic/projeto/specs/pedidos/spec.md
**Status:** draft

## Decisões
1. Um módulo — **Por quê:** simples — **Verificado por:** por revisão

## Contrato executável
- O que é: criar_pedido
- Como se valida: `true`

## Tasks
| Task | Objetivo | Branch |
|---|---|---|
| tasks/001-criar.md | criar | pedidos/001-criar |

## Itens N3 (aprovação no Gate 1)
<!-- comentário -->
| # | Item | Gatilho | Decisão do humano |
|---|---|---|---|
| N3-1 | contrato público | contrato público | <aprovado em AAAA-MM-DD, ou recusado> |

## Impacto
- `src/pedidos/criar.py:3` ganha a função

## Como isso se prova
- CA1: teste de criação
- CA2: teste de dono

## O que não muda
- nada
EOT
  cat > "$r/$S/tasks/001-criar.md" <<'EOT'
# Task 001: criar

**Spec:** agentic/projeto/specs/pedidos/spec.md
**Status:** pendente
**Branch:** pedidos/001-criar

## Objetivo
criar pedido

## Arquivos
- `src/pedidos/*`

## Interfaces
- Produz: `criar_pedido(dados)`
- Consome: nada

## N3 aprovados no Gate 1
- Nenhum.

## Critérios de pronto
- CA1 (R1): nasce aberto
- CA2 (R2): tem dono
- `sh agentic/mecanismos/scripts/verify.sh` verde
EOT
  printf 'def criar_pedido(dados):\n    pass\n' > "$r/src/pedidos/criar.py"
  printf '%s\n' "$r"
}

# prepara_mudanca: documento enxuto mínimo e válido, na branch ajuste/001-ajuste.
prepara_mudanca() {
  r=$(tl_repo)
  git -C "$r" checkout -q -b ajuste/001-ajuste
  mkdir -p "$r/agentic/projeto/specs/ajuste/tasks" "$r/src"
  cat > "$r/$M" <<'EOT'
# Mudança: ajuste

**Status:** pendente
**Branch:** ajuste/001-ajuste
**Trilha:** enxuta
<!-- autoria -->

## Problema e resultado
algo

## Regras
| # | Regra | Fonte |
|---|---|---|
| R1 | regra | humano:2026-11-15 |

## Critérios de aceite
- CA1 (R1): dado x, quando y, então z

## Arquivos
- `src/ajuste.py`

## Contrato executável
- Não há.

## Itens N3 (aprovação no Gate 1)
| # | Item | Por que é só acréscimo | Decisão do humano |
|---|---|---|---|

## Decisões novas
- Nenhuma.

## Questionário
- Nenhuma.

## Questões em aberto
- Nenhuma.

## Rulings
- Nenhuma.
EOT
  printf '%s\n' "$r"
}

roda() { sh -c "cd '$r' && sh '$dir/verifica-artefato.sh' $*"; }
cfg() { printf '%s\n' "$1" >> "$r/agentic/config"; }
sub() { sed -i "$1" "$r/$2"; }  # sub <expressão sed> <arquivo relativo>
# duas <motivo da 2ª>: design com duas tasks e a coluna; a 1ª fica sem motivo.
duas() {
  r=$(prepara_spec)
  sed 's/001-criar/002-avisar/;s/001: criar/002: avisar/' "$r/$S/tasks/001-criar.md" > "$r/$S/tasks/002-avisar.md"
  sub 's/^| Task | Objetivo | Branch |$/| Task | Objetivo | Branch | Por que é separada |/;s/^|---|---|---|$/|---|---|---|---|/' $S/design.md
  sub "s#^| tasks/001-criar.md .*#| tasks/001-criar.md | criar | pedidos/001-criar | |\n| tasks/002-avisar.md | avisar | pedidos/002-avisar | $1 |#" $S/design.md
}

case $1 in
spec)

r=$(prepara_spec)
tl_espera 0 "spec válida passa" roda spec $S
tl_contem "verifica-artefato: OK (spec" "linha final de sucesso"

r=$(prepara_spec)
sub 's/^| R2 | .*/&\n| R3 | sem CA | humano:2026-11-15 | confirmada |/' $S/spec.md
tl_espera 1 "spec: regra sem CA bloqueia" roda spec $S
tl_contem "R3 sem critério de aceite" "nomeia a regra"

r=$(prepara_spec)
sub 's/^- CA2 (R2).*/&\n- CA9 (R9): dado, quando, então/' $S/spec.md
tl_espera 1 "spec: CA cita regra inexistente" roda spec $S
tl_contem "CA9 cita R9" "nomeia o CA"

r=$(prepara_spec)
sub 's/^| R1 | Pedido nasce aberto | humano:2026-11-15 |/| R1 | Pedido nasce aberto | Q2 |/' $S/spec.md
tl_espera 1 "spec: confirmada com fonte Q<n> bloqueia" roda spec $S
tl_contem "R1 confirmada com fonte Q2" "nomeia a regra"
r=$(prepara_spec)
sub 's/^## Questionário de decisão$/&\n1. Q1: pergunta? (a) (b)\n   Resposta (humano:2026-11-19): a — ok/' $S/spec.md
tl_espera 1 "spec: resposta no Questionário escrita fora de comentário" roda spec $S
tl_contem "corpo do commit do Gate 1" "diz onde a resposta fica"
r=$(prepara_spec)
tl_espera 0 "spec: resposta em comentário não conta" roda spec $S

r=$(prepara_spec)
tl_espera 0 "design válido passa" roda design $S
tl_contem "verifica-artefato: OK (design" "linha final de sucesso"

;;
design)
# checagem 1
r=$(prepara_spec)
sub '/^- CA2 (R2): tem dono$/d' $S/tasks/001-criar.md
tl_espera 1 "design: CA sem task bloqueia" roda design $S
tl_contem "CA2 sem task" "nomeia o CA"
r=$(prepara_spec)
sub '/^- CA2: teste de dono$/d' $S/design.md
tl_espera 1 "design: CA fora de Como isso se prova" roda design $S
tl_contem "CA2 fora de 'Como isso se prova'" "nomeia o CA"

# checagem 2
r=$(prepara_spec)
sub 's|^- `src/pedidos/criar.py:3` ganha a função|&\n- `docs/inexistente.md` muda|' $S/design.md
tl_espera 1 "design: caminho citado inexistente" roda design $S
tl_contem "docs/inexistente.md" "nomeia o caminho"
r=$(prepara_spec)
sub 's|^- `src/pedidos/criar.py:3` ganha a função|&\n- `src/pedidos/novo.py` nasce|' $S/design.md
tl_espera 0 "design: caminho a criar dentro de ## Arquivos passa" roda design $S
r=$(prepara_spec)
sub 's|criar.py:3`|criar.py:12-30`|' $S/design.md
tl_espera 0 "sufixo :12-30 é ignorado na existência" roda design $S

;;
branch)
# checagem 3
r=$(prepara_spec)
sub 's|^\*\*Branch:\*\* .*|**Branch:** feature/criar|' $S/tasks/001-criar.md
tl_espera 1 "design: branch fora do formato <spec>/NNN-" roda design $S
tl_contem "**Branch:**" "nomeia o campo"
r=$(prepara_spec)
cp "$r/$S/tasks/001-criar.md" "$r/$S/tasks/002-outra.md"
tl_espera 1 "design: duas tasks com a mesma branch" roda design $S
r=$(prepara_spec)
git -C "$r" checkout -q -b pedidos/001-x
tl_espera 1 "design: worktree pedidos/001-x e task 001 com outra branch" roda design $S

# checagem 4
r=$(prepara_spec)
sub 's/| <aprovado em AAAA-MM-DD, ou recusado> |/| aprovado em 2026-11-15 |/' $S/design.md
tl_espera 1 "design: Decisão do humano preenchida" roda design $S
tl_contem "Decisão do humano" "nomeia a coluna"
r=$(prepara_spec)
sub 's/^\*\*Status:\*\* draft/**Status:** aprovado/' $S/design.md
tl_espera 1 "design: Status diferente de draft" roda design $S

;;
n3)
# checagem 5
r=$(prepara_spec)
mkdir -p "$r/agentic"; cfg 'CAMINHOS_N3="src/pedidos/*"'
tl_espera 1 "design: arquivo em CAMINHOS_N3 sem item N3 na task" roda design $S
tl_contem "CAMINHOS_N3" "explica a origem"
r=$(prepara_spec)
tl_espera 0 "design: sem CAMINHOS_N3 pula com aviso" roda design $S
tl_contem "aviso: CAMINHOS_N3" "avisa"
r=$(prepara_spec)
mkdir -p "$r/agentic"; cfg 'CAMINHOS_N3="src/pedidos/*"'
sub 's/^- Nenhum\.$/- N3-1 (design): contrato público/' $S/tasks/001-criar.md
tl_espera 0 "design: arquivo em CAMINHOS_N3 com item N3 passa" roda design $S

# checagem 6
r=$(prepara_spec)
printf 'def outra():\n    pass\n' > "$r/src/pedidos/criar.py"
tl_espera 1 "design: símbolo de Produz ausente do contrato" roda design $S
tl_contem "criar_pedido" "nomeia o símbolo"

;;
contrato)
# checagem 7
r=$(prepara_spec)
mkdir -p "$r/agentic"; cfg 'CMD_VALIDA_CONTRATO="echo quebrou; false"'
tl_espera 1 "design: CMD_VALIDA_CONTRATO falha" roda design $S
tl_contem "CMD_VALIDA_CONTRATO" "nomeia o comando"
tl_contem "quebrou" "mostra a saída do comando"
r=$(prepara_spec)
tl_espera 0 "design: sem CMD_VALIDA_CONTRATO pula com aviso" roda design $S
tl_contem "aviso: CMD_VALIDA_CONTRATO" "avisa"
r=$(prepara_spec)
mkdir -p "$r/agentic"; cfg 'CMD_VALIDA_CONTRATO="true"'
tl_espera 0 "design: CMD_VALIDA_CONTRATO verde passa" roda design $S

r=$(prepara_spec)
mkdir -p "$r/agentic"; cfg 'CMD_VALIDA_CONTRATO="ls src/pedidos/*.py >/dev/null"'
tl_espera 0 "design: CMD_VALIDA_CONTRATO com glob roda com globbing" roda design $S
r=$(prepara_spec)
mkdir -p "$r/agentic"; cfg 'CMD_VALIDA_CONTRATO="{{CMD_VALIDA_CONTRATO}}"'
tl_espera 0 "design: placeholder não preenchido conta como vazio" roda design $S
tl_contem "aviso: CMD_VALIDA_CONTRATO" "avisa"

;;
linhas)
# CA citado no meio da linha de outro: o verifica-red.sh só lê o que abre a linha, e o CA ficaria sem teste.
for l in '- CA1 e CA2: nasce aberto e com dono' '- CA1 (R1): nasce aberto (e CA2)'; do
  r=$(prepara_spec)
  sed -i "s/^- CA1 .*/$l/;/^- CA2 /d" "$r/$S/tasks/001-criar.md"
  tl_espera 1 "design: '$l' bloqueia" roda design $S
  tl_contem "CA2 sem linha própria" "'$l': nomeia o CA"
done
r=$(prepara_spec)
sed -i 's/^- CA2 /- [ ] CA2 /' "$r/$S/tasks/001-criar.md"
tl_espera 0 "design: linha com caixa de marcar vale" roda design $S
;;
separadas)
# separação das tasks (docs/specs/2027-01-01-tasks-e-planejamento-design.md, 5.1)
duas 'vai ao ar antes (N1): o aviso já serve sozinho'
tl_espera 0 "design: 2ª task com motivo passa, e a 1ª não precisa dele" roda design $S
;;
vazias)
for m in '' '—' '<motivo>' 'Nenhum' 'tamanho: 2.700 linhas' 'risco a provar: o formato' 'vai ao ar antes: sem a escolha' 'vai ao ar antes (N1): <o porquê>'; do
  duas "$m"
  tl_espera 1 "design: 2ª task com motivo '$m' bloqueia" roda design $S
  tl_contem "002-avisar" "motivo '$m': nomeia a task"
  tl_contem "Por que é separada" "motivo '$m': nomeia a coluna"
done
;;
tabela)
duas ''
sed 's/$/\r/' "$r/$S/design.md" > "$r/$S/d.crlf" && mv "$r/$S/d.crlf" "$r/$S/design.md"
tl_espera 1 "design: motivo vazio com CRLF bloqueia igual" roda design $S
duas 'vai ao ar antes (N1): o formato `a\\|b` muda o desenho'
tl_espera 0 "design: motivo com barra escapada passa" roda design $S
duas 'vai ao ar antes (N1): o aviso'
sub 's/^| tasks\/002-avisar.md .*$//' $S/design.md
tl_espera 1 "design: task fora da tabela bloqueia" roda design $S
tl_contem "002-avisar" "task fora da tabela: nomeia a task"
duas 'vai ao ar antes (N1): o aviso'
sub 's#^| tasks/002-avisar.md #| tasks/1002-avisar.md #' $S/design.md
tl_espera 1 "design: nome que só contém o da task não conta" roda design $S
duas 'x'
sub 's/ Por que é separada |$//;s/^|---|---|---|---|$/|---|---|---|/;s/ x |$//' $S/design.md
tl_espera 0 "design: tabela antiga, sem a coluna, passa" roda design $S
tl_contem "aviso: a tabela de tasks não tem a coluna" "tabela sem a coluna: avisa"
r=$(prepara_spec)
tl_espera 0 "design: uma task só não pede motivo" roda design $S
tl_nao_contem "Por que é separada" "uma task só: nem avisa"

;;
mudanca)
# modo mudanca
r=$(prepara_mudanca)
tl_espera 0 "mudança válida passa" roda mudanca $M
tl_contem "verifica-artefato: OK (mudanca" "linha final de sucesso"
r=$(prepara_mudanca)
sub 's|^\*\*Branch:\*\* .*|**Branch:** outra/001-x|' $M
tl_espera 1 "mudança: Branch diferente da branch atual" roda mudanca $M
r=$(prepara_mudanca)
sub '/^## Rulings/,$ s/^- Nenhuma\./- R-1 (design): algo — por quê: x — descartado: y/' $M
tl_espera 1 "mudança: Rulings não vazia antes do Gate 1" roda mudanca $M
r=$(prepara_mudanca)
sub 's/^## Questionário$/&\n1. Q1: pergunta? opções (a) (b)\n   Resposta (humano:2026-11-15): a — ok/' $M
tl_espera 1 "mudança: resposta no Questionário escrita fora de comentário" roda mudanca $M
tl_contem "corpo do commit do Gate 1" "diz onde a resposta fica"
r=$(prepara_mudanca)
sub 's|`src/ajuste.py`|`src/api/novo.py`|' $M
mkdir -p "$r/agentic"; cfg 'CAMINHOS_N3="src/api/*"'
tl_espera 1 "mudança: arquivo em CAMINHOS_N3 com tabela N3 sem linha" roda mudanca $M
tl_contem "CAMINHOS_N3" "explica a origem"
r=$(prepara_mudanca)
sub 's/^- CA1 (R1).*/&\n- CA2 (R7): dado, quando, então/' $M
tl_espera 1 "mudança: CA cita regra inexistente" roda mudanca $M

r=$(prepara_mudanca)
sub 's|^## Contrato executável|## Impacto\n- `docs/inexistente.md` muda\n\n&|' $M
tl_espera 1 "mudança: Impacto cita caminho inexistente fora de Arquivos" roda mudanca $M
tl_contem "docs/inexistente.md" "nomeia o caminho"
r=$(prepara_mudanca)
sub 's|^## Contrato executável|## Impacto\n- `src/ajuste.py:4-9` muda\n\n&|' $M
tl_espera 0 "mudança: Impacto cita caminho dentro de Arquivos passa" roda mudanca $M

;;
citacoes)
# citações com ::teste, #âncora, rota e {chave} não são caminhos do repositório
r=$(prepara_mudanca)
mkdir -p "$r/tests"; : > "$r/tests/test_criar.py"
sub 's|^## Contrato executável|## Impacto\n- `tests/test_criar.py::test_aberto` e `src/ajuste.py#L4` mudam; rota `/api/pedidos/{id}` e `src/{a,b}/x.py` são só texto\n\n\&|' $M
tl_espera 0 "mudança: ::teste, #âncora, rota e {chave} em Impacto não são caminhos faltando" roda mudanca $M
r=$(prepara_mudanca)
sub 's|^## Contrato executável|## Impacto\n- `tests/test_nao_existe.py::test_x` muda\n\n\&|' $M
tl_espera 1 "mudança: ::teste de arquivo inexistente continua bloqueando" roda mudanca $M
tl_contem "tests/test_nao_existe.py" "nomeia o arquivo sem o ::teste"

# mudança montada com Questões/Rulings do texto REAL do template passa a verificação 4
r=$(prepara_mudanca)
sed '/^## Questões em aberto/,$d' "$r/$M" > "$r/novo.md"
sed -n '/^## Questões em aberto/,$p' "$dir/../../core/templates/mudanca.md" >> "$r/novo.md"
mv "$r/novo.md" "$r/$M"
tl_espera 0 "mudança com Questões/Rulings do template real passa" roda mudanca $M
# cópia antiga do template: linha só de <placeholders> conta como vazia
r=$(prepara_mudanca)
sub '/^## Rulings/,$ s/^- Nenhuma\./- R-1 (<fase>): <o quê> — por quê: <…> — descartado: <alternativa>/' $M
tl_espera 0 "mudança: linha só de <placeholders> em Rulings conta como vazia" roda mudanca $M
;;
revisao)
# Review Focus 1–3
r=$(prepara_spec)
for f in spec.md design.md tasks/001-criar.md; do sed 's/$/\r/' "$r/$S/$f" > "$r/$S/$f.crlf" && mv "$r/$S/$f.crlf" "$r/$S/$f"; done
tl_espera 0 "artefatos com CRLF passam igual" roda design $S
r=$(prepara_spec)
sub 's|^## O que não muda|<!-- CA7 (R7) `docs/x/y.md` -->\n<!--\nCA8 (R8) `docs/z/w.md`\n-->\n&|' $S/design.md
tl_espera 0 "comentários do template não contam" roda design $S
r=$(prepara_spec)
tl_espera 2 "modo desconhecido é erro de uso" roda outro x
r=$(prepara_spec)
sub 's/^- CA2 (R2).*/&\n- CA9 (R9): dado, quando, então/' $S/spec.md
sub 's/^| R2 | .*/&\n| R3 | sem CA | humano:2026-11-15 | confirmada |/' $S/spec.md
tl_espera 1 "acumula as falhas antes de sair" roda spec $S
tl_contem "BLOQUEADO (2 falha(s))" "conta as falhas"

;;
registro)
# Artefato já registrado no Gate 1 (#46, item 4): o script sai 0 dizendo que não verificou.
r=$(prepara_spec); sub 's/^\*\*Status:\*\* draft/**Status:** aprovado/' $S/spec.md
tl_espera 1 "spec aprovada sem registro do Gate 1 segue bloqueando" roda spec $S
git -C "$r" add -A; git -C "$r" commit -q -m "docs(spec): pedidos aprovada (Gate 1)"
tl_espera 0 "spec registrada no Gate 1 não é verificada" roda spec $S
tl_contem "não verificado" "registrada: diz que não verificou"
tl_contem "docs(spec): pedidos aprovada (Gate 1)" "registrada: cita o registro"
tl_espera 0 "design de spec registrada no Gate 1 não é verificado" roda design $S
r=$(prepara_spec); git -C "$r" add -A; git -C "$r" commit -q -m "docs(spec): pedidos aprovada (Gate 1 delegado)"
sub 's/^\*\*Status:\*\* draft/**Status:** aprovado/' $S/design.md
tl_espera 0 "registro do Gate 1 delegado também vale" roda design $S
r=$(prepara_spec); sub 's/^\*\*Status:\*\* draft/**Status:** aprovado/' $S/spec.md
git -C "$r" add -A; git -C "$r" commit -q -m "docs(spec): pedidos-v2 aprovada (Gate 1)"
tl_espera 1 "registro de spec com nome prefixo (pedidos-v2) não vale para pedidos" roda spec $S
r=$(prepara_spec); sub 's/^\*\*Status:\*\* draft/**Status:** aprovado/' $S/spec.md
git -C "$r" add -A; git -C "$r" commit -q -m "docs: cita docs(spec): pedidos aprovada (Gate 1)"
tl_espera 1 "registro só citado no assunto não vale" roda spec $S
r=$(prepara_mudanca); sub 's/^\*\*Status:\*\* pendente/**Status:** aprovado/' $M
git -C "$r" add -A; git -C "$r" commit -q -m "docs(mudanca): ajuste aprovada (Gate 1)"
tl_espera 0 "mudança registrada no Gate 1 não é verificada" roda mudanca $M
tl_contem "não verificado" "mudança registrada: diz que não verificou"

;;
auditoria)
# Auditoria (média): URL e tipo MIME entre crases não são caminho do repositório.
r=$(prepara_spec)
sub 's|^## Impacto$|&\n- Resposta em `application/json` e `application/vnd.api+json`; doc em `https://exemplo.invalid/a/b`.|' $S/design.md
tl_espera 0 "design: URL e tipo MIME não são caminho" roda design $S
r=$(prepara_spec)
sub 's|^## Impacto$|&\n- Ícone em `image/logo.png`.|' $S/design.md
tl_espera 0 "design: a linha nova está no Impacto" grep -q 'image/logo.png' "$r/$S/design.md"
tl_espera 1 "design: caminho com cara de MIME e extensão de arquivo continua conferido" roda design $S
tl_contem "image/logo.png" "design: nomeia o caminho"

# Auditoria (média): spec sem regra e regra confirmada sem Fonte bloqueiam.
r=$(prepara_spec)
sub '/^| R[12] |/d' $S/spec.md; sub 's/^- CA[12] (R[12]).*//' $S/spec.md
tl_espera 1 "spec: zero regras bloqueia" roda spec $S
tl_contem "nenhuma regra" "spec sem regra: explica"
r=$(prepara_spec)
sub 's/^| R2 | Pedido tem dono | humano:2026-11-15 | confirmada |/| R2 | Pedido tem dono |  | confirmada |/' $S/spec.md
tl_espera 1 "spec: regra confirmada sem Fonte bloqueia" roda spec $S
tl_contem "R2 confirmada sem Fonte" "spec: nomeia a regra sem Fonte"
r=$(prepara_mudanca)
sub 's/^| R1 | regra | humano:2026-11-15 |/| R1 | regra |  |/' $M
tl_espera 1 "mudança: regra sem Fonte bloqueia" roda mudanca $M
tl_contem "R1 sem Fonte" "mudança: nomeia a regra sem Fonte"

;;
*) echo "bloco desconhecido: $1"; exit 2 ;;
esac
tl_fim

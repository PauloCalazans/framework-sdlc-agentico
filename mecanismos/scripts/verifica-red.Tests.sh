#!/bin/sh
# Testes do verifica-red.sh com um projeto mínimo em sh (independe de stack).
dir=$(cd "$(dirname "$0")" && pwd)
. "$dir/testlib.sh"

prepara() {
  r=$(tl_repo)
  mkdir -p "$r/agentic/.estado" "$r/src" "$r/tests"
  cat > "$r/agentic/config" <<'EOT'
CMD_TESTE="sh tests/run.sh"
DIRS_TESTE="tests/"
MARCADOR_ASSERCAO="assert_igual"
EOT
  echo 'soma() { echo 0; }' > "$r/src/soma.sh"
  [ -z "${1:-}" ] || printf 'assert_igual\n' > "$r/$1" # prepara [arquivo-na-base]: um teste que já existia
  git -C "$r" add -A; git -C "$r" commit -q -m "base"
  git -C "$r" checkout -q -b feat/soma
  printf '%s\n' "$r"
}
teste_red() {
  cat > "$1/tests/run.sh" <<'EOT'
. ./src/soma.sh
assert_igual() { [ "$1" = "$2" ] || { echo "esperado $2, obtido $1"; exit 1; }; }
assert_igual "$(soma 2 3)" 5
EOT
}

# Caso feliz: RED falha, GREEN passa.
r=$(prepara); teste_red "$r"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"
echo 'soma() { echo $(($1 + $2)); }' > "$r/src/soma.sh"
git -C "$r" add -A; git -C "$r" commit -q -m "feat(green): soma"
tl_espera 0 "aceita RED que falhava e GREEN que mantém asserções" sh -c "cd '$r' && sh '$dir/verifica-red.sh'"

# RED que já passava não é evidência.
r=$(prepara)
echo 'soma() { echo $(($1 + $2)); }' > "$r/src/soma.sh"
git -C "$r" add -A; git -C "$r" commit -q -m "feat: soma antes do teste"
teste_red "$r"; git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"
tl_espera 1 "rejeita RED cujos testes passavam" sh -c "cd '$r' && sh '$dir/verifica-red.sh'"
tl_contem "PASSAVAM" "explica que o RED não falhava"
tl_contem "classe base ou apoio, sem caso próprio, vai num commit test: antes do test(red):" "RED que passa: diz para onde vai a classe base"

# RED tocando produção.
r=$(prepara); teste_red "$r"; echo '# mexi' >> "$r/src/soma.sh"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"
tl_espera 1 "rejeita RED que toca fora dos diretórios de teste" sh -c "cd '$r' && sh '$dir/verifica-red.sh'"
tl_contem "src/soma.sh" "aponta o arquivo de produção"

# RED que atualiza o documento da task (docs/) e o intent: documentação não é produção.
r=$(prepara); teste_red "$r"
mkdir -p "$r/agentic/projeto/specs/x/tasks" "$r/agentic/projeto/intent"
echo '- [x] RED' > "$r/agentic/projeto/specs/x/tasks/001-x.md"
echo 'intenção' > "$r/agentic/projeto/intent/001-x.md"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma + atualiza task"
echo 'soma() { echo $(($1 + $2)); }' > "$r/src/soma.sh"
git -C "$r" add -A; git -C "$r" commit -q -m "feat(green): soma"
tl_espera 0 "aceita RED que também atualiza agentic/projeto/specs/x/tasks/001-x.md e agentic/projeto/intent/" sh -c "cd '$r' && sh '$dir/verifica-red.sh'"

# Isenção é só para docs/ e agentic/projeto/: produção fora de DIRS_TESTE segue bloqueada mesmo com doc junto.
r=$(prepara); teste_red "$r"
mkdir -p "$r/agentic/projeto/specs/x/tasks"; echo '- [x] RED' > "$r/agentic/projeto/specs/x/tasks/001-x.md"
echo 'module.exports = 1' > "$r/src/x.js"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"
tl_espera 1 "rejeita RED que toca src/x.js mesmo junto com doc da task" sh -c "cd '$r' && sh '$dir/verifica-red.sh'"
tl_contem "src/x.js" "aponta src/x.js"

# Nome parecido com docs/ não é isento (casamento por prefixo de diretório).
r=$(prepara); teste_red "$r"
mkdir -p "$r/docsx"; echo 'x' > "$r/docsx/a.md"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"
tl_espera 1 "rejeita RED que toca docsx/ (não é docs/)" sh -c "cd '$r' && sh '$dir/verifica-red.sh'"

# GREEN que remove asserção.
r=$(prepara); teste_red "$r"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"
printf '. ./src/soma.sh\n' > "$r/tests/run.sh"
git -C "$r" add -A; git -C "$r" commit -q -m "feat(green): removi o teste"
tl_espera 1 "rejeita quando asserções diminuem depois do RED" sh -c "cd '$r' && sh '$dir/verifica-red.sh'"

# Sem commit RED.
r=$(prepara)
tl_espera 0 "sem commit RED não falha" sh -c "cd '$r' && sh '$dir/verifica-red.sh'"
tl_contem "nenhum commit test(red):" "informa ausência de RED"

# Base explícita inválida: falha fechada.
r=$(prepara)
tl_espera 1 "base explícita inválida sai 1" sh -c "cd '$r' && sh '$dir/verifica-red.sh' naoexiste"
tl_contem "base inválida" "informa base inválida"

# Nomes de arquivo com acento e espaço no RED: lidos por linha e sem aspas do quotepath.
r=$(prepara); teste_red "$r"
echo 'dado' > "$r/tests/cenário de preço.txt"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma com acento"
echo 'soma() { echo $(($1 + $2)); }' > "$r/src/soma.sh"
git -C "$r" add -A; git -C "$r" commit -q -m "feat(green): soma"
tl_espera 0 "aceita RED com arquivo de teste com acento e espaço" sh -c "cd '$r' && sh '$dir/verifica-red.sh'"

# CMD_TESTE inexistente (127) ou não executável (126) não é evidência de RED.
r=$(prepara); teste_red "$r"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"
echo 'CMD_TESTE="comando-que-nao-existe-xyz"' >> "$r/agentic/config"
tl_espera 1 "CMD_TESTE inexistente bloqueia" sh -c "cd '$r' && sh '$dir/verifica-red.sh'"
tl_contem "comando de teste não encontrado" "explica o comando ausente"

r=$(prepara); teste_red "$r"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"
echo 'CMD_TESTE="./tests"' >> "$r/agentic/config" # diretório: exit 126 em qualquer plataforma
tl_espera 1 "CMD_TESTE não executável (126) bloqueia" sh -c "cd '$r' && sh '$dir/verifica-red.sh'"
tl_contem "nada foi provado no RED" "126: diz que nada foi provado (#46)"
tl_nao_contem "não encontrado" "126: não diz que o comando não foi encontrado"

# Contagem de asserções fail-closed.
r=$(prepara); teste_red "$r"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"
echo 'MARCADOR_ASSERCAO="assert_igual("' >> "$r/agentic/config"
tl_espera 1 "git grep com erro (regex inválida) bloqueia" sh -c "cd '$r' && sh '$dir/verifica-red.sh'"
tl_contem "asserções" "explica a falha na contagem"

r=$(prepara); teste_red "$r"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"
echo 'MARCADOR_ASSERCAO=""' >> "$r/agentic/config"
tl_espera 1 "MARCADOR_ASSERCAO vazio com RED bloqueia" sh -c "cd '$r' && sh '$dir/verifica-red.sh'"
tl_contem "MARCADOR_ASSERCAO" "aponta o marcador vazio"

r=$(prepara); teste_red "$r"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"
echo 'DIRS_TESTE=""' >> "$r/agentic/config"
tl_espera 1 "DIRS_TESTE vazio com RED bloqueia" sh -c "cd '$r' && sh '$dir/verifica-red.sh'"
tl_contem "DIRS_TESTE" "aponta DIRS_TESTE vazio"

# --- Prova por arquivo (CMD_TESTE_ARQUIVO) e comparação de asserções por arquivo.
# prepara_multi: projeto com suíte que roda tests/t_*.sh e um teste antigo (tests/t_velho.sh, 2 asserções)
# que já passa na base.
prepara_multi() {
  r=$(prepara)
  cat > "$r/tests/run.sh" <<'EOS'
for t in tests/t_*.sh; do sh "$t" || exit 1; done
EOS
  echo 'dobro() { echo $(($1 * 2)); }' > "$r/src/dobro.sh"
  escreve_teste "$r" t_velho dobro "2 4" "3 6"
  git -C "$r" add -A; git -C "$r" commit -q -m "chore: teste antigo"
  printf '%s\n' "$r"
}
# escreve_teste <repo> <nome> <funcao> "<arg> <esperado>"...: grava tests/<nome>.sh com uma asserção por par.
escreve_teste() {
  et_r=$1; et_n=$2; et_f=$3; shift 3
  {
    echo ". ./src/$et_f.sh"
    echo 'assert_igual() { [ "$1" = "$2" ] || { echo "esperado $2, obtido $1"; exit 1; }; }'
    for et_p in "$@"; do
      set -- $et_p
      echo "assert_igual \"\$($et_f $1)\" $2"
    done
  } > "$et_r/tests/$et_n.sh"
}
# teste_soma <repo> [2]: grava tests/t_soma.sh com 1 asserção (ou 2); a definição de assert_igual também casa o marcador.
teste_soma() {
  { echo '. ./src/soma.sh'
    echo 'assert_igual() { [ "$1" = "$2" ] || { echo "esperado $2, obtido $1"; exit 1; }; }'
    echo 'assert_igual "$(soma 2 3)" 5'
    [ -n "$2" ] && echo 'assert_igual "$(soma 1 1)" 2'
  } > "$1/tests/t_soma.sh"
}
green_soma() {
  echo 'soma() { echo $(($1 + $2)); }' > "$1/src/soma.sh"
  git -C "$1" add -A; git -C "$1" commit -q -m "feat(green): soma"
}
modo_arquivo() { config_extra "$1" 'CMD_TESTE_ARQUIVO="sh {}"'; }
config_extra() { echo "$2" >> "$1/agentic/config"; git -C "$1" add -A; git -C "$1" commit -q -m "chore: config"; }

# (a) Prova por arquivo.
r=$(prepara_multi); modo_arquivo "$r"; teste_soma "$r"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"; green_soma "$r"
tl_espera 0 "por arquivo: aceita RED cujo arquivo de teste falhava" sh -c "cd '$r' && sh '$dir/verifica-red.sh'"
tl_contem "falhava (tests/t_soma.sh)" "por arquivo: roda o arquivo tocado pelo RED"

r=$(prepara_multi); modo_arquivo "$r"; teste_soma "$r"
escreve_teste "$r" t_dobro dobro "5 10" # arquivo novo no RED que já passa: não é evidência
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma e dobro"; green_soma "$r"
tl_espera 1 "por arquivo: rejeita RED em que um dos arquivos já passava (a suíte inteira falharia)" sh -c "cd '$r' && sh '$dir/verifica-red.sh'"
tl_contem "PASSAVAM no RED" "por arquivo: explica que o arquivo passava"
tl_contem "tests/t_dobro.sh" "por arquivo: aponta o arquivo que passava"

r=$(prepara_multi); modo_arquivo "$r"
echo 'dado' > "$r/tests/fixture.txt"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): só fixture"
tl_espera 1 "por arquivo: rejeita RED sem nenhum arquivo de teste com asserção" sh -c "cd '$r' && sh '$dir/verifica-red.sh'"
tl_contem "nenhum arquivo de teste com asserção" "por arquivo: explica a ausência de arquivo de teste"

r=$(prepara_multi); config_extra "$r" 'CMD_TESTE_ARQUIVO="comando-que-nao-existe-xyz {}"'; teste_soma "$r"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"
tl_espera 1 "por arquivo: CMD_TESTE_ARQUIVO inexistente bloqueia" sh -c "cd '$r' && sh '$dir/verifica-red.sh'"
tl_contem "comando de teste não encontrado" "por arquivo: explica o comando ausente (127)"

r=$(prepara_multi); modo_arquivo "$r"; teste_soma "$r"
mv "$r/tests/t_soma.sh" "$r/tests/t_it's soma.sh"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"; green_soma "$r"
tl_espera 0 "por arquivo: caminho com espaço e aspas simples é passado intacto" sh -c "cd '$r' && sh '$dir/verifica-red.sh'"

r=$(prepara_multi); teste_soma "$r"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"; green_soma "$r"
tl_espera 0 "sem CMD_TESTE_ARQUIVO: RED provado pela suíte inteira" sh -c "cd '$r' && sh '$dir/verifica-red.sh'"
tl_contem "degradado: CMD_TESTE_ARQUIVO não configurado" "sem CMD_TESTE_ARQUIVO: avisa o modo degradado"

# (b) Asserções por arquivo.
r=$(prepara_multi); teste_soma "$r" 2
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"; green_soma "$r"
teste_soma "$r"; git -C "$r" add -A; git -C "$r" commit -q -m "refactor: tirei uma asserção do RED"
tl_espera 1 "asserção removida no arquivo do RED bloqueia" sh -c "cd '$r' && sh '$dir/verifica-red.sh'"
tl_contem "em tests/t_soma.sh: 3 -> 2" "aponta o arquivo e a contagem"

r=$(prepara_multi); teste_soma "$r" 2
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"; green_soma "$r"
teste_soma "$r"; escreve_teste "$r" t_velho dobro "2 4" "3 6" "4 8" # soma total igual
git -C "$r" add -A; git -C "$r" commit -q -m "refactor: movi asserção"
tl_espera 1 "asserção removida do arquivo do RED e somada noutro (total igual) bloqueia" sh -c "cd '$r' && sh '$dir/verifica-red.sh'"

r=$(prepara_multi); teste_soma "$r"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"; green_soma "$r"
escreve_teste "$r" t_velho dobro "2 4"
git -C "$r" add -A; git -C "$r" commit -q -m "refactor: enxuga teste antigo"
tl_espera 0 "refactor que reduz asserções em arquivo NÃO tocado pelo RED não bloqueia" sh -c "cd '$r' && sh '$dir/verifica-red.sh'"

r=$(prepara_multi); teste_soma "$r"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"; green_soma "$r"
git -C "$r" rm -q tests/t_soma.sh; git -C "$r" commit -q -m "refactor: apaguei o teste"
tl_espera 1 "arquivo de teste do RED removido em HEAD bloqueia (cai para zero)" sh -c "cd '$r' && sh '$dir/verifica-red.sh'"
tl_contem "2 -> 0" "aponta a queda para zero"

# --- (c) Remoção autorizada por trailer "Assercoes-removidas: <arquivo> <n> [em <sha>] (<ref>)".
# grava_t <repo> <arquivo> "<chamada>|<esperado>"...: teste que carrega src/*.sh, com uma asserção por par
# (a definição de assert_igual também casa o marcador: contagem = pares + 1).
grava_t() {
  gt_r=$1; gt_f=$2; shift 2
  {
    echo 'for s in ./src/*.sh; do . "$s"; done'
    echo 'assert_igual() { [ "$1" = "$2" ] || { echo "esperado $2, obtido $1"; exit 1; }; }'
    for gt_p in "$@"; do echo "assert_igual \"\$(${gt_p%|*})\" ${gt_p#*|}"; done
  } > "$gt_r/tests/$gt_f"
}
# ruling <repo> <ref>: registra a referência no documento da task, num commit docs(task).
ruling() {
  mkdir -p "$1/agentic/projeto/specs/x/tasks"
  echo "- $2 (execução): o comportamento sai — por quê: decisão do dono" >> "$1/agentic/projeto/specs/x/tasks/001-x.md"
  git -C "$1" add -A; git -C "$1" commit -q -m "docs(task): $2"
}
# commita <repo> <assunto> [trailer...]: commit de tudo, com cada trailer numa linha do último parágrafo.
commita() {
  cm_r=$1; cm_s=$2; shift 2
  git -C "$cm_r" add -A
  if [ $# -gt 0 ]; then
    git -C "$cm_r" commit -q --allow-empty -m "$cm_s" -m "$(printf '%s\n' "$@")"
  else
    git -C "$cm_r" commit -q --allow-empty -m "$cm_s"
  fi
}
# prepara_rem <repo>: RED com 3 asserções em tests/t_soma.sh (contagem 4) e GREEN.
prepara_rem() {
  r=$(prepara_multi)
  grava_t "$r" t_soma.sh "soma 2 3|5" "soma 1 1|2" "soma 0 4|4"
  commita "$r" "test(red): soma"; green_soma "$r"
  printf '%s\n' "$r"
}
vr() { sh -c "cd '$1' && sh '$dir/verifica-red.sh'"; }

r=$(prepara_rem); ruling "$r" R-1
grava_t "$r" t_soma.sh "soma 2 3|5" "soma 1 1|2"
commita "$r" "test: soma sem o caso 0+4 (R-1)" "Assercoes-removidas: tests/t_soma.sh 1 (R-1)"
tl_espera 0 "remoção: trailer igual ao removido, com Ruling registrada antes, passa" vr "$r"
tl_contem "tests/t_soma.sh: 4 -> 3 desde o RED" "remoção: informa a queda aceita"
tl_contem "1 removidas autorizadas por trailer" "remoção: informa o total autorizado"

r=$(prepara_rem); ruling "$r" R-1
grava_t "$r" t_soma.sh "soma 2 3|5"
commita "$r" "test: soma enxuta (R-1)" "Assercoes-removidas: tests/t_soma.sh 1 (R-1)"
tl_espera 1 "remoção: trailer que declara menos que o removido bloqueia" vr "$r"
tl_contem "4 -> 2 (removidas autorizadas: 1)" "remoção: mostra o total autorizado"

r=$(prepara_rem); ruling "$r" R-1
grava_t "$r" t_soma.sh "soma 2 3|5" "soma 1 1|2"
commita "$r" "test: soma sem o caso 0+4 (R-1)" "Assercoes-removidas: tests/t_soma.sh 5 (R-1)"
grava_t "$r" t_soma.sh "soma 2 3|5"
commita "$r" "refactor: tirei mais uma"
tl_espera 1 "remoção: trailer acima da queda do commit não dá folga para remoção posterior" vr "$r"
tl_contem "4 -> 2 (removidas autorizadas: 1)" "remoção: o crédito é limitado à queda do commit"

r=$(prepara_rem); ruling "$r" R-1
grava_t "$r" t_soma.sh "soma 2 3|5" "soma 1 1|2"
commita "$r" "test: soma sem o caso 0+4" "Assercoes-removidas: tests/t_soma.sh 1 (porque sim)"
tl_espera 1 "remoção: trailer sem referência R-n, D<n> ou Emenda n não conta" vr "$r"

r=$(prepara_rem); ruling "$r" R-1
grava_t "$r" t_soma.sh "soma 2 3|5" "soma 1 1|2"
commita "$r" "test: soma sem o caso 0+4 (R-9)" "Assercoes-removidas: tests/t_soma.sh 1 (R-9)"
tl_espera 1 "remoção: referência que não está registrada nos documentos não conta" vr "$r"
tl_contem "R-9" "remoção: aponta a referência sem registro"

# D:<slug>: a decisão é um arquivo agentic/projeto/decisoes/<slug>.md, registrado antes da remoção.
r=$(prepara_rem)
mkdir -p "$r/agentic/projeto/decisoes"; printf '# Remove x\n\n**Status:** vigente\n' > "$r/agentic/projeto/decisoes/remove-x.md"
commita "$r" "docs(decisao): remove-x"
grava_t "$r" t_soma.sh "soma 2 3|5" "soma 1 1|2"
commita "$r" "test: soma sem o caso 0+4 (D:remove-x)" "Assercoes-removidas: tests/t_soma.sh 1 (D:remove-x)"
tl_espera 0 "remoção: trailer com D:<slug> registrado antes da remoção dá crédito" vr "$r"
tl_contem "1 removidas autorizadas por trailer" "remoção: D:<slug> informa o total autorizado"

r=$(prepara_rem)
grava_t "$r" t_soma.sh "soma 2 3|5" "soma 1 1|2"
commita "$r" "test: soma sem o caso 0+4 (D:remove-x)" "Assercoes-removidas: tests/t_soma.sh 1 (D:remove-x)"
tl_espera 1 "remoção: trailer com D:<slug> sem arquivo é ignorado" vr "$r"
tl_contem "D:remove-x não foi registrada sob agentic/projeto/ antes da remoção" "remoção: aponta o D:<slug> sem registro"

r=$(prepara_rem)
grava_t "$r" t_soma.sh "soma 2 3|5" "soma 1 1|2"
commita "$r" "test: soma sem o caso 0+4 (D:Remove_X)" "Assercoes-removidas: tests/t_soma.sh 1 (D:Remove_X)"
tl_espera 1 "remoção: D: com slug inválido é ignorado" vr "$r"
tl_contem "referência não é R-n, D<n>, D:<slug> nem Emenda n" "remoção: slug inválido tem mensagem própria"

r=$(prepara_rem); ruling "$r" R-12
grava_t "$r" t_soma.sh "soma 2 3|5" "soma 1 1|2"
commita "$r" "test: soma sem o caso 0+4 (R-1)" "Assercoes-removidas: tests/t_soma.sh 1 (R-1)"
tl_espera 1 "remoção: R-1 não casa com R-12 registrada" vr "$r"

r=$(prepara_rem)
grava_t "$r" t_soma.sh "soma 2 3|5" "soma 1 1|2"
commita "$r" "test: soma sem o caso 0+4 (R-1)" "Assercoes-removidas: tests/t_soma.sh 1 (R-1)"
ruling "$r" R-1
tl_espera 1 "remoção: Ruling registrada só depois da remoção não conta" vr "$r"

r=$(prepara_rem); ruling "$r" R-1
grava_t "$r" t_soma.sh "soma 2 3|5" "soma 1 1|2"
commita "$r" "test: soma sem o caso 0+4 (R-1)" "Assercoes-removidas: tests/t_velho.sh 1 (R-1)"
tl_espera 1 "remoção: trailer de outro arquivo não conta para este" vr "$r"

r=$(prepara_multi); ruling "$r" R-1
commita "$r" "chore: declaração antecipada" "Assercoes-removidas: tests/t_soma.sh 1 (R-1)"
grava_t "$r" t_soma.sh "soma 2 3|5" "soma 1 1|2" "soma 0 4|4"
commita "$r" "test(red): soma"; green_soma "$r"
grava_t "$r" t_soma.sh "soma 2 3|5" "soma 1 1|2"
commita "$r" "test: soma sem o caso 0+4"
tl_espera 1 "remoção: trailer num commit anterior ao RED não conta" vr "$r"

# Commit vazio posterior apontando o commit da remoção ("em <sha>"): a história não é reescrita.
r=$(prepara_rem); ruling "$r" "Emenda 2"
grava_t "$r" t_soma.sh "soma 2 3|5" "soma 1 1|2"
commita "$r" "test: soma segue a Emenda 2"; x=$(git -C "$r" rev-parse --short HEAD)
commita "$r" "chore: declara remoções" "Assercoes-removidas: tests/t_soma.sh 1 em $x (Emenda 2)"
tl_espera 0 "remoção: commit vazio com 'em <sha>' autoriza a remoção daquele commit" vr "$r"
tl_contem "1 removidas autorizadas por trailer" "remoção: em <sha> informa o total autorizado"

r=$(prepara_rem); ruling "$r" R-1
grava_t "$r" t_soma.sh "soma 2 3|5" "soma 1 1|2"
commita "$r" "test: soma sem o caso 0+4"
commita "$r" "chore: declara remoções" "Assercoes-removidas: tests/t_soma.sh 1 em deadbeef (R-1)"
tl_espera 1 "remoção: 'em <sha>' inexistente não conta" vr "$r"

r=$(prepara_rem); ruling "$r" R-1
grava_t "$r" t_soma.sh "soma 2 3|5" "soma 1 1|2"
commita "$r" "test: soma sem o caso 0+4 (R-1)" "Assercoes-removidas: tests/t_soma.sh 1 (R-1)"
x=$(git -C "$r" rev-parse --short HEAD)
commita "$r" "chore: repete a declaração" "Assercoes-removidas: tests/t_soma.sh 1 em $x (R-1)"
grava_t "$r" t_soma.sh "soma 2 3|5"
commita "$r" "refactor: tirei mais uma"
tl_espera 1 "remoção: duas declarações do mesmo commit somam no máximo a queda dele" vr "$r"

# RED posterior à remoção não recebe o crédito, mesmo com o commit vazio no fim da branch.
r=$(prepara_rem); ruling "$r" "Emenda 2"
grava_t "$r" t_soma.sh "soma 2 3|5" "soma 1 1|2"
commita "$r" "test: soma segue a Emenda 2"; x=$(git -C "$r" rev-parse --short HEAD)
grava_t "$r" t_soma.sh "soma 2 3|5" "soma 1 1|2" "triplo 2|6" "triplo 3|9"
commita "$r" "test(red): triplo"
echo 'triplo() { echo $(($1 * 3)); }' > "$r/src/triplo.sh"; commita "$r" "feat(green): triplo"
grava_t "$r" t_soma.sh "soma 2 3|5" "soma 1 1|2" "triplo 2|6"
commita "$r" "refactor: tirei um caso do triplo"
commita "$r" "chore: declara remoções" "Assercoes-removidas: tests/t_soma.sh 1 em $x (Emenda 2)"
tl_espera 1 "remoção: RED posterior ao commit da remoção não recebe o crédito" vr "$r"
tl_contem "tests/t_soma.sh: 5 -> 4" "remoção: aponta a queda do RED posterior"

# Caminho com espaço: o trailer é lido de trás para frente.
r=$(prepara_multi)
grava_t "$r" "t_soma x.sh" "soma 2 3|5" "soma 1 1|2"
commita "$r" "test(red): soma"; green_soma "$r"; ruling "$r" R-1
grava_t "$r" "t_soma x.sh" "soma 2 3|5"
commita "$r" "test: soma sem o caso 1+1 (R-1)" "Assercoes-removidas: tests/t_soma x.sh 1 (R-1)"
tl_espera 0 "remoção: caminho com espaço no trailer" vr "$r"

# Branch empilhada: o RED da base (que passa no HEAD da base) não é cobrado da task empilhada, que não o fez.
r=$(prepara)
echo 'soma() { echo $(($1 + $2)); }' > "$r/src/soma.sh"
git -C "$r" add -A; git -C "$r" commit -q -m "feat: soma antes do teste"
teste_red "$r"; git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"
git -C "$r" branch -q pedidos/001
mkdir -p "$r/agentic/projeto/specs/pedidos/tasks"
printf '# T2
**Status:** em-andamento
**Branch:** feat/soma
**Base:** pedidos/001

## Arquivos
- src/*
' > "$r/agentic/projeto/specs/pedidos/tasks/002-t.md"
git -C "$r" add -A; git -C "$r" commit -q -m "task 2"
tl_espera 0 "avulso em branch empilhada não prova o RED da base" env -u AGENTIC_BASE sh -c "cd '$r' && sh '$dir/verifica-red.sh'"
tl_contem "nenhum commit test(red):" "avulso empilhado: só os REDs da própria task"


# --- Cache da prova de RED (por SHA + assinatura) ---
vrc() { sh -c "cd '$1' && sh '$dir/verifica-red.sh'" </dev/null; }
conta() { [ "$(wc -l < "$cont")" -eq "$1" ]; }
prepara_cache() {
  r=$(prepara)
  cont=$(mktemp)
  : > "$cont"
  printf 'CMD_TESTE_ARQUIVO="echo x >> '"'%s'"'; sh {}"\n' "$cont" >> "$r/agentic/config"
  git -C "$r" add -A; git -C "$r" commit -q -m "config: contador"
  teste_red "$r"; git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"
  echo 'soma() { echo $(($1 + $2)); }' > "$r/src/soma.sh"
  git -C "$r" add -A; git -C "$r" commit -q -m "feat(green): soma"
}
prepara_cache
tl_espera 0 "cache: 1ª prova executa" vrc "$r"
tl_espera 0 "cache: contador 1" conta 1
tl_espera 0 "cache: 2ª chamada usa o cache" vrc "$r"
tl_contem "já provado (tests/run.sh) (ok)" "cache: diz que usou o cache"
tl_espera 0 "cache: contador continua 1" conta 1
git -C "$r" worktree add -q --detach "$r.wt" HEAD
tl_espera 0 "cache: compartilhado entre worktrees" vrc "$r.wt"
tl_contem "já provado" "cache: o worktree ligado usou a prova do diretório comum"
tl_espera 0 "cache: contador inalterado no worktree ligado" conta 1
git -C "$r" worktree remove --force "$r.wt"
tl_espera 0 "cache: AGENTIC_RED_SEM_CACHE=1 prova de novo" env AGENTIC_RED_SEM_CACHE=1 sh -c "cd '$r' && sh '$dir/verifica-red.sh'" </dev/null
tl_espera 0 "cache: contador 2" conta 2
printf 'CMD_TESTE_ARQUIVO="echo y >> '"'%s'"'; sh {}"\n' "$cont" >> "$r/agentic/config"
git -C "$r" add -A; git -C "$r" commit -q -m "config: outro comando"
tl_espera 0 "cache: assinatura nova prova de novo" vrc "$r"
tl_espera 0 "cache: contador 3" conta 3
tl_espera 0 "cache: depois da nova assinatura usa o cache" vrc "$r"
tl_espera 0 "cache: contador segue 3" conta 3

# RED que passava nunca é guardado.
r=$(prepara)
echo 'soma() { echo $(($1 + $2)); }' > "$r/src/soma.sh"
git -C "$r" add -A; git -C "$r" commit -q -m "feat: soma antes do teste"
teste_red "$r"; git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"
tl_espera 1 "cache: RED que passava não é guardado (1ª)" vrc "$r"
tl_espera 1 "cache: RED que passava não é guardado (2ª)" vrc "$r"
tl_contem "PASSAVAM" "cache: segue explicando"

# Preparo com falha nunca é guardado.
r=$(prepara); teste_red "$r"; echo 'CMD_PREPARAR_TESTE="exit 1"' >> "$r/agentic/config"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"
tl_espera 1 "cache: preparo com falha bloqueia (1ª)" vrc "$r"
tl_espera 1 "cache: preparo com falha bloqueia (2ª)" vrc "$r"
tl_contem "CMD_PREPARAR_TESTE falhou" "cache: preparo com falha segue explicado"

# Asserções removidas depois: verificadas mesmo com prova guardada.
prepara_cache
tl_espera 0 "cache: guarda a prova" vrc "$r"
printf '. ./src/soma.sh\n' > "$r/tests/run.sh"
git -C "$r" add -A; git -C "$r" commit -q -m "refactor: removi a asserção"
tl_espera 1 "cache: contagem de asserções roda mesmo com cache" vrc "$r"
tl_contem "asserções diminuíram" "cache: aponta a queda"
tl_contem "já provado" "cache: e ainda usou a prova guardada"

# Produção no RED: bloqueia mesmo com a prova guardada para esse SHA.
r=$(prepara); teste_red "$r"; echo '# mexi' >> "$r/src/soma.sh"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"
red=$(git -C "$r" rev-parse HEAD)
mkdir -p "$r/.git/agentic"
sig=$(printf '%s\n%s\n%s\n' "" "" "sh tests/run.sh" | git hash-object --stdin)
printf '%s %s %s\n' "$red" "$sig" '*suite*' > "$r/.git/agentic/red-provados"
tl_espera 1 "cache: recusa de produção roda mesmo com prova guardada" vrc "$r"
tl_contem "já provado (*suite*)" "cache: a prova guardada estava valendo (assinatura certa)"
tl_contem "src/soma.sh" "cache: aponta a produção"

# Modo degradado: a suíte inteira é guardada como *suite*.
r=$(prepara); teste_red "$r"; git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"
tl_espera 0 "cache degradado: 1ª prova" vrc "$r"
tl_espera 0 "cache degradado: 2ª usa o cache" vrc "$r"
tl_contem "já provado (*suite*)" "cache degradado: diz que usou o cache"
tl_espera 0 "cache degradado: arquivo guarda *suite* literal" grep -qF ' *suite*' "$r/.git/agentic/red-provados"

# Execução interrompida (rc >= 124: timeout ou sinal) não vira prova permanente.
r=$(prepara); cont=$(mktemp); : > "$cont"
printf 'CMD_TESTE_ARQUIVO="echo x >> '"'%s'"'; exit 130"
' "$cont" >> "$r/agentic/config"
git -C "$r" add -A; git -C "$r" commit -q -m "config: interrompido"
printf 'exit 1
assert_igual
' > "$r/tests/a.sh"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): a"
tl_espera 0 "cache: rc 130 mantém o veredicto (falhava)" vrc "$r"
tl_contem "falhava (tests/a.sh) (ok)" "cache: rc 130 segue 'falhava (ok)'"
tl_espera 0 "cache: rc 130 executou uma vez" conta 1
tl_espera 0 "cache: rc 130 prova de novo na 2ª chamada" vrc "$r"
tl_nao_contem "já provado" "cache: rc 130 não imprime 'já provado'"
tl_espera 0 "cache: rc 130 não foi guardado (contador 2)" conta 2

# Cache parcial: um arquivo já provado e outro novo; só o novo executa.
parcial() {
  r=$(prepara); cont=$(mktemp); : > "$cont"
  cmdarq="echo x >> '$cont'; sh {}"
  printf 'CMD_TESTE_ARQUIVO="%s"
' "$cmdarq" >> "$r/agentic/config"
  git -C "$r" add -A; git -C "$r" commit -q -m "config: contador"
  printf 'exit 1
assert_igual
' > "$r/tests/a.sh"
  printf '%s
assert_igual
' "$1" > "$r/tests/b.sh"
  git -C "$r" add -A; git -C "$r" commit -q -m "test(red): a e b"
  red=$(git -C "$r" rev-parse HEAD)
  sig=$(printf '%s
%s
%s
' "" "$cmdarq" "sh tests/run.sh" | git hash-object --stdin)
  mkdir -p "$r/.git/agentic"
  printf '%s %s %s
' "$red" "$sig" 'tests/a.sh' > "$r/.git/agentic/red-provados"
}
parcial 'exit 1'
tl_espera 0 "cache parcial: a provado, b novo" vrc "$r"
tl_contem "já provado (tests/a.sh) (ok)" "cache parcial: a veio do cache"
tl_contem "falhava (tests/b.sh) (ok)" "cache parcial: b foi provado"
tl_espera 0 "cache parcial: só o novo executou" conta 1
parcial 'exit 0'
tl_espera 1 "cache parcial: b novo que passa bloqueia" vrc "$r"
tl_contem "já provado (tests/a.sh)" "cache parcial: a segue do cache"
tl_contem "PASSAVAM no RED" "cache parcial: explica que b passava"
tl_espera 0 "cache parcial: b executou" conta 1

# Review Focus 5: comando que lê stdin não come a lista de arquivos.
r=$(prepara)
echo 'CMD_TESTE_ARQUIVO="cat >/dev/null; sh {}"' >> "$r/agentic/config"
git -C "$r" add -A; git -C "$r" commit -q -m "config: lê stdin"
printf 'exit 1\nassert_igual\n' > "$r/tests/a.sh"; printf 'exit 1\nassert_igual\n' > "$r/tests/b.sh"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): a e b"
tl_espera 0 "stdin: comando que lê stdin não come a lista de arquivos" vrc "$r"
tl_contem "(tests/a.sh)" "stdin: provou a.sh"
tl_contem "(tests/b.sh)" "stdin: provou b.sh"


# --- Vínculo CA -> teste no commit RED (Task 9)
# vinculo <texto-da-seção> [titulo] [arquivo-na-base]: repo com a task da branch; o RED toca tests/a.sh e tests/b.sh.
vinculo() {
  r=$(prepara "${3:-}")
  mkdir -p "$r/agentic/projeto/specs/x/tasks"
  printf '# Task 001\n**Status:** pendente\n**Branch:** feat/soma\n\n## %s\n' "${2:-Critérios de pronto}" > "$r/agentic/projeto/specs/x/tasks/001-x.md"
  printf '%b\n\n## Questões em aberto\n- nada\n' "$1" >> "$r/agentic/projeto/specs/x/tasks/001-x.md"
  git -C "$r" add -A; git -C "$r" commit -q -m "docs: task"
  printf 'exit 1\nassert_igual\n' > "$r/tests/a.sh"; printf 'exit 1\nassert_igual\n' > "$r/tests/b.sh"
  printf 'x\n' > "$r/tests/outro.sh"
  printf 'exit 1
' > "$r/tests/run.sh"
  git -C "$r" add tests/a.sh tests/b.sh tests/run.sh; git -C "$r" commit -q -m "test(red): a e b"
}
vv() { sh -c "cd '$1' && sh '$dir/verifica-red.sh'"; }
vinculo '- CA1 (R1): a → test: tests/a.sh::um\n- CA2 (R2): b → test: tests/b.sh::dois\n- `sh verify.sh` verde'
tl_espera 0 "vínculo: todo CA anotado com arquivo do RED passa" vv "$r"
vinculo '- CA1 (R1): a → test: tests/a.sh::um\n- CA2 (R2): b sem anotação'
tl_espera 1 "vínculo: CA sem anotação, com outro anotado, bloqueia" vv "$r"
tl_contem "CA2 sem → test:" "vínculo: nomeia o CA"
vinculo '- CA1 (R1): a → test: tests/outro.sh::um'
tl_espera 1 "vínculo: arquivo anotado fora dos commits RED bloqueia" vv "$r"
tl_contem "tests/outro.sh" "vínculo: nomeia o arquivo"
vinculo '- CA1 (R1): a\n- CA2 (R2): b'
tl_espera 0 "vínculo: task sem nenhuma anotação passa com aviso" vv "$r"
tl_contem "aviso: task sem anotação" "vínculo: avisa"
vinculo '- CA1 (R1): a → test: tests/a.sh::um; tests/b.sh::dois'
tl_espera 0 "vínculo: dois testes num CA separados por ; " vv "$r"
vinculo '- CA1 (R1): a → test: tests/a.sh::um\r\n- CA2 (R2): b → test: `tests/b.sh::dois`\r'
tl_espera 0 "vínculo: anotação com CRLF" vv "$r"
vinculo '- CA1 (R1): a → test: tests/a.sh::um\n<!-- - CA9 (R9): comentado sem anotação -->'
tl_espera 0 "vínculo: CA dentro de comentário HTML é ignorado" vv "$r"
vinculo '- CA1 (R1): a → test: tests/a.sh::um\n- CA2 (R2): b' "Critérios de aceite"
tl_espera 1 "vínculo: mudança lê Critérios de aceite" vv "$r"
r=$(prepara); printf 'exit 1\nassert_igual\n' > "$r/tests/a.sh"; echo "exit 1" > "$r/tests/run.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "test(red): a"
tl_espera 0 "vínculo: branch sem task (trilha rápida) não checa" vv "$r"


# Correções da revisão: anotação sem arquivo e CA em checkbox
vinculo '- CA1 (R1): a → test: tests/a.sh::um\n- CA2 (R2): b → test: ::x'
tl_espera 1 "vínculo: → test: ::x (sem arquivo) bloqueia" vv "$r"
tl_contem "CA2 com → test: sem arquivo" "vínculo: nomeia o CA sem arquivo"
vinculo '- CA1 (R1): a → test: tests/a.sh::um\n- CA2 (R2): b → test:'
tl_espera 1 "vínculo: → test: vazio bloqueia" vv "$r"
tl_contem "CA2 com → test: sem arquivo" "vínculo: nomeia o CA com anotação vazia"
vinculo '- CA1 (R1): b → test:'
tl_espera 1 "vínculo: única anotação vazia não vira aviso" vv "$r"
vinculo '- [x] CA1 (R1): a → test: tests/a.sh::um\n- [ ] CA2 (R2): b sem anotação'
tl_espera 1 "vínculo: CA em checkbox sem anotação bloqueia" vv "$r"
tl_contem "CA2 sem → test:" "vínculo: nomeia o CA do checkbox"
vinculo '- [x] CA1 (R1): a → test: tests/a.sh::um\n- [ ] CA2 (R2): b → test: tests/b.sh::dois'
tl_espera 0 "vínculo: CA em checkbox anotado passa" vv "$r"

# Separador e nome (auditoria A7): ; com ou sem espaço; cada teste exige ::<nome>.
vinculo '- CA1 (R1): a → test: tests/a.sh::um;tests/b.sh::dois'
tl_espera 0 "vínculo: ; sem espaço separa os testes" vv "$r"
vinculo '- CA1 (R1): a → test: tests/a.sh::um;tests/outro.sh::x'
tl_espera 1 "vínculo: ; sem espaço, segundo arquivo fora do RED bloqueia" vv "$r"
tl_contem "tests/outro.sh anotado em CA1" "vínculo: confere o segundo arquivo"
vinculo '- CA1 (R1): a → test: tests/a.sh'
tl_espera 1 "vínculo: arquivo sem ::<nome> bloqueia" vv "$r"
tl_contem "tests/a.sh anotado em CA1 sem ::<nome>" "vínculo: nomeia o arquivo sem nome de teste"
vinculo '- CA1 (R1): a → test: tests/a.sh::um; tests/b.sh::'
tl_espera 1 "vínculo: ::<nome> vazio bloqueia" vv "$r"
tl_contem "tests/b.sh anotado em CA1 sem ::<nome>" "vínculo: nomeia o arquivo com nome vazio"

# ";" dentro do nome do teste: pedaço sem :: continua o nome anterior, salvo quando parece arquivo ou é nenhum. Um CA por
# caso, numa task só: os que passam não aparecem na saída.
vinculo '- CA1 (R1): → test: tests/a.sh::para no teto; o hold sair depois não sobe nada; e/ou o resto\n- CA2 (R1): → test (existente): tests/base.sh::a; b; c\n- CA3 (R1): → test: tests/a.sh::sem lote; nenhum lote sai\n- CA4 (R1): → test: tests/a.sh::vai de 1; 1.5 e fim.; tests/b.sh::dois; ex.: três' "" tests/base.sh
tl_espera 0 "; no nome: pedaço sem :: continua o nome do teste" vv "$r"
vinculo '- CA1 (R1): → test: tests/a.sh::um; tests/b.sh\n- CA2 (R1): → test: tests/a.sh::um; b.sh\n- CA3 (R1): → test: tests/a.sh::um; tests/b.sh dois\n- CA4 (R1): → test: tests/a.sh::um; tests/b.sh: dois\n- CA5 (R1): → test (existente): tests/base.sh::r; x/SomaTest.java (stubs trocados)\n- CA6 (R1): → test: tests/a.sh::um; config.json ausente\n- CA7 (R1): → test: tests/a.sh::; resto do nome\n- CA8 (R1): → test: resto; tests/a.sh::um\n- CA9 (R1): → test: tests/a.sh::um; nenhum\n- CA10 (R1): → test: tests/a.sh::um; nenhum (delegado N3)\n- CA11 (R1): → test (existente): tests/base.sh::r; nenhum\n- CA12 (R1): → test (existente): tests/base.sh::r; nenhum (delegado N3)\n- CA13 (R1): → test: tests/a.sh::um; dois; tests/b.sh\n- CA14 (R1): → test: tests/a.sh::um; dois; tests/fora.sh::x; três\n- CA15 (R1): → test: tests/a.sh::um; tests/meu arquivo.sh\n- CA16 (R1): → test: tests/a.sh::um; SomaTest.java#dois casos\n- CA17 (R1): → test: tests/a.sh::um; tests/b.sh(dois casos)' "" tests/base.sh
r_nomes=$r
tl_espera 1 "; no nome: o que parece arquivo e o nenhum seguem bloqueados" vv "$r"
for m in "tests/b.sh anotado em CA1 sem ::" "b.sh anotado em CA2 sem ::" "tests/b.sh dois anotado em CA3 sem ::" "tests/b.sh: dois anotado em CA4 sem ::" \
  "x/SomaTest.java (stubs trocados) anotado em CA5 sem ::" "config.json ausente anotado em CA6 sem ::" "tests/a.sh anotado em CA7 sem ::" \
  "resto do nome anotado em CA7 sem ::" "resto anotado em CA8 sem ::" "CA9 mistura nenhum" "CA10 mistura nenhum" "nenhum anotado em CA11 sem ::" \
  "nenhum (delegado N3) anotado em CA12 sem ::" "tests/b.sh anotado em CA13 sem ::" "tests/fora.sh anotado em CA14 não foi tocado" \
  "tests/meu arquivo.sh anotado em CA15 sem ::" "SomaTest.java#dois casos anotado em CA16 sem ::" "tests/b.sh(dois casos) anotado em CA17 sem ::"; do
  tl_contem "$m" "; no nome: $m"
done
D=" do teste (se for parte do nome anterior, troque o ; por vírgula)"
tl_contem "config.json ausente anotado em CA6 sem ::<nome>$D" "; no nome: a mensagem diz como resolver"
tl_contem "tests/b.sh anotado em CA13 sem ::<nome>$D" "; no nome: a dica vale depois de um nome já continuado"
for m in "tests/a.sh anotado em CA7" "resto do nome anotado em CA7" "resto anotado em CA8" "nenhum anotado em CA11"; do
  tl_nao_contem "$m sem ::<nome>$D" "; no nome: sem dica em $m"
done
vinculo '- CA1 (R1): → test: tests/a.sh\n- CA2 (R1): → test: tests/a.sh::um; tests/b.sh::'
tl_espera 1 "; no nome: primeiro pedaço e nome vazio bloqueiam" vv "$r"
tl_contem "tests/b.sh anotado em CA2 sem ::<nome> do teste" "; no nome: nome vazio nomeia o arquivo"
tl_nao_contem "troque o ;" "; no nome: sem dica no primeiro pedaço e no nome vazio"
r=$r_nomes
tl_espera 0 "; no nome: um bloqueio por caso, nenhum a mais" test "$(sh -c "cd '$r' && sh '$dir/verifica-red.sh'" 2>&1 | grep -c '^agentic: BLOQUEADO')" -eq 18

# O vínculo vem antes da prova do RED: com erro de anotação, para sem rodar nenhum teste.
vinculo '- CA1 (R1): a → test: tests/a.sh\n- CA2 (R2): b → test: tests/fora.sh::x'
mkdir -p "$r/agentic/.estado"; echo "de outra rodada" > "$r/agentic/.estado/verifica-red.log"
cont=$(mktemp); echo "CMD_TESTE=\"echo x >> '$cont'; exit 1\"" >> "$r/agentic/config"
tl_espera 1 "vínculo primeiro: anotação errada bloqueia" vv "$r"
tl_contem "tests/a.sh anotado em CA1 sem ::<nome>" "vínculo primeiro: mostra o primeiro erro"
tl_contem "tests/fora.sh anotado em CA2 não foi tocado" "vínculo primeiro: mostra todos os erros"
tl_contem "o RED não foi provado nesta execução" "vínculo primeiro: diz que parou antes da prova"
tl_espera 1 "vínculo primeiro: nenhum teste executado" test -s "$cont"
tl_espera 1 "vínculo primeiro: o log não fica com a execução anterior" test -s "$r/agentic/.estado/verifica-red.log"
sed 's/tests.a.sh$/tests\/a.sh::um/; s/tests.fora.sh::x/tests\/b.sh::x/' "$r/agentic/projeto/specs/x/tasks/001-x.md" > "$r/t" && mv "$r/t" "$r/agentic/projeto/specs/x/tasks/001-x.md"
tl_espera 0 "vínculo primeiro: anotação corrigida, prova o RED" vv "$r"
tl_espera 0 "vínculo primeiro: agora o teste rodou" test -s "$cont"
# awk que falha ao ler as tasks: bloqueia, com e sem commit RED (saída vazia não é "sem erros").
falso=$(mktemp -d); printf '#!/bin/sh\nfor a in "$@"; do [ "$a" != etapa=tasks ] || exit 2; done\nexec "%s" "$@"\n' "$(command -v awk)" > "$falso/awk"; chmod +x "$falso/awk"
tl_espera 1 "awk falho: bloqueia com commit RED" sh -c "cd '$r' && PATH='$falso:$PATH' sh '$dir/verifica-red.sh'"
tl_contem "falha ao ler as tasks do vínculo" "awk falho: explica"
git -C "$r" checkout -q -- . && git -C "$r" reset -q --hard HEAD^
tl_espera 1 "awk falho: bloqueia sem commit RED" sh -c "cd '$r' && PATH='$falso:$PATH' sh '$dir/verifica-red.sh'"
tl_contem "falha ao ler as tasks do vínculo" "awk falho: explica sem commit RED"

# CA sem teste automatizado (#46, item 1): → test: nenhum (<humano:AAAA-MM-DD|delegado> N<n>).
vinculo '- CA1 (R1): a → test: tests/a.sh::um\n- CA2 (R2): limpeza manual → test: nenhum (humano:2026-11-30 N3)'
tl_espera 0 "nenhum: fonte humano:<data> N<n> passa" vv "$r"
vinculo '- CA1 (R1): a → test: tests/a.sh::um\n- CA2 (R2): limpeza → test: nenhum (delegado N4)'
tl_espera 0 "nenhum: fonte delegado N<n> passa" vv "$r"
vinculo '- CA1 (R1): a → test: tests/a.sh::um\n- CA2 (R2): limpeza → test: nenhum (representante:2026-12-24 N5)'
tl_espera 0 "nenhum: fonte representante:<data> N<n> passa" vv "$r"
vinculo '- CA1 (R1): a → test: tests/a.sh::um\n- CA2 (R2): limpeza → test: nenhum (representante N5)'
tl_espera 1 "nenhum: representante sem data bloqueia" vv "$r"
vinculo '- CA1 (R1): a → test: tests/a.sh::um\n- CA2 (R2): limpeza → test: nenhum (representante:2026-12-24)'
tl_espera 1 "nenhum: representante sem N<n> bloqueia" vv "$r"
vinculo '- CA1 (R1): a → test: tests/a.sh::um\n- CA2 (R2): limpeza → test:  nenhum  ( humano:2026-11-30  N3 ) '
tl_espera 0 "nenhum: espaço extra passa" vv "$r"
vinculo '- CA1 (R1): a → test: tests/a.sh::um\n- CA2 (R2): limpeza → test: nenhum (humano:2026-11-30 N3 "limpo à mão depois")'
tl_espera 0 "nenhum: fonte com o trecho, como na Fonte: da regra, passa" vv "$r"
vinculo '- CA1 (R1): a → test: tests/a.sh::um\n- CA2 (R2): limpeza → test: nenhum'
tl_espera 1 "nenhum: sem fonte bloqueia" vv "$r"
tl_contem "CA2 com → test: nenhum sem fonte" "nenhum: nomeia o CA sem fonte"
vinculo '- CA1 (R1): a → test: tests/a.sh::um\n- CA2 (R2): limpeza → test: nenhum (R-2)'
tl_espera 1 "nenhum: Ruling não é fonte" vv "$r"
tl_contem "CA2 com → test: nenhum sem fonte" "nenhum: Ruling recusada"
vinculo '- CA1 (R1): a → test: tests/a.sh::um\n- CA2 (R2): limpeza → test: nenhum (humano:30/11 N3)'
tl_espera 1 "nenhum: data fora de AAAA-MM-DD bloqueia" vv "$r"
vinculo '- CA1 (R1): a → test: nenhum (humano:2026-11-30 N3); tests/a.sh::um'
tl_espera 1 "nenhum: seguido de arquivo bloqueia" vv "$r"
tl_contem "CA1 mistura nenhum e teste" "nenhum: misturado depois"
vinculo '- CA1 (R1): a → test: tests/a.sh::um; nenhum (delegado N3)'
tl_espera 1 "nenhum: depois de arquivo bloqueia" vv "$r"
tl_contem "CA1 mistura nenhum e teste" "nenhum: misturado antes"
vinculo '- CA1 (R1): a → test: tests/nenhum.sh::x'
tl_espera 1 "nenhum: arquivo chamado nenhum.sh é arquivo" vv "$r"
tl_contem "tests/nenhum.sh anotado em CA1" "nenhum: confere o arquivo"
vinculo '- CA1 (R1): limpeza → test: nenhum (delegado N1)'
tl_espera 0 "nenhum: task só com nenhum passa" vv "$r"
tl_nao_contem "aviso: task sem anotação" "nenhum: task só com nenhum não cai no aviso"

# CA de não regressão (#46, item 2): → test (existente): <arq>::<nome>, arquivo em HEAD e na base ou criado por
# commit test: da branch (caracterização); que passa, a etapa stack prova.
vinculo '- CA1 (R1): a → test: tests/a.sh::um\n- CA2 (R2): continua → test (existente): tests/base.sh::regressao' "" tests/base.sh
tl_espera 0 "existente: arquivo da base passa" vv "$r"
vinculo '- CA1 (R1): continua → test (existente): tests/base.sh::regressao' "" tests/base.sh
tl_espera 0 "existente: task só com existente passa" vv "$r"
tl_nao_contem "aviso: task sem anotação" "existente: task só com existente não cai no aviso"
vinculo '- CA1 (R1): a → test: tests/a.sh::um\n- CA2 (R2): continua → test (existente): tests/b.sh::dois'
tl_espera 1 "existente: arquivo criado pelo RED bloqueia" vv "$r"
tl_contem "tests/b.sh anotado em CA2 como existente foi criado na branch fora de commit test:" "existente: nomeia o arquivo do RED"
vinculo '- CA1 (R1): a → test: tests/a.sh::um\n- CA2 (R2): continua → test (existente): tests/carac.sh::legado'
printf 'assert_igual\n' > "$r/tests/carac.sh"; git -C "$r" add tests/carac.sh; git -C "$r" commit -q -m "test: caracterização do legado"
tl_espera 0 "existente: arquivo criado por commit test: (caracterização) passa" vv "$r"
vinculo '- CA1 (R1): a → test: tests/a.sh::um\n- CA2 (R2): continua → test (existente): tests/f.sh::x'
printf 'assert_igual\n' > "$r/tests/f.sh"; git -C "$r" add tests/f.sh; git -C "$r" commit -q -m "feat: com teste"
tl_espera 1 "existente: arquivo criado por commit feat bloqueia" vv "$r"
tl_contem "tests/f.sh anotado em CA2 como existente foi criado na branch fora de commit test:" "existente: nomeia o arquivo do feat"
vinculo '- CA1 (R1): a → test: tests/a.sh::um\n- CA2 (R2): continua → test (existente): tests/sumiu.sh::x'
tl_espera 1 "existente: arquivo ausente em HEAD bloqueia" vv "$r"
tl_contem "tests/sumiu.sh anotado em CA2 como existente não existe em HEAD" "existente: nomeia o arquivo ausente"
vinculo '- CA1 (R1): continua → test (existente): tests/base.sh' "" tests/base.sh
tl_espera 1 "existente: sem ::<nome> bloqueia" vv "$r"
tl_contem "tests/base.sh anotado em CA1 sem ::<nome>" "existente: nomeia o arquivo sem nome de teste"
vinculo '- CA1 (R1): a → test: tests/a.sh::um → test (existente): tests/base.sh::r' "" tests/base.sh
tl_espera 1 "existente: as duas formas na mesma linha bloqueiam" vv "$r"
tl_contem "CA1 com → test: e → test (existente):" "existente: pede CA separados"

# Varredura de coerência: GREEN sem RED numa task com CA bloqueia; só registro/contrato ainda não.
semred() {
  r=$(prepara)
  mkdir -p "$r/agentic/projeto/specs/x/tasks"
  printf '# Task 001\n**Status:** pendente\n**Branch:** feat/soma\n\n## Critérios de pronto\n- CA1 (R1): a\n' > "$r/agentic/projeto/specs/x/tasks/001-x.md"
  git -C "$r" add -A; git -C "$r" commit -q -m "docs(spec): x aprovada (Gate 1)"
  echo 'soma() { echo 9; }' > "$r/src/soma.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "chore: contrato executável"
}
semred
tl_espera 0 "sem RED: só docs e chore ainda não bloqueia" vv "$r"
tl_contem "nenhum commit test(red):" "sem RED: informa"
echo 'soma() { echo $(($1 + $2)); }' > "$r/src/soma.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "feat(green): soma"
tl_espera 1 "sem RED: task com CA e GREEN sem RED bloqueia" vv "$r"
tl_contem "sem nenhum test(red):" "sem RED: explica"
r=$(prepara); echo 'soma() { echo 1; }' > "$r/src/soma.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "fix: sem task"
tl_espera 0 "sem RED: branch sem task (trilha rápida) não bloqueia" vv "$r"
# Revisão: mesma definição de CA do vínculo; test: e o que um merge trouxe não contam como GREEN.
semred_task() {
  r=$(prepara "${2:-}")
  mkdir -p "$r/agentic/projeto/specs/x/tasks"
  printf '%b\n' "$1" > "$r/agentic/projeto/specs/x/tasks/001-x.md"
  git -C "$r" add -A; git -C "$r" commit -q -m "docs(spec): x aprovada (Gate 1)"
}
semred_task '# Task 001\n**Branch:** feat/soma\n\n## Critérios de pronto\n<!-- - CA1 (R1): exemplo -->\n- `sh verify.sh` verde'
echo 'soma() { echo 1; }' > "$r/src/soma.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "feat: x"
tl_espera 0 "sem RED: CA só em comentário HTML não conta" vv "$r"
semred_task '# Task 001\n**Branch:** feat/soma\n\n## Contexto\n- CA1 citado fora dos critérios\n\n## Critérios de pronto\n- `sh verify.sh` verde'
echo 'soma() { echo 1; }' > "$r/src/soma.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "feat: x"
tl_espera 0 "sem RED: CA fora da seção de critérios não conta" vv "$r"
semred
printf 'assert_igual\n' > "$r/tests/carac.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "test: caracterização do legado"
tl_espera 0 "sem RED: commit test: (caracterização) não é GREEN" vv "$r"
semred
git -C "$r" checkout -q main; echo y > "$r/src/outro.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "feat: de outra task, já integrada"
git -C "$r" checkout -q feat/soma; git -C "$r" merge -q --no-edit main
tl_espera 0 "sem RED: commits da principal trazidos por merge não contam" vv "$r"
# Task só com CA sem teste ou de não regressão: não há o que o RED provar; o vínculo é conferido mesmo sem RED (#46).
semred_task '# Task 001\n**Branch:** feat/soma\n\n## Critérios de pronto\n- CA1 (R1): continua → test (existente): tests/base.sh::r\n- CA2 (R2): limpeza → test: nenhum (delegado N2)' tests/base.sh
echo 'soma() { echo 1; }' > "$r/src/soma.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "refactor: x"
tl_espera 0 "sem RED: task só com existente e nenhum não exige RED" vv "$r"
semred_task '# Task 001\n**Branch:** feat/soma\n\n## Critérios de pronto\n- CA1 (R1): continua → test (existente): tests/sumiu.sh::r'
echo 'soma() { echo 1; }' > "$r/src/soma.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "refactor: x"
tl_espera 1 "sem RED: vínculo existente inválido bloqueia mesmo sem RED" vv "$r"
tl_contem "tests/sumiu.sh anotado em CA1 como existente não existe em HEAD" "sem RED: nomeia o arquivo ausente"
semred_task '# Task 001\n**Branch:** feat/soma\n\n## Critérios de pronto\n- CA1 (R1): novo → test: tests/a.sh::um\n- CA2 (R2): limpeza → test: nenhum (delegado N2)'
echo 'soma() { echo 1; }' > "$r/src/soma.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "feat: x"
tl_espera 1 "sem RED: CA com teste novo ao lado de nenhum segue exigindo RED" vv "$r"
tl_contem "sem nenhum test(red):" "sem RED: GREEN sem RED"

# Série inteira de uma vez (PR por intent): a saída é comparada linha a linha, com casos válidos e com cada erro.
serie_vinculo() { # serie_vinculo: repo em $r com seis tasks em specs/s/tasks; a lista delas fica em $serie
  r=$(prepara tests/base.sh)
  mkdir -p "$r/agentic/projeto/specs/s/tasks"
  sv=$r/agentic/projeto/specs/s/tasks
  cat > "$sv/001-valida.md" <<'EOT'
# Task 001

## Contexto
- CA9 citado fora da seção → test: tests/nada.sh

## Critérios de pronto
<!-- - CA8 (R1): exemplo → test: tests/nada.sh -->
- CA1 (R1): a → test: `tests/a.sh::um`; tests/b.sh::dois
* [x] CA2 (R1): b → test: tests/a.sh::um;tests/b.sh::três;
  - [ ] CA3 (R1): c → test: nenhum (humano:2026-11-30 N3 "limpo; depois")
- CA4 (R2): d → test: nenhum ( representante:2026-12-24  N5 )
- CA5 (R2): e → test (existente): tests/base.sh::r; tests/carac.sh::legado
- CA6 (R2): f <!-- → test: tests/nada.sh --> → test: tests/com espaço.sh::nome <!-- comentário
- CA7 (R2): dentro do comentário
--> 
- `sh verify.sh` verde

## Critérios de aceite
- CA1 (R1): outra seção, não lida

## Critérios de pronto
- CA1 (R1): seção repetida, não lida
EOT
  cat > "$sv/002-erros.md" <<'EOT'
## Critérios de pronto
- CA1 (R1): válido → test: tests/a.sh::um
- CA2 (R1): sem anotação
- CA3 (R1): fora do RED → test: tests/a.sh::um; tests/outro.sh::x; tests/fora.sh::y
- CA4 (R1): sem nome → test: tests/a.sh; tests/b.sh::
- CA5 (R1): vazio → test:
- CA6 (R1): só separador → test: ; ;
- CA7 (R1): sem arquivo → test: ::nome; tests/a.sh::um
- CA8 (R1): → test: nenhum
- CA9 (R1): → test: nenhum (humano:30/11 N3)
- CA10 (R1): → test: nenhum (delegado N3); tests/a.sh::um
- CA11 (R1): → test: tests/a.sh::um; nenhum (delegado N3)
- CA12 (R1): → test: tests/a.sh::um → test (existente): tests/base.sh::r
- CA13 (R1): → test (existente): tests/sumiu.sh::x; tests/base.sh::r; tests/a.sh::um
- CA14 (R1): → test (existente): nenhum (delegado N3)
- CA15 (R1): → test (existente): tests/feat.sh::x
- CA16 (R1): → test: tests/nenhum.sh::x
- CA17 (R1): → test (existente): 
- CA18 (R1): → test: tests/A.sh::maiúscula
EOT
  printf '## Critérios de pronto\n- CA1 (R1): anterior ao kit\n- CA2 (R1): idem\n' > "$sv/003-antiga.md"
  printf '## Critérios de aceite\r\n- CA1 (R1): mudança com CRLF → test: tests/fora.sh::x\r\n- CA2 (R1): b → test: tests/a.sh::um\r\n' > "$sv/004-aceite.md"
  printf '## Critérios de pronto\n- veja o CA1 acima\n\n## Critérios de aceite\n- CA1 (R1): a → test: tests/fora.sh::x\n' > "$sv/005-prosa.md"
  : > "$sv/006-vazia.md"
  git -C "$r" add -A; git -C "$r" commit -q -m "docs(spec): s aprovada (Gate 1)"
  printf 'assert_igual\n' > "$r/tests/carac.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "test: caracterização do legado"
  printf 'assert_igual\n' > "$r/tests/feat.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "feat: com teste"
  serie=$(cd "$r" && ls agentic/projeto/specs/s/tasks/*.md; echo agentic/projeto/specs/s/tasks/999-nao-existe.md)
}
vserie() { ( cd "$1" && AGENTIC_SERIE=$serie AGENTIC_TASK=agentic/projeto/specs/s/tasks/001-valida.md sh "$dir/verifica-red.sh" ) </dev/null; }
serie_vinculo
for f in a.sh b.sh run.sh "com espaço.sh"; do printf 'exit 1\nassert_igual\n' > "$r/tests/$f"; done
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): a, b e com espaço"
tl_espera 1 "série: a passada única bloqueia" vserie "$r"
grep -v '^degradado: ' "$TL_SAIDA" | sed 's#agentic/projeto/specs/s/tasks/##g' > "$r/obtido"
cat > "$r/esperado" <<'EOT'
aviso: task sem anotação → test: (anterior a esta versão do kit) — vínculo CA → teste não verificado (003-antiga.md)
agentic: BLOQUEADO — CA2 sem → test: na task 002-erros.md
agentic: BLOQUEADO — tests/outro.sh anotado em CA3 não foi tocado por commit test(red): (teste que já existia: → test (existente):) (task 002-erros.md)
agentic: BLOQUEADO — tests/fora.sh anotado em CA3 não foi tocado por commit test(red): (teste que já existia: → test (existente):) (task 002-erros.md)
agentic: BLOQUEADO — tests/a.sh anotado em CA4 sem ::<nome> do teste (task 002-erros.md)
agentic: BLOQUEADO — tests/b.sh anotado em CA4 sem ::<nome> do teste (task 002-erros.md)
agentic: BLOQUEADO — CA5 com → test: sem arquivo na task 002-erros.md
agentic: BLOQUEADO — CA6 com → test: sem arquivo na task 002-erros.md
agentic: BLOQUEADO — CA7 com → test: sem arquivo na task 002-erros.md
agentic: BLOQUEADO — CA8 com → test: nenhum sem fonte: use nenhum (humano:AAAA-MM-DD N<n>), nenhum (representante:AAAA-MM-DD N<n>) ou nenhum (delegado N<n>) na task 002-erros.md
agentic: BLOQUEADO — CA9 com → test: nenhum sem fonte: use nenhum (humano:AAAA-MM-DD N<n>), nenhum (representante:AAAA-MM-DD N<n>) ou nenhum (delegado N<n>) na task 002-erros.md
agentic: BLOQUEADO — CA10 mistura nenhum e teste no → test: da task 002-erros.md
agentic: BLOQUEADO — CA11 mistura nenhum e teste no → test: da task 002-erros.md
agentic: BLOQUEADO — CA12 com → test: e → test (existente): na mesma linha (separe em dois CA) na task 002-erros.md
agentic: BLOQUEADO — tests/sumiu.sh anotado em CA13 como existente não existe em HEAD (task 002-erros.md)
agentic: BLOQUEADO — tests/a.sh anotado em CA13 como existente foi criado na branch fora de commit test: (caracterização): test(red): a, b e com espaço — teste do RED de uma task anterior: na série, use → test: (task 002-erros.md)
agentic: BLOQUEADO — nenhum (delegado N3) anotado em CA14 sem ::<nome> do teste (task 002-erros.md)
agentic: BLOQUEADO — tests/feat.sh anotado em CA15 como existente foi criado na branch fora de commit test: (caracterização): feat: com teste (task 002-erros.md)
agentic: BLOQUEADO — tests/nenhum.sh anotado em CA16 não foi tocado por commit test(red): (teste que já existia: → test (existente):) (task 002-erros.md)
agentic: BLOQUEADO — CA17 com → test (existente): sem arquivo na task 002-erros.md
agentic: BLOQUEADO — tests/A.sh anotado em CA18 não foi tocado por commit test(red): (teste que já existia: → test (existente):) (task 002-erros.md)
agentic: BLOQUEADO — tests/fora.sh anotado em CA1 não foi tocado por commit test(red): (teste que já existia: → test (existente):) (task 004-aceite.md)
verifica-red: corrija as anotações acima; o RED não foi provado nesta execução
EOT
tl_espera 0 "série: a saída inteira, linha a linha e na ordem" diff "$r/esperado" "$r/obtido"
# Sem commit RED, a lista de arquivos tocados é vazia: o vínculo de task só com existente e nenhum vale do mesmo jeito.
semred_task '# Task 001\n**Branch:** feat/soma\n\n## Critérios de pronto\n- CA1 (R1): a → test (existente): tests/sumiu.sh::r\n- CA2 (R2): b → test: nenhum'
tl_espera 1 "sem RED: lista de tocados vazia não esconde vínculo inválido" vv "$r"
tl_contem "tests/sumiu.sh anotado em CA1 como existente não existe em HEAD" "sem RED: acusa o existente ausente"
tl_contem "CA2 com → test: nenhum sem fonte" "sem RED: acusa o nenhum sem fonte"

# Varredura de coerência: verify.sh --task exporta AGENTIC_TASK; a task chega ao vínculo numa branch de nome imposto.
vinculo '- CA1 (R1): a → test: tests/a.sh::um\n- CA2 (R2): b sem anotação'
git -C "$r" checkout -q -b copilot/imposta
tl_espera 0 "branch imposta sem AGENTIC_TASK: sem task associada, não checa" vv "$r"
tl_espera 1 "branch imposta com AGENTIC_TASK: vínculo checado" sh -c "cd '$r' && AGENTIC_TASK=agentic/projeto/specs/x/tasks/001-x.md sh '$dir/verifica-red.sh'"
tl_contem "CA2 sem → test:" "branch imposta: nomeia o CA"
tl_espera 0 "verify.sh exporta a task para o verifica-red" grep -q 'AGENTIC_TASK=$task; export AGENTIC_TASK' "$dir/verify.sh"

# Re-revisão: test: com produção conta; remoção autorizada não bloqueia; GREEN de sub-branch conta.
semred
echo 'soma() { echo 2; }' > "$r/src/soma.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "test: disfarçado"
tl_espera 1 "sem RED: test: que toca produção conta como GREEN" vv "$r"
semred
printf '\n## Rulings\n- R-1 (4): tira x — por quê: decisão — descartado: manter\n' >> "$r/agentic/projeto/specs/x/tasks/001-x.md"
git -C "$r" add -A; git -C "$r" commit -q -m "docs(task): R-1"
printf 'x\n' > "$r/tests/velho.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "test: remove x (R-1)" -m "Assercoes-removidas: tests/velho.sh 1 (R-1)"
echo 'soma() { echo 3; }' > "$r/src/soma.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "refactor: tira comportamento"
tl_espera 0 "sem RED: task de remoção de comportamento não bloqueia" vv "$r"
semred
git -C "$r" checkout -q -b sub; echo 'soma() { echo 4; }' > "$r/src/soma.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "feat(green): na sub"
git -C "$r" checkout -q feat/soma; git -C "$r" merge -q --no-ff --no-edit sub
tl_espera 1 "sem RED: GREEN trazido de sub-branch por merge conta" vv "$r"

semred
echo 'soma() { echo 5; }' > "$r/src/soma.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "feat(green): x" -m "Assercoes-removidas: tests/x.sh 0 (R-99)"
tl_espera 1 "sem RED: trailer com referência não registrada não libera" vv "$r"

semred
echo 'soma() { echo 6; }' > "$r/src/soma.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "docs(task): ajuste"
tl_espera 1 "sem RED: docs que toca produção conta como GREEN" vv "$r"

# Auditoria A7: a referência do trailer é texto, não regex, e não é dividida por espaço.
semred
echo 'soma() { echo 7; }' > "$r/src/soma.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "feat(green): x" -m "Assercoes-removidas: tests/x.sh 0 (a.*)"
tl_espera 1 "sem RED: referência (a.*) não vira regex nem libera a branch" vv "$r"
semred
printf '\n## Rulings\n- Emenda 2 (spec y): outra emenda\n' >> "$r/agentic/projeto/specs/x/tasks/001-x.md"
git -C "$r" add -A; git -C "$r" commit -q -m "docs(task): Emenda 2"
echo 'soma() { echo 8; }' > "$r/src/soma.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "feat(green): x" -m "Assercoes-removidas: tests/x.sh 0 (Emenda 1)"
tl_espera 1 "sem RED: (Emenda 1) não casa com Emenda 2 registrada" vv "$r"
semred
printf '\n## Rulings\n- Emenda 1 (spec y): tira x\n' >> "$r/agentic/projeto/specs/x/tasks/001-x.md"
git -C "$r" add -A; git -C "$r" commit -q -m "docs(task): Emenda 1"
echo 'soma() { echo 8; }' > "$r/src/soma.sh"; git -C "$r" add -A; git -C "$r" commit -q -m "refactor: tira x" -m "Assercoes-removidas: tests/x.sh 0 (Emenda 1)"
tl_espera 0 "sem RED: (Emenda 1) registrada libera" vv "$r"

# Auditoria A7: docs/ e agentic/projeto/ são isentos mesmo quando um TESTE_<n>_PADROES casa com eles.
r=$(prepara); config_extra "$r" 'TESTE_1_PADROES="*.md tests/*"
TESTE_1_COMANDO="sh {}"'; teste_red "$r"
mkdir -p "$r/docs"; printf 'assert_igual\nexit 1\n' > "$r/docs/nota.md"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma e nota"
tl_espera 0 "docs/: isento mesmo com padrão de executor que casa" vrc "$r"
tl_nao_contem "docs/nota.md" "docs/: não roda o .md como teste"

# Auditoria A7: interrompido (TERM), o verifica-red remove o worktree do RED.
r=$(prepara); teste_red "$r"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"
echo 'CMD_TESTE="kill -TERM $$; sleep 1; exit 1"' >> "$r/agentic/config"
tl_espera 143 "TERM: sai com 143" vrc "$r"
tl_espera 0 "TERM: nenhum worktree sobra" sh -c "[ \"\$(git -C '$r' worktree list | wc -l)\" -eq 1 ]"

# --- Teste colocalizado (TESTE_<n>_PADROES): arquivo de teste ao lado da produção.
# spec_soma <repo>: grava src/soma.spec.sh, que falha enquanto soma devolve 0.
spec_soma() {
  { echo '. ./src/soma.sh'
    echo 'assert_igual() { [ "$1" = "$2" ] || { echo "esperado $2, obtido $1"; exit 1; }; }'
    echo 'assert_igual "$(soma 2 3)" 5'
  } > "$1/src/soma.spec.sh"
}
colocalizado() { r=$(prepara); config_extra "$r" 'TESTE_1_PADROES="src/*.spec.sh"
TESTE_1_COMANDO="sh {}"'; spec_soma "$r"; }
colocalizado
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma colocalizada"; green_soma "$r"
tl_espera 0 "colocalizado: RED com src/soma.spec.sh é aceito (não é produção)" vrc "$r"
r=$(prepara); modo_arquivo "$r"; printf '# assert_igual x\n' >> "$r/src/soma.sh"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): só produção"
tl_espera 1 "ambiente: TESTE_<n>_* exportado não transforma produção em teste" env TESTE_1_PADROES='*' TESTE_1_COMANDO='exit 1' sh -c "cd '$r' && sh '$dir/verifica-red.sh'" </dev/null
tl_contem "código de produção): src/soma.sh" "ambiente: segue recusando a produção"
colocalizado; echo '# mexi' >> "$r/src/soma.sh"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma colocalizada"
tl_espera 1 "colocalizado: RED que também toca src/soma.sh é recusado" vrc "$r"
tl_contem "src/soma.sh" "colocalizado: aponta a produção"
semred; config_extra "$r" 'TESTE_1_PADROES="src/*.spec.sh"
TESTE_1_COMANDO="sh {}"'
spec_soma "$r"; git -C "$r" add -A; git -C "$r" commit -q -m "test: caracterização colocalizada"
tl_espera 0 "colocalizado: commit test: só com src/soma.spec.sh não conta como GREEN sem RED" vv "$r"
tl_contem "nenhum commit test(red):" "colocalizado: o test: só de teste passa sem bloqueio"
r=$(prepara); config_extra "$r" 'DIRS_TESTE=""
TESTE_1_PADROES="src/*.spec.sh"
TESTE_1_COMANDO="sh {}"'; spec_soma "$r"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma colocalizada"
tl_espera 0 "colocalizado: DIRS_TESTE vazio com executor não bloqueia" vrc "$r"

# --- Prova pelo executor do caminho (TESTE_<n>_*).
# prepara_exec: suíte que roda tests/[abt]_*.sh e dois executores que registram a chamada em $cont.
prepara_exec() {
  r=$(prepara_multi); cont=$(mktemp); : > "$cont"
  echo 'for t in tests/[abt]_*.sh; do sh "$t" || exit 1; done' > "$r/tests/run.sh"
  config_extra "$r" "TESTE_1_PADROES=\"tests/a_*\"
TESTE_1_COMANDO=\"echo 1 >> '$cont'; sh {}\"
TESTE_1_PREPARO=\"echo p1 >> '$cont'\"
TESTE_2_PADROES=\"tests/b_*\"
TESTE_2_COMANDO=\"echo 2 >> '$cont'; sh {}\"
TESTE_2_PREPARO=\"echo p2 >> '$cont'\""
}
# soma_em <repo> <arquivo sob tests/>: teste de soma que falha enquanto soma devolve 0.
soma_em() { teste_soma "$1"; mv "$1/tests/t_soma.sh" "$1/tests/$2"; }
linhas() { [ "$(grep -cxF -- "$1" "$cont")" -eq "$2" ]; }

prepara_exec; soma_em "$r" a_soma.sh; soma_em "$r" b_soma.sh
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): a e b"
tl_espera 0 "executor: cada arquivo pelo seu executor" vrc "$r"
tl_nao_contem degradado "executor: sem aviso de degradado"
tl_espera 0 "executor: executor 1 rodou uma vez" linhas 1 1
tl_espera 0 "executor: executor 2 rodou uma vez" linhas 2 1
tl_espera 0 "executor: preparo p1 uma vez" linhas p1 1
tl_espera 0 "executor: preparo p2 uma vez" linhas p2 1
prepara_exec; soma_em "$r" a_soma.sh
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): a"
tl_espera 0 "executor: preparo só do executor tocado (sem p2)" sh -c "cd '$r' && sh '$dir/verifica-red.sh' </dev/null && ! grep -qx p2 '$cont' && grep -qx p1 '$cont'"
prepara_exec; soma_em "$r" a_soma.sh; escreve_teste "$r" b_dobro dobro "5 10"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): a e b"
tl_espera 1 "executor: arquivo do executor 2 que já passava bloqueia" vrc "$r"
tl_contem "tests/b_dobro.sh" "executor: aponta o arquivo que passava"

prepara_exec; teste_soma "$r"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): t"
tl_espera 0 "fallback: arquivo sem executor e sem CMD_TESTE_ARQUIVO cai na suíte" vrc "$r"
tl_contem "degradado: tests/t_soma.sh sem executor — RED provado pela suíte inteira" "fallback: avisa por arquivo"
tl_contem "falhava (suíte inteira)" "fallback: provado pela suíte"
prepara_exec; config_extra "$r" "CMD_TESTE=\"echo s >> '$cont'; sh tests/run.sh\""
teste_soma "$r"; escreve_teste "$r" t_tri dobro "1 3"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): t e tri"
tl_espera 0 "fallback: dois arquivos sem executor rodam a suíte uma vez só" sh -c "cd '$r' && sh '$dir/verifica-red.sh' </dev/null && [ \$(grep -cx s '$cont') -eq 1 ]"
prepara_exec; config_extra "$r" "CMD_TESTE_ARQUIVO=\"echo a >> '$cont'; sh {}\"
CMD_PREPARAR_TESTE=\"echo pp >> '$cont'\""
teste_soma "$r"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): t"
tl_espera 0 "fallback: CMD_TESTE_ARQUIVO preenchido atende o arquivo sem executor" sh -c "cd '$r' && sh '$dir/verifica-red.sh' </dev/null && grep -qx a '$cont' && grep -qx pp '$cont'"
tl_contem "falhava (tests/t_soma.sh)" "fallback: provado pelo CMD_TESTE_ARQUIVO"
prepara_exec; config_extra "$r" "CMD_PREPARAR_TESTE=\"echo pp >> '$cont'\""
soma_em "$r" a_soma.sh
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): a"
tl_espera 0 "fallback: CMD_PREPARAR_TESTE só roda com prova por CMD_TESTE_ARQUIVO ou suíte" sh -c "cd '$r' && sh '$dir/verifica-red.sh' </dev/null && ! grep -qx pp '$cont'"

prepara_exec; config_extra "$r" "TESTE_1_COMANDO=\"sh {} || exit 10\"
TESTE_1_RC_RED=\"10\""
soma_em "$r" a_soma.sh; git -C "$r" add -A; git -C "$r" commit -q -m "test(red): a"
tl_espera 0 "rc_red: código igual ao RC_RED é RED" vrc "$r"
prepara_exec; config_extra "$r" "TESTE_1_COMANDO=\"sh {} || exit 10\"
TESTE_1_RC_RED=\"7\""
soma_em "$r" a_soma.sh; git -C "$r" add -A; git -C "$r" commit -q -m "test(red): a"
tl_espera 1 "rc_red: outro código não é evidência" vrc "$r"
tl_contem "não é evidência no RED" "rc_red: explica"
tl_contem "(código 10, esperado 7)" "rc_red: mostra os códigos"
prepara_exec; config_extra "$r" 'TESTE_1_COMANDO=""'
soma_em "$r" a_soma.sh; git -C "$r" add -A; git -C "$r" commit -q -m "test(red): a"
tl_espera 1 "config: COMANDO vazio bloqueia" vrc "$r"
tl_contem "TESTE_1_COMANDO vazio" "config: aponta a chave"
prepara_exec; config_extra "$r" 'TESTE_1_RC_RED="um"'
soma_em "$r" a_soma.sh; git -C "$r" add -A; git -C "$r" commit -q -m "test(red): a"
tl_espera 1 "config: RC_RED não numérico bloqueia" vrc "$r"
tl_contem "TESTE_1_RC_RED" "config: aponta a chave"

prepara_exec; config_extra "$r" "TESTE_1_COMANDO=\"echo {classe} >> '$cont'; exit 1\""
printf 'package com.x\n\nassert_igual\n' > "$r/tests/a_T.kt"
printf 'assert_igual\n' > "$r/tests/a_U.kt"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): kotlin"
tl_espera 0 "classe: RED com {classe} roda" vrc "$r"
tl_espera 0 "classe: {classe} com package vira pacote.Nome" linhas com.x.a_T 1
tl_espera 0 "classe: sem package vira só o nome" linhas a_U 1
prepara_exec; soma_em "$r" "a_it's soma.sh"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): a"; green_soma "$r"
tl_espera 0 "executor: caminho com espaço e aspas simples intacto em {}" vrc "$r"
tl_contem "falhava (tests/a_it's soma.sh)" "executor: provou o arquivo com aspas"

# RED sem red-junit.sh no commit (anterior à atualização do kit): {kit}/red-junit.sh e caminho relativo funcionam.
prepara_exec; config_extra "$r" "TESTE_1_COMANDO=\"sh {kit}/red-junit.sh 'out/*.xml' -- sh -c 'mkdir -p out && printf \\\"<testsuite><testcase><failure/></testcase></testsuite>\\\" > out/r.xml'\"
TESTE_1_RC_RED=\"1\""
soma_em "$r" a_soma.sh; git -C "$r" add -A; git -C "$r" commit -q -m "test(red): red-junit via {kit}"
tl_espera 0 "red-junit: {kit}/red-junit.sh funciona em RED sem red-junit.sh no commit" vrc "$r"

prepara_exec; config_extra "$r" "TESTE_1_COMANDO=\"sh agentic/mecanismos/scripts/red-junit.sh 'out/*.xml' -- sh -c 'mkdir -p out && printf \\\"<testsuite><testcase><failure/></testcase></testsuite>\\\" > out/r.xml'\"
TESTE_1_RC_RED=\"1\""
soma_em "$r" a_soma.sh; git -C "$r" add -A; git -C "$r" commit -q -m "test(red): red-junit relativo"
tl_espera 0 "red-junit: caminho relativo funciona em RED sem red-junit.sh no commit" vrc "$r"

# Auditoria A1: dois arquivos no mesmo RED, pelo red-junit no mesmo worktree; o XML vermelho do primeiro não prova o
# segundo, que passa.
prepara_exec; config_extra "$r" "TESTE_1_COMANDO=\"sh {kit}/red-junit.sh 'out/*.xml' -- sh {}\"
TESTE_1_RC_RED=\"1\""
printf 'mkdir -p out; printf "<testsuite><testcase><failure/></testcase></testsuite>" > out/A.xml # assert_igual\n' > "$r/tests/a_1.sh"
printf 'mkdir -p out; printf "<testsuite><testcase/></testsuite>" > out/B.xml # assert_igual\n' > "$r/tests/a_2.sh"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): a_1 vermelho, a_2 verde"
tl_espera 1 "red-junit: o XML do primeiro arquivo não prova o segundo" vrc "$r"
tl_contem "PASSAVAM no RED" "red-junit: o segundo passava"
tl_contem "tests/a_2.sh" "red-junit: nomeia o segundo arquivo"

# red-saida.sh pelo verifica-red: ERE com aspas, \[ e | passa pelo eval; o mesmo vale para RED anterior ao kit.
prepara_exec; config_extra "$r" "TESTE_1_COMANDO=\"sh {kit}/red-saida.sh 'Executed [1-9][0-9]* of [0-9]+.*FAILED' 'error TS[0-9]+|\\[ERROR\\]|Executed 0 of 0' -- sh -c 'echo \\\"Executed 1 of 1 (1 FAILED)\\\"; exit 1'\"
TESTE_1_RC_RED=\"1\""
soma_em "$r" a_soma.sh; git -C "$r" add -A; git -C "$r" commit -q -m "test(red): red-saida via {kit}"
tl_espera 0 "red-saida: {kit}/red-saida.sh com RED provado" vrc "$r"

prepara_exec; config_extra "$r" "TESTE_1_COMANDO=\"sh agentic/mecanismos/scripts/red-saida.sh 'FAILED' 'error TS[0-9]+|\\[ERROR\\]' -- sh -c 'echo \\\"[ERROR] TS2304: x\\\"; echo FAILED; exit 1'\"
TESTE_1_RC_RED=\"1\""
soma_em "$r" a_soma.sh; git -C "$r" add -A; git -C "$r" commit -q -m "test(red): red-saida relativo"
tl_espera 1 "red-saida: nada rodou (\\[ERROR\\]) bloqueia o RED, caminho relativo sem red-saida.sh no commit" vrc "$r"
tl_contem "red-saida: red s nada-rodou s -> 126" "red-saida: o resumo chega à saída do verifica-red"

# --- Assinatura por executor e migração das provas pela suíte.
prepara_mig() {
  prepara_exec; config_extra "$r" "TESTE_1_PADROES=\"\"
CMD_TESTE=\"echo s >> '$cont'; sh tests/run.sh\""
  soma_em "$r" a_soma.sh; git -C "$r" add -A; git -C "$r" commit -q -m "test(red): a"
}
prepara_mig
tl_espera 0 "migração: RED provado no degradado" vrc "$r"
tl_espera 0 "migração: a suíte rodou" linhas s 1
config_extra "$r" "TESTE_1_PADROES=\"tests/a_*\"
CMD_TESTE=\"echo S >> '$cont'; sh tests/run.sh\""
tl_espera 0 "migração: prova *suite* de assinatura antiga vale depois de ligar executores" vrc "$r"
tl_contem "provado antes pela suíte (assinatura anterior) (ok)" "migração: diz de onde veio a prova"
tl_espera 0 "migração: nada rodou" sh -c "[ \$(wc -l < '$cont') -eq 1 ]"
tl_espera 0 "migração: AGENTIC_RED_SEM_CACHE=1 refaz pelo executor" sh -c "cd '$r' && AGENTIC_RED_SEM_CACHE=1 sh '$dir/verifica-red.sh' </dev/null && grep -qx 1 '$cont'"
r=$(prepara); cont=$(mktemp); : > "$cont"; config_extra "$r" "CMD_TESTE=\"echo s >> '$cont'; sh tests/run.sh\""
teste_red "$r"; git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"
vrc "$r" >/dev/null
config_extra "$r" "CMD_TESTE=\"echo S >> '$cont'; sh tests/run.sh\""
tl_espera 0 "migração: sem executor, CMD_TESTE novo prova de novo" sh -c "cd '$r' && sh '$dir/verifica-red.sh' </dev/null && grep -qx S '$cont'"

prepara_exec; soma_em "$r" a_soma.sh; soma_em "$r" b_soma.sh
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): a e b"
vrc "$r" >/dev/null
config_extra "$r" "TESTE_2_COMANDO=\"echo 22 >> '$cont'; sh {}\""
tl_espera 0 "assinatura: mudar o executor 2 não refaz a prova do executor 1" sh -c "cd '$r' && sh '$dir/verifica-red.sh' </dev/null && [ \$(grep -cx 1 '$cont') -eq 1 ] && grep -qx 22 '$cont'"
tl_contem "já provado (tests/a_soma.sh) (ok)" "assinatura: o executor 1 veio do cache"
config_extra "$r" "TESTE_1_COMANDO=\"echo 11 >> '$cont'; sh {}\""
tl_espera 0 "assinatura: mudar o executor 1 refaz a prova dele" sh -c "cd '$r' && sh '$dir/verifica-red.sh' </dev/null && grep -qx 11 '$cont' && [ \$(grep -cx 22 '$cont') -eq 1 ]"

# --- Log em agentic/.estado/verifica-red.log.
r=$(prepara); teste_red "$r"; git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"
tl_espera 0 "log: RED provado" vrc "$r"
tl_espera 0 "log: escrito com a seção do arquivo" grep -qF "== RED " "$r/agentic/.estado/verifica-red.log"
tl_espera 0 "log: guarda a saída do teste" grep -qF "esperado 5, obtido 0" "$r/agentic/.estado/verifica-red.log"
tl_espera 0 "log: cabeçalho com o executor" grep -qF "*suite* (CMD_TESTE)" "$r/agentic/.estado/verifica-red.log"
tl_espera 0 "log: rodapé com código e duração" grep -qE "^-- 1 em [0-9]+ s$" "$r/agentic/.estado/verifica-red.log"
tl_espera 0 "log: reescrito na execução seguinte (uma seção só)" sh -c "cd '$r' && AGENTIC_RED_SEM_CACHE=1 sh '$dir/verifica-red.sh' </dev/null && [ \$(grep -c '^== RED ' agentic/.estado/verifica-red.log) -eq 1 ]"
r=$(prepara)
echo 'soma() { echo $(($1 + $2)); }' > "$r/src/soma.sh"
git -C "$r" add -A; git -C "$r" commit -q -m "feat: soma antes do teste"
teste_red "$r"; echo 'echo saida-do-teste-que-passava' >> "$r/tests/run.sh"
git -C "$r" add -A; git -C "$r" commit -q -m "test(red): soma"
tl_espera 1 "log: RED que passava bloqueia e repete o trecho" vrc "$r"
tl_contem "últimas 40 linhas" "log: anuncia o trecho repetido"
tl_contem "saida-do-teste-que-passava" "log: repete a saída da execução"

# --- Série do PR por intent (AGENTIC_SERIE): o vínculo vale para cada task da série, com os CA de cada uma.
# serie_vinc <linha-CA-da-task-002>: repo do vinculo (task 001, RED toca tests/a.sh e tests/b.sh) com a task 002.
serie_vinc() {
  vinculo '- CA1 (R1): a → test: tests/a.sh::um'
  printf '# Task 002\n**Branch:** feat/soma-2\n**Base:** feat/soma\n\n## Critérios de pronto\n%s\n' "$1" \
    > "$r/agentic/projeto/specs/x/tasks/002-y.md"
  git -C "$r" add -A; git -C "$r" commit -q -m "docs: task 002"
}
vs() { sh -c "cd '$1' && AGENTIC_SERIE='agentic/projeto/specs/x/tasks/001-x.md
agentic/projeto/specs/x/tasks/002-y.md' && export AGENTIC_SERIE && sh '$dir/verifica-red.sh'"; }
serie_vinc '- CA1 (R1): b → test: tests/b.sh::dois'
tl_espera 0 "série: CA1 de cada task anotado no próprio teste" vs "$r"
serie_vinc '- CA1 (R1): z → test: tests/z.sh::z'
tl_espera 1 "série: CA da task 002 aponta teste que nenhum RED tocou" vs "$r"
tl_contem "tests/z.sh" "série: nomeia o arquivo"
tl_contem "002-y.md" "série: nomeia a task"
tl_espera 0 "sem AGENTIC_SERIE: só a task da branch" vv "$r"
# Teste criado pelo RED de uma task anterior da série: a task seguinte o cita com → test: (o RED da série o tocou).
serie_vinc '- CA1 (R1): a de novo → test: tests/a.sh::um'
tl_espera 0 "série: task seguinte cita com → test: o teste do RED da anterior" vs "$r"
serie_vinc '- CA1 (R1): a de novo → test (existente): tests/a.sh::um'
tl_espera 1 "série: existente para teste criado por RED da série bloqueia" vs "$r"
tl_contem "na série, use → test:" "série: a mensagem aponta a forma certa"

# --- Contagem de asserções em lote: um git grep por revisão, e não um por arquivo (a etapa crescia com a série).
# lote <repo>: roda o verifica-red com um git que registra em <repo>/.git/greps cada "git grep" chamado.
lote() {
  mkdir -p "$1/.git/bin"
  printf '#!/bin/sh\nfor a in "$@"; do [ "$a" = grep ] && echo "$*" >> "%s"; done\nexec "%s" "$@"\n' "$1/.git/greps" "$(command -v git)" > "$1/.git/bin/git"
  chmod +x "$1/.git/bin/git"; : > "$1/.git/greps"
  ( cd "$1" && PATH="$1/.git/bin:$PATH" sh "$dir/verifica-red.sh" ) </dev/null
}
r=$(prepara_multi); modo_arquivo "$r"
for f in t_a.sh t_b.sh "t com espaço e ação.sh"; do grava_t "$r" "$f" "soma 2 3|5" "soma 1 1|2"; done
commita "$r" "test(red): soma em três arquivos"; green_soma "$r"
tl_espera 0 "lote: três arquivos, um com espaço e acento, passam" lote "$r"
tl_contem "falhava (tests/t com espaço e ação.sh) (ok)" "lote: o arquivo com espaço e acento foi provado"
tl_espera 0 "lote: um git grep de asserção por revisão (RED e HEAD)" sh -c "[ \"\$(grep -c ' grep -c ' '$r/.git/greps')\" -eq 2 ]"
# Os outros dois são da chave de conteúdo (quem cita a documentação), um par por RED.
tl_espera 0 "lote: nenhum git grep por arquivo" sh -c "[ \"\$(wc -l < '$r/.git/greps')\" -eq 4 ]"
grava_t "$r" "t com espaço e ação.sh" "soma 2 3|5"
commita "$r" "test: tira asserção"
tl_espera 1 "lote: asserção tirada do arquivo com espaço e acento bloqueia" lote "$r"
tl_contem "em tests/t com espaço e ação.sh: 3 -> 2" "lote: nomeia o arquivo e as contagens"

# --- Prova só dos RED da task (AGENTIC_BASE_TASK), com a conferência barata na série inteira.
# serie_prova <linha-CA-da-task-002>: task 001 com RED, GREEN e Ruling R-1 na branch feat/soma; a branch feat/soma-2 (task
# 002) sai dela. $bt = base da task 002; $cont registra cada arquivo de teste executado.
serie_prova() {
  r=$(prepara_multi); cont=$(mktemp); : > "$cont"
  git -C "$r" branch -f main HEAD # o teste antigo já está na principal
  config_extra "$r" "PR_POR=intent
CMD_TESTE_ARQUIVO=\"echo {} >> '$cont'; sh {}\""
  mkdir -p "$r/agentic/projeto/specs/x/tasks"
  printf '# Task 001\n**Branch:** feat/soma\n\n## Critérios de pronto\n- CA1 (R1): soma → test: tests/t_soma.sh::soma\n' \
    > "$r/agentic/projeto/specs/x/tasks/001-x.md"
  printf '# Task 002\n**Branch:** feat/soma-2\n**Base:** feat/soma\n\n## Critérios de pronto\n%s\n' "$1" \
    > "$r/agentic/projeto/specs/x/tasks/002-y.md"
  ruling "$r" R-1
  grava_t "$r" t_soma.sh "soma 2 3|5" "soma 1 1|2"
  commita "$r" "test(red): soma"; green_soma "$r"
  git -C "$r" checkout -q -b feat/soma-2; bt=$(git -C "$r" rev-parse HEAD)
}
# vt <repo> [base-da-task]: o verifica-red como a prova da task 002 o chama.
vt() {
  ( cd "$1" && AGENTIC_BASE_TASK=${2:-} AGENTIC_TASK=agentic/projeto/specs/x/tasks/002-y.md \
      AGENTIC_SERIE='agentic/projeto/specs/x/tasks/001-x.md
agentic/projeto/specs/x/tasks/002-y.md' sh "$dir/verifica-red.sh" ) </dev/null
}
serie_prova '- CA1 (R1): dobro → test: tests/t_dobro.sh::dobro
- CA2 (R1): antigo → test (existente): tests/t_velho.sh::velho; tests/t_velho.sh::outro'
grava_t "$r" t_dobro.sh "triplo 2|6"; commita "$r" "test(red): triplo"
tl_espera 0 "prova da task: o RED da task 002 falhava, passa" vt "$r" "$bt"
tl_contem "falhava (tests/t_dobro.sh) (ok)" "prova da task: prova o RED da task"
tl_nao_contem "t_soma.sh" "prova da task: não fala do RED da task 001"
tl_espera 0 "prova da task: o teste da task 001 não rodou" linhas tests/t_soma.sh 0
tl_espera 0 "sem AGENTIC_BASE_TASK: prova a série inteira" vt "$r"
tl_espera 0 "sem AGENTIC_BASE_TASK: o teste da task 001 rodou" linhas tests/t_soma.sh 1
tl_espera 1 "AGENTIC_BASE_TASK inválida bloqueia" vt "$r" naoexiste
tl_contem "naoexiste" "AGENTIC_BASE_TASK inválida: diz qual"
testes_da() { ( cd "$1" && sh "$dir/verifica-red.sh" --testes "$2" ) </dev/null; }
tl_espera 0 "--testes: lista os arquivos citados" testes_da "$r" agentic/projeto/specs/x/tasks/002-y.md
tl_espera 0 "--testes: novo e existente, sem repetir, um por linha" sh -c "[ \"\$(cd '$r' && sh '$dir/verifica-red.sh' --testes agentic/projeto/specs/x/tasks/002-y.md)\" = 'tests/t_dobro.sh
tests/t_velho.sh' ]"
tl_espera 1 "--testes: task inexistente bloqueia" testes_da "$r" agentic/projeto/specs/x/tasks/009-z.md
# Anotação fora de linha de CA<n>: não regressão sem critério na spec, ou continuação de um CA na linha de baixo.
printf '# Task 003\n\n## Critérios de pronto\n%s\n\n## Rulings\n- R-1: → test: tests/t_fora.sh::x\n' \
  '- CA1 (R1): dobro → test: tests/t_dobro.sh::dobro
  → test: tests/t_abaixo.sh::a
- Regra pura → test: tests/t_um.sh::um; dois → test (existente): tests/t_dois.sh::a; b
- Sem automatizar. → test: nenhum (humano:2026-01-01 N1)
<!-- - Exemplo → test: tests/t_comentado.sh::x -->' > "$r/agentic/projeto/specs/x/tasks/003-z.md"
tl_espera 0 "--testes: lê também a anotação em linha sem CA" sh -c "[ \"\$(cd '$r' && sh '$dir/verifica-red.sh' --testes agentic/projeto/specs/x/tasks/003-z.md | sort | tr '\n' ' ')\" = 'tests/t_abaixo.sh tests/t_dobro.sh tests/t_dois.sh tests/t_um.sh ' ]"
for ruim in 'tests/t_velho.sh' 'tests/t_velho.sh (7 testes) e tests/t_dobro.sh' ''; do
  printf '# Task 003\n\n## Critérios de pronto\n- CA1 (R1): dobro → test: tests/t_dobro.sh::dobro\n- Fica igual → test (existente): %s\n' "$ruim" \
    > "$r/agentic/projeto/specs/x/tasks/003-z.md"
  tl_espera 1 "--testes: anotação sem CA que não dá para ler bloqueia ('$ruim')" testes_da "$r" agentic/projeto/specs/x/tasks/003-z.md
  tl_contem "- Fica igual → test (existente):" "--testes: mostra a linha ('$ruim')"
done
rm -f "$r/agentic/projeto/specs/x/tasks/003-z.md"

# A task 002 tira asserção do teste da 001: a contagem segue na série, e a referência registrada na 001 autoriza.
grava_t "$r" t_soma.sh "soma 2 3|5"; commita "$r" "test: soma enxuta"
tl_espera 1 "prova da task: asserção tirada do teste da task 001 bloqueia" vt "$r" "$bt"
tl_contem "em tests/t_soma.sh: 3 -> 2" "prova da task: nomeia o arquivo da task 001"
git -C "$r" commit -q --amend -m "test: soma enxuta (R-1)" -m "Assercoes-removidas: tests/t_soma.sh 1 (R-1)"
tl_espera 0 "prova da task: remoção autorizada por Ruling registrada na task 001 passa" vt "$r" "$bt"

# Task sem test(red): próprio, que só cita teste herdado da série.
serie_prova '- CA1 (R1): soma de novo → test: tests/t_soma.sh::soma'
echo '# nota' >> "$r/src/soma.sh"; commita "$r" "feat(green): mais"
tl_espera 0 "RED herdado: task sem RED próprio passa" vt "$r" "$bt"
tl_contem "RED herdado: tests/t_soma.sh" "RED herdado: nomeia o arquivo"
tl_espera 0 "RED herdado: não prova de novo" linhas tests/t_soma.sh 0

# Linha sem CA não vira RED herdado: código com CA a provar e sem RED continua bloqueado.
serie_prova '- CA1 (R1): dobro
- Não regressão → test: tests/t_soma.sh::soma'
echo '# nota' >> "$r/src/soma.sh"; commita "$r" "feat(green): nota"
tl_espera 1 "sem CA: teste herdado citado fora de CA não dispensa o RED da task" vt "$r" "$bt"
tl_contem "sem nenhum test(red):" "sem CA: diz que falta o RED"

# --- Código da task sem RED próprio nem herdado: a série tem RED, a task não.
serie_prova '- CA1 (R1): dobro'
echo '# nota' >> "$r/src/soma.sh"; commita "$r" "feat(green): dobro"
tl_espera 1 "GREEN sem RED na task: CA sem anotação e código bloqueiam" vt "$r" "$bt"
tl_contem "002-y.md tem CA e a branch tem código sem nenhum test(red):" "GREEN sem RED na task: nomeia a task"
tl_contem "$(git -C "$r" rev-parse --short=7 HEAD)" "GREEN sem RED na task: nomeia o commit"
tl_espera 0 "GREEN sem RED na task: sem AGENTIC_BASE_TASK, só o aviso de sempre" vt "$r"
serie_prova '- CA1 (R1): dobro'
commita "$r" "docs: nada"; git -C "$r" commit -q --allow-empty -m "docs: nada"
tl_espera 0 "GREEN sem RED na task: só documentação passa" vt "$r" "$bt"
serie_prova '- CA1 (R1): manual → test: nenhum (humano:2026-01-01 N1)'
echo '# nota' >> "$r/src/soma.sh"; commita "$r" "feat(green): manual"
tl_espera 0 "GREEN sem RED na task: só CA nenhum passa" vt "$r" "$bt"

tl_fim

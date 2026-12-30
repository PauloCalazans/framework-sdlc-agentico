#!/bin/sh
# Testes da prova achada pelo conteúdo (lib-prova.sh, prova_conteudo), dos casos e motivos guardados com ela e da parada no
# primeiro arquivo sem caso, no verifica-red.sh e no verifica-green.sh. Projeto mínimo; os "testes" são .py rodados pelo sh.
dir=$(cd "$(dirname "$0")" && pwd)
. "$dir/testlib.sh"

commita() { git -C "$1" add -A; git -C "$1" commit -q -m "$2"; }
emenda() { git -C "$1" add -A; git -C "$1" commit -q --amend --no-edit; }
# prepara [config]: branch x/001 com a task e o apoio; $cont registra cada execução ("<arquivo>").
prepara() {
  r=$(tl_repo); cont=$(mktemp); : > "$cont"
  mkdir -p "$r/agentic/projeto/specs/x/tasks" "$r/src" "$r/tests"
  printf 'DIRS_TESTE="tests/"\nMARCADOR_ASSERCAO="assert_igual"\nCMD_TESTE="sh tests/tudo"\n%s\n' \
    "${1-CMD_TESTE_ARQUIVO=\"echo {\} >> @CONT@; sh {\}\"}" | sed "s#{\\\\}#{}#g; s#@CONT@#'$cont'#g" > "$r/agentic/config"
  printf 'agentic/.estado/\n' > "$r/.gitignore"
  printf 'um() { echo 0; }\n' > "$r/src/f.sh"
  printf '. ./src/f.sh\n' > "$r/tests/apoio.sh"
  printf '# Guia\n' > "$r/README.md"
  commita "$r" base
  git -C "$r" checkout -q -b x/001
  printf '# T1\n**Branch:** x/001\n\n## Critérios de pronto\n- CA1 (R1): um → test: tests/test_a.py::um\n' > "$r/$t1"
  commita "$r" "docs: task"
}
t1=agentic/projeto/specs/x/tasks/001-a.md
# Configuração com executor e JUnit, para os casos e motivos.
casos="$(printf 'TESTE_1_PADROES="tests/*.py"\nTESTE_1_COMANDO="echo {} >> @CONT@; sh {kit}/red-junit.sh o.xml -- sh {}"\nTESTE_1_RC_RED="1"')"
# teste <arquivo> [linha extra]: teste que falha enquanto um() não devolve 1.
teste() {
  printf '%s\n. ./tests/apoio.sh\nassert_igual() { [ "$1" = "$2" ] || { echo "esperado $2, obtido $1"; exit 1; }; }\nassert_igual "$(um)" 1\n' \
    "${2-#}" > "$r/$1"
}
tres() { teste tests/test_a.py; teste tests/test_b.py; teste tests/test_c.py "${1-#}"; commita "$r" "test(red): tres"; }
vr() { ( cd "$r" && sh "$dir/verifica-red.sh" ) </dev/null; }
vg() { ( cd "$r" && sh "$dir/verifica-green.sh" "$t1" ) </dev/null; }
# rodaram <arquivos…>: exatamente estes rodaram desde a última chamada, nesta ordem.
rodaram() { rd=$(tr '\n' ' ' < "$cont"); : > "$cont"; [ "$rd" = "$*${1:+ }" ] || { echo "rodaram: $rd"; return 1; }; }
a=tests/test_a.py; b=tests/test_b.py; c=tests/test_c.py

# RED: a emenda de um arquivo só refaz a prova dele.
prepara; tres
tl_espera 0 "red: os três falham" vr
tl_espera 0 "red: os três rodaram" rodaram $a $b $c
echo '# retoque' >> "$r/$b"; emenda "$r"
tl_espera 0 "red: retoque num arquivo passa" vr
tl_espera 0 "red: só o retocado rodou" rodaram $b
tl_espera 0 "red: de novo no mesmo commit" vr
tl_contem "já provado ($a) (ok)" "red: diz que o vizinho já estava provado"
tl_espera 0 "red: nada rodou no mesmo commit" rodaram
printf '\nNota.\n' >> "$r/$t1"; emenda "$r"
tl_espera 0 "red: emenda só no documento passa" vr
tl_espera 0 "red: documento não refaz nada" rodaram
teste tests/test_d.py; emenda "$r"
tl_espera 0 "red: arquivo novo passa" vr
tl_espera 0 "red: só o novo rodou" rodaram tests/test_d.py
tl_espera 0 "red: AGENTIC_RED_SEM_CACHE=1 passa" env AGENTIC_RED_SEM_CACHE=1 sh -c "cd '$r' && sh '$dir/verifica-red.sh'" </dev/null
tl_espera 0 "red: AGENTIC_RED_SEM_CACHE=1 refaz tudo" rodaram $a $b $c tests/test_d.py

# RED: o que o teste usa mudou.
echo '# nota' >> "$r/tests/apoio.sh"; emenda "$r"
tl_espera 0 "red: apoio mudado passa" vr
tl_espera 0 "red: apoio mudado refaz todos" rodaram $a $b $c tests/test_d.py
git -C "$r" checkout -q main; echo '# nota' >> "$r/src/f.sh"; commita "$r" "feat: producao"
git -C "$r" checkout -q x/001; git -C "$r" rebase -q main >/dev/null 2>&1
tl_espera 0 "red: rebase sobre produção mudada passa" vr
tl_espera 0 "red: produção mudada refaz todos" rodaram $a $b $c tests/test_d.py
sed -i 's/; sh {}/; sh -e {}/' "$r/agentic/config"; git -C "$r" update-index --assume-unchanged agentic/config
tl_espera 0 "red: comando mudado passa" vr
tl_espera 0 "red: comando mudado refaz todos" rodaram $a $b $c tests/test_d.py

# RED: teste citado por outro é dependência.
prepara; tres '# from test_a import x'
tl_espera 0 "citado: os três falham" vr; : > "$cont"
echo '# retoque' >> "$r/$a"; emenda "$r"
tl_espera 0 "citado: retoque no citado passa" vr
tl_espera 0 "citado: retoque no citado refaz todos" rodaram $a $b $c
echo '# retoque' >> "$r/$b"; emenda "$r"
tl_espera 0 "citado: retoque em quem ninguém cita passa" vr
tl_espera 0 "citado: só ele roda" rodaram $b

# RED: nome que contém o de outro, conftest e linguagem fora da lista contam como dependência.
prepara; teste $a; teste tests/test_a_b.py; teste tests/conftest.py; teste tests/x_test.go; commita "$r" "test(red): q"
tl_espera 0 "dependência: falham" vr; : > "$cont"
echo '# retoque' >> "$r/tests/conftest.py"; emenda "$r"
tl_espera 0 "dependência: conftest passa" vr
tl_espera 0 "dependência: conftest refaz todos" rodaram tests/conftest.py $a tests/test_a_b.py tests/x_test.go
echo '# retoque' >> "$r/tests/x_test.go"; emenda "$r"
tl_espera 0 "dependência: go passa" vr
tl_espera 0 "dependência: go refaz todos" rodaram tests/conftest.py $a tests/test_a_b.py tests/x_test.go
echo '# usa test_a_b' >> "$r/tests/apoio.sh"; emenda "$r"
tl_espera 0 "dependência: apoio passa" vr; : > "$cont"
echo '# retoque' >> "$r/tests/test_a_b.py"; emenda "$r"
tl_espera 0 "dependência: citado de nome maior passa" vr
tl_espera 0 "dependência: o nome maior não se perde no menor" rodaram tests/conftest.py $a tests/test_a_b.py tests/x_test.go

# RED: teste que lê documentação depende dela; os outros não.
prepara; teste $a '# rota "/docs", que não é a pasta'; teste $b '# le docs/guia.md'; teste tests/test_p.py '# le agentic/projeto/x.md'; teste $c '# Path("..", "docs")'; mkdir -p "$r/docs"; echo um > "$r/docs/guia.md"; commita "$r" "test(red): doc"
tl_espera 0 "doc: falham" vr; : > "$cont"
printf '\nNota.\n' >> "$r/$t1"; emenda "$r"
tl_espera 0 "doc: emenda na task passa" vr
tl_espera 0 "doc: a task só refaz quem cita agentic/projeto" rodaram tests/test_p.py
echo dois >> "$r/docs/guia.md"; emenda "$r"
tl_espera 0 "doc: emenda passa" vr
tl_espera 0 "doc: só quem cita docs/ roda; a rota /docs não conta" rodaram $b $c tests/test_p.py
# O apoio, com ou sem asserção, a produção e a configuração que citam a documentação levam todos; a task, não.
for q in "tests/apoio.sh:# le docs/guia.md" "tests/apoio.sh:# assert_igual docs/guia.md" "src/f.sh:# cat docs/guia.md" "pom.xml:dir: docs"; do
  prepara; echo "${q#*:}" >> "$r/${q%%:*}"; mkdir -p "$r/docs"; echo um > "$r/docs/guia.md"
  git -C "$r" add -A; git -C "$r" commit -q -m "chore: base"; teste $a; commita "$r" "test(red): doc"
  tl_espera 0 "doc em $q: falha" vr; : > "$cont"
  printf '\nNota.\n' >> "$r/$t1"; emenda "$r"
  tl_espera 0 "doc em $q: emenda na task passa" vr
  tl_espera 0 "doc em $q: a task não refaz" rodaram
  echo dois >> "$r/docs/guia.md"; emenda "$r"
  tl_espera 0 "doc em $q: emenda no documento passa" vr
  tl_espera 0 "doc em $q: o documento refaz" rodaram $a
done
# O caso que não pode passar: com o documento mudado, o teste do RED passa a passar.
prepara; mkdir -p "$r/docs"; echo 0 > "$r/docs/taxa.txt"; echo 'um() { cat docs/taxa.txt; }' > "$r/src/f.sh"; commita "$r" "chore: base"
teste $a; commita "$r" "test(red): a"; tl_espera 0 "doc na produção: falha" vr
echo 1 > "$r/docs/taxa.txt"; emenda "$r"
tl_espera 1 "doc na produção: o RED que passou a passar bloqueia" vr
tl_contem "PASSAVAM" "doc na produção: explica"
tl_espera 0 "bloqueio: não sobra o red-casos de outra prova" sh -c "[ ! -e '$r/agentic/.estado/red-casos.txt' ]"

# Erro de vínculo para antes da prova: o red-casos da execução anterior também não fica.
prepara; teste $a; commita "$r" "test(red): a"; vr >/dev/null 2>&1
printf -- '- CA2 (R1): dois → test: tests/nao_existe.py::x\n' >> "$r/$t1"; commita "$r" "docs: task"
tl_espera 1 "vínculo: bloqueia" vr
tl_espera 0 "vínculo: não sobra o red-casos anterior" sh -c "[ ! -e '$r/agentic/.estado/red-casos.txt' ]"

# git grep que falha não é "ninguém cita": sem chave, prova de novo.
prepara; tres; vr >/dev/null 2>&1; : > "$cont"; echo '# retoque' >> "$r/$b"; emenda "$r"
falso=$(mktemp -d); real=$(command -v git)
printf '#!/bin/sh\ncase " $* " in *" grep -I "*) exit 128 ;; esac\nexec "%s" "$@"\n' "$real" > "$falso/git"; chmod +x "$falso/git"
tl_espera 0 "grep falho: passa" env PATH="$falso:$PATH" sh -c "cd '$r' && sh '$dir/verifica-red.sh'" </dev/null
tl_espera 0 "grep falho: refaz todos" rodaram $a $b $c

# RED que passou a passar não se aproveita da prova do vizinho.
prepara; tres; tl_espera 0 "passa: falham" vr; : > "$cont"
printf 'exit 0 # assert_igual\n' > "$r/$b"; emenda "$r"
tl_espera 1 "passa: o arquivo que virou verde bloqueia" vr
tl_contem "PASSAVAM" "passa: explica"
tl_espera 0 "passa: só ele rodou" rodaram $b

# GREEN: o mesmo, por conteúdo.
prepara; tres; vr >/dev/null 2>&1; sed -i 's/echo 0/echo 1/' "$r/src/f.sh"; commita "$r" "feat(green): um"; : > "$cont"
tl_espera 0 "green: passam" vg
tl_espera 0 "green: os três rodaram" rodaram $a $b $c
printf '\nNota.\n' >> "$r/$t1"; commita "$r" "docs: task"
tl_espera 0 "green: documento passa" vg
tl_contem "já provado ($b) (ok)" "green: diz que já estava provado"
tl_espera 0 "green: documento não refaz nada" rodaram
echo '# retoque' >> "$r/$c"; commita "$r" "test: retoque"
tl_espera 0 "green: retoque passa" vg
tl_espera 0 "green: só o retocado rodou" rodaram $c
echo '# nota' >> "$r/src/f.sh"; commita "$r" "refactor: nota"
tl_espera 0 "green: produção passa" vg
tl_espera 0 "green: produção refaz todos" rodaram $a $b $c
printf '\nMais.\n' >> "$r/$t1"; commita "$r" "docs: task"
tl_espera 0 "green: AGENTIC_VERIFY_SEM_CACHE=1 passa" env AGENTIC_VERIFY_SEM_CACHE=1 sh -c "cd '$r' && sh '$dir/verifica-green.sh' $t1" </dev/null
tl_espera 0 "green: AGENTIC_VERIFY_SEM_CACHE=1 refaz todos" rodaram $a $b $c

# Casos e motivos: do JUnit, também do arquivo reaproveitado; sem relatório, o fim da saída.
junit() { printf '# %s\necho "<testsuite><testcase classname=\\"m\\" name=\\"%s\\"><failure message=\\"%s\\"/></testcase></testsuite>" > o.xml # assert_igual\n' "$4" "$2" "$3" > "$r/$1"; }
rc_casos() { cat "$r/agentic/.estado/red-casos.txt"; }
prepara "$casos"; junit $a caso_um "esperado 1&#10;obtido 0" x; junit $b caso_dois "sem saldo" x; commita "$r" "test(red): ab"
tl_espera 0 "casos: falham" vr
tl_contem "agentic/.estado/red-casos.txt" "casos: diz onde estão"
tl_espera 0 "casos: o arquivo existe" rc_casos
tl_contem "m::caso_um: esperado 1" "casos: caso e primeira linha do motivo"
tl_contem "m::caso_dois: sem saldo" "casos: do segundo arquivo"
tl_nao_contem "obtido 0" "casos: só a primeira linha"
junit $b caso_tres "sem limite" y; emenda "$r"; : > "$cont"
tl_espera 0 "casos: retoque passa" vr
tl_espera 0 "casos: só o retocado rodou" rodaram $b
tl_espera 0 "casos: arquivo depois do retoque" rc_casos
tl_contem "m::caso_um: esperado 1" "casos: o reaproveitado mantém o motivo"
tl_contem "m::caso_tres: sem limite" "casos: o retocado traz o novo"
tl_nao_contem "caso_dois" "casos: o motivo velho saiu"
AGENTIC_RED_SEM_CACHE=1; export AGENTIC_RED_SEM_CACHE; vr >/dev/null 2>&1; unset AGENTIC_RED_SEM_CACHE
vr >/dev/null 2>&1
tl_espera 0 "casos: refeito, não repete o caso" sh -c "[ \"\$(grep -c caso_um '$r/agentic/.estado/red-casos.txt')\" -eq 1 ]"
prepara; teste $a; commita "$r" "test(red): a"; vr >/dev/null 2>&1
tl_espera 0 "casos: sem relatório por caso" rc_casos
tl_contem "esperado 1, obtido 0" "casos: vai o fim da saída"

# Primeiro arquivo sem caso nenhum: os outros do executor não rodam; os de outro executor, sim.
prepara "$(printf 'TESTE_1_PADROES="tests/*.py"\nTESTE_1_COMANDO="echo {} >> @CONT@; echo sem banco; exit 126"\nTESTE_2_PADROES="tests/*.js"\nTESTE_2_COMANDO="echo {} >> @CONT@; exit 1"')"
teste $a; teste $b; teste tests/z.js; teste $c; commita "$r" "test(red): q"
tl_espera 1 "ambiente: bloqueia" vr
tl_contem "sem banco" "ambiente: mostra o erro"
tl_contem "2 arquivo(s) do executor 1 não rodaram" "ambiente: diz quantos ficaram"
tl_contem "falhava (tests/z.js)" "ambiente: o outro executor roda"
tl_espera 0 "ambiente: só o primeiro de cada executor" rodaram $a tests/z.js
prepara 'CMD_TESTE_ARQUIVO="echo {\} >> @CONT@; nao-existe-xyz"'
tres
tl_espera 1 "ambiente: comando inexistente bloqueia" vr
tl_espera 0 "ambiente: comando inexistente roda uma vez" rodaram $a
prepara 'CMD_TESTE_ARQUIVO="echo caiu o banco; exit 130"'; teste $a; commita "$r" "test(red): a"
tl_espera 0 "interrompido: mantém o veredicto" vr
tl_espera 0 "interrompido: o motivo também fica registrado" rc_casos
tl_contem "caiu o banco" "interrompido: com o fim da saída"
# 126 depois de um que rodou é do arquivo: os seguintes rodam.
prepara 'CMD_TESTE_ARQUIVO="echo {\} >> @CONT@; ! grep -q SEMCASO {\} || exit 126; sh {\}"'
teste $a; teste $b '# SEMCASO'; teste $c; commita "$r" "test(red): q"
tl_espera 1 "ambiente: 126 no segundo bloqueia" vr
tl_espera 0 "ambiente: e o terceiro roda" rodaram $a $b $c
sed -i 's/echo 0/echo 1/' "$r/src/f.sh"; commita "$r" "feat(green): um"
tl_espera 1 "ambiente: GREEN com 126 no segundo bloqueia" vg
tl_espera 0 "ambiente: GREEN roda os três" rodaram $a $b $c
sed -i 's/! grep.*exit 126;/echo sem banco; exit 126;/' "$r/agentic/config"; git -C "$r" update-index --assume-unchanged agentic/config
tl_espera 1 "ambiente: GREEN sem caso no primeiro bloqueia" vg
tl_contem "2 arquivo(s) do CMD_TESTE_ARQUIVO não rodaram" "ambiente: GREEN diz quantos ficaram"
tl_contem "sem banco" "ambiente: GREEN mostra o erro"
tl_espera 0 "ambiente: GREEN roda só o primeiro" rodaram $a
tl_fim

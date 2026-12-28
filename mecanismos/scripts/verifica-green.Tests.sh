#!/bin/sh
# Testes do verifica-green.sh com um projeto mínimo em sh (independe de stack).
dir=$(cd "$(dirname "$0")" && pwd)
. "$dir/testlib.sh"

commita() { git -C "$1" add -A; git -C "$1" commit -q -m "$2"; }
# teste <repo> <arquivo> <função> <esperado>: teste que carrega src/ e falha enquanto a função não devolve o esperado.
teste() {
  mkdir -p "$1/$(dirname "$2")"
  printf '. ./src/f.sh\nassert_igual() { [ "$1" = "$2" ] || { echo "esperado $2, obtido $1"; exit 1; }; }\nassert_igual "$(%s)" %s\n' \
    "$3" "$4" > "$1/$2"
}
# prepara <linhas-CA> [linhas-de-config]: série de duas tasks; tests/t_um.sh é o RED da 001, já verde, e a branch x/002
# (task 002, com os CA dados) sai dali. $cont registra cada execução de teste ("<arquivo>"), preparo ("preparo") e suíte.
prepara() {
  r=$(tl_repo); cont=$(mktemp); : > "$cont"
  mkdir -p "$r/agentic/projeto/specs/x/tasks" "$r/src"
  printf 'PR_POR="intent"\nDIRS_TESTE="tests/"\nMARCADOR_ASSERCAO="assert_igual"\nCMD_TESTE="echo suite >> %s"\n%s\n' "'$cont'" \
    "${2-$por_arquivo}" | sed "s#@CONT@#'$cont'#g" > "$r/agentic/config"
  printf 'agentic/.estado/\n' > "$r/.gitignore"
  printf 'um() { echo 0; }\ndois() { echo 0; }\ntres() { echo 0; }\n' > "$r/src/f.sh"
  teste "$r" tests/t_velho.sh "echo 7" 7
  commita "$r" base
  git -C "$r" checkout -q -b x/001
  printf '# T1\n**Branch:** x/001\n\n## Critérios de pronto\n- CA1 (R1): um → test: tests/t_um.sh::um\n' > "$r/agentic/projeto/specs/x/tasks/001-a.md"
  printf '# T2\n**Branch:** x/002\n**Base:** x/001\n\n## Critérios de pronto\n%s\n' "$1" > "$r/$t2"
  commita "$r" "docs: tasks"
  teste "$r" tests/t_um.sh um 1; commita "$r" "test(red): um"
  sed -i 's/^um.*/um() { echo 1; }/' "$r/src/f.sh"; commita "$r" "feat(green): um"
  git -C "$r" checkout -q -b x/002
}
t2=agentic/projeto/specs/x/tasks/002-b.md
por_arquivo='CMD_TESTE_ARQUIVO="echo {} >> @CONT@; sh {}"'
vg() { ( cd "$1" && sh "$dir/verifica-green.sh" "$t2" ) </dev/null; }
rodou() { [ "$(grep -cxF -- "$1" "$cont")" -eq "$2" ]; }
verde() { sed -i "s/^$2.*/$2() { echo $3; }/" "$1/src/f.sh"; commita "$1" "feat(green): $2"; }

# Passa e falha; todos rodam, mesmo depois de uma falha.
prepara '- CA1 (R1): dois → test: tests/t_dois.sh::dois; tests/t_tres.sh::tres'
teste "$r" tests/t_dois.sh dois 2; teste "$r" tests/t_tres.sh tres 3; commita "$r" "test(red): dois e tres"
verde "$r" tres 3
tl_espera 1 "falha: um dos dois testes da task não passa em HEAD" vg "$r"
tl_contem "tests/t_dois.sh falha" "falha: nomeia o arquivo"
tl_contem "esperado 2, obtido 0" "falha: mostra a saída do teste"
tl_contem "passa (tests/t_tres.sh) (ok)" "falha: o segundo arquivo rodou depois da falha do primeiro"
tl_nao_contem "t_um.sh" "falha: o teste da task 001 não entra"
verde "$r" dois 2
tl_espera 0 "passa: os testes da task passam em HEAD" vg "$r"
tl_contem "passa (tests/t_dois.sh) (ok)" "passa: diz qual"
tl_espera 0 "passa: a suíte inteira não rodou" rodou suite 0
tl_espera 0 "passa: nenhum worktree sobra" sh -c "[ \"\$(git -C '$r' worktree list | wc -l)\" -eq 1 ]"

# Reaproveitamento: mesma árvore, arquivo e caminho de prova.
: > "$cont"
tl_espera 0 "reaproveita: mesmo commit passa" vg "$r"
tl_contem "já provado (tests/t_dois.sh) (ok)" "reaproveita: diz que já estava provado"
tl_espera 0 "reaproveita: nada rodou" rodou tests/t_dois.sh 0
tl_espera 0 "reaproveita: AGENTIC_VERIFY_SEM_CACHE=1 refaz" env AGENTIC_VERIFY_SEM_CACHE=1 sh -c "cd '$r' && sh '$dir/verifica-green.sh' $t2" </dev/null
tl_espera 0 "reaproveita: rodou de novo" rodou tests/t_dois.sh 1
echo '# nota' >> "$r/src/f.sh"; commita "$r" "refactor: nota"
tl_espera 0 "reaproveita: commit com outra árvore passa" vg "$r"
tl_espera 0 "reaproveita: outra árvore roda de novo" rodou tests/t_dois.sh 2
printf 'CMD_TESTE_ARQUIVO="echo {} >> %s; sh -e {}"\n' "'$cont'" >> "$r/agentic/config"; git -C "$r" update-index --assume-unchanged agentic/config
tl_espera 0 "reaproveita: comando mudado passa" vg "$r"
tl_espera 0 "reaproveita: comando mudado roda de novo, na mesma árvore" rodou tests/t_dois.sh 3

# Árvore suja: a prova é do commit.
prepara '- CA1 (R1): um de novo → test: tests/t_um.sh::um'
tl_espera 0 "herdado: teste do RED de uma task anterior, citado na task, é provado" vg "$r"
tl_espera 0 "herdado: rodou" rodou tests/t_um.sh 1
echo '# nota' >> "$r/$t2"
tl_espera 0 "suja: mudança só em agentic/projeto/ não bloqueia" vg "$r"
echo '# nota' >> "$r/src/f.sh"
tl_espera 1 "suja: mudança não commitada em produção bloqueia" vg "$r"
tl_contem "src/f.sh" "suja: nomeia o arquivo"

# Existente, só nenhum, citado que sumiu.
prepara '- CA1 (R1): velho → test (existente): tests/t_velho.sh::velho'
tl_espera 0 "existente: teste citado é provado" vg "$r"
tl_contem "passa (tests/t_velho.sh) (ok)" "existente: diz qual"
git -C "$r" mv tests/t_velho.sh tests/t_novo.sh; commita "$r" "refactor: renomeia"
tl_espera 1 "citado que sumiu de HEAD bloqueia" vg "$r"
tl_contem "tests/t_velho.sh" "citado que sumiu: nomeia o arquivo"
prepara '- CA1 (R1): manual → test: nenhum (humano:2026-01-01 N1)'
tl_espera 0 "só nenhum: passa" vg "$r"
tl_contem "nenhum teste a provar" "só nenhum: diz isso"

# Anotação em linha sem CA<n>: não regressão que nenhum critério da spec cobre.
prepara '- CA1 (R1): manual → test: nenhum (humano:2026-01-01 N1)
- Não regressão do que a task toca. → test (existente): tests/t_velho.sh::velho; tests/t_um.sh::um'
tl_espera 0 "sem CA: não regressão é provada" vg "$r"
tl_contem "passa (tests/t_velho.sh) (ok)" "sem CA: o teste da base rodou"
tl_contem "passa (tests/t_um.sh) (ok)" "sem CA: o teste do RED de uma task anterior rodou"
sed -i 's/^um.*/um() { echo 9; }/' "$r/src/f.sh"; commita "$r" "refactor: quebra um"
tl_espera 1 "sem CA: não regressão que falha bloqueia" vg "$r"
tl_contem "tests/t_um.sh falha" "sem CA: nomeia o arquivo que falha"
prepara '- Não regressão. → test (existente): tests/t_velho.sh'
tl_espera 1 "sem CA: anotação sem ::<nome> bloqueia, em vez de sumir" vg "$r"
tl_contem "Não regressão. → test (existente): tests/t_velho.sh" "sem CA malformada: mostra a linha"

# 126 (nada rodou), comando inexistente, preparo que falha.
prepara '- CA1 (R1): um → test: tests/t_um.sh::um' 'CMD_TESTE_ARQUIVO="exit 126"'
tl_espera 1 "126: bloqueia" vg "$r"
tl_contem "nada foi provado" "126: mensagem própria"
prepara '- CA1 (R1): um → test: tests/t_um.sh::um' "$por_arquivo
CMD_PREPARAR_TESTE=\"echo sem rede; exit 3\""
tl_espera 1 "preparo que falha bloqueia" vg "$r"
tl_contem "CMD_PREPARAR_TESTE falhou no GREEN" "preparo: diz qual e onde"
tl_espera 0 "preparo que falha: nenhum teste roda" rodou tests/t_um.sh 0

# Sem executor nem CMD_TESTE_ARQUIVO: degradado, sem cair na suíte.
prepara '- CA1 (R1): um → test: tests/t_um.sh::um' ''
tl_espera 0 "sem executor: passa como degradado" vg "$r"
tl_contem "degradado: tests/t_um.sh sem executor" "sem executor: nomeia o arquivo"
tl_espera 0 "sem executor: a suíte inteira não rodou" rodou suite 0

# Executor por caminho, com preparo próprio; caminho com espaço e acento.
prepara '- CA1 (R1): ação → test: tests/t com ação.sh::um; tests/t_um.sh::um' 'TESTE_1_PADROES="tests/*"
TESTE_1_PREPARO="echo preparo >> @CONT@"
TESTE_1_COMANDO="echo {} >> @CONT@; sh {}"'
teste "$r" "tests/t com ação.sh" um 1; commita "$r" "test: caracteriza"
tl_espera 0 "executor: prova pelo TESTE_<n>_COMANDO, com espaço e acento no caminho" vg "$r"
tl_contem "passa (tests/t com ação.sh) (ok)" "executor: nomeia o arquivo com espaço e acento"
tl_espera 0 "executor: um preparo para os dois arquivos" rodou preparo 1

# Executor sem COMANDO: o eval vazio daria 0, um GREEN sem prova.
prepara '- CA1 (R1): velho → test (existente): tests/t_velho.sh::velho' 'TESTE_1_PADROES="tests/*"'
tl_espera 1 "executor sem COMANDO bloqueia" vg "$r"
tl_contem "TESTE_1_COMANDO vazio" "executor sem COMANDO: aponta a chave"
prepara '- CA1 (R1): um → test: tests/t_um.sh::um' "$por_arquivo"

# Lote (TESTE_<n>_LOTE): uma execução para os arquivos do executor, com o resultado de cada um lido do relatório dele.
# lote <comando-do-lote> [relatorio]: três testes que passam (t_dois, t_tres e t_velho); lote.sh grava rel/<arquivo>.xml.
por_teste='rel/{}.xml'
lote() {
  prepara '- CA1 (R1): dois → test: tests/t_dois.sh::dois; tests/t_tres.sh::tres
- Não regressão. → test (existente): tests/t_velho.sh::velho' "TESTE_1_PADROES=\"tests/*\"
TESTE_1_COMANDO=\"echo {} >> @CONT@; sh {}\"
TESTE_1_LOTE='$1'
TESTE_1_LOTE_RELATORIO='${2-$por_teste}'"
  cat > "$r/lote.sh" <<'FIM'
rc=0; mkdir -p rel/tests
for f in "$@"; do
  if sh "$f"; then echo '<testsuite failures="0"><testcase name="a"/></testsuite>' > "rel/$f.xml"
  else rc=1; printf '<testsuite failures="1"><testcase name="a"><failure message="x">y</failure></testcase></testsuite>\n' > "rel/$f.xml"; fi
done
exit $rc
FIM
  teste "$r" tests/t_dois.sh dois 2; teste "$r" tests/t_tres.sh tres 3; commita "$r" "test(red): dois e tres"
  verde "$r" dois 2; verde "$r" tres 3
}
sozinhos() { [ "$(grep -c '^tests/' "$cont")" -eq "$1" ]; }
roda_lote="echo lote >> @CONT@; sh lote.sh {arquivos}"
lote "$roda_lote"
tl_espera 0 "lote: os três passam" vg "$r"
tl_espera 0 "lote: uma execução só" rodou lote 1
tl_espera 0 "lote: nenhum arquivo roda sozinho" sozinhos 0
tl_espera 0 "lote: reaproveita por arquivo" vg "$r"
tl_contem "já provado (tests/t_tres.sh) (ok)" "lote: a prova é de cada arquivo"
tl_espera 0 "lote: não roda de novo" rodou lote 1
verde "$r" dois 9
tl_espera 1 "lote: um que falha bloqueia" vg "$r"
tl_contem "tests/t_dois.sh falha" "lote: nomeia quem falha"
tl_contem "esperado 2, obtido 9" "lote: mostra a saída de quem falha, rodado sozinho"
tl_contem "passa (tests/t_tres.sh) (ok)" "lote: quem passou no lote vale"
tl_espera 0 "lote: só quem falhou roda sozinho" sozinhos 1
# Classe que só falha junto das outras: vale o resultado dela sozinha.
lote "$roda_lote; echo \"<testcase/><error/>\" > rel/tests/t_dois.sh.xml; exit 1"
tl_espera 0 "lote: quem só falha junto passa sozinho" vg "$r"
tl_espera 0 "lote: só ele roda sozinho" rodou tests/t_dois.sh 1
# Sem relatório, relatório sem caso, relatório velho (versionado) que o lote não regravou, classe aninhada que falha.
lote "$roda_lote; rm rel/tests/t_dois.sh.xml; echo \"<testsuite/>\" > rel/tests/t_tres.sh.xml; echo \"<testcase/><failure/>\" > \"rel/tests/t_velho.sh\\\$Dentro.xml\"; exit 1"
tl_espera 0 "lote: sem relatório, sem caso ou com aninhada falhando, roda sozinho" vg "$r"
tl_espera 0 "lote: os três rodaram sozinhos" sozinhos 3
lote "echo lote {arquivos} >> @CONT@"
mkdir -p "$r/rel/tests"; for f in dois tres velho; do echo '<testcase/>' > "$r/rel/tests/t_$f.sh.xml"; done; commita "$r" "chore: relatório velho"
tl_espera 0 "lote: relatório velho não conta" vg "$r"
tl_espera 0 "lote: relatório velho, os três rodam sozinhos" sozinhos 3
# Comando que sai diferente de zero e nenhum relatório acusa: ninguém passa por ele.
lote "$roda_lote; exit 3"
tl_espera 0 "lote: código diferente de zero sem falha no relatório" vg "$r"
tl_espera 0 "lote: sem explicação para o código, os três rodam sozinhos" sozinhos 3
# Um arquivo só não usa o lote; configuração incompleta bloqueia.
lote "$roda_lote"; sed -i '/^- /d' "$r/$t2"; echo '- CA1 (R1): velho → test (existente): tests/t_velho.sh::velho' >> "$r/$t2"; commita "$r" docs
git -C "$r" branch -f x/001 HEAD; git -C "$r" commit -q --allow-empty -m "feat(green): nada"
tl_espera 0 "lote: um arquivo só" vg "$r"
tl_espera 0 "lote: um arquivo só não sobe o lote" rodou lote 0
lote "$roda_lote" ""
tl_espera 1 "lote sem o relatório bloqueia" vg "$r"
tl_contem "TESTE_1_LOTE_RELATORIO" "lote sem o relatório: aponta a chave"
lote "$roda_lote" "rel/todos.xml"
tl_espera 1 "lote com um relatório para todos bloqueia" vg "$r"
tl_contem "um relatório por arquivo" "lote com um relatório para todos: explica"
lote "sh lote.sh"
tl_espera 1 "lote sem {classes} nem {arquivos} bloqueia" vg "$r"
# Dois arquivos com o mesmo relatório: o verde de um não prova o outro; os dois rodam sozinhos.
lote "$roda_lote; rm -rf rel; mkdir rel; echo \"<testcase/>\" > rel/T.xml" 'rel/T{classe}.xml'
sed -i "s#^TESTE_1_LOTE_RELATORIO=.*#TESTE_1_LOTE_RELATORIO='rel/{classe}.xml'#; s#> rel/T.xml#> rel/t.xml#" "$r/agentic/config"
mkdir -p "$r/tests/a" "$r/tests/b"; for d in a b; do cp "$r/tests/t_velho.sh" "$r/tests/$d/t.sh"; done
sed -i '/^- /d' "$r/$t2"; echo '- CA1 (R1): t → test (existente): tests/a/t.sh::a; tests/b/t.sh::b' >> "$r/$t2"
commita "$r" "test: homônimos"; git -C "$r" branch -f x/001 HEAD
echo 'echo quebrado; exit 1' >> "$r/tests/b/t.sh"; commita "$r" "feat(green): quebra b"
tl_espera 1 "lote: relatório repetido não prova quem falha" vg "$r"
tl_contem "tests/b/t.sh falha" "lote: relatório repetido, nomeia quem falha"
tl_espera 0 "lote: relatório repetido, os dois rodam sozinhos" sozinhos 2
# Classe JVM: {classes} separadas por vírgula, {classe} no relatório.
prepara '- CA1 (R1): a → test (existente): tests/AIT.java::a; tests/BIT.java::b' "TESTE_1_PADROES=\"tests/*.java\"
TESTE_1_COMANDO=\"echo sozinho {classe} >> @CONT@\"
TESTE_1_LOTE='echo lote {classes} >> @CONT@; for c in com.x.AIT com.x.BIT; do echo \"<testcase/>\" > TEST-\$c.xml; done'
TESTE_1_LOTE_RELATORIO='TEST-{classe}.xml'"
for c in AIT BIT; do printf 'package com.x;\nclass %s { void a() { assert_igual(); } }\n' $c > "$r/tests/$c.java"; done; commita "$r" "test: java"
tl_espera 0 "lote: classes JVM" vg "$r"
tl_espera 0 "lote: {classes} com vírgula, numa execução só" rodou "lote com.x.AIT,com.x.BIT" 1
tl_espera 0 "lote: classes JVM, ninguém sozinho" sh -c "! grep -q sozinho '$cont'"

# Task e base que não existem; interrupção.
tl_espera 1 "task inexistente bloqueia" sh -c "cd '$r' && sh '$dir/verifica-green.sh' agentic/projeto/specs/x/tasks/009.md"
git -C "$r" branch -q -D x/001
tl_espera 1 "**Base:** ausente bloqueia" vg "$r"
tl_contem "x/001" "**Base:** ausente: nomeia a branch"
prepara '- CA1 (R1): um → test: tests/t_um.sh::um' 'CMD_TESTE_ARQUIVO="kill -TERM $$; sleep 1; exit 0"'
tl_espera 143 "TERM: sai com 143" vg "$r"
tl_espera 0 "TERM: nenhum worktree sobra" sh -c "[ \"\$(git -C '$r' worktree list | wc -l)\" -eq 1 ]"
tl_fim

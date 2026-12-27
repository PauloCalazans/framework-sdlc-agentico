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

# Task e base que não existem; interrupção.
tl_espera 1 "task inexistente bloqueia" sh -c "cd '$r' && sh '$dir/verifica-green.sh' agentic/projeto/specs/x/tasks/009.md"
git -C "$r" branch -q -D x/001
tl_espera 1 "**Base:** ausente bloqueia" vg "$r"
tl_contem "x/001" "**Base:** ausente: nomeia a branch"
prepara '- CA1 (R1): um → test: tests/t_um.sh::um' 'CMD_TESTE_ARQUIVO="kill -TERM $$; sleep 1; exit 0"'
tl_espera 143 "TERM: sai com 143" vg "$r"
tl_espera 0 "TERM: nenhum worktree sobra" sh -c "[ \"\$(git -C '$r' worktree list | wc -l)\" -eq 1 ]"
tl_fim

#!/bin/sh
# red-junit.sh [--error-red] '<glob dos XML>' -- <comando…> — ajuda opcional para TESTE_<n>_COMANDO, usada com TESTE_<n>_RC_RED="1".
# Roda o comando (o código de saída dele é ignorado), expande o glob DEPOIS e decide pelo JUnit XML que ELE gravou
# (XML que já existia antes, com o mesmo conteúdo, fica de fora):
#   1   (RED): pelo menos um <testcase> e pelo menos um <failure>;
#   0        : casos rodaram e nenhum tem <failure> nem <error>;
#   126      : nenhum XML, zero <testcase>, ou <error> sem <failure> (compilação, coleta, fixture: nada foi provado).
# --error-red: <error> conta como <failure> (1 com pelo menos um <testcase> e um <failure> ou <error>). Para o
#   Maven Surefire, que grava como <error> toda exceção que não é asserção: stub que lança, NullPointerException,
#   mas também @BeforeEach, @BeforeAll e inicialização da classe quebrados; o XML não separa uns dos outros.
#   Sem XML (compilação falhou) e zero casos continuam 126. Não use com pytest, onde <error> é só fixture.
# Sem "--" ou sem comando: 126, com o uso em stderr. Imprime "red-junit: casos <c> failure <f> error <e> -> <rc>".
# Limite declarado: o Gradle grava como <failure> também a exceção lançada no corpo do teste, e o --error-red
# deixa o Surefire igual; nos dois, ver se o teste falha pelo motivo certo é dever do `testes` e do revisor.
rj_error_red=""
if [ "${1-}" = "--error-red" ]; then
  rj_error_red=1
  shift
fi
if [ $# -lt 3 ] || [ "$2" != "--" ]; then
  echo "uso: red-junit.sh [--error-red] '<glob dos XML>' -- <comando…>" >&2
  exit 126
fi
rj_glob=$1
shift 2
# Só conta o XML que o comando gravou: o glob é expandido antes e o conteúdo de cada XML que já existia é guardado
# (cksum); depois do comando, XML igual ao de antes fica de fora. No mesmo worktree, o XML de um arquivo anterior
# (Surefire sem clean: um XML por classe) não prova o arquivo seguinte. XML reescrito igual, byte a byte, também
# fica de fora: cai em 126 (bloqueia), nunca em RED falso.
rj_antes=""
set +f
# shellcheck disable=SC2086
for rj_a in $rj_glob; do
  [ -f "$rj_a" ] || continue
  rj_antes="$rj_antes$(cksum < "$rj_a") $rj_a
"
done
set -f
"$@"

# rj_conta <elemento> <arquivo>: ocorrências da tag de abertura (não casa atributos como failures="0").
rj_conta() { grep -oE "<$1([[:space:]/>]|\$)" "$2" | wc -l | tr -d ' '; }

rj_casos=0; rj_fal=0; rj_err=0
set +f
# O padrão é expandido como glob; os nomes resultantes (mesmo com espaço) não são re-divididos.
# shellcheck disable=SC2086
for rj_a in $rj_glob; do
  [ -f "$rj_a" ] || continue
  case "$rj_antes" in *"$(cksum < "$rj_a") $rj_a
"*) continue ;; esac
  rj_casos=$((rj_casos + $(rj_conta testcase "$rj_a")))
  rj_fal=$((rj_fal + $(rj_conta failure "$rj_a")))
  rj_err=$((rj_err + $(rj_conta error "$rj_a")))
done
rj_red=$rj_fal
[ -n "$rj_error_red" ] && rj_red=$((rj_fal + rj_err))
if [ "$rj_casos" -gt 0 ] && [ "$rj_red" -gt 0 ]; then
  rj_rc=1
elif [ "$rj_casos" -gt 0 ] && [ "$rj_err" -eq 0 ]; then
  rj_rc=0
else
  rj_rc=126
fi
echo "red-junit: casos $rj_casos failure $rj_fal error $rj_err -> $rj_rc"
exit $rj_rc

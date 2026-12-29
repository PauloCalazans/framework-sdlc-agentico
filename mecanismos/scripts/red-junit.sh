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
# Antes do resumo, uma linha por caso que falhou, com a primeira linha do motivo ("red-junit: failure <classe>::<caso>: <motivo>").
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

# rj_le <arquivo>: os casos que falharam, com a primeira linha do motivo ("red-junit: <failure|error> <classe>::<caso>:
# <motivo>", só informam), e, na última linha, as marcas de abertura contadas: "<testcase> <failure> <error>". O texto que o
# teste imprime (CDATA) não é marca: não entra na conta.
rj_le() {
  # LC_ALL=C: byte a byte; relatório que não é UTF-8 não perde o nome do caso, e a leitura é mais rápida.
  tr -d '\r' < "$1" | LC_ALL=C awk 'BEGIN { RS = "<" }
    function atr(r, n,   v) {
      if (match(r, "[ \t\n]" n "=\"[^\"]*\"")) { v = substr(r, RSTART, RLENGTH); sub(/^[^"]*"/, "", v) }
      else if (match(r, "[ \t\n]" n "=\047[^\047]*\047")) { v = substr(r, RSTART, RLENGTH); sub(/^[^\047]*\047/, "", v) }
      else return ""
      return substr(v, 1, length(v) - 1) }
    function limpa(t) {
      gsub(/&#(10|13|xA|xa|xD|xd);/, "\n", t); gsub(/&lt;/, "<", t); gsub(/&gt;/, ">", t); gsub(/&quot;/, "\"", t)
      gsub(/&apos;|&#39;/, "\047", t); gsub(/&amp;/, "\\&", t); sub(/^[ \t\n]+/, "", t); sub(/\n.*/, "", t); gsub(/\t/, " ", t)
      return substr(t, 1, 300) }
    function mostra(   c, caso) {
      if (tipo == "") return
      if (marca != "") { c = limpa(atr(marca, "classname")); caso = (c != "" ? c "::" : "") limpa(atr(marca, "name")) }
      print "red-junit: " tipo " " (caso != "" ? caso : "(fora de caso)") ": " (motivo != "" ? motivo : "sem motivo no relatório")
      tipo = "" }
    # Bloco CDATA: o "<" de dentro não abre marca; o texto só interessa enquanto falta o motivo.
    function bloco(t,   f) {
      f = index(t, "]]>"); if (f) t = substr(t, 1, f - 1)
      if (tipo != "" && motivo == "" && length(texto) < 2000) texto = texto t
      cdata = !f
      if (f && texto != "") { motivo = limpa(texto); texto = "" } }
    NR == 1 { next } # o que vem antes da primeira marca
    cdata { bloco("<" $0); next }
    /^!\[CDATA\[/ { bloco(substr($0, 9)); next }
    $1 ~ /^testcase([\/>]|$)/ { nc++; mostra(); marca = ($0 ~ /\/>[ \t\n]*$/ ? "" : $0)
      next }
    /^\/testcase/ { mostra(); marca = ""; next }
    $1 ~ /^(failure|error)([\/>]|$)/ { mostra(); tipo = ($1 ~ /^f/ ? "failure" : "error"); n[tipo]++; motivo = limpa(atr($0, "message"))
      if (motivo == "") { t = $0; if (sub(/^[^>]*>/, "", t)) motivo = limpa(t) }
      next }
    END { mostra(); print nc + 0, n["failure"] + 0, n["error"] + 0 }'
}

rj_nl='
'
rj_casos=0; rj_fal=0; rj_err=0
set +f
# O padrão é expandido como glob; os nomes resultantes (mesmo com espaço) não são re-divididos.
# shellcheck disable=SC2086
for rj_a in $rj_glob; do
  [ -f "$rj_a" ] || continue
  case "$rj_antes" in *"$(cksum < "$rj_a") $rj_a
"*) continue ;; esac
  rj_s=$(rj_le "$rj_a")
  rj_n=${rj_s##*"$rj_nl"}
  [ "$rj_s" = "$rj_n" ] || printf '%s\n' "${rj_s%"$rj_nl"*}"
  # Leitura que falhou não conta nada: sem caso, o resultado é 126, nunca verde nem RED.
  case "$rj_n" in [0-9]*" "[0-9]*" "[0-9]*) ;; *) rj_n="0 0 0" ;; esac
  rj_casos=$((rj_casos + ${rj_n%% *})); rj_n=${rj_n#* }
  rj_fal=$((rj_fal + ${rj_n% *})); rj_err=$((rj_err + ${rj_n#* }))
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

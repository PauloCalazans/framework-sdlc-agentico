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
# red-junit.sh --lote <tabela> <prefixo> [<xml>] — uso do lib-prova.sh (prova em lote): não roda nada, diz de que arquivo é cada caso.
# Tabela: "<xml>\t<arquivo>" (relatório de cada arquivo) ou "\t<arquivo>", com o <xml> único no fim. No único, as pistas são o file, o
# classname (caminho; em Python, Dart e JVM, também o módulo com pontos) e o nome da suíte; sem classname, o do caso (erro de
# coleta do pytest). Têm de apontar o mesmo arquivo: discordando, o caso fica sem dono e os arquivos, ambíguos. O node --test não
# serve (classname "test"): o file dele é onde o test() foi escrito, e não o arquivo que rodou.
# Imprime "<casos> <failure> <error> <1 se ambíguo> <pulados>\t<arquivo>", na ordem da tabela, e por último, sem arquivo, o que não
# tem dono; grava em <prefixo><ordem> as linhas dos casos que falharam. Ambíguo: não prova nada.
# Limite declarado: o Gradle grava como <failure> também a exceção lançada no corpo do teste, e o --error-red
# deixa o Surefire igual; nos dois, ver se o teste falha pelo motivo certo é dever do `testes` e do revisor.
# rj_le <arquivo>: os casos que falharam, com a primeira linha do motivo ("red-junit: <failure|error> <classe>::<caso>:
# <motivo>", só informam), e, na última linha, as marcas de abertura contadas: "<testcase> <failure> <error>". O texto que o
# teste imprime (CDATA) não é marca: não entra na conta. Com RJ_TABELA, por arquivo (--lote).
rj_le() {
  # Caminho relativo com "=" seria uma atribuição do awk.
  [ $# -eq 0 ] || case $1 in /*|?:*|./*) ;; *) set -- "./$1" ;; esac
  # LC_ALL=C: byte a byte; relatório que não é UTF-8 não perde o nome do caso, e a leitura é mais rápida.
  LC_ALL=C awk '
    BEGIN { lote = ENVIRON["RJ_TABELA"]; if (lote != "") tabela(); RS = "<" }
    function atr(r, n,   v) {
      if (match(r, "[ \t\n]" n "=\"[^\"]*\"")) { v = substr(r, RSTART, RLENGTH); sub(/^[^"]*"/, "", v) }
      else if (match(r, "[ \t\n]" n "=\047[^\047]*\047")) { v = substr(r, RSTART, RLENGTH); sub(/^[^\047]*\047/, "", v) }
      else return ""
      return substr(v, 1, length(v) - 1) }
    function decod(t) {
      gsub(/&#(10|13|xA|xa|xD|xd);/, "\n", t); gsub(/&lt;/, "<", t); gsub(/&gt;/, ">", t); gsub(/&quot;/, "\"", t)
      gsub(/&apos;|&#39;/, "\047", t); gsub(/&amp;/, "\\&", t); return t }
    function limpa(t) {
      t = decod(t); sub(/^[ \t\n]+/, "", t); sub(/\n.*/, "", t); gsub(/\t/, " ", t)
      return substr(t, 1, 300) }
    # Lote: os arquivos (arq, na ordem), o dono de cada XML (dono_xml) e as formas por que o relatório pode citar o arquivo.
    function tabela(   l, p, x, f, k, v) {
      while ((getline l < lote) > 0) {
        p = index(l, "\t"); x = substr(l, 1, p - 1); f = substr(l, p + 1)
        if (!(f in ordem)) { ordem[f] = ++nf; arq[nf] = f; cam[nf] = tolower(f)
          v = f; sub(/\.[^.\/]*$/, "", v); raiz[nf] = v; sub(/.*\//, "", raiz[nf]); gsub(/\//, ".", v); ponto[nf] = v }
        if (x == "") continue
        k = tolower(x)
        if (k in dono_xml) { if (dono_xml[k] != f) { ambiguo[f]; ambiguo[dono_xml[k]] } }
        else { dono_xml[k] = f; if ((getline v < x) >= 0) { close(x); ARGV[ARGC++] = x } } }
      for (f in ambiguo) for (k in dono_xml) if (dono_xml[k] == f) dono_xml[k] = "" }
    # Quanto do caminho i e do arquivo k coincide, contado do fim, em pastas inteiras (0 = um não é o fim do outro). Mais longo
    # que o arquivo, só o caminho absoluto: "outro/tests/x" não é tests/x.
    function por_caminho(i, k,   F, a, b) {
      F = cam[k]; a = length(i); b = length(F)
      if (a > b) return i ~ /^(\/|[a-z]:|file:|\.\.\/)/ && substr(i, a - b) == "/" F ? b : 0
      return i == F || substr(F, b - a) == "/" i ? a : 0 }
    # O mesmo para o módulo com pontos: tests.a.test_x e tests.a.test_x.TestX são backend/tests/a/test_x.py.
    # Só onde o classname é módulo ou classe: no jest ele é o título do describe, texto livre.
    function por_modulo(i, k,   S) {
      if (cam[k] !~ /\.(py|dart|java|kt|groovy|scala)$/) return 0
      S = ponto[k]
      while (1) {
        if (i == S || index(i, S ".") == 1) return length(S)
        if (length(S) <= length(raiz[k])) return 0
        S = substr(S, index(S, ".") + 1) } }
    # acha: o arquivo que melhor casa com o texto; "" se nenhum, ou se mais de um casa igual (os dois ficam ambíguos).
    function acha(i, modo,   k, v, m, n, q) {
      if (modo == "c") { gsub(/\\/, "/", i); sub(/^(\.\/)+/, "", i); i = tolower(i) }
      if (i == "") return ""
      if ((modo i) in memo) return memo[modo i]
      for (k = 1; k <= nf; k++) { v = (modo == "c" ? por_caminho(i, k) : por_modulo(i, k)); casa[k] = v
        if (v > m) { m = v; n = 1; q = arq[k] } else if (v && v == m) n++ }
      if (n > 1) { q = ""; for (k = 1; k <= nf; k++) if (casa[k] == m) ambiguo[arq[k]] }
      return memo[modo i] = q }
    # junta: mais uma pista do mesmo caso; se ela aponta outro arquivo, os dois ficam ambíguos.
    function junta(q) {
      if (q == "" || q == eleito) return
      if (eleito == "") { eleito = q; return }
      ambiguo[q]; ambiguo[eleito]; briga = 1 }
    function de_quem(r,   c, i, q) {
      if (dono_xml[tolower(FILENAME)] != "") return dono_xml[tolower(FILENAME)]
      c = decod(atr(r, "classname")); if (c == "test") return ""
      eleito = ""; briga = 0
      junta(acha(decod(atr(r, "file")), "c")); junta(acha(c, "c")); junta(acha(c, "m"))
      for (i = nivel; i > 0; i--) if ((q = acha(s_file[i], "c")) != "" || (q = acha(s_nome[i], "c")) != "") { junta(q); break }
      if (c == "") junta(acha(decod(atr(r, "name")), "m"))
      return briga ? "" : eleito }
    function mostra(   c, caso) {
      if (tipo == "") return
      if (marca != "") { c = limpa(atr(marca, "classname")); caso = (c != "" ? c "::" : "") limpa(atr(marca, "name")) }
      c = "red-junit: " tipo " " (caso != "" ? caso : "(fora de caso)") ": " (motivo != "" ? motivo : "sem motivo no relatório")
      if (lote == "") print c; else txt[dono] = txt[dono] c "\n"
      tipo = "" }
    # Bloco CDATA: o "<" de dentro não abre marca; o texto só interessa enquanto falta o motivo.
    function bloco(t,   f) {
      f = index(t, "]]>"); if (f) t = substr(t, 1, f - 1)
      if (tipo != "" && motivo == "" && length(texto) < 2000) texto = texto t
      cdata = !f
      if (f && texto != "") { motivo = limpa(texto); texto = "" } }
    { gsub(/\r/, "") }
    FNR == 1 { mostra(); marca = texto = ""; cdata = nivel = 0; if (lote != "") dono = dono_xml[tolower(FILENAME)]; next } # antes da 1ª marca
    cdata { bloco("<" $0); next }
    /^!\[CDATA\[/ { bloco(substr($0, 9)); next }
    $1 ~ /^testcase([\/>]|$)/ { mostra(); marca = ($0 ~ /\/>[ \t\n]*$/ ? "" : $0)
      if (lote != "") dono = de_quem($0)
      nc[dono]++; if (lote != "" && marca == "") dono = dono_xml[tolower(FILENAME)]
      next }
    /^\/testcase/ { mostra(); marca = ""; if (lote != "") dono = dono_xml[tolower(FILENAME)]; next }
    lote != "" && $1 ~ /^testsuite([\/>]|$)/ { if ($0 !~ /\/>[ \t\n]*$/) { nivel++; s_file[nivel] = decod(atr($0, "file")); s_nome[nivel] = decod(atr($0, "name")) }
      next }
    lote != "" && /^\/testsuite[ \t\n]*>/ { nivel--; next }
    lote != "" && $1 ~ /^skipped([\/>]|$)/ { pulado[dono]++; next }
    $1 ~ /^(failure|error)([\/>]|$)/ { mostra(); tipo = ($1 ~ /^f/ ? "failure" : "error"); n[tipo, dono]++; motivo = limpa(atr($0, "message"))
      if (motivo == "") { t = $0; if (sub(/^[^>]*>/, "", t)) motivo = limpa(t) }
      next }
    END { mostra()
      if (lote == "") { print nc[""] + 0, n["failure", ""] + 0, n["error", ""] + 0; exit }
      arq[nf + 1] = ""
      for (k = 1; k <= nf + 1; k++) { f = arq[k]
        printf "%s", txt[f] > (ENVIRON["RJ_CASOS"] k); close(ENVIRON["RJ_CASOS"] k)
        print nc[f] + 0, n["failure", f] + 0, n["error", f] + 0, (f in ambiguo) " " pulado[f] + 0 "\t" f } }' "$@" </dev/null
}
if [ "${1-}" = "--lote" ]; then
  RJ_TABELA=$2 RJ_CASOS=$3
  export RJ_TABELA RJ_CASOS
  shift 3
  [ -f "${1-}" ] || set --
  rj_le "$@"
  exit
fi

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
  rj_s=$(RJ_TABELA="" rj_le "$rj_a")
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

#!/bin/sh
# red-saida.sh '<ERE de RED>' '<ERE de nada rodou>' -- <comando…> — ajuda opcional para TESTE_<n>_COMANDO, usada com
# TESTE_<n>_RC_RED="1", para executor que não gera JUnit XML (com XML, prefira o red-junit.sh).
# Roda o comando, guarda stdout e stderr e repassa a saída; o código de saída dele só conta quando nada casou.
# Antes de comparar, tira as cores ANSI e troca \r por quebra de linha (o progresso que reescreve a linha):
#   126 (nada rodou): casou a ERE de nada rodou; prevalece, porque erro de compilação não é RED;
#   1   (RED)       : senão, casou a ERE de RED;
#   0               : senão, o comando saiu com 0;
#   126             : senão (o comando falhou e nenhuma ERE explica: nada foi provado).
# ERE vazia, ERE inválida, sem "--" ou sem comando: 126, com o motivo em stderr.
# Imprime "red-saida: red <s|n> nada-rodou <s|n> -> <rc>".
# Limite declarado: o texto muda com a versão do executor, o idioma e o reporter; a ERE é do projeto e vale o que
# foi medido nas saídas reais dele. ERE errada cai em 126 (bloqueia), nunca em RED falso, exceto se a ERE de RED
# casar texto que não é falha de teste: ver se o teste falha pelo motivo certo é dever do `testes` e do revisor.
uso() { echo "uso: red-saida.sh '<ERE de RED>' '<ERE de nada rodou>' -- <comando…>${1:+ ($1)}" >&2; exit 126; }
[ $# -ge 4 ] && [ "$3" = "--" ] || uso
[ -n "$1" ] || uso "ERE de RED vazia"
[ -n "$2" ] || uso "ERE de nada rodou vazia"
for rs_ere in "$1" "$2"; do
  printf '' | grep -qE -- "$rs_ere" 2>/dev/null
  [ $? -eq 2 ] && uso "ERE inválida: $rs_ere"
done
rs_red=$1
rs_nada=$2
shift 3

rs_bruta=$(mktemp) || { echo "red-saida: mktemp falhou" >&2; exit 126; }
rs_limpa=$(mktemp) || { rm -f "$rs_bruta"; echo "red-saida: mktemp falhou" >&2; exit 126; }
"$@" >"$rs_bruta" 2>&1
rs_cmd=$?
cat "$rs_bruta"
rs_esc=$(printf '\033')
tr '\r' '\n' < "$rs_bruta" | sed "s/${rs_esc}\[[0-9;?]*[A-Za-z]//g" > "$rs_limpa"

rs_r=n; rs_n=n
grep -qE -- "$rs_red" "$rs_limpa" && rs_r=s
grep -qE -- "$rs_nada" "$rs_limpa" && rs_n=s
rm -f "$rs_bruta" "$rs_limpa"
if [ "$rs_n" = s ]; then
  rs_rc=126
elif [ "$rs_r" = s ]; then
  rs_rc=1
elif [ "$rs_cmd" -eq 0 ]; then
  rs_rc=0
else
  rs_rc=126
fi
echo "red-saida: red $rs_r nada-rodou $rs_n -> $rs_rc"
exit $rs_rc

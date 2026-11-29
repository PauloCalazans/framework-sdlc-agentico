#!/bin/sh
# Testes do red-saida.sh: o código de saída vem da saída de texto do comando, não do código dele.
dir=$(cd "$(dirname "$0")" && pwd)
. "$dir/testlib.sh"

esc=$(printf '\033')
cr=$(printf '\r')
r=$(mktemp -d)
# rs <ERE de RED> <ERE de nada rodou> <texto> [código do comando] [stderr]: o comando imprime o texto (em stdout ou,
# com o 5º argumento, em stderr) e sai com o código.
rs() {
  printf '%s\n' "$3" > "$r/saida"
  if [ -n "${5-}" ]; then
    sh "$dir/red-saida.sh" "$1" "$2" -- sh -c "cat '$r/saida' >&2; exit ${4:-0}"
  else
    sh "$dir/red-saida.sh" "$1" "$2" -- sh -c "cat '$r/saida'; exit ${4:-0}"
  fi
}
red='Executed [1-9][0-9]* of [0-9]+.*FAILED'
nada='error TS[0-9]+|Executed 0 of 0'

tl_espera 1 "saida: casou RED é RED" rs "$red" "$nada" 'Executed 1 of 1 (1 FAILED)' 1
tl_contem "red-saida: red s nada-rodou n -> 1" "saida: resumo na saída"
tl_contem "Executed 1 of 1 (1 FAILED)" "saida: repassa a saída do comando"
tl_espera 1 "saida: o código do comando é ignorado quando casa RED" rs "$red" "$nada" 'Executed 1 of 1 (1 FAILED)' 0
tl_espera 126 "saida: nada rodou prevalece sobre RED" rs "$red" "$nada" 'src/a.spec.ts: error TS2304: x
Executed 1 of 1 (1 FAILED)' 1
tl_contem "red-saida: red s nada-rodou s -> 126" "saida: resumo com os dois"
tl_espera 126 "saida: zero casos não é evidência" rs "$red" "$nada" 'Executed 0 of 0 ERROR' 1
tl_espera 0 "saida: sem casar nada e comando com 0 passa" rs "$red" "$nada" 'Executed 3 of 3 SUCCESS' 0
tl_contem "red-saida: red n nada-rodou n -> 0" "saida: resumo verde"
tl_espera 126 "saida: sem casar nada e comando com erro não é evidência" rs "$red" "$nada" 'Segmentation fault' 2
tl_espera 1 "saida: lê stderr" rs "$red" "$nada" 'Executed 2 of 2 (1 FAILED)' 1 stderr
tl_espera 1 "saida: cores ANSI não quebram o regex" rs 'of 1 \(1 FAILED\)$' "$nada" "Executed 1 of 1 ${esc}[31m(1 FAILED)${esc}[39m" 1
tl_espera 1 "saida: \\r do progresso vira quebra de linha" rs '^Executed 1 of 1 .*FAILED' "$nada" "Executed 0 of 1${cr}Executed 1 of 1 (1 FAILED)" 1
tl_espera 1 "saida: argumentos do comando com espaço intactos" sh "$dir/red-saida.sh" 'a b FAILED' 'nada' -- printf '%s\n' 'a b FAILED'

# Karma medido numa instância (2026-11-28, issue #42): Angular 18, Karma 6.4.4, reporter progress, Chrome Headless.
# O exemplo do config.padrao é extraído e rodado como o verifica-red roda ({kit} e {} trocados, eval), com um npx
# falso que imprime as linhas reais de cada cenário (com o ESC[1A ESC[2K do progress) e sai com o código do Karma.
k_ex=$(sed -n "s/^#    \(TESTE_1_COMANDO=\)/\1/p" "$dir/../../bootstrap/config.padrao")
# A atribuição, como no source do agentic/config, tira as aspas externas do valor.
TESTE_1_COMANDO=""; [ -n "$k_ex" ] && eval "$k_ex"; k_ex=$TESTE_1_COMANDO
tl_espera 0 "karma: exemplo do config.padrao encontrado" test -n "$k_ex"
mkdir -p "$r/k/frontend" "$r/bin"
cat > "$r/bin/npx" <<EOF
#!/bin/sh
case "\$KARMA_CENARIO" in
  verde) printf 'Executed 0 of 1 SUCCESS (0 secs / 0 secs)\r${esc}[1A${esc}[2KExecuted 1 of 1 SUCCESS (0.01 secs / 0.005 secs)\nTOTAL: 1 SUCCESS\n'; exit 0 ;;
  red) printf 'Executed 0 of 1 SUCCESS (0 secs / 0 secs)\r${esc}[1A${esc}[2K${esc}[31mExecuted 1 of 1 (1 FAILED)${esc}[39m (0.02 secs / 0.01 secs)\nTOTAL: 1 FAILED, 0 SUCCESS\n'; exit 1 ;;
  ts) printf 'src/app/a.spec.ts:3:7 - error TS2322: Type string is not assignable to type number.\nERROR [karma-server]: Error: Found 1 load error\n'; exit 1 ;;
  zero) printf 'Executed 0 of 0 SUCCESS (0 secs / 0 secs)\nTOTAL: 0 SUCCESS\n'; exit 1 ;;
esac
EOF
chmod +x "$r/bin/npx"
k_cmd=$(printf '%s' "$k_ex" | sed "s#{kit}#'$dir'#; s#{}#'frontend/src/app/a.spec.ts'#")
# karma <cenário>: roda o exemplo no diretório falso, com o npx falso no PATH.
karma() { ( cd "$r/k" && KARMA_CENARIO=$1 PATH="$r/bin:$PATH" && export KARMA_CENARIO PATH && eval "$k_cmd" ); }
tl_espera 0 "karma: tudo verde passa (progresso 'Executed 0 of 1' não é zero casos)" karma verde
tl_espera 1 "karma: spec falhando é RED" karma red
tl_contem "red-saida: red s nada-rodou n -> 1" "karma: RED com cores e progresso"
tl_espera 126 "karma: não compila (TS2322) não é evidência" karma ts
tl_espera 126 "karma: --include sem casar nada (zero casos) não é evidência" karma zero

tl_espera 126 "saida: sem -- é uso inválido" sh "$dir/red-saida.sh" 'x' 'y' sh -c 'exit 0'
tl_contem "uso:" "saida: explica o uso"
tl_espera 126 "saida: sem comando é uso inválido" sh "$dir/red-saida.sh" 'x' 'y' --
tl_espera 126 "saida: ERE de RED vazia é uso inválido" sh "$dir/red-saida.sh" '' 'y' -- true
tl_espera 126 "saida: ERE de nada rodou vazia é uso inválido" sh "$dir/red-saida.sh" 'x' '' -- true
tl_espera 126 "saida: ERE inválida não vira verde" sh "$dir/red-saida.sh" 'x' '(' -- true
tl_contem "ERE inválida" "saida: aponta a ERE inválida"

rm -rf "$r"
tl_fim

#!/bin/bash
# Acha e roda todos os testes sem janela. Sai com 0 só se todos passarem.
#   tests/run_all.sh [trecho do caminho ...]     ex.: tests/run_all.sh modes/ core/test_profile
# Um teste é um .gd em tests/ que estende SceneTree (roda sozinho, sai com quit(código))
# ou tests/lib/caso.gd (roda dentro do jogo, com os autoloads). Erro no log também reprova,
# a não ser que o arquivo diga "# erros esperados: <regex>".
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
export ZC_WORK=$(realpath -m "${ZC_WORK:-${TMPDIR:-/tmp}/zona-cinza-testes}")
godot=${GODOT:-godot}
"$here/../tools/run.sh" check > /dev/null
cd "$ZC_WORK/p" || exit 1
logs=$ZC_WORK/logs; rm -rf "$logs"; mkdir -p "$logs"
# Recursos guardados em cache até o fim do processo viram este aviso na saída; não é falha do teste.
noise='still in use at exit|were leaked at exit|Pages in use exist'

one() {
  file=$1
  name=${file#./tests/}; name=${name%.gd}
  log=$logs/${name//\//_}.log
  # Cada teste tem a própria pasta de dados: o perfil de um não vaza para o outro.
  export XDG_DATA_HOME=$ZC_WORK/dados/${name//\//_}; rm -rf "$XDG_DATA_HOME"; mkdir -p "$XDG_DATA_HOME"
  limit=$(sed -n 's/^# *limite: *\([0-9]*\).*/\1/p' "$file" | head -1)
  started=$(date +%s%N)
  if grep -q 'extends "res://tests/lib/caso.gd"' "$file"; then
    timeout "${limit:-120}" "$godot" --headless --path . --audio-driver Dummy --fixed-fps 60 \
      --script res://tests/lib/launcher.gd -- "res://tests/$name.gd" > "$log" 2>&1
  else
    timeout "${limit:-120}" "$godot" --headless --path . --audio-driver Dummy --script "res://tests/$name.gd" > "$log" 2>&1
  fi
  code=$?
  spent=$((($(date +%s%N) - started) / 1000000))
  allowed=$(sed -n 's/^# *erros esperados: *//p' "$file" | head -1)
  errors=$(grep -E '^(SCRIPT ERROR|ERROR|USER ERROR|USER SCRIPT ERROR)|^ *Parse Error' "$log" | grep -vE "$noise" | grep -vE "${allowed:-^$}" | sort | uniq -c | sort -rn)
  if [ $code -eq 0 ] && [ -z "$errors" ]; then
    printf 'ok      %-34s %6d ms\n' "$name" $spent
  else
    { printf 'FALHOU  %-34s %6d ms (código %d%s)\n' "$name" $spent $code "$([ $code -eq 124 ] && echo ', tempo esgotado')"
    grep -E '^ *FALHA' "$log" | head -20
    [ -n "$errors" ] && grep -E -A6 '^(SCRIPT ERROR|ERROR|USER ERROR|USER SCRIPT ERROR)|^ *Parse Error' "$log" | grep -vE "^--|$noise" | awk '!seen[$0]++' | head -24 | sed 's/^/        /'; } > "$log.resumo"
    cat "$log.resumo"; touch "$logs/falhou.${name//\//_}"
  fi
}
export -f one; export logs noise godot

files=$(find ./tests -name '*.gd' ! -path './tests/lib/*' ! -name 'medir_*' -print | sort | xargs grep -lE '^extends (SceneTree|"res://tests/lib/caso.gd")')
if [ $# -gt 0 ]; then files=$(for part in "$@"; do grep -F "$part" <<< "$files"; done | sort -u); fi
total=$(grep -c . <<< "$files")
# JOBS testes ao mesmo tempo, cada um no seu processo.
xargs -P "${JOBS:-3}" -I{} bash -c 'one {}' <<< "$files"
bad=$(find "$logs" -name 'falhou.*' | wc -l)
echo "-- $((total - bad)) passaram, $bad falharam. Logs em $logs"
[ "$bad" -eq 0 ] && [ "$total" -gt 0 ]

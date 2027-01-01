#!/usr/bin/env bash
# Confere o projeto e testa o nucleo, sem a Unreal.  bash Tests/run.sh [filtro]
#   CXX=g++       outro compilador (padrao: clang++, senao g++)
#   SEM_DADOS=1   nao exige os arquivos do exportador
set -euo pipefail
raiz="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cxx="${CXX:-$(command -v clang++ || command -v g++)}"
saida="$raiz/Tests/bin"; mkdir -p "$saida/obj"
if [ -z "${SEM_DADOS:-}" ] && [ ! -f "$raiz/Content/Data/cars.json" ]; then
	echo "Faltam os dados do jogo: rode antes bash Tools/Exporter/run.sh (ou use SEM_DADOS=1)." >&2; exit 3
fi
[ $# -gt 0 ] || python3 -I "$raiz/Tests/checar_projeto.py"
# Verificadores de memoria, se o compilador os tiver (o clang as vezes vem sem as bibliotecas; o g++ costuma ter).
# shellcheck disable=SC2054 # as virgulas sao do -fsanitize
vigia=(-fsanitize=address,undefined -fno-sanitize-recover=undefined)
tem_vigia() { echo 'int main(){}' | "$1" "${vigia[@]}" -x c++ - -o "$saida/vigia" 2>/dev/null; }
if ! tem_vigia "$cxx"; then
	if [ -z "${CXX:-}" ] && command -v g++ > /dev/null && tem_vigia g++; then cxx=g++; else vigia=(); fi
fi
echo "compilador: $cxx, verificadores: ${vigia[*]:-nenhum}"
opcoes=(-std=c++17 -O1 -g -Wall -Wextra -fno-exceptions -fno-rtti "${vigia[@]}"
	-I"$raiz/Source/RallyCore" -I"$raiz/Tests" "-DRALLY_ROOT=\"$raiz\"")
# Um processo por nucleo, para o Json, a pista etc. compilarem juntos.
objetos=(); fontes=()
for f in "$raiz"/Tests/*.cpp; do fontes+=("$f"); objetos+=("$saida/obj/$(basename "${f%.cpp}").o"); done
rm -f "$saida"/obj/*.o
printf '%s\n' "${fontes[@]}" | xargs -P "$(nproc)" -I{} sh -c '
	f="$1"; d="$2"; shift 2; exec "$@" -c "$f" -o "$d/$(basename "${f%.cpp}").o"' _ {} "$saida/obj" "$cxx" "${opcoes[@]}"
"$cxx" "${vigia[@]}" "${objetos[@]}" -o "$saida/testes"
cd "$raiz"
"$saida/testes" "$@"

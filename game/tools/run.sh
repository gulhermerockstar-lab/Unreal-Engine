#!/bin/bash
# Roda o projeto numa cópia própria, para vários trabalhos ao mesmo tempo não disputarem o cache.
#   tools/run.sh check                      importa e acusa erros de script
#   tools/run.sh test res://tests/x.gd ...  roda um SceneTree sem janela
#   tools/run.sh shot foto.png [cena] [-- args]   desenha em software e guarda o último quadro
# ZC_WORK: pasta da cópia. METHOD: forward_plus|mobile|gl_compatibility. RES, FRAMES, LIMIT (s).
set -eo pipefail
src=$(cd "$(dirname "$0")/.." && pwd)
work=${ZC_WORK:-${TMPDIR:-/tmp}/zona-cinza}; mkdir -p "$work/p"
cmd=$1; shift
find "$work/p" -mindepth 1 -maxdepth 1 ! -name .godot -exec rm -rf {} +
tar -C "$src" --exclude=./.godot -cf - . | tar -C "$work/p" -xf -
cd "$work/p"
export XDG_DATA_HOME="$work/data"
touch "$work/stamp.new"
if [ "$cmd" = check ] || [ ! -d .godot ] || [ -n "$(find . -path ./.godot -prune -o -type f -newer "$work/stamp" -print -quit 2>/dev/null)" ]; then
  timeout "${LIMIT:-170}" godot --headless --path . --import 2>&1 | grep -E 'ERROR|WARNING|Parse|at:|res://' | head -60 || true
  mv "$work/stamp.new" "$work/stamp"
  # As imagens de dentro dos .glb são extraídas na importação.
  for f in assets/models/*.{jpg,png}; do [ ! -e "$f" ] || [ -e "$src/$f" ] || cp "$f" "$src/$f"; done
  # Identidades e opções de importação nascem na cópia e pertencem ao projeto.
  find . -path ./.godot -prune -o \( -name '*.uid' -o -name '*.import' \) -print | while read -r f; do [ -e "$src/$f" ] || { [ -e "$src/${f%.*}" ] && cp "$f" "$src/$f"; }; done || true
fi
case $cmd in
check) ;;
test) timeout "${LIMIT:-60}" godot --headless --path . --audio-driver Dummy --script "$@" ;;
shot)
  out=$(realpath -m "$OLDPWD/$1"); [[ $1 = /* ]] && out=$1; shift
  method=${METHOD:-forward_plus}; driver=(); [ "$method" = gl_compatibility ] && driver=(--rendering-driver opengl3)
  export VK_ICD_FILENAMES=${VK_ICD_FILENAMES:-/opt/lavapipe/lvp_icd.json}
  rm -rf "$work/f"; mkdir "$work/f"
  # Um desenho por vez na máquina inteira: cada um já usa todos os núcleos.
  flock /tmp/zona-cinza-gpu timeout "${LIMIT:-110}" xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --rendering-method "$method" "${driver[@]}" \
    --resolution "${RES:-800x450}" --audio-driver Dummy --fixed-fps 30 --quit-after "${FRAMES:-15}" --write-movie "$work/f/f.png" "$@" 2>&1 \
    | grep -E 'ERROR|WARNING|at:|SCRIPT|^>' | grep -vE 'leaked|Leaked|PagedAlloc|paged_alloc|utilities.cpp|_free_rids' | awk '!seen[$0]++' | head -40 || true
  last=$(ls "$work"/f/f*.png | tail -1); cp "$last" "$out"; echo "foto: $out" ;;
esac

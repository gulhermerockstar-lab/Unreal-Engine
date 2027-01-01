#!/bin/bash
# Instala o Godot oficial e os modelos de exportação pedidos (Linux x86_64), conferindo o SHA-512.
#   tools/install_godot.sh <pasta do executável> [windows web android ios]
set -euo pipefail
version=4.8
bin=${1:?pasta do executável}; shift
base=https://github.com/godotengine/godot-builds/releases/download/$version-stable
editor=Godot_v$version-stable_linux.x86_64.zip
pack=Godot_v$version-stable_export_templates.tpz
templates=${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/$version.stable
tmp=$(mktemp -d); trap 'rm -rf "$tmp"' EXIT
mkdir -p "$bin" "$templates"; bin=$(cd "$bin" && pwd)
get() {
  curl -fsSL --retry 5 -o "$tmp/$1" "$base/$1"
  (cd "$tmp" && grep -F "  $1" sums.txt | sha512sum -c --quiet)
}
curl -fsSL --retry 5 -o "$tmp/sums.txt" "$base/SHA512-SUMS.txt"
if [ ! -x "$bin/godot" ]; then
  get "$editor"
  unzip -q -o "$tmp/$editor" -d "$tmp"
  mv "$tmp/Godot_v$version-stable_linux.x86_64" "$bin/godot"; chmod +x "$bin/godot"
fi
files=()
for target in "$@"; do
  case $target in
  windows) file=windows_release_x86_64.exe ;;
  web) file=web_nothreads_release.zip ;;
  android) file=android_release.apk ;;
  ios) file=ios.zip ;;
  *) echo "alvo desconhecido: $target"; exit 2 ;;
  esac
  [ -s "$templates/$file" ] || files+=("templates/$file")
done
if [ ${#files[@]} -gt 0 ]; then
  get "$pack"
  unzip -q -o -j "$tmp/$pack" "${files[@]}" templates/version.txt -d "$templates"
fi
"$bin/godot" --version

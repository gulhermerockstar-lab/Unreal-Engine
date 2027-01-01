#!/bin/bash
# Baixa só o que o Godot exige para empacotar e assinar o APK.
#   tools/android_sdk.sh <pasta fora do repositório>
# O uso das ferramentas segue a licença do Android SDK: https://developer.android.com/studio/terms
set -euo pipefail
sdk=${1:?pasta de destino}
mkdir -p "$sdk"; sdk=$(cd "$sdk" && pwd)
base=https://dl.google.com/android/repository
# Nome e SHA-1 publicados em repository2-3.xml.
fetch() { # arquivo sha1 pasta_final
  [ -d "$sdk/$3" ] && return
  local tmp; tmp=$(mktemp -d "$sdk/.baixando.XXXX")
  curl -fsSL --retry 4 -o "$tmp/a.zip" "$base/$1"
  echo "$2  $tmp/a.zip" | sha1sum -c --quiet
  unzip -q "$tmp/a.zip" -d "$tmp/x"
  mkdir -p "$(dirname "$sdk/$3")"
  mv "$tmp/x/"* "$sdk/$3"
  rm -rf "$tmp"
}
# O Godot 4.8 exige exatamente a 36.1.0.
fetch build-tools_r36.1_linux.zip 936a0d6bd5ae3e2118a7567dddbc95ff67ed46e9 build-tools/36.1.0
fetch platform-tools_r37.0.4-linux.zip ea47cb02c83c6194957d618fe62c3d68bccd7f38 platform-tools
fetch platform-36_r02.zip 2c1a80dd4d9f7d0e6dd336ec603d9b5c55a6f576 platforms/android-36
fetch commandlinetools-linux-17093898_latest.zip 004febf4fc1c08a429c3a8bb9811ce5b48c69652 cmdline-tools/latest
echo "$sdk"

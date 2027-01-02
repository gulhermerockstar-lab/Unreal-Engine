#!/bin/bash
# Compila o jogo numa cópia própria, sem mexer no projeto aberto.
#   tools/build.sh windows|web|android|ios [...]     sai em ../build (ou em ZC_OUT)
# ZC_BUILD: pasta de trabalho (guarda a importação entre compilações). GODOT: executável.
# VERSION: 1.2.3 troca a versão do jogo; VERSION_CODE: número da versão no Android e no iOS.
# Android: ANDROID_SDK (padrão: $ANDROID_HOME, ou baixa o necessário), JAVA_HOME, e a chave em
#   GODOT_ANDROID_KEYSTORE_RELEASE_{PATH,USER,PASSWORD}. Sem chave, assina com uma de teste.
set -eo pipefail
src=$(cd "$(dirname "$0")/.." && pwd)
out=$(realpath -m "${ZC_OUT:-$src/../build}")
work=$(realpath -m "${ZC_BUILD:-${TMPDIR:-/tmp}/zona-cinza-build}")
godot=${GODOT:-godot}
[ $# -gt 0 ] || { sed -n '2,8p' "$0"; exit 2; }
mkdir -p "$work/p" "$out"
find "$work/p" -mindepth 1 -maxdepth 1 ! -name .godot -exec rm -rf {} +
tar -C "$src" --exclude=./.godot -cf - . | tar -C "$work/p" -xf -
cd "$work/p"
if [ -n "${VERSION:-}" ]; then
  [[ $VERSION =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || { echo "VERSION inválida: $VERSION"; exit 2; }
  sed -i.bak -E "s|^(config/version=).*|\1\"$VERSION\"|" project.godot
  sed -i.bak -E "s|^(version/name=).*|\1\"$VERSION\"|; s|^(application/short_version=).*|\1\"$VERSION\"|; s|^(application/(file\|product)_version=).*|\1\"$VERSION.0\"|; s|^(version/code=).*|\1${VERSION_CODE:-1}|; s|^(application/version=).*|\1\"${VERSION_CODE:-1}\"|" export_presets.cfg
  rm -f ./*.bak
fi

# Configuração do editor só desta compilação, para não tocar na de quem compila.
# No macOS o Godot ignora XDG_CONFIG_HOME; lá só se exporta iOS, que não precisa dela.
export XDG_CONFIG_HOME="$work/config"
mkdir -p "$XDG_CONFIG_HOME/godot"
if [[ " $* " == *" android "* ]]; then
  sdk=${ANDROID_SDK:-${ANDROID_HOME:-}}
  for need in build-tools/36.1.0 platform-tools platforms/android-36 cmdline-tools/latest; do
    [ -n "$sdk" ] && [ -d "$sdk/$need" ] || { sdk=$("$src/tools/android_sdk.sh" "$work/android-sdk" | tail -1); break; }
  done
  java_home=${JAVA_HOME:-$(dirname "$(dirname "$(readlink -f "$(command -v java)")")")}
  if [ -z "${GODOT_ANDROID_KEYSTORE_RELEASE_PATH:-}" ]; then
    key=${ZC_DEBUG_KEYSTORE:-$work/teste.keystore}
    [ -f "$key" ] || keytool -genkeypair -keystore "$key" -storepass android -keypass android -alias androiddebugkey \
      -dname "CN=Zona Cinza teste" -keyalg RSA -keysize 2048 -validity 10000 2>/dev/null
    export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$key" GODOT_ANDROID_KEYSTORE_RELEASE_USER=androiddebugkey GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=android
    echo "Aviso: APK assinado com chave de teste (não serve para loja)."
  fi
  cat > "$XDG_CONFIG_HOME/godot/editor_settings-4.8.tres" <<CFG
[gd_resource type="EditorSettings" format=3]

[resource]
export/android/java_sdk_path = "$java_home"
export/android/android_sdk_path = "$sdk"
CFG
fi

# Cada plataforma leva texturas do seu tamanho: 2048 no Windows, 1024 no celular e 512 na Web, que baixa tudo antes
# de jogar. Por isso cada tamanho se compila numa pasta, e uma importação não desfaz a outra.
limit_of() { case $1 in web) echo 512 ;; android|ios) echo 1024 ;; *) echo 0 ;; esac; }
limit=$(limit_of "$1"); now=(); later=()
for t in "$@"; do [ "$(limit_of "$t")" = "$limit" ] && now+=("$t") || later+=("$t"); done
if [ ${#later[@]} -gt 0 ]; then
  ZC_BUILD="$work/menor" ZC_OUT="$out" "$src/tools/build.sh" "${later[@]}"
  set -- "${now[@]}"
fi
find assets/textures -name '*.import' -exec sed -i "s|^process/size_limit=.*|process/size_limit=$limit|" {} +

"$godot" --headless --path . --import > "$work/import.log" 2>&1 || { tail -40 "$work/import.log"; exit 1; }
if grep -E -A2 'SCRIPT ERROR|Parse Error' "$work/import.log"; then echo "Falhou: erro de script na importação"; exit 1; fi

for target in "$@"; do
  case $target in
  windows) preset=Windows file=$out/windows/ZonaCinza.exe ;;
  web) preset=Web file=$out/web/index.html ;;
  android) preset=Android file=$out/android/ZonaCinza.apk ;;
  ios) preset=iOS file=$out/ios/ZonaCinza.ipa ;;
  *) echo "alvo desconhecido: $target"; exit 2 ;;
  esac
  dir=$(dirname "$file"); rm -rf "$dir"; mkdir -p "$dir"
  echo "== $preset"
  "$godot" --headless --path . --export-release "$preset" "$file" > "$work/$target.log" 2>&1 || { tail -40 "$work/$target.log"; exit 1; }
  grep -E 'ERROR|WARNING' "$work/$target.log" | sort | uniq -c | head -20 || true
  case $target in
  ios) ls -d "$dir"/*.xcodeproj ;;
  web) ls "$dir"/index.{html,js,wasm,pck} > /dev/null; touch "$dir/.nojekyll" ;;
  *) [ -s "$file" ] ;;
  esac || { echo "Falhou: $preset não gerou a saída"; tail -40 "$work/$target.log"; exit 1; }
  du -sh "$dir"
done

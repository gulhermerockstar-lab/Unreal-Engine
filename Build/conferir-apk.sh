#!/usr/bin/env bash
# Confere um APK pronto: bash Build/conferir-apk.sh arquivo.apk
# Recusa pacote vazio, sem ARM64, sem a engine, sem os dados do jogo, desalinhado, mal assinado ou com assinatura de teste.
set -euo pipefail
apk="${1:?informe o APK}"
falha() { echo "::error::APK recusado: $*" >&2; exit 1; }
[ -s "$apk" ] || falha "arquivo nao existe: $apk"
f="${ANDROID_HOME:?defina ANDROID_HOME}/build-tools/36.0.0"
[ -x "$f/aapt2" ] || falha "faltam as build-tools 36.0.0 em $ANDROID_HOME"
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT

tamanho=$(stat -c %s "$apk")
[ "$tamanho" -gt $((40 * 1024 * 1024)) ] || falha "so $((tamanho / 1048576)) MB; um jogo da Unreal completo e maior que 40 MB."
unzip -tqq "$apk" || falha "zip corrompido"
unzip -Z1 "$apk" > "$tmp/lista"
"$f/aapt2" dump badging "$apk" > "$tmp/ficha"
pacote=$(sed -n "s/^package: name='\([^']*\)'.*/\1/p" "$tmp/ficha")
[ -n "$pacote" ] || falha "sem nome de pacote"
abis=$(sed -n 's#^lib/\([^/]*\)/.*#\1#p' "$tmp/lista" | sort -u | tr '\n' ' ')
[ "$abis" = "arm64-v8a " ] || falha "arquiteturas: '$abis' (esperado so arm64-v8a)"
grep -qx 'lib/arm64-v8a/libUnreal.so' "$tmp/lista" || falha "falta lib/arm64-v8a/libUnreal.so"
unzip -p "$apk" lib/arm64-v8a/libUnreal.so > "$tmp/lib.so"
python3 -I - "$tmp/lib.so" <<'P' || falha "libUnreal.so nao e um ELF ARM64"
import struct, sys
b = open(sys.argv[1], "rb").read(20)
sys.exit(0 if b[:5] == b"\x7fELF\x02" and struct.unpack("<H", b[18:20])[0] == 183 else 1)
P
if grep -q '^application-debuggable' "$tmp/ficha"; then falha "esta em modo de depuracao"; fi

# Dados dentro do APK: a Unreal os guarda como assets/main.obb.png, que e um zip com .pak/.ucas.
if grep -qx 'assets/main.obb.png' "$tmp/lista"; then
	unzip -p "$apk" assets/main.obb.png > "$tmp/obb"
	unzip -l "$tmp/obb" > "$tmp/dados" || falha "assets/main.obb.png nao abre"
else
	unzip -l "$apk" > "$tmp/dados"
fi
dados=$(awk '/\.(pak|ucas)$/ {s += $1} END {printf "%d", s}' "$tmp/dados")
[ "$dados" -gt $((10 * 1024 * 1024)) ] || falha "sem os dados do jogo (.pak/.ucas somam $dados bytes)"

"$f/zipalign" -c -P 16 4 "$apk" || falha "desalinhado"
"$f/apksigner" verify --verbose --print-certs "$apk" > "$tmp/assinatura" || falha "assinatura invalida"
grep -qE 'v2 scheme.*true|v3 scheme.*true' "$tmp/assinatura" || falha "falta a assinatura v2/v3"
if grep -qiE 'CN=(Android Debug|Rally Provisoria)' "$tmp/assinatura"; then falha "assinado com a chave de teste"; fi

{
	echo "Pacote: $pacote $(sed -n "s/.*versionName='\([^']*\)'.*/\1/p" "$tmp/ficha" | head -1)"
	echo "Tamanho: $((tamanho / 1048576)) MB (dados do jogo: $((dados / 1048576)) MB)"
	echo "Arquitetura: arm64-v8a"
	grep -E "^(sdkVersion|minSdkVersion|targetSdkVersion)" "$tmp/ficha" | tr '\n' ' '; echo
	grep -m1 'SHA-256 digest' "$tmp/assinatura" || true
	echo "SHA-256 do arquivo: $(sha256sum "$apk" | cut -d' ' -f1)"
} | tee "$(dirname "$apk")/conferencia.txt"

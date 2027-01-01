#!/usr/bin/env bash
# Instala e abre o APK no aparelho/emulador ligado ao adb. bash Build/testar-emulador.sh jogo.apk pasta-de-saida
# Escreve resultado.txt: "abriu", "fechou: ..." ou "nao testado: ...". Nunca chama de teste o que nao rodou.
set -uo pipefail
apk="$1"; saida="$2"; mkdir -p "$saida"
dizer() { echo "$*" | tee "$saida/resultado.txt"; exit 0; }
f="$(find "$ANDROID_HOME/build-tools" -name aapt2 | sort -V | tail -1)"
pacote=$("$f" dump badging "$apk" | sed -n "s/^package: name='\([^']*\)'.*/\1/p")
adb wait-for-device
echo "ABIs do aparelho: $(adb shell getprop ro.product.cpu.abilist)" | tee "$saida/aparelho.txt"
if ! adb install -r -g "$apk" > "$saida/instalacao.txt" 2>&1; then
	if grep -q NO_MATCHING_ABIS "$saida/instalacao.txt"; then dizer "nao testado: este emulador x86 nao executa ARM64"; fi
	dizer "nao testado: a instalacao no emulador falhou ($(tail -1 "$saida/instalacao.txt"))"
fi
adb logcat -c
adb shell monkey -p "$pacote" -c android.intent.category.LAUNCHER 1 > /dev/null 2>&1
vivo=""
for i in 1 2 3 4 5 6; do
	sleep 20
	adb exec-out screencap -p > "$saida/tela-$i.png"
	vivo="$(adb shell pidof "$pacote" | tr -d '\r')"
	[ -n "$vivo" ] || break
done
adb logcat -d > "$saida/logcat.txt"
[ -n "$vivo" ] || dizer "fechou: o jogo encerrou no emulador; veja logcat.txt"
grep -q 'LogRally\|LogInit\|UE  ' "$saida/logcat.txt" || dizer "nao testado: o processo ficou aberto, mas a engine nao escreveu nada"
dizer "abriu"

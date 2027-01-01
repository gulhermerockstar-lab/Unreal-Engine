#!/usr/bin/env bash
# Prova que Build/conferir-apk.sh recusa APK ruim. Monta pacotes de mentira, so para este teste, em uma pasta temporaria.
# Precisa de aapt, aapt2, zipalign, apksigner, zip, keytool, android-framework-res (ou ANDROID_JAR) e gcc-aarch64-linux-gnu.
set -euo pipefail
raiz="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
base="$(mktemp -d)"
ferramentas="$base/sdk/build-tools/36.0.0"; mkdir -p "$ferramentas"
export ANDROID_HOME="$base/sdk"
ln -s "$(command -v aapt2)" "$ferramentas/aapt2"
ln -s "$(command -v apksigner)" "$ferramentas/apksigner"
# O zipalign das distribuicoes pode nao ter -P (paginas de 16 KB): aqui ele vira -p.
cat > "$ferramentas/zipalign" <<'E'
#!/usr/bin/env bash
a=(); while [ $# -gt 0 ]; do if [ "$1" = -P ]; then a+=(-p); shift 2; else a+=("$1"); shift; fi; done
exec zipalign "${a[@]}"
E
chmod +x "$ferramentas/zipalign"
senha=senhadeteste1
cat > "$base/AndroidManifest.xml" <<'E'
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="com.teste.conferidor" android:versionCode="1" android:versionName="0.0.1"><uses-sdk android:minSdkVersion="26" android:targetSdkVersion="35"/><application android:label="x"/></manifest>
E
aapt package -f -I "${ANDROID_JAR:-/usr/share/android-framework-res/framework-res.apk}" -M "$base/AndroidManifest.xml" -F "$base/base.apk"
echo 'int f(void) { return 1; }' > "$base/a.c"
aarch64-linux-gnu-gcc -shared -o "$base/lib.so" "$base/a.c"
for dono in "boa:CN=Rally" "teste:CN=Android Debug" "provisoria:CN=Rally Provisoria"; do
	keytool -genkeypair -keystore "$base/${dono%%:*}.ks" -alias rally -storepass "$senha" -keypass "$senha" -keyalg RSA -validity 99 -dname "${dono#*:}" 2> /dev/null
done

# caso <nome> <trecho esperado, ou "aceito"> <MB de dados> <MB de enchimento> <abis> <chave ou nada>
caso() {
	local d="$base/$1" r=0; mkdir -p "$d/assets"; cp "$base/base.apk" "$d/u.apk"
	if [ "$3" -gt 0 ]; then head -c "$(($3 * 1048576))" /dev/urandom > "$d/d.pak"; (cd "$d" && zip -q0 assets/main.obb.png.zip d.pak && mv assets/main.obb.png.zip assets/main.obb.png); fi
	head -c "$(($4 * 1048576))" /dev/urandom > "$d/assets/enche"
	for abi in $5; do mkdir -p "$d/lib/$abi"; cp "$base/lib.so" "$d/lib/$abi/libUnreal.so"; done
	(cd "$d" && zip -q0r u.apk assets && if [ -d lib ]; then zip -q0r u.apk lib; fi)
	"$ferramentas/zipalign" -f -P 16 4 "$d/u.apk" "$d/jogo.apk"
	[ "$6" = nada ] || apksigner sign --ks "$base/$6.ks" --ks-key-alias rally --ks-pass "pass:$senha" "$d/jogo.apk" 2> /dev/null
	bash "$raiz/Build/conferir-apk.sh" "$d/jogo.apk" > "$d/saida.txt" 2>&1 || r=$?
	if { [ "$2" = aceito ] && [ "$r" = 0 ]; } || { [ "$2" != aceito ] && [ "$r" != 0 ] && grep -qF "$2" "$d/saida.txt"; }; then
		echo "ok     $1"
	else
		echo "FALHOU $1 (esperava: $2)"; cat "$d/saida.txt"; touch "$base/falhou"
	fi
}
caso pequeno          "so "                  1  0 arm64-v8a          boa &
caso sem_dados        "sem os dados do jogo" 0 45 arm64-v8a          boa &
caso sem_engine       "arquiteturas: ''"    45  0 ""                 boa &
caso com_x86          "arquiteturas"        45  0 "arm64-v8a x86_64" boa &
caso sem_assinatura   "assinatura invalida" 45  0 arm64-v8a          nada &
caso chave_de_teste   "chave de teste"      45  0 arm64-v8a          teste &
caso chave_provisoria "chave de teste"      45  0 arm64-v8a          provisoria &
wait
caso estrutura_valida aceito                45  0 arm64-v8a          boa
echo "pasta temporaria: $base"
[ ! -e "$base/falhou" ]

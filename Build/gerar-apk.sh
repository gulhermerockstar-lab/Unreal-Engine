#!/usr/bin/env bash
# Gera o APK ARM64 de verdade: compila, cria os assets, cozinha em ASTC, empacota e assina. Precisa da Unreal 5.9 com Android.
#   UE_ROOT                    raiz da engine
#   CONFIGURACAO=Shipping      ou Development (registra mais, bom para achar erros)
#   CHAVE, CHAVE_SENHA, CHAVE_NOME   arquivo .keystore, senha e apelido (alias)
# Opcionais, para maquinas pequenas ou sem IPv6:
#   PRONTO=1                   usa o editor e o Content/Gerado que ja existem (pula os passos 1 e 2)
#   ARGS_UBT                   ex.: "-NoUBA -NoDebugInfo -MaxParallelActions=4"
#   ARGS_EDITOR                ex.: "-DDC=(Local)" (cache em arquivos: o Zen precisa de IPv6)
# Saida: Saida/Rally-Unreal-Android.apk
set -euo pipefail
raiz="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
falha() { echo "::error::$*" >&2; exit 1; }
[ "$(id -u)" != 0 ] || falha "A Unreal nao roda como root. Use um usuario comum."
ue="$(bash "$raiz/Build/achar-engine.sh")"
projeto="$raiz/RallyUnreal.uproject"
configuracao="${CONFIGURACAO:-Shipping}"
case "$configuracao" in Shipping|Development) ;; *) falha "CONFIGURACAO deve ser Shipping ou Development." ;; esac
for v in CHAVE CHAVE_SENHA CHAVE_NOME; do [ -n "${!v:-}" ] || falha "Falta $v: sem chave o APK nao pode ser assinado (docs/COMPILAR.md, parte 3)."; done
[ -s "$CHAVE" ] || falha "Arquivo da chave nao encontrado: $CHAVE"
for v in ANDROID_HOME NDKROOT JAVA_HOME; do [ -d "${!v:-/nao-existe}" ] || falha "$v nao aponta para uma pasta. Rode Build/nuvem/preparar-vm.sh ou ajuste o ambiente."; done
[ -f "$raiz/Content/Data/cars.json" ] && [ -d "$raiz/SourceArt/Meshes" ] || falha "Faltam os dados exportados. Rode antes: bash Tools/Exporter/run.sh"
"$JAVA_HOME/bin/keytool" -list -keystore "$CHAVE" -alias "$CHAVE_NOME" -storepass:env CHAVE_SENHA > /dev/null 2>&1 || falha "A senha ou o apelido da chave nao conferem."

read -ra ubt <<< "${ARGS_UBT:-}"; read -ra doeditor <<< "${ARGS_EDITOR:-}"; uat=()
[ -z "${ARGS_UBT:-}" ] || uat+=("-UbtArgs=$ARGS_UBT")
[ -z "${ARGS_EDITOR:-}" ] || uat+=("-AdditionalCookerOptions=$ARGS_EDITOR")

editor="$ue/Engine/Binaries/Linux/UnrealEditor" # no Linux o proprio AutomationTool usa este, sem -Cmd
if [ "${PRONTO:-}" != 1 ]; then
echo "== 1/4 Compilar o editor do projeto"
"$ue/Engine/Build/BatchFiles/Linux/Build.sh" RallyUnrealEditor Linux Development -project="$projeto" -waitmutex "${ubt[@]}"
echo "== 2/4 Criar os assets a partir de SourceArt"
rm -rf "$raiz/Content/Gerado"
"$editor" "$projeto" -run=RallyContent -unattended -nopause -nosplash -nullrhi -stdout -FullStdOutLogOutput "${doeditor[@]}"
else uat+=(-nocompileeditor); fi
[ -x "$editor" ] || falha "O editor nao foi gerado: $editor"
for d in Cars Maps Plants Audio Textures Materials; do
	[ -n "$(find "$raiz/Content/Gerado/$d" -name '*.uasset' -print -quit 2>/dev/null)" ] || falha "O RallyContent nao criou nada em Content/Gerado/$d."
done

echo "== 3/4 Cozinhar e empacotar ($configuracao, ASTC, ARM64)"
# -distribution e obrigatorio para o APK sair sem modo de depuracao, e exige uma chave. A Unreal escreve a senha dela em
# Intermediate/Android/*/gradle.properties; por isso recebe uma chave provisoria, e a verdadeira so passa pelo apksigner, no fim.
ini="$raiz/Config/Android/AndroidEngine.ini"; copia="$(mktemp)"; tinha=""; provisoria="$raiz/Build/Android/provisoria.keystore"
mkdir -p "$(dirname "$ini")" "$raiz/Build/Android"
if [ -f "$ini" ]; then tinha=1; cp "$ini" "$copia"; fi
limpar() { if [ -n "$tinha" ]; then cp "$copia" "$ini"; else rm -f "$ini"; fi; rm -f "$copia" "$provisoria"; }
trap limpar EXIT
rm -f "$provisoria"
"$JAVA_HOME/bin/keytool" -genkeypair -keystore "$provisoria" -storetype PKCS12 -alias provisoria -storepass provisoria -keypass provisoria \
	-keyalg RSA -keysize 2048 -validity 365 -dname "CN=Rally Provisoria" 2> /dev/null
{
	echo
	echo "[/Script/AndroidRuntimeSettings.AndroidRuntimeSettings]"
	echo "KeyStore=$(basename "$provisoria")"
	echo "KeyAlias=provisoria"
	echo "KeyStorePassword=provisoria"
	echo "KeyPassword=provisoria"
} >> "$ini"
rm -rf "$raiz/Saida"; mkdir -p "$raiz/Saida"
"$ue/Engine/Build/BatchFiles/RunUAT.sh" BuildCookRun -project="$projeto" -noP4 -utf8output -unattended \
	-platform=Android -cookflavor=ASTC -clientconfig="$configuracao" -distribution \
	-build -cook -stage -package -pak -iostore -compressed -archive -archivedirectory="$raiz/Saida/pacote" "${uat[@]}"
limpar; trap - EXIT

echo "== 4/4 Assinar e conferir"
mapfile -t apks < <(find "$raiz/Saida/pacote" -name '*.apk' ! -name 'AFS*')
[ "${#apks[@]}" = 1 ] || falha "Esperava um APK, achei ${#apks[@]}."
ferramentas="$ANDROID_HOME/build-tools/36.0.0"
apk="$raiz/Saida/Rally-Unreal-Android.apk"
"$ferramentas/zipalign" -f -P 16 4 "${apks[0]}" "$apk"
"$ferramentas/apksigner" sign --ks "$CHAVE" --ks-key-alias "$CHAVE_NOME" --ks-pass env:CHAVE_SENHA --key-pass env:CHAVE_SENHA "$apk"
rm -f "$apk.idsig"
bash "$raiz/Build/conferir-apk.sh" "$apk"

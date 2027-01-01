#!/usr/bin/env bash
# Prepara uma maquina Ubuntu 22.04 ou 24.04 (x86_64) na nuvem para compilar o jogo e a registra como runner do GitHub.
# Rode com um usuario comum que tenha sudo. Pode ser repetido: o que ja esta pronto e reaproveitado.
#
#   bash preparar-vm.sh                      faz tudo
#   MODO=instalada bash preparar-vm.sh       gera tambem a engine "instalada" com Android (mais disco e horas)
#   UE_ROOT=/pasta bash preparar-vm.sh       usa uma engine 5.7 que ja esta na maquina
#   SEM_RUNNER=1                             so prepara, sem ligar ao GitHub
#   RUNNER=fixo                              o runner fica ligado para varias execucoes (so em repositorio PRIVADO)
#
# A licenca da Unreal nao deixa redistribuir a engine: nao publique esta pasta, um disco com ela nem uma imagem Docker dela.
set -euo pipefail
falha() { echo "ERRO: $*" >&2; exit 1; }
passo() { printf '\n== %s\n' "$*"; }
[ "$(id -u)" != 0 ] || falha "nao rode como root: a Unreal se recusa a abrir. Crie um usuario com sudo e entre com ele."
[ "$(uname -m)" = x86_64 ] || falha "precisa de processador x86_64."
modo="${MODO:-fonte}"; case "$modo" in fonte|instalada) ;; *) falha "MODO deve ser fonte ou instalada." ;; esac
ue="${UE_ROOT:-$HOME/UnrealEngine}"; ramo="${UE_RAMO:-5.7}"
android="$HOME/Android/Sdk"; ndk="27.2.12479018" # r27c
repo="${REPO:-gulhermerockstar-lab/rally-unreal}"

passo "Conferir a maquina"
livre=$(df -BG --output=avail "$HOME" | tail -1 | tr -dc 0-9); memoria=$(awk '/MemTotal/ {print int($2 / 1048576)}' /proc/meminfo)
echo "$(nproc) nucleos, $memoria GB de memoria, $livre GB livres"
if [ ! -x "$ue/Engine/Binaries/Linux/UnrealEditor-Cmd" ]; then
	minimo=250; [ "$modo" = fonte ] || minimo=450 # estimativas
	[ "$livre" -ge "$minimo" ] || falha "menos de $minimo GB livres para compilar a engine. Aumente o disco da maquina."
	[ "$memoria" -ge 30 ] || falha "menos de 32 GB de memoria: a compilacao da engine costuma ser morta no meio."
fi

passo "Programas do sistema"
sudo apt-get update -qq
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq git curl unzip zip jq python3 build-essential openjdk-21-jdk-headless \
	xdg-user-dirs libvulkan1 libnss3 libx11-6 libxcb1 libfontconfig1 libglib2.0-0 > /dev/null
java="$(dirname "$(dirname "$(readlink -f /usr/lib/jvm/java-21-openjdk-amd64/bin/javac)")")"

passo "Android SDK 35, build-tools 35.0.1, NDK r27c"
if [ ! -x "$android/cmdline-tools/latest/bin/sdkmanager" ]; then
	t="$(mktemp -d)"
	curl -fsSL -o "$t/f.zip" https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip
	unzip -q "$t/f.zip" -d "$t"; mkdir -p "$android/cmdline-tools"; mv "$t/cmdline-tools" "$android/cmdline-tools/latest"; rm -rf "$t"
fi
export JAVA_HOME="$java" ANDROID_HOME="$android" ANDROID_SDK_ROOT="$android" NDKROOT="$android/ndk/$ndk" NDK_ROOT="$android/ndk/$ndk"
echo "Ao continuar voce aceita as licencas do Android SDK (https://developer.android.com/studio/terms)."
set +o pipefail; yes | "$android/cmdline-tools/latest/bin/sdkmanager" --licenses > /dev/null; set -o pipefail
"$android/cmdline-tools/latest/bin/sdkmanager" --install platform-tools "platforms;android-35" "build-tools;35.0.1" "ndk;$ndk" "cmake;3.22.1" > /dev/null
[ -d "$NDKROOT" ] || falha "o NDK r27c nao foi instalado."

if [ ! -f "$ue/Engine/Build/Build.version" ]; then
	passo "Baixar o codigo da Unreal $ramo"
	echo "Precisa de conta Epic ligada ao GitHub e do convite da organizacao EpicGames aceito (docs/COMPILAR.md, parte 1)."
	if [ -z "${EPIC_TOKEN:-}" ]; then read -rsp "Token do GitHub (classic, escopo repo; nao aparece na tela): " EPIC_TOKEN; echo; fi
	export EPIC_TOKEN
	codigo=$(curl -s -o /dev/null -w '%{http_code}' -K - https://api.github.com/repos/EpicGames/UnrealEngine <<<"header = \"Authorization: Bearer $EPIC_TOKEN\"")
	[ "$codigo" = 200 ] || falha "este token nao enxerga EpicGames/UnrealEngine (resposta $codigo). Confira a ligacao Epic-GitHub, o convite e o escopo repo."
	# O token so existe na memoria: o git pergunta a este ajudante e nada fica gravado.
	pergunta="$(mktemp)"; printf '#!/bin/sh\ncase "$1" in Username*) echo x-access-token ;; *) echo "$EPIC_TOKEN" ;; esac\n' > "$pergunta"; chmod 700 "$pergunta"
	GIT_ASKPASS="$pergunta" GIT_TERMINAL_PROMPT=0 git -c credential.helper= clone --depth 1 -b "$ramo" https://github.com/EpicGames/UnrealEngine.git "$ue" || { rm -f "$pergunta"; falha "o download da engine falhou."; }
	rm -f "$pergunta"; unset EPIC_TOKEN
fi

if [ ! -x "$ue/Engine/Binaries/Linux/UnrealEditor-Cmd" ]; then
	passo "Compilar o editor (horas; deixe rodando, por exemplo dentro do tmux)"
	[ ! -f "$ue/Setup.sh" ] || (cd "$ue" && ./Setup.sh)
	for alvo in ShaderCompileWorker UnrealPak InterchangeWorker UnrealEditor; do
		"$ue/Engine/Build/BatchFiles/Linux/Build.sh" "$alvo" Linux Development -waitmutex
	done
fi

if [ "$modo" = instalada ]; then
	passo "Gerar a engine instalada com Android"
	pronta="$ue/LocalBuilds/Engine/Linux"
	(cd "$ue" && ./Engine/Build/BatchFiles/RunUAT.sh BuildGraph -target="Make Installed Build Linux" -script=Engine/Build/InstalledEngineBuild.xml \
		-set:HostPlatformOnly=true -set:WithAndroid=true -set:WithDDC=false -set:WithFullDebugInfo=false -set:GameConfigurations="Development;Shipping" -clean)
	UE_ROOT="$pronta" bash "$(dirname "${BASH_SOURCE[0]}")/../achar-engine.sh" > /dev/null || falha "a engine instalada saiu sem Android. Use MODO=fonte, que compila o Android junto com o jogo."
	ue="$pronta"
fi

passo "Gravar o ambiente"
{
	echo "UE_ROOT=$ue"; echo "JAVA_HOME=$JAVA_HOME"; echo "ANDROID_HOME=$android"; echo "ANDROID_SDK_ROOT=$android"; echo "NDKROOT=$NDKROOT"; echo "NDK_ROOT=$NDKROOT"
} > "$HOME/rally-ambiente.env"
cat "$HOME/rally-ambiente.env"

[ -z "${SEM_RUNNER:-}" ] || { echo "Maquina pronta (sem runner)."; exit 0; }
passo "Ligar ao GitHub como runner de $repo"
runner="$HOME/actions-runner"
if [ ! -x "$runner/config.sh" ]; then
	mkdir -p "$runner"
	ficha="$(curl -fsSL https://api.github.com/repos/actions/runner/releases/latest | jq -c '.assets[] | select(.name | test("^actions-runner-linux-x64-[0-9.]+\\.tar\\.gz$"))')"
	curl -fsSL -o "$runner/r.tgz" "$(jq -r .browser_download_url <<<"$ficha")"
	soma="$(jq -r '.digest // empty' <<<"$ficha")"; [ -n "$soma" ] || falha "o GitHub nao informou a soma do runner."
	echo "${soma#sha256:}  $runner/r.tgz" | sha256sum -c -
	tar -xzf "$runner/r.tgz" -C "$runner"; rm "$runner/r.tgz"
	(cd "$runner" && sudo ./bin/installdependencies.sh > /dev/null)
fi
cp "$HOME/rally-ambiente.env" "$runner/.env"
echo "No GitHub: $repo > Settings > Actions > Runners > New self-hosted runner. Copie so o codigo depois de --token (vale 1 hora)."
read -rsp "Codigo: " codigo_runner; echo
opcoes=(--unattended --replace --url "https://github.com/$repo" --token "$codigo_runner" --labels unreal-android --name "unreal-$(hostname)")
[ "${RUNNER:-efemero}" = fixo ] || opcoes+=(--ephemeral)
cd "$runner"
rm -f .runner .credentials .credentials_rsaparams
./config.sh "${opcoes[@]}"
echo "Esperando uma execucao do fluxo \"APK Android\". Deixe esta janela aberta. No modo normal o runner atende UMA execucao e se desliga;"
echo "para outra, rode este script de novo. DESLIGUE a maquina quando terminar: ela cobra por hora."
exec ./run.sh

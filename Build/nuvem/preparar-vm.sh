#!/usr/bin/env bash
# Prepara uma maquina Ubuntu 22.04 ou 24.04 (x86_64) na nuvem para compilar o jogo e a registra como runner do GitHub.
# Rode com um usuario comum que tenha sudo. Pode ser repetido: o que ja esta pronto e reaproveitado.
#
#   bash preparar-vm.sh                      faz tudo
#   MODO=instalada bash preparar-vm.sh       gera tambem a engine "instalada" com Android (mais disco e horas)
#   UE_ROOT=/pasta bash preparar-vm.sh       usa uma engine 5.9 que ja esta na maquina
#   SEM_RUNNER=1                             so prepara, sem ligar ao GitHub
#   UE_REPO, UE_COMMIT                       outro fork ou outra versao da engine
#   RUNNER=fixo                              o runner fica ligado para varias execucoes (so em repositorio PRIVADO)
#
# A licenca da Unreal nao deixa redistribuir a engine: nao publique esta pasta, um disco com ela nem uma imagem Docker dela.
set -euo pipefail
falha() { echo "ERRO: $*" >&2; exit 1; }
passo() { printf '\n== %s\n' "$*"; }
[ "$(id -u)" != 0 ] || falha "nao rode como root: a Unreal se recusa a abrir. Crie um usuario com sudo e entre com ele."
[ "$(uname -m)" = x86_64 ] || falha "precisa de processador x86_64."
modo="${MODO:-fonte}"; case "$modo" in fonte|instalada) ;; *) falha "MODO deve ser fonte ou instalada." ;; esac
ue="${UE_ROOT:-$HOME/UnrealEngine}"; ue_repo="${UE_REPO:-gulhermerockstar-lab/UnrealEngine}"
# Sempre o mesmo commit: o ramo release da Epic muda e quebraria o projeto.
ue_commit="${UE_COMMIT:-57158df66100894d30bfab1ef1050c8ca62b4707}"
android="$HOME/Android/Sdk"; ndk="27.2.12479018" # r27c
repo="${REPO:-gulhermerockstar-lab/rally-unreal}"
projeto="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)/RallyUnreal.uproject"
export NuGetAudit=false # como no Dockerfile da Epic: avisos de auditoria derrubariam a compilacao das ferramentas

passo "Conferir a maquina"
livre=$(df -BG --output=avail "$HOME" | tail -1 | tr -dc 0-9); memoria=$(awk '/MemTotal/ {print int($2 / 1048576)}' /proc/meminfo)
echo "$(nproc) nucleos, $memoria GB de memoria, $livre GB livres"
if [ ! -x "$ue/Engine/Binaries/Linux/ShaderCompileWorker" ]; then
	minimo=250; [ "$modo" = fonte ] || minimo=450 # estimativas
	[ "$livre" -ge "$minimo" ] || falha "menos de $minimo GB livres para compilar a engine. Aumente o disco da maquina."
	[ "$memoria" -ge 30 ] || falha "menos de 32 GB de memoria: a compilacao da engine costuma ser morta no meio."
fi

passo "Programas do sistema"
sudo apt-get update -qq
# Bibliotecas de Engine/Extras/Containers/Dockerfiles/linux/dev: sem elas o editor pode nao abrir nem cozinhar.
som=libasound2; if apt-cache show libasound2t64 > /dev/null 2>&1; then som=libasound2t64; fi # nome novo no Ubuntu 24.04
sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq git curl unzip zip jq python3 build-essential openjdk-21-jdk-headless \
	ca-certificates netbase shared-mime-info tzdata xdg-user-dirs xdg-utils "$som" libatk1.0-0 libatk-bridge2.0-0 libcairo2 libfontconfig1 \
	libfreetype6 libgbm1 libglu1-mesa libnss3 libnspr4 libpango-1.0-0 libpangocairo-1.0-0 libsm6 libxcomposite1 libxcursor1 libxdamage1 \
	libxi6 libxkbcommon-x11-0 libxrandr2 libxrender1 libxss1 libxtst6 libxv1 x11-xkb-utils xkb-data libavahi-client3 libvulkan1 > /dev/null
java="$(dirname "$(dirname "$(readlink -f /usr/lib/jvm/java-21-openjdk-amd64/bin/javac)")")"

# Versoes de Engine/Config/Android/Android_SDK.json. A engine aceita JDK 17 ou mais novo (AndroidPlatformSDK.cs).
passo "Android SDK 36, build-tools 36.0.0, NDK r27c"
if [ ! -x "$android/cmdline-tools/latest/bin/sdkmanager" ]; then
	t="$(mktemp -d)"
	curl -fsSL -o "$t/f.zip" https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip
	unzip -q "$t/f.zip" -d "$t"; mkdir -p "$android/cmdline-tools"; mv "$t/cmdline-tools" "$android/cmdline-tools/latest"; rm -rf "$t"
fi
export JAVA_HOME="$java" ANDROID_HOME="$android" ANDROID_SDK_ROOT="$android" NDKROOT="$android/ndk/$ndk" NDK_ROOT="$android/ndk/$ndk"
echo "Ao continuar voce aceita as licencas do Android SDK (https://developer.android.com/studio/terms)."
set +o pipefail; yes | "$android/cmdline-tools/latest/bin/sdkmanager" --licenses > /dev/null; set -o pipefail
"$android/cmdline-tools/latest/bin/sdkmanager" --install platform-tools "platforms;android-36" "build-tools;36.0.0" "ndk;$ndk" "cmake;3.22.1" > /dev/null
[ -d "$NDKROOT" ] || falha "o NDK r27c nao foi instalado."

if [ ! -f "$ue/Engine/Build/Build.version" ]; then
	passo "Baixar o codigo da Unreal ($ue_repo, commit ${ue_commit:0:12})"
	echo "O fork e privado: precisa de um token seu do GitHub que possa ler $ue_repo (docs/COMPILAR.md, parte 2)."
	if [ -z "${EPIC_TOKEN:-}" ]; then read -rsp "Token (nao aparece na tela): " EPIC_TOKEN; echo; fi
	export EPIC_TOKEN
	codigo=$(curl -s -o /dev/null -w '%{http_code}' -K - "https://api.github.com/repos/$ue_repo/commits/$ue_commit" <<<"header = \"Authorization: Bearer $EPIC_TOKEN\"")
	[ "$codigo" = 200 ] || falha "este token nao le o commit em $ue_repo (resposta $codigo). Confira o acesso do token e se sua conta continua na organizacao EpicGames."
	# O token so existe na memoria: o git pergunta a este ajudante e nada fica gravado.
	pergunta="$(mktemp)"; printf '#!/bin/sh\ncase "$1" in Username*) echo x-access-token ;; *) echo "$EPIC_TOKEN" ;; esac\n' > "$pergunta"; chmod 700 "$pergunta"
	mkdir -p "$ue"; git -C "$ue" init -q
	git -C "$ue" remote add origin "https://github.com/$ue_repo.git" 2> /dev/null || git -C "$ue" remote set-url origin "https://github.com/$ue_repo.git"
	ok=""; for _ in 1 2 3; do
		if GIT_ASKPASS="$pergunta" GIT_TERMINAL_PROMPT=0 git -C "$ue" -c credential.helper= fetch --depth 1 origin "$ue_commit"; then ok=1; break; fi
	done
	rm -f "$pergunta"; unset EPIC_TOKEN
	[ -n "$ok" ] || falha "o download da engine falhou."
	git -C "$ue" checkout -q --detach FETCH_HEAD
fi

instalada=""; if [ -f "$ue/Engine/Build/InstalledBuild.txt" ]; then instalada=1; fi
if [ -z "$instalada" ] && [ ! -f "$ue/Engine/Build/OneTimeSetupPerformed" ]; then
	passo "Baixar as dependencias da engine (cdn.unrealengine.com)"
	# Somas de Commit.gitdeps.xml: tudo = 33,3 GB baixados e 93,4 GB no disco. Com estes cortes, 14,1 e 44,6 GB (instalada: 15,5 e 46,3).
	fora=(Win32 Win64 WinArm64 WinArm64ec Mac IOS TVOS VisionOS osx-x64 osx-arm64 win-x64 win-x86 win-arm64 LinuxArm64 linux-arm64
		aarch64-unknown-linux-gnueabi /Engine/Plugins/MetaHuman/MetaHumanCharacter/Content /Engine/Plugins/MetaHuman/MetaHumanAnimator/Content
		/Engine/Documentation /Engine/Extras/Horde /Engine/Extras/P4VUtils /Engine/Extras/Maya_AnimationRiggingTools)
	# "Make Feature Packs" da engine instalada le Templates e Samples; a de codigo-fonte nao precisa deles.
	[ "$modo" = instalada ] || fora+=(/Samples /Templates)
	# --no-cache: senao uma segunda copia dos pacotes fica em .git/ue-gitdeps.
	(cd "$ue" && ./Setup.sh --force --no-cache "${fora[@]/#/--exclude=}")
fi

if [ -z "$instalada" ] && [ "$modo" = fonte ]; then
	passo "Compilar as ferramentas e o editor (horas; deixe rodando, por exemplo dentro do tmux)"
	(cd "$ue" && ./Engine/Build/BatchFiles/BuildUBT.sh)
	for alvo in ShaderCompileWorker UnrealPak InterchangeWorker; do
		"$ue/Engine/Build/BatchFiles/Linux/Build.sh" "$alvo" Linux Development -waitmutex
	done
	# O editor do projeto compila so os plugins usados; o alvo UnrealEditor compila todos os modulos da engine.
	"$ue/Engine/Build/BatchFiles/Linux/Build.sh" RallyUnrealEditor Linux Development -project="$projeto" -waitmutex ||
		echo "AVISO: o editor ainda nao compilou. Se o erro for no codigo do jogo, ele aparece de novo no fluxo APK Android; a parte pronta da engine fica guardada."
fi

if [ -z "$instalada" ] && [ "$modo" = instalada ]; then
	passo "Gerar a engine instalada com Android (horas, mais que no modo fonte)"
	pronta="$ue/LocalBuilds/Engine/Linux"
	if [ ! -f "$pronta/Engine/Build/InstalledBuild.txt" ]; then
		(cd "$ue" && ./Engine/Build/BatchFiles/BuildUBT.sh && ./Engine/Build/BatchFiles/RunUAT.sh BuildGraph \
			-target="Make Installed Build Linux" -script=Engine/Build/InstalledEngineBuild.xml -NoP4 \
			-set:HostPlatformOnly=true -set:WithAndroid=true -set:WithLinuxArm64=false -set:WithDDC=false -set:GameConfigurations="Development;Shipping")
	fi
	ue="$pronta"
fi
UE_ROOT="$ue" bash "$(dirname "$projeto")/Build/achar-engine.sh" > /dev/null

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

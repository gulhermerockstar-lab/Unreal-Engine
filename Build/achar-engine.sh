#!/usr/bin/env bash
# Acha a Unreal 5.9 com Android e escreve o caminho. Sai com 1 e explica se nao houver.
#   UE_ROOT=/pasta  raiz da engine (a pasta que contem "Engine"). Sem ela: ~/UnrealEngine e /opt/UnrealEngine.
set -euo pipefail
falha() { echo "::error::$*" >&2; echo "Veja docs/COMPILAR.md." >&2; exit 1; }
ue=""
for p in "${UE_ROOT:-}" "$HOME/UnrealEngine" /opt/UnrealEngine; do
	if [ -n "$p" ] && [ -f "$p/Engine/Build/Build.version" ]; then ue="$p"; break; fi
done
[ -n "$ue" ] || falha "Unreal Engine nao encontrada nesta maquina. Rode Build/nuvem/preparar-vm.sh nela ou defina a variavel UE_ROOT."
versao="$(python3 -I -c 'import json,sys; v=json.load(open(sys.argv[1])); print("%d.%d" % (v["MajorVersion"], v["MinorVersion"]))' "$ue/Engine/Build/Build.version")"
[ "$versao" = "5.9" ] || falha "A engine em $ue e a $versao; o projeto usa a 5.9."
if [ -f "$ue/Engine/Build/InstalledBuild.txt" ]; then
	[ -x "$ue/Engine/Binaries/Linux/UnrealEditor" ] || falha "A engine instalada em $ue nao tem o editor (Engine/Binaries/Linux/UnrealEditor)."
else
	# Codigo-fonte: o editor e o Android sao compilados junto com o jogo, mas Setup.sh e as ferramentas precisam estar prontos.
	[ -f "$ue/Engine/Build/OneTimeSetupPerformed" ] || falha "A engine em $ue nao foi preparada (Setup.sh)."
	[ -x "$ue/Engine/Binaries/Linux/ShaderCompileWorker" ] || falha "A engine em $ue nao tem as ferramentas compiladas (ShaderCompileWorker)."
fi
# A instalada so compila Android se veio com ele.
if [ -f "$ue/Engine/Build/InstalledBuild.txt" ] && [ -z "$(find "$ue/Engine/Intermediate/Build/Android" -type f -print -quit 2>/dev/null)" ]; then
	falha "A engine instalada em $ue nao inclui Android (e o caso das imagens oficiais da Epic). Gere outra com WithAndroid=true ou use a de codigo-fonte."
fi
echo "$ue"

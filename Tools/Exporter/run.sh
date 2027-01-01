#!/usr/bin/env bash
# Exporta o jogo original para SourceArt/ e Content/Data/. Precisa do SDK do .NET 8 (ou mais novo), git e ffmpeg (so para a musica).
#   JOGO=/pasta        copia local do repositorio rally-car (padrao: baixa o commit fixo em .cache/)
#   ABERTO=1           inclui o mundo livre, "mundo" (grande)
#   MAPAS="neve serra" exporta so estes mapas
#   PROCESSOS=4        quantos processos ao mesmo tempo
#   bash run.sh fichas carros sons texturas musica mapas   escolhe as partes (padrao: todas)
set -euo pipefail
aqui="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
raiz="$(cd "$aqui/../.." && pwd)"
commit=c079545517821d303dd2934f044578aa9ccbf1ed
if [ -z "${JOGO:-}" ]; then
  JOGO="$aqui/.cache/rally-car"
  if [ "$(git -C "$JOGO" rev-parse HEAD 2>/dev/null || true)" != "$commit" ]; then
    mkdir -p "$JOGO"
    git -C "$JOGO" init -q
    git -C "$JOGO" fetch -q --depth 1 https://github.com/gulhermerockstar-lab/rally-car "$commit"
    git -C "$JOGO" checkout -q --detach FETCH_HEAD
  fi
elif [ "$(git -C "$JOGO" rev-parse HEAD 2>/dev/null || true)" != "$commit" ]; then
  echo "aviso: $JOGO nao esta no commit $commit" >&2
fi
export JOGO ARTE="${ARTE:-$raiz/SourceArt}" DADOS="${DADOS:-$raiz/Content/Data}"
export DOTNET_CLI_TELEMETRY_OPTOUT=1 DOTNET_NOLOGO=1 DOTNET_TieredPGO=0
export MAPAS="${MAPAS:-neve serra terra aberto litoral outono canion neon${ABERTO:+ mundo}}"
partes="${*:-fichas carros sons texturas musica mapas}"
saida="$aqui/.cache/bin"
mkdir -p "$ARTE" "$DADOS" "$saida"
dotnet build "$aqui/Exporter.csproj" -c Release -v quiet -clp:NoSummary -o "$saida" "-p:BaseIntermediateOutputPath=$aqui/.cache/obj/" "-p:MSBuildProjectExtensionsPath=$aqui/.cache/obj/"
n="${PROCESSOS:-$(nproc)}"
{
  # Os mapas primeiro: sao as tarefas mais longas.
  case " $partes " in *" mapas "*) for m in $MAPAS; do echo "mapa $m"; done;; esac
  for p in carros sons; do case " $partes " in *" $p "*) for i in 0 1 2; do echo "$p $i 3"; done;; esac; done
  for p in fichas texturas; do case " $partes " in *" $p "*) echo "$p";; esac; done
} | xargs -P "$n" -L 1 dotnet "$saida/Exporter.dll"
case " $partes " in *" musica "*)
  mkdir -p "$ARTE/Audio"
  for f in "$JOGO"/Assets/WebGLTemplates/RallyCar/musica/*.mp3; do
    nome="$(basename "$f" .mp3)"
    ffmpeg -y -loglevel error -i "$f" -ar 44100 -ac 2 -c:a pcm_s16le "$ARTE/Audio/L_Musica_${nome//-/_}.wav" < /dev/null &
  done
  wait;;
esac
du -sh "$ARTE" "$DADOS"

#!/bin/bash
# Refaz o mapa pronto: tools/bake.sh industrial
set -euo pipefail
cd "$(dirname "$0")/.."
export ZC_WORK=$(realpath -m "${ZC_WORK:-${TMPDIR:-/tmp}/zona-cinza}")
tools/run.sh check
(cd "$ZC_WORK/p" && timeout 100 godot --headless --path . --script res://tools/bake_map.gd -- "$1" "$ZC_WORK/baked" 2>&1 | grep -E '^>|ERROR')
cp "$ZC_WORK/baked/$1.scn" world/maps/baked/

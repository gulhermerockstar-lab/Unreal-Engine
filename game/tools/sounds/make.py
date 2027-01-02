#!/usr/bin/env python3
"""Gera game/assets/audio. Precisa de numpy, scipy, ffmpeg e das gravações CC0 do pacote npm
game-sound-effects (créditos em docs/CREDITOS.md):
    npm pack game-sound-effects && tar xzf game-sound-effects-*.tgz
    python3 make.py package/public/sounds ../../assets/audio [parte...]
Partes: guns foley ambience music"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import ambience
import dsp
import foley
import guns
import music

pack, out, parts = sys.argv[1], sys.argv[2], sys.argv[3:] or ["guns", "foley", "ambience", "music"]
os.makedirs(out, exist_ok=True)
if "guns" in parts:
    guns.make(out, {str(i): dsp.read(os.path.join(pack, "opengameart", f"gunshot-{i}.mp3")) for i in range(1, 5)})
if "foley" in parts:
    foley.make(out, pack)
if "ambience" in parts:
    ambience.make(out, pack)
if "music" in parts:
    music.make(out)

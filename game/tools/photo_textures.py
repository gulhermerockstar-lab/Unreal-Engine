#!/usr/bin/env python3
"""Texturas de foto (Poly Haven, CC0) no formato do jogo: albedo, normal e orm em WebP.
   python3 tools/photo_textures.py pasta_de_trabalho [nome ...]
Baixa o que faltar na pasta, aproxima o tom médio do que a cena já usa e grava em assets/textures."""
import os, subprocess, sys
from concurrent.futures import ThreadPoolExecutor
import numpy as np
from PIL import Image

# nome no jogo: (foto, lado em pixels, tom médio sRGB, quanto puxar para ele, girar)
SETS = {
    "asphalt_wet": ("asphalt_02", 2048, (62, 62, 64), 0.9, 0),
    "brick": ("red_brick_03", 2048, (112, 82, 72), 0.6, 0),
    "concrete": ("dirty_concrete", 2048, (134, 130, 122), 0.7, 0),
    "concrete_floor": ("concrete_floor_02", 2048, (112, 109, 101), 0.9, 0),
    "corrugated": ("worn_corrugated_iron", 2048, (122, 126, 128), 0.8, 0),
    "dirt": ("brown_mud_02", 2048, (84, 70, 55), 0.7, 0),
    "planks": ("weathered_brown_planks", 2048, (104, 86, 70), 0.6, 0),
    "metal_rust": ("rusty_metal_04", 2048, (112, 80, 66), 0.6, 0),
    "plaster": ("grey_plaster_03", 1024, (160, 155, 143), 0.9, 0),
    "metal_floor": ("metal_plate", 1024, (98, 92, 86), 0.95, 0),
    "wood": ("oak_veneer_01", 1024, (118, 90, 62), 0.9, 1),
    "plywood": ("plywood", 1024, (152, 122, 84), 0.9, 0),
    "roof": ("tarred_gravel", 1024, (74, 73, 72), 0.9, 0),
    "fabric": ("hessian_230", 1024, (116, 106, 82), 0.8, 0),
    "grass": ("leafy_grass", 1024, (78, 84, 52), 0.8, 0),
    "rock": ("rock_face_03", 1024, (114, 108, 99), 0.85, 0),
    "bark": ("bark_brown_02", 1024, (84, 72, 58), 0.8, 0),
}
URL = "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/2k/{0}/{0}_{1}_2k.jpg"
here = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "textures")


def fetch(work, photo, part):
    path = os.path.join(work, f"{photo}_{part}_2k.jpg")
    if not os.path.exists(path):
        subprocess.run(["curl", "-sSf", "-m", "120", "-o", path, URL.format(photo, part)], check=True)
    return Image.open(path).convert("RGB")


def convert(work, name):
    photo, size, tone, pull, turn = SETS[name]
    albedo, normal, orm = (fetch(work, photo, x).resize((size, size), Image.LANCZOS) for x in ("diff", "nor_gl", "arm"))
    a = np.asarray(albedo, np.float32)
    gain = 1 + pull * (np.array(tone) / np.maximum(a.mean((0, 1)), 1) - 1)
    a = a * gain
    n = np.asarray(normal, np.float32)
    o = np.asarray(orm)
    if turn:  # girar a imagem gira também a direção do relevo
        a, n, o = np.rot90(a), np.rot90(n).copy(), np.rot90(o)
        x = n[..., 0].copy()
        n[..., 0], n[..., 1] = 255 - n[..., 1], x
    folder = os.path.join(here, name)
    os.makedirs(folder, exist_ok=True)
    for file, data, quality in (("albedo", a, 86), ("normal", n, 90), ("orm", o, 82)):
        Image.fromarray(np.clip(data, 0, 255).astype(np.uint8)).save(os.path.join(folder, file + ".webp"), quality=quality, method=4)
    return name


if __name__ == "__main__":
    work = sys.argv[1]
    os.makedirs(work, exist_ok=True)
    with ThreadPoolExecutor(4) as pool:
        for done in pool.map(lambda x: convert(work, x), sys.argv[2:] or SETS):
            print(done)

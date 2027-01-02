"""Folha de prova: cada material sob sol rasante. uso: preview.py saida.png lado nome..."""
import sys
from lib import *

out, side, names = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
cells = []
for name in names:
    a, n, o = (np.asarray(Image.open(os.path.join(OUT, name, k + ".webp")).convert("RGB"), np.float32) / 255 for k in ("albedo", "normal", "orm"))
    n = n * 2 - 1
    light = np.array([-0.55, 0.45, 0.7]); light /= np.linalg.norm(light)
    half = light + [0, 0, 1]; half /= np.linalg.norm(half)
    d = np.clip(n @ light, 0, 1)
    gloss = 2 / np.clip(o[..., 1], .1, 1) ** 4
    s = np.clip(n @ half, 0, 1) ** gloss * (gloss + 2) / 30 * 0.25
    col = a ** 2.2 * (d * 1.5 + 0.35 * o[..., 0])[..., None] + s[..., None]
    im = Image.fromarray((np.clip(col, 0, 1) ** (1 / 2.2) * 255).astype(np.uint8))
    cells.append(im.crop((0, 0, side, side)) if side <= N else im)
cols = min(len(cells), 3)
sheet = Image.new("RGB", (cols * side, -(-len(cells) // cols) * side))
for i, c in enumerate(cells):
    sheet.paste(c, (i % cols * side, i // cols * side))
sheet.save(out)

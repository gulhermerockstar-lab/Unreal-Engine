"""Madeira, tábuas, compensado, grama, tecido, papelão, borracha, casca e a mancha macro."""
from lib import *


def macro():
    """Quatro ruídos independentes de 0 a 1 para variação em grande escala."""
    folder = os.path.join(OUT, "_macro")
    os.makedirs(folder, exist_ok=True)
    data = np.stack([uni(noise(900 + i, b, 1, hi)) for i, (b, hi) in enumerate([(2.6, 24), (2.2, 60), (1.9, 120), (2.7, 40)])], -1)
    small = np.asarray(Image.fromarray((data * 255).astype(np.uint8), "RGBA").resize((512, 512), Image.BOX))
    Image.fromarray(small, "RGBA").save(os.path.join(folder, "macro.png"))


def grain_of(seed, rings=26.0, knots=5):
    """Veio ao longo de U, com nós que desviam as linhas."""
    bend = noise(seed, 3.0, 1, 10, ax=5) * 0.010 + noise(seed + 1, 2.4, 2, 50, ax=6) * 0.0025
    y = V + bend
    dark = np.zeros((N, N), np.float32)
    r = rng(seed + 2)
    for _ in range(knots):
        cx, cy, s = r.random(), r.random(), r.uniform(0.008, 0.018)
        dx, dy = (U - cx + .5) % 1 - .5, (V - cy + .5) % 1 - .5
        q = (dx / (s * 3.2)) ** 2 + (dy / s) ** 2
        y = y + np.sign(dy) * s * 0.8 * np.exp(-q * 0.35)
        dark = np.maximum(dark, np.exp(-q * 1.6))
    ring = 0.5 + 0.5 * np.sin(y * 2 * np.pi * rings + 2.2 * noise(seed + 3, 2.4, 1, 14, ax=7))
    fiber = noise(seed + 4, 0.9, 30, 512, ax=16)
    return ring ** 1.7, fiber, dark


def wood():
    m = 1.4
    ring, fiber, knot = grain_of(310)
    alb = ramp(np.clip(ring * 0.6 + 0.22 + 0.09 * fiber, 0, 1), (0, "95724c"), (0.5, "7a5a3a"), (1, "553b25"))
    alb = mix(alb, rgb("2f1e13"), knot * 0.85)
    wear = step(0.6, 0.95, uni(noise(316, 2.2, 1, 60, ax=2)))
    alb = mix(alb, rgb("8a7c68"), wear * 0.4)
    s = scratches(317, 90, (30, 260), (-0.2, 0.2))
    save("wood", mix(alb, rgb("b39a78"), s * 0.35), 0.10 * fiber - 0.25 * ring - s * 0.35, 0.62 + 0.05 * fiber + 0.15 * wear, m)


def boards(name, seed, rows, m, tones, gray, gap):
    row = np.floor(V * rows)
    ids = row.astype(int)
    shift = per_id(seed + 9, ids)
    # Emenda de topo num ponto sorteado de cada fiada.
    along = (U + shift) % 1
    lot = ids * 2 + (along > 0.5)
    ring, fiber, knot = grain_of(seed, rows * 5.0, 9)
    off = per_id(seed + 10, lot, 0, N)
    ring, fiber, knot = (warp(x, off, 0 * off) for x in (ring, fiber, knot))
    t = np.clip(ring * 0.5 + 0.28 + 0.13 * fiber + per_id(seed + 11, lot, -0.18, 0.18), 0, 1)
    alb = ramp(t, *tones)
    alb = mix(alb, rgb("2a1d14"), knot * 0.8)
    alb = mix(alb, rgb(gray) * (0.9 + 0.12 * fiber)[..., None], step(0.3, 0.9, uni(noise(seed + 12, 2.2, 1, 50, ax=3))) * 0.65)
    v = (V * rows) % 1
    edge = np.minimum(v, 1 - v) / rows * m * 1000 + 0.5 * noise(seed + 13, 2, 3, 80, ax=3)
    end = np.minimum(np.abs(along - 0.5), np.minimum(along, 1 - along)) * m * 1000
    slot = np.maximum(1 - step(gap * 0.5, gap * 0.5 + 2, edge), 1 - step(0.8, 2.4, end))
    split = step(0.93, 0.99, uni(noise(seed + 14, 1.3, 4, 300, ax=26)))
    # Pregos perto das emendas, com ferrugem em volta.
    nail = np.full((N, N), 1e3, np.float32)
    for dx in (0.018, -0.018):
        for c in (0.0, 0.5):
            for dv in (0.25, 0.75):
                d = np.hypot(((along - c - dx + .5) % 1 - .5) * m * 1000, (v - dv) / rows * m * 1000)
                nail = np.minimum(nail, d)
    head = 1 - step(3.0, 4.2, nail)
    alb = mix(alb, rgb("4a2c1c"), np.exp(-nail / 9) * 0.55)
    alb = mix(alb, rgb("3b3a39"), head)
    alb = mix(alb, rgb("120d0a"), np.maximum(slot * 0.92, split * 0.6))
    h = 0.35 * fiber - 0.5 * ring - split * 1.2 - slot * 7 + per_id(seed + 15, lot, -0.8, 0.8) - head * 0.6
    save(name, alb, h, 0.8 + 0.05 * fiber - 0.15 * head, m, metal=head * 0.6, gain=0.8)


def planks():
    boards("planks", 330, 11, 1.8, ((0, "94795b"), (0.5, "6f563d"), (1, "463425")), "77716a", 3.0)


def plywood():
    m = 2.4
    ring, fiber, knot = grain_of(350, 7, 4)
    alb = ramp(np.clip(ring * 0.5 + 0.25 + 0.06 * fiber, 0, 1), (0, "b8996b"), (0.6, "a17e50"), (1, "7d5c38"))
    alb = mix(alb, rgb("4c331f"), knot * 0.8)
    damp = step(0.7, 0.95, uni(noise(355, 2.4, 1, 30)))
    save("plywood", mix(alb, rgb("6b5b47"), damp * 0.55), 0.07 * fiber - 0.1 * ring, 0.72 + 0.04 * fiber, m)


def blades(seed, count, length, width):
    """Folhas desenhadas uma a uma: altura e índice da de cima."""
    r = rng(seed)
    hi = Image.new("F", (N, N))
    idx = Image.new("F", (N, N))
    dh, di = ImageDraw.Draw(hi), ImageDraw.Draw(idx)
    for i in range(count):
        x, y, a, l = r.random() * N, r.random() * N, r.uniform(0, 6.283), r.uniform(*length)
        bend, w = r.normal(0, 0.6), r.uniform(*width)
        t = np.linspace(0, 1, 7)
        px, py = x + np.cos(a + bend * t) * l * t, y + np.sin(a + bend * t) * l * t
        nx, ny = -np.sin(a + bend * t) * w * (1 - t ** 2), np.cos(a + bend * t) * w * (1 - t ** 2)
        poly = list(zip(px + nx, py + ny)) + list(zip(px - nx, py - ny))[::-1]
        tone = i / count
        for ox in (-N, 0, N):
            for oy in (-N, 0, N):
                if -l < x + ox < N + l and -l < y + oy < N + l:
                    q = [(a_ + ox, b_ + oy) for a_, b_ in poly]
                    dh.polygon(q, fill=0.15 + 0.85 * tone)
                    di.polygon(q, fill=float(i + 1))
    return np.asarray(hi, np.float32), np.asarray(idx, np.float32).astype(int)


def grass():
    m = 2.0
    h, ids = blades(370, 30000, (16, 44), (1.0, 2.3))
    t = per_id(371, ids)
    alb = ramp(t, (0, "2c3518"), (0.45, "46522a"), (0.72, "5f6636"), (0.88, "7f7448"), (1, "93825a"))
    dry = step(0.62, 0.95, uni(noise(372, 2.4, 1, 24)))
    alb = mix(alb, ramp(t, (0, "4d4128"), (1, "978459")), dry * 0.75) * (0.35 + 0.75 * h)[..., None]
    alb = np.where((ids == 0)[..., None], rgb("2c241a"), alb)
    save("grass", alb, h * 9 + 1.5 * noise(373, 2.6, 1, 20), 0.82 - 0.1 * h, m, gain=0.55, ao=0.7)


def fabric():
    m = 0.7
    c = 96
    u, v = U * c, V * c
    over = (np.floor(u) + np.floor(v)) % 2
    warp_h = np.abs(np.sin(u * np.pi)) * (0.6 + 0.4 * over) + np.abs(np.sin(v * np.pi)) * (1 - 0.4 * over)
    f = noise(390, 0.8, 80, 512)
    dirt = uni(noise(391, 2.4, 1, 40))
    alb = ramp(np.clip(warp_h * 0.4 + 0.06 * f + dirt * 0.25, 0, 1), (0, "3b382a"), (0.5, "66614a"), (1, "857e64"))
    alb = mix(alb, rgb("3d3426"), step(0.75, 0.97, dirt) * 0.6)
    save("fabric", alb, warp_h * 0.7 + 0.08 * f + 2.5 * noise(392, 3, 1, 6), 0.93 + 0.02 * f, m, gain=0.7)


def cardboard():
    m = 1.0
    f = noise(400, 0.9, 40, 512, ax=1, ay=3)
    flute = np.sin(U * 2 * np.pi * 130)
    c = uni(noise(401, 2.4, 1, 40))
    alb = ramp(c * 0.6 + 0.2 + 0.04 * f + 0.02 * flute, (0, "7d5f3d"), (0.5, "9b7b53"), (1, "b2946b"))
    dent = cracks(402, 6, 5, 26, 0.25)
    damp = step(0.72, 0.9, uni(noise(403, 2.6, 1, 20)))
    alb = mix(mix(alb, rgb("644a31"), damp * 0.6), rgb("c2a884"), dent * 0.35)
    save("cardboard", alb, 0.06 * flute + 0.05 * f - dent * 1.2 + 1.5 * noise(404, 3, 1, 5), 0.88 + 0.03 * f, m)


def rubber():
    m = 0.8
    g = noise(410, 0.5, 90, 512)
    dust = uni(noise(411, 2.0, 1, 90))
    alb = mix(rgb("1b1b1c")[None, None] * (1 + 0.1 * g)[..., None], rgb("5d574e"), step(0.55, 0.98, dust) * 0.45)
    s = scratches(412, 160, (15, 120))
    save("rubber", mix(alb, rgb("4a4846"), s * 0.4), 0.05 * g - 0.15 * s, 0.74 + 0.2 * dust, m)


def bark():
    m = 1.2
    dx, dy = noise(420, 2.6, 2, 40) * 9, noise(421, 2.6, 2, 40) * 16
    d, i = worley(422, 420, dx, dy, sx=1.0, sy=0.28)
    edge = (d[..., 1] - d[..., 0]) * N
    plate = step(1, 13, edge)
    f = noise(423, 1.2, 8, 400, ax=1, ay=7)
    alb = ramp(np.clip(plate * 0.55 + per_id(424, i[..., 0], 0, 0.25) + 0.08 * f, 0, 1), (0, "1d1712"), (0.5, "4b3f33"), (1, "7b6d5c"))
    moss = step(0.78, 0.96, uni(noise(425, 2.2, 1, 60))) * plate
    save("bark", mix(alb, rgb("4b5230"), moss * 0.6), plate * 9 + 1.1 * f, 0.9 + 0.03 * f, m, gain=0.6)


if __name__ == "__main__":
    import sys
    for name in sys.argv[1:]:
        globals()[name]()

"""Metais: pintado, enferrujado, galvanizado, xadrez e telha trapezoidal."""
from lib import *


def rust_color(seed):
    t = uni(noise(seed, 1.7, 3, 300) + 0.3 * noise(seed + 1, 0.7, 60, 512))
    return ramp(t, (0, "35211a"), (0.3, "532f1f"), (0.6, "744226"), (0.85, "8d5730"), (1, "a5713f")), t


def metal_painted():
    m = 2.0
    peel, grain = noise(301, 0.8, 90, 300), noise(302, 0.3, 120, 512)
    cloud = uni(noise(303, 2.6, 1, 80))
    alb = ramp(cloud, (0, "878a8a"), (0.5, "979a99"), (1, "a3a5a3")) * (1 + 0.012 * grain)[..., None]
    h = 0.03 * peel + 0.5 * noise(304, 3.2, 1, 12)
    # Lascas: nascem em pontos, crescem em manchas, com halo de ferrugem e escorrido.
    d, i = worley(305, 700, noise(306, 2, 8, 250) * 3, noise(307, 2, 8, 250) * 3)
    size = per_id(308, i[..., 0]) ** 7 * 26 * (0.35 + step(0.35, 0.9, uni(noise(309, 2.4, 1, 10))))
    dist = d[..., 0] * N + 2.2 * noise(310, 1.6, 20, 300)
    chip = 1 - step(-0.5, 0.5, dist - size)
    halo = np.exp(-np.clip(dist - size, 0, 99) / 7) * step(2, 6, size)
    rc, rt = rust_color(311)
    drip = np.zeros((N, N), np.float32)
    acc = chip * step(4, 9, size)
    # O escorrido é o rastro das lascas grandes levado para baixo, com perda.
    for k in range(3 * N):
        row, prev = k % N, (k - 1) % N
        drip[row] = np.maximum(acc[row], drip[prev] * 0.990)
    drip = blur(drip * (0.25 + uni(noise(312, 1.6, 20, 300, ax=1, ay=18))), 0.8) * (1 - chip)
    alb = mix(alb, rgb("7d5334"), np.clip(halo * 0.55 + drip ** 1.5 * 0.55, 0, 0.8))
    bare = (per_id(313, i[..., 0]) > 0.72) * chip
    inside = mix(rc, rgb("6f6f6e") * (1 + 0.08 * grain)[..., None], bare * step(0.3, 0.6, uni(noise(314, 1.8, 10, 300))))
    alb = mix(alb, inside, chip)
    h += -chip * 0.45 + chip * 0.35 * rt
    scr = scratches(315, 130, (10, 200), width=1)
    alb = mix(alb, rgb("bfc0bd"), scr * 0.3)
    h -= scr * 0.08
    dirt = step(0.45, 1, uni(noise(316, 1.9, 2, 200, ax=1, ay=3)))
    alb = mix(alb, rgb("6a665c"), dirt * 0.42)
    rough = 0.42 + 0.2 * dirt + 0.45 * chip * (1 - bare) + 0.12 * halo + 0.06 * (cloud - .5) + 0.08 * scr
    save("metal_painted", alb, h, rough, m, metal=bare * 0.8, ao=0.8)


def metal_rust():
    m = 1.8
    alb, t = rust_color(321)
    grain, fine = noise(322, 0.5, 100, 512), noise(323, 1.3, 20, 300)
    broad = uni(noise(324, 2.7, 1, 30))
    alb = alb * (0.75 + 0.5 * broad + 0.07 * grain)[..., None]
    scale = step(0.55, 0.57, uni(noise(325, 2.2, 3, 200)))   # casca solta
    pit = step(0.84, 0.95, uni(noise(326, 1.3, 30, 300)))
    h = 0.5 * fine + 0.15 * grain + scale * 0.8 - pit * 0.9 + 0.5 * noise(327, 2.6, 2, 40)
    alb = mix(alb, alb * 0.62, scale * 0.55)
    alb = mix(alb, rgb("2c1c16"), pit * 0.55)
    orange = step(0.8, 1, uni(noise(328, 1.9, 4, 250)))
    alb = mix(alb, rgb("a8632c"), orange * 0.45)
    run = step(0.6, 1, uni(noise(329, 1.8, 3, 200, ax=1, ay=12)))
    alb = mix(alb, rgb("3b241b"), run * 0.4)
    steel = step(0.965, 0.99, uni(noise(330, 1.8, 5, 300)))
    alb = mix(alb, rgb("6e6a66"), steel * 0.7)
    save("metal_rust", alb, h, 0.86 - 0.3 * steel + 0.04 * fine, m, metal=0.05 + steel * 0.75)


def metal_bare():
    m = 1.6
    d, i = worley(341, 1500, noise(342, 1.8, 10, 250) * 4, noise(343, 1.8, 10, 250) * 4)
    sp = per_id(344, i[..., 0])
    grain = noise(345, 0.3, 120, 512)
    hair = noise(346, 0.5, 6, 512, ax=1, ay=22)
    cloud = uni(noise(347, 2.4, 1, 100))
    alb = ramp(0.45 * sp + 0.55 * cloud, (0, "6c6f71"), (0.5, "85888a"), (1, "9da0a1")) * (1 + 0.02 * grain)[..., None]
    white = step(0.78, 0.97, uni(noise(348, 1.8, 2, 250)))
    alb = mix(alb, rgb("aaa9a3"), white * 0.5)
    rc, rt = rust_color(349)
    r = step(0.93, 0.985, uni(noise(350, 2.0, 2, 250)))
    alb = mix(alb, rc, r * 0.9)
    scr = scratches(351, 260, (10, 320), width=1, curve=0.03)
    alb *= (1 + 0.22 * scr)[..., None]
    h = 0.05 * grain + 0.03 * hair - 0.12 * scr + 0.4 * r * rt + 0.6 * noise(352, 3, 1, 10)
    rough = 0.34 + 0.16 * sp + 0.25 * white + 0.45 * r + 0.1 * (cloud - .5)
    save("metal_bare", alb, h, rough, m, metal=np.clip(0.85 - 0.5 * white - 0.85 * r, 0, 1))


def metal_floor():
    m = 1.0
    n = 16
    x, y = U * n, V * n
    cx, cy = np.floor(x), np.floor(y)
    fx, fy = x - cx - .5, y - cy - .5
    s = np.where((cx + cy) % 2 == 0, 1.0, -1.0)
    a, b = (fx + s * fy) * .7071, (-s * fx + fy) * .7071
    lens = 1 - ((a / 0.60) ** 2 + (b / 0.13) ** 2)
    bump = np.sqrt(np.clip(lens, 0, 1))
    grain, fine = noise(361, 0.4, 100, 512), noise(362, 1.5, 15, 300)
    wear = uni(noise(363, 2.3, 1, 80))
    rc, rt = rust_color(364)
    alb = ramp(wear, (0, "4f5051"), (0.5, "646566"), (1, "787a7a")) * (1 + 0.04 * grain)[..., None]
    alb = mix(alb, rgb("96989a"), step(0.45, 0.9, bump) * 0.55)
    low = (1 - step(0, 0.3, bump))
    dirt = low * step(0.25, 0.9, uni(noise(365, 1.9, 3, 250)))
    alb = mix(alb, rgb("38322b"), dirt * 0.7)
    r = step(0.72, 0.9, uni(noise(366, 2, 2, 250))) * (0.35 + 0.65 * low)
    alb = mix(alb, rc, r * 0.8)
    h = bump * 1.7 + 0.05 * grain + 0.08 * fine + 0.15 * r
    save("metal_floor", alb, h, 0.5 + 0.28 * dirt + 0.3 * r - 0.15 * step(.5, .9, bump), m, metal=np.clip(0.8 - dirt * .7 - r, 0, 1))


def corrugated():
    m, ribs = 2.0, 10
    x = (U * ribs) % 1
    rib = step(0.06, 0.2, x) - step(0.42, 0.56, x)      # trapézio
    groove = np.exp(-((x - 0.78) / 0.025) ** 2)          # nervura fina no vale
    sheet = np.floor(U * 2)
    grain, fine = noise(371, 0.3, 120, 512), noise(372, 1.2, 20, 300)
    cloud = uni(noise(373, 2.5, 1, 80))
    alb = ramp(cloud, (0, "858988"), (0.5, "969a98"), (1, "a6a9a5")) * (1 + 0.015 * grain + 0.04 * (sheet - .5))[..., None]
    dent = noise(374, 3.0, 1, 14)
    h = rib * 28 - groove * 3 + 1.8 * dent + 0.05 * grain
    # Emenda horizontal das chapas e parafusos no alto das ondas.
    y = V * m * 1000
    lap = step(0, 2.5, y - 1000 + 1.5 * noise(375, 2.4, 2, 30))
    h += lap * 2.2 - lap * step(1000, 2000, y) * 2.2
    alb = mix(alb, rgb("4a4640"), np.exp(-np.abs(y - 1003) / 4) * 0.7)
    screw = np.zeros((N, N), np.float32)
    source = np.zeros((N, N), np.float32)
    for v0 in (40, 960, 1040):
        q = np.hypot((x - 0.31) * m * 1000 / ribs, y - v0)
        on = np.floor(U * ribs) % 2 == 0
        screw = np.maximum(screw, (1 - step(5, 6.5, q)) * on)
        source = np.maximum(source, (1 - step(7, 13, q + 3 * fine)) * on * per_id(376 + v0, (np.floor(U * ribs)).astype(int)))
    h += screw * 4
    rc, rt = rust_color(377)
    edge = step(0.72, 0.9, uni(noise(378, 1.9, 3, 250)) * 0.75 + 0.35 * np.exp(-np.clip(y - 1000, 0, 999) / 50) * (y > 1000) + 0.3 * np.exp(-(2000 - y) / 60))
    spot = np.maximum(source, edge)
    drip = np.zeros((N, N), np.float32)
    for k in range(3 * N):
        drip[k % N] = np.maximum(spot[k % N], drip[(k - 1) % N] * 0.9925)
    drip = blur(drip * (0.2 + 0.9 * uni(noise(379, 1.5, 15, 300, ax=1, ay=20))), 0.7)
    alb = mix(alb, rgb("7b4b2b"), np.clip(drip ** 1.4 * 0.75, 0, 0.8))
    alb = mix(alb, rc, step(0.25, 0.7, spot))
    dirt = np.clip(0.55 * uni(noise(380, 1.8, 3, 250, ax=1, ay=8)) * (1 - rib * .6) + 0.35 * step(.3, 1, V) * (1 - rib * .5), 0, 1)
    alb = mix(alb, rgb("57534a"), dirt * 0.6)
    alb = mix(alb, rgb("77746d"), screw * 0.8)
    rough = 0.45 + 0.25 * dirt + 0.4 * step(.2, .7, spot) + 0.1 * np.clip(drip, 0, 1)
    save("corrugated", alb, blur(h, 0.7), rough, m, metal=0.15 * (1 - step(.1, .5, spot)), ao=1.0, cavity=0.55)


if __name__ == "__main__":
    import sys
    for name in sys.argv[1:] or ["metal_painted", "metal_rust", "metal_bare", "metal_floor", "corrugated"]:
        globals()[name]()

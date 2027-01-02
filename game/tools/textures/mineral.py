"""Concreto, asfalto, tijolo, reboco, azulejo, brita, terra, rocha e manta de cobertura."""
from lib import *


def concrete():
    m = 2.6
    grain, fine = noise(1, 0.6, 60, 512), noise(2, 1.2, 20, 300)
    cloud, broad = uni(noise(3, 2.6, 2, 60)), uni(noise(4, 3.0, 1, 10))
    alb = ramp(cloud * 0.55 + broad * 0.45, (0, "6f6c66"), (0.35, "85827b"), (0.65, "959189"), (1, "a7a399"))
    alb *= (1 + 0.035 * grain + 0.03 * fine)[..., None]
    h = 0.12 * grain + 0.35 * fine + 0.7 * noise(5, 2.6, 2, 40)
    # Marcas da fôrma: painéis de 1,3 m com leve desnível, rebarba na junta e furos de tirante.
    seam_u, seam_v = np.abs(np.mod(U * 2 + 0.5, 1) - 0.5) / 2 * N, np.abs(np.mod(V * 2 + 0.5, 1) - 0.5) / 2 * N
    wob = noise(6, 2, 2, 60) * 0.8
    seam = np.maximum(1 - step(0.6, 2.6, seam_u + wob), 1 - step(0.6, 2.6, seam_v + wob))
    pu, pv = np.floor(U * 2), np.floor(V * 2)
    tone = (np.mod(pu * 1.7 + pv * 2.3, 1.9) - 0.9) * 0.05
    alb *= (1 + tone)[..., None]
    h += seam * (1.2 * step(-0.5, 0.8, noise(7, 2, 3, 40))) + tone * 6
    alb = mix(alb, rgb("5c5850"), seam * 0.45)
    fu, fv = np.mod(U * 4, 1) - 0.5, np.mod(V * 2, 1) - 0.5
    hole = np.hypot(fu / 4, fv / 2) * m * 1000
    cup = 1 - step(13, 16, hole)
    h -= cup * 9
    alb = mix(alb, rgb("4b4843"), cup * 0.75)
    drip = (np.abs(fu / 4) * m * 1000 < 16 + 5 * noise(8, 2, 3, 40)) * step(0, 0.03, fv / 2) * np.exp(-np.clip(fv, 0, 1) * 7)
    alb = mix(alb, rgb("6b5a45"), blur(drip.astype(np.float32), 3) * 0.35)
    # Bolhas de ar e desagregação.
    d, i = worley(11, 2600, *(noise(s, 2, 10, 200) * 1.5 for s in (12, 13)))
    size = per_id(14, i[..., 0], 0, 1) ** 12 * 6
    bub = 1 - step(0.55, 1.0, d[..., 0] * N / np.maximum(size, 0.01))
    h -= bub * np.minimum(size, 5) * 0.8
    alb = mix(alb, rgb("47443f"), bub * 0.7)
    spall = step(0.965, 0.985, uni(noise(15, 2.2, 3, 120)))
    h -= spall * (2.2 + 0.8 * noise(16, 1, 30, 300))
    alb = mix(alb, ramp(uni(noise(17, 1, 40, 400)), (0, "6b655c"), (1, "a8a196")), spall * 0.75)
    c = cracks(20, 9, 2.2, 22, 0.3)
    h -= c * 3
    alb = mix(alb, rgb("38352f"), c * 0.75)
    # Escorridos verticais.
    run = uni(noise(21, 1.8, 3, 200, ax=1, ay=14)) * step(0.35, 0.9, uni(noise(22, 2.6, 1, 6)))
    alb = mix(alb, alb * rgb("877b6a")[None, None] * 1.1, step(0.45, 0.85, run) * 0.7)
    lime = step(0.86, 0.97, uni(noise(23, 1.9, 3, 150, ax=1, ay=8)))
    alb = mix(alb, rgb("bdb9af"), lime * 0.35)
    save("concrete", alb, h, 0.82 + 0.05 * fine - 0.08 * cloud + 0.1 * bub, m, ao=1.2)


def concrete_floor():
    m = 3.0
    grain, fine = noise(31, 0.5, 80, 512), noise(32, 1.3, 20, 300)
    cloud = uni(noise(33, 2.5, 2, 90))
    alb = ramp(cloud, (0, "5b5853"), (0.3, "6d6a64"), (0.7, "7c7971"), (1, "8d897f"))
    alb *= (1 + 0.045 * grain + 0.03 * fine)[..., None]
    h = 0.06 * grain + 0.12 * fine + 0.5 * noise(34, 2.8, 1, 30)
    # Desempenadeira: arcos largos e riscos.
    arcs = np.zeros((N, N), np.float32)
    for k in range(9):
        cx, cy = rng(40 + k).random(2)
        r = np.hypot((U - cx + .5) % 1 - .5, (V - cy + .5) % 1 - .5)
        arcs += np.sin(r * (210 + 40 * k) + noise(50 + k, 2, 1, 12) * 2) * (1 - step(0.2, 0.33, r))
    alb *= (1 + 0.014 * arcs)[..., None]
    h += arcs * 0.05
    # Óleo, pneus e poeira.
    oil = step(0.86, 0.96, uni(noise(60, 2.8, 2, 60)))
    spots = np.clip(1 - worley(61, 60)[0][..., 0] * N / 10, 0, 1) ** 0.5 * step(0.5, 0.7, uni(noise(62, 2, 1, 6)))
    oil = np.maximum(oil, step(0.2, 0.6, spots))
    alb = mix(alb, rgb("33302b"), oil * 0.6)
    dust = step(0.55, 0.95, uni(noise(63, 2.3, 2, 200)))
    alb = mix(alb, rgb("8f8674"), dust * 0.35)
    scr = scratches(64, 170, (15, 260), width=1)
    alb = mix(alb, rgb("a39f94"), scr * 0.45)
    h -= scr * 0.25
    pit = worley(65, 1500)
    size = per_id(66, pit[1][..., 0]) ** 10 * 9
    hole = 1 - step(0.5, 1, pit[0][..., 0] * N / np.maximum(size, 0.01) + 0.12 * fine)
    h -= hole * 2.5
    alb = mix(alb, rgb("4f4a42"), hole * 0.6)
    c = cracks(67, 7, 2.6, 26, 0.45)
    c = np.maximum(c, cracks(77, 26, 1.3, 16, 0.14))
    chip = step(0.3, 0.9, blur(c, 2.5) * 2.2 + 0.25 * fine * (blur(c, 3) > 0.1))
    h -= c * 4 + chip * 0.8
    alb = mix(alb, rgb("2e2a25"), c * 0.85)
    rough = 0.66 + 0.1 * (1 - cloud) + 0.04 * fine + 0.15 * dust - 0.28 * oil + 0.1 * hole
    save("concrete_floor", alb, h, rough, m)


def asphalt():
    m = 2.4
    top, ids = stones(70, 15000, (2.2, 7.5), 0.55, 0.5)
    tar = uni(noise(71, 2.2, 2, 120))
    level = 2.0 + 2.1 * tar  # o betume sobe e cobre parte da brita
    show = step(0, 1.1, top - level)
    tone = per_id(72, ids) ** 1.6
    stone = ramp(tone, (0, "3a3a3a"), (0.4, "55534f"), (0.8, "75726b"), (1, "98938a"))
    g = noise(73, 0.5, 100, 512)
    alb = mix(ramp(tar, (0, "3a3a3b"), (1, "28282a")), stone, show * 0.8) * (1 + 0.07 * g)[..., None]
    h = np.maximum(top, level) * 0.55 + 0.15 * g + 0.9 * noise(74, 2.8, 1, 20)
    dust = step(0.5, 1, uni(noise(75, 2.2, 2, 100))) * (1 - show * 0.6)
    alb = mix(alb, rgb("57504a"), dust * 0.3)
    c = np.maximum(cracks(76, 8, 4.5, 30, 0.35), cracks(86, 60, 2.0, 16, 0.14))
    h -= c * 6
    alb = mix(alb, rgb("191817"), c * 0.8)
    save("asphalt_wet", alb, h, 0.9 - 0.12 * show + 0.03 * g - 0.1 * tar * (1 - show), m, ao=1.1)


def brick():
    m, cols, rows = 1.8, 8, 24
    jx, jy = noise(90, 2.6, 2, 100) * 1.1, noise(91, 2.6, 2, 100) * 0.9
    x, y = np.mod(U * N + jx, N) / N * cols, np.mod(V * N + jy, N) / N * rows
    row = np.floor(y).astype(int) % rows
    x = x + (row % 2) * 0.5 + (rng(92).normal(0, 0.03, rows))[row]
    col = np.floor(x).astype(int) % cols
    ids = row * cols + col
    bw, bh = 225.0, 75.0
    fx, fy = (x - np.floor(x)) * bw, (y - np.floor(y)) * bh
    shrink = per_id(93, ids, 4.2, 7.0)
    ex, ey = np.minimum(fx, bw - fx) - shrink, np.minimum(fy, bh - fy) - shrink * 0.95
    rough_edge = noise(94, 1.6, 15, 300) * 0.75
    corner = np.where((ex < 7) & (ey < 7), 7 - np.hypot(np.minimum(ex, 7) - 7, np.minimum(ey, 7) - 7), np.minimum(ex, ey))
    e = corner + rough_edge
    body = step(0, 2.2, e)
    fine, grain = noise(95, 1.0, 40, 400), noise(96, 0.4, 120, 512)
    chip = body * step(0.9, 0.95, uni(noise(97, 2.0, 8, 200) - 0.03 * np.clip(e, 0, 30)))
    hue, val = per_id(98, ids), per_id(99, ids)
    alb = ramp(hue, (0, "54392f"), (0.25, "6d4a3c"), (0.5, "7b5444"), (0.75, "87604e"), (0.92, "86705f"), (1, "463832"))
    inner = uni(noise(100, 2, 6, 200))
    alb *= (0.78 + 0.3 * val + 0.28 * (inner - 0.5) + 0.07 * fine + 0.05 * grain)[..., None]
    speck = worley(101, 9000)
    sp = (speck[0][..., 0] * N < per_id(102, speck[1][..., 0]) ** 8 * 4)
    alb = np.where(sp[..., None], alb * np.where(per_id(103, speck[1][..., 0]) > 0.6, 1.3, 0.5)[..., None], alb)
    alb = mix(alb, rgb("9c6a52") * (1 + 0.12 * fine)[..., None], chip * 0.7)
    mortar = ramp(uni(noise(104, 1.4, 8, 400)), (0, "6a655c"), (0.5, "858077"), (1, "a09a8e")) * (1 + 0.09 * grain)[..., None]
    alb = mix(mortar, alb, body)
    h = body * (6.5 + per_id(105, ids, -1.2, 1.2)) + body * (0.35 * fine + 0.2 * grain) - chip * 2.6 + (1 - body) * (1.1 * noise(106, 1.4, 20, 300))
    h += body * ((fx / bw - .5) * per_id(107, ids, -1.6, 1.6) + (fy / bh - .5) * per_id(108, ids, -1, 1))
    gone = step(0.93, 0.97, uni(noise(109, 2.2, 3, 60))) * (1 - body)
    h -= gone * 7
    alb = mix(alb, rgb("3a342d"), gone * 0.6)
    # Salitre e fuligem.
    salt = step(0.72, 1.0, uni(noise(110, 2.1, 2, 200))) * (0.5 + 0.5 * uni(fine))
    alb = mix(alb, rgb("b3ada2"), salt * 0.38)
    soot = step(0.5, 1, uni(noise(111, 2.6, 1, 60, ax=1, ay=2.5)))
    alb *= (1 - 0.38 * soot)[..., None]
    save("brick", alb, blur(h, 0.6), 0.86 + 0.05 * fine - 0.05 * body, m, ao=1.1)


def plaster():
    m = 2.8
    fine, grain = noise(121, 1.3, 20, 350), noise(122, 0.4, 100, 512)
    cloud = uni(noise(123, 2.6, 1, 80))
    trowel = noise(124, 2.2, 4, 120, ax=1, ay=2.6)
    paint = ramp(cloud, (0, "8f8b7e"), (0.4, "a5a193"), (0.75, "b3afa1"), (1, "bdb9ac")) * (1 + 0.02 * fine + 0.015 * grain)[..., None]
    h = 0.45 * trowel + 0.15 * fine + 0.05 * grain
    pd, pi = worley(130, 420, noise(131, 2, 4, 200) * 5, noise(132, 2, 4, 200) * 5)
    shape = warp(noise(125, 3.2, 2, 60), noise(133, 2, 8, 200) * 3, noise(134, 2, 8, 200) * 3) + 0.55 * per_id(135, pi[..., 0], -1, 1)
    lost = uni(shape)
    flake = step(0.83, 0.836, lost)          # tinta solta
    deep = step(0.945, 0.952, lost + 0.004 * fine)  # reboco caído até a alvenaria
    under = ramp(uni(noise(127, 1.7, 6, 400)), (0, "77726a"), (0.5, "8f897e"), (1, "a59e92")) * (1 + 0.06 * grain)[..., None]
    alb = mix(paint, under, flake)
    lip = np.clip(blur(flake, 2.0) - flake, 0, 1) * 2
    alb = mix(alb, rgb("cdc9bd"), np.clip(lip, 0, 1) * 0.55)
    h -= flake * 0.9 - lip * 0.5
    coarse = noise(128, 1.5, 15, 400)
    base = ramp(uni(coarse), (0, "5d574e"), (0.6, "7d756a"), (1, "948b7e"))
    alb = mix(alb, base, deep)
    h -= deep * (5.5 - 0.9 * coarse)
    c = np.maximum(cracks(129, 10, 1.9, 30, 0.45) * (1 - deep), cracks(139, 90, 1.0, 12, 0.2) * (1 - flake))
    h -= c * 1.6
    alb = mix(alb, rgb("4c473f"), c * 0.7)
    run = step(0.5, 0.95, uni(noise(140, 1.7, 3, 180, ax=1, ay=16)) * 0.6 + 0.5 * uni(noise(141, 2.6, 1, 8)))
    alb = mix(alb, alb * rgb("9a8a70") * 1.05, run * 0.65)
    mold = step(0.84, 0.99, uni(noise(142, 1.7, 2, 300)))
    alb = mix(alb, rgb("4a4b40"), mold * 0.5)
    save("plaster", alb, h, 0.78 + 0.12 * flake + 0.03 * fine, m, ao=1.1)


def tiles():
    m, n = 1.2, 8
    px = m * 1000 / N
    x, y = U * n, V * n
    ids = (np.floor(y) * n + np.floor(x)).astype(int)
    s = 1000 * m / n
    fx, fy = (x % 1) * s, (y % 1) * s
    e = np.minimum(np.minimum(fx, s - fx), np.minimum(fy, s - fy)) - 1.9 + 0.25 * noise(150, 1.5, 10, 300)
    body = step(0, 1.0, e)
    fine, grain = noise(151, 1.2, 20, 400), noise(152, 0.4, 100, 512)
    alb = ramp(per_id(153, ids), (0, "9fa199"), (0.5, "b2b3aa"), (0.85, "bcbcb2"), (1, "97998f"))
    craz = cracks(154, 900, 1.0, 5, 0.5)
    alb = mix(alb, rgb("7b776b"), craz * 0.35)
    alb *= (1 + 0.03 * (uni(noise(155, 2, 2, 100)) - .5))[..., None]
    grout = ramp(uni(noise(156, 1.7, 3, 300)), (0, "3f3b34"), (0.6, "5f5a50"), (1, "7d776b"))
    shard = worley(158, 420, noise(166, 2, 6, 200) * 1.2, noise(167, 2, 6, 200) * 1.2)
    broken = ((per_id(157, ids) > 0.9) & (per_id(168, shard[1][..., 0]) > 0.35)).astype(np.float32)
    broken = np.maximum(broken, (per_id(169, ids) > 0.97).astype(np.float32))
    broken = step(0.4, 0.6, blur(broken, 0.6))
    c = cracks(159, 14, 1.7, 8, 0.45) * body
    alb = mix(alb, rgb("3c3830"), c * 0.85)
    bed = ramp(uni(noise(160, 1.5, 10, 400)), (0, "5f594f"), (1, "8d8578"))
    full = body * (1 - broken)
    alb = mix(mix(grout, bed, broken), alb, full)
    tilt = (fx / s - .5) * per_id(161, ids, -.5, .5) + (fy / s - .5) * per_id(162, ids, -.5, .5)
    h = full * (3.2 + tilt - 0.5 * np.exp(-np.clip(e, 0, 9) / 1.4)) + (1 - full) * 0.35 * noise(163, 1.3, 20, 400) - c * 1.0
    dirt = step(0.45, 1, uni(noise(164, 2.1, 2, 250))) * 0.55 + 0.5 * np.exp(-np.clip(e, 0, 60) / 9) * uni(noise(165, 1.8, 3, 90))
    alb = mix(alb, rgb("5a5142"), np.clip(dirt, 0, 1) * 0.6)
    rough = mix(0.85, 0.2 + 0.4 * np.clip(dirt, 0, 1) + 0.15 * craz, full)
    save("tiles", alb, h, rough, m)


def gravel():
    m = 1.6
    soil = 3 + 3 * uni(noise(170, 2, 3, 100))
    a, ia = stones(171, 5200, (4, 15), 0.6, 0.55)
    b, ib = stones(172, 1100, (10, 27), 0.6, 0.55)
    b = b + 1.0
    top = np.maximum(a, np.where(ib > 0, b, 0))
    ids = np.where((ib > 0) & (b >= a), ib + 6000, ia)
    show = step(0, 1.2, top - soil)
    fine, grain = noise(173, 1.1, 30, 400), noise(174, 0.3, 120, 512)
    hue, val = per_id(175, ids), per_id(176, ids)
    st = ramp(hue, (0, "5e5c58"), (0.3, "77746d"), (0.55, "8a857a"), (0.75, "8c7d69"), (0.9, "9f9a90"), (1, "504c48"))
    st *= (0.72 + 0.42 * val + 0.06 * fine + 0.05 * grain)[..., None]
    earth = ramp(uni(noise(177, 1.3, 10, 400)), (0, "3a3128"), (1, "66594a"))
    alb = mix(earth, st, show)
    alb = mix(alb, rgb("7c7160"), (1 - step(0, 7, top - soil)) * show * 0.35)
    h = np.maximum(top, soil) * m * 1000 / N * 0.85 + 0.25 * grain
    save("gravel", alb, h, 0.88 + 0.04 * grain, m, ao=1.15, cavity=0.6)


def dirt():
    m = 2.4
    base = noise(180, 2.2, 1, 300)
    clod = noise(181, 1.5, 12, 400)
    grain = noise(182, 0.4, 110, 512)
    t = uni(base + 0.45 * clod)
    alb = ramp(t, (0, "392d22"), (0.35, "4f4031"), (0.7, "64523f"), (1, "7a6750")) * (1 + 0.08 * grain)[..., None]
    h = 2.6 * base + 1.5 * clod + 0.3 * grain
    st, ids = stones(183, 1500, (1.8, 11), 0.5, 0.55)
    st = st * (uni(noise(184, 2.2, 1, 20)) > 0.3)
    show = step(0.4, 2.0, st)
    col = ramp(per_id(185, ids), (0, "5f574c"), (0.6, "80776a"), (1, "9a9184")) * (0.9 + 0.08 * grain)[..., None]
    alb = mix(alb, col, show * 0.9)
    h += st * 1.7
    c = cracks(186, 130, 2.4, 9, 0.3) * (1 - show)
    h -= c * 3
    alb = mix(alb, rgb("2a211a"), c * 0.6)
    # Gravetos e palha.
    straw = scratches(187, 240, (6, 34), width=1, curve=0.6) * (uni(noise(188, 2, 1, 14)) > 0.45)
    alb = mix(alb, rgb("94805c"), straw * 0.75)
    h += straw * 1.5
    save("dirt", alb, h, 0.93 - 0.05 * show + 0.02 * grain, m, ao=1.0, cavity=0.5)


def rock():
    m = 3.0
    dx, dy = noise(190, 3.4, 1, 30) * 22, noise(191, 3.4, 1, 30) * 22
    jx, jy = noise(237, 1.8, 20, 300) * 1.2, noise(238, 1.8, 20, 300) * 1.2
    h = np.zeros((N, N), np.float32)
    # Planos inclinados de fratura em quatro escalas: cada célula é uma faceta.
    for k, (c, a) in enumerate(((14, 75), (70, 34), (380, 13), (2400, 4))):
        pts = rng(192 + k).random((c, 2))
        d, i = worley(192 + k, c, dx + jx, dy + jy, 1, 1.6)
        ids = i[..., 0]
        ux = (U + (dx + jx) / N - pts[ids, 0] + .5) % 1 - .5
        uy = (V + (dy + jy) / N - pts[ids, 1] + .5) % 1 - .5
        h += a * ((ux * per_id(200 + k, ids, -1.6, 1.6) + uy * per_id(210 + k, ids, -0.6, 2.2)) * c ** .5 * 0.55 + per_id(220 + k, ids, -.3, .3))
    fine, grain = noise(232, 1.5, 20, 400), noise(233, 0.4, 100, 512)
    h = blur(h, 0.9) + 1.3 * fine + 0.35 * grain
    t = uni(0.35 * uni(h) + 0.6 * uni(noise(234, 2.2, 2, 200)) + 0.07 * fine)
    alb = ramp(t, (0, "4c4943"), (0.4, "66625b"), (0.75, "79746b"), (1, "908b82")) * (1 + 0.06 * grain)[..., None]
    lichen = step(0.86, 0.95, uni(noise(235, 1.9, 3, 250)))
    alb = mix(alb, rgb("7c7e66"), lichen * 0.4)
    c = cracks(236, 9, 4, 30, 0.4)
    h -= c * 14
    save("rock", mix(alb, rgb("2e2b27"), c * 0.6), h, 0.88 + 0.03 * fine, m, gain=0.7, ao=0.7, cavity=0.5)


def roof():
    m = 2.2
    top, ids = stones(240, 24000, (1.4, 3.6), 0.6, 0.6)
    grain = noise(241, 0.4, 100, 512)
    alb = ramp(per_id(242, ids), (0, "343332"), (0.5, "4b4a48"), (0.85, "62605b"), (1, "7c7870"))
    wear = step(0.8, 0.95, uni(noise(243, 2.1, 2, 150)))
    alb = mix(alb, rgb("2a2928"), wear * 0.7) * (0.85 + 0.35 * uni(noise(244, 2.4, 1, 60)) + 0.05 * grain)[..., None]
    h = top * 0.35 * (1 - wear * 0.8) + 1.2 * noise(245, 2.6, 1, 20)
    # Emendas da manta com betume escorrido.
    y = (V * 2) % 1 * m * 500 + 3 * noise(246, 2, 2, 50)
    h += step(0, 6, y) * 3.0 - (y / (m * 500)) * 3.0
    tar = np.exp(-((y - 2) / 9) ** 2) + np.exp(-((y - m * 500) / 9) ** 2)
    alb = mix(alb, rgb("1d1c1c"), np.clip(tar, 0, 1) * 0.8)
    save("roof", alb, h, 0.92 - 0.2 * np.clip(tar + wear * .4, 0, 1), m)


if __name__ == "__main__":
    import sys
    for name in sys.argv[1:] or ["concrete", "concrete_floor", "asphalt", "brick", "plaster", "tiles", "gravel", "dirt", "rock", "roof"]:
        globals()[name]()

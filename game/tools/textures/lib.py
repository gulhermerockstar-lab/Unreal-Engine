"""Ruídos periódicos, relevo e gravação de mapas PBR. Tudo fecha nas bordas (tileável)."""
import os
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, map_coordinates
from scipy.spatial import cKDTree

N = 1024
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "textures")
V, U = np.mgrid[0:N, 0:N].astype(np.float32) / N  # V desce a imagem


def rng(seed):
    return np.random.default_rng(seed)


def noise(seed, beta=2.0, lo=1, hi=512, ax=1.0, ay=1.0):
    """Ruído espectral 1/f^beta entre as frequências lo e hi (ciclos por ladrilho), média 0 e desvio 1.
    ax, ay > 1 esticam o desenho naquele eixo."""
    f = np.fft.fftfreq(N, 1 / N)
    r = np.sqrt((f[None, :] * ax) ** 2 + (f[:, None] * ay) ** 2)
    amp = np.where((r >= lo) & (r <= hi), 1.0 / np.maximum(r, 1e-3) ** (beta / 2), 0.0)
    amp[0, 0] = 0
    phase = np.fft.fft2(rng(seed).standard_normal((N, N)))
    out = np.fft.ifft2(phase * amp).real
    return ((out - out.mean()) / (out.std() + 1e-9)).astype(np.float32)


def uni(x):
    """Leva o ruído para 0..1 com distribuição uniforme: o limiar vira a fração de área."""
    order = np.argsort(x, axis=None)
    out = np.empty(x.size, np.float32)
    out[order] = np.linspace(0, 1, x.size, dtype=np.float32)
    return out.reshape(x.shape)


def blur(x, s):
    return gaussian_filter(x, s, mode="wrap")


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def mix(a, b, t):
    if np.ndim(a) == 3 or np.ndim(b) == 3 or np.shape(a) == (3,) or np.shape(b) == (3,):
        t = t[..., None] if np.ndim(t) == 2 else t
    return a * (1 - t) + b * t


def warp(img, dx, dy):
    """Desloca a amostragem, em pixels."""
    c = [V * N + dy, U * N + dx]
    if img.ndim == 3:
        return np.stack([map_coordinates(img[..., i], c, order=1, mode="grid-wrap") for i in range(img.shape[2])], -1)
    return map_coordinates(img, c, order=1, mode="grid-wrap")


def worley(seed, count, dx=0, dy=0, sx=1.0, sy=1.0, k=2):
    """Distâncias (em fração do ladrilho) aos k pontos mais próximos e o índice do primeiro."""
    p = rng(seed).random((count, 2))
    q = np.stack([np.mod(U + dx / N, 1).ravel(), np.mod(V + dy / N, 1).ravel()], -1)
    # cKDTree é periódico por eixo: esticar é só mudar a caixa.
    tree = cKDTree(p * [sx, sy], boxsize=[sx, sy])
    d, i = tree.query(np.minimum(q * [sx, sy], np.array([sx, sy]) * (1 - 1e-7)), k=k, workers=-1)
    return d.reshape(N, N, k).astype(np.float32), i.reshape(N, N, k)


def per_id(seed, ids, lo=0.0, hi=1.0):
    return rng(seed).uniform(lo, hi, int(ids.max()) + 1).astype(np.float32)[ids]


def cracks(seed, cells, width, wob=14.0, keep=0.35):
    """Trincas: bordas de células deformadas, apagadas por manchas para não virarem rede fechada."""
    dx = noise(seed + 1, 3.0, 2, 40) * wob + noise(seed + 5, 1.6, 30, 260) * 0.9
    dy = noise(seed + 2, 3.0, 2, 40) * wob + noise(seed + 6, 1.6, 30, 260) * 0.9
    d, _ = worley(seed, cells, dx, dy)
    edge = d[..., 1] - d[..., 0]
    w = width * (0.35 + 0.9 * uni(noise(seed + 3, 2, 2, 30)))
    line = 1 - step(0, 1, edge * N / np.maximum(w, 0.3))
    return line * step(1 - keep, 1 - keep + 0.12, uni(noise(seed + 4, 2.6, 1, 8)))


def rgb(h):
    return np.array([int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)], np.float32)


def ramp(t, *stops):
    """Rampa de cor: stops = (posição, 'rrggbb')."""
    xs = [s[0] for s in stops]
    cs = np.stack([rgb(s[1]) for s in stops])
    return np.stack([np.interp(t, xs, cs[:, i]) for i in range(3)], -1).astype(np.float32)


def normal_map(h_mm, meters, gain=1.0):
    """Relevo em milímetros para normal (OpenGL, verde para cima)."""
    px = meters * 1000 / N
    gx = (np.roll(h_mm, -1, 1) - np.roll(h_mm, 1, 1)) / (2 * px) * gain
    gy = (np.roll(h_mm, -1, 0) - np.roll(h_mm, 1, 0)) / (2 * px) * gain
    n = np.stack([-gx, gy, np.ones_like(gx)], -1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


def occlusion(h_mm, meters, strength=1.0):
    px = meters * 1000 / N
    ao = np.zeros_like(h_mm)
    for s in (2, 5, 12, 28):
        ao += np.clip((blur(h_mm, s) - h_mm) / (s * px), 0, 1.2)
    return np.clip(1 - ao * 0.75 * strength, 0.15, 1)


def save(name, albedo, h_mm, rough, meters, metal=0.0, gain=1.0, ao=1.0, cavity=0.35):
    folder = os.path.join(OUT, name)
    os.makedirs(folder, exist_ok=True)
    occ = occlusion(h_mm, meters, ao)
    # Um pouco de sombra de cavidade na cor: é o que uma foto de verdade traz.
    albedo = np.clip(albedo, 0, 1) * (1 - cavity * (1 - occ))[..., None]
    n = normal_map(h_mm, meters, gain) * 0.5 + 0.5
    orm = np.stack([occ, np.clip(rough, 0.04, 1), np.broadcast_to(metal, occ.shape)], -1)
    for key, data, q in (("albedo", albedo, 90), ("normal", n, 93), ("orm", orm, 86)):
        Image.fromarray((np.clip(data, 0, 1) * 255 + 0.5).astype(np.uint8)).save(
            os.path.join(folder, key + ".webp"), quality=q, method=5)
    print(name, "albedo", np.round(albedo.mean((0, 1)), 2), "rug", round(float(np.mean(rough)), 2), flush=True)


def scratches(seed, count, length=(40, 300), angle=(0, 3.14), width=1, curve=0.1):
    """Riscos finos, 0..1, com desenho periódico."""
    r = rng(seed)
    img = Image.new("L", (N * 2, N * 2))
    draw = ImageDraw.Draw(img)
    for _ in range(count):
        x, y = r.random(2) * N * 2
        a, l, bend = r.uniform(*angle), r.uniform(*length) * 2, r.normal(0, curve)
        t = np.linspace(0, 1, 9)
        px = x + np.cos(a + bend * t) * l * t
        py = y + np.sin(a + bend * t) * l * t
        tone = int(r.uniform(60, 255))
        for ox in (-2 * N, 0, 2 * N):
            for oy in (-2 * N, 0, 2 * N):
                if -l < x + ox < 2 * N + l and -l < y + oy < 2 * N + l:
                    draw.line(list(zip(px + ox, py + oy)), fill=tone, width=max(1, int(r.uniform(1, width * 2 + 1))))
    return np.asarray(img.resize((N, N), Image.BOX), np.float32) / 255


def stones(seed, count, size, angular=0.35, flat=0.6, base=None):
    """Pedras sobrepostas de verdade: devolve altura (px) e índice da pedra de cima."""
    r = rng(seed)
    top = np.zeros((N, N), np.float32) if base is None else base.copy()
    ids = np.zeros((N, N), np.int32)
    sizes = np.sort(r.uniform(0, 1, count) ** 2.2)[::-1] * (size[1] - size[0]) + size[0]
    for i, s in enumerate(sizes):
        m = int(s * 1.6) + 2
        y, x = np.mgrid[-m:m + 1, -m:m + 1].astype(np.float32)
        a, sq = r.uniform(0, 6.28), r.uniform(0.6, 1.0)
        rx, ry = x * np.cos(a) + y * np.sin(a), (-x * np.sin(a) + y * np.cos(a)) / sq
        ang = np.arctan2(ry, rx)
        # Contorno facetado: o máximo de alguns planos sorteados.
        planes = r.uniform(0, 6.28, 11)
        d = np.max([(rx * np.cos(p) + ry * np.sin(p)) / r.uniform(0.78, 1.05) for p in planes], 0)
        d = d * angular + np.hypot(rx, ry) * (1 - angular) * (1 + 0.06 * np.sin(ang * 3 + a))
        k = np.clip(1 - (d / s) ** 2, 0, None)
        h = np.minimum(np.sqrt(k), flat + 0.25 * (rx * r.normal(0, .4) + ry * r.normal(0, .4)) / s) * s * r.uniform(0.6, 1.0)
        h = np.where(k > 0, h + r.uniform(0, 0.35) * s, 0)
        cx, cy = r.integers(0, N, 2)
        iy, ix = np.ix_((np.arange(-m, m + 1) + cy) % N, (np.arange(-m, m + 1) + cx) % N)
        win = h > top[iy, ix]
        top[iy, ix] = np.where(win, h, top[iy, ix])
        ids[iy, ix] = np.where(win, i + 1, ids[iy, ix])
    return top, ids

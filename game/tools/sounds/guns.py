"""Tiros em camadas: onda de boca, corpo, gravação real, mecânica; caudas e versão distante à parte."""
import numpy as np
from dsp import *

# blast: duração da onda de boca (ms); body: queda do ruído; thump: grave; bright: teto do estalo;
# rec: (gravação, tom, ganho); mech: instantes da mecânica; level: pico.
GUNS = {
    "rifle": dict(blast=1.5, body=0.050, thump=(150, 52, 0.075, 1.0), bright=9500, rec=("1", 1.0, 0.8), mech=(0.038, 0.072), push=3.2, peak=-1.0),
    "smg": dict(blast=0.9, body=0.032, thump=(190, 74, 0.045, 0.7), bright=8200, rec=("3", 1.05, 0.7), mech=(0.028, 0.055), push=2.5, peak=-2.5),
    "pistol": dict(blast=1.0, body=0.038, thump=(200, 82, 0.05, 0.75), bright=8800, rec=("4", 0.92, 0.8), mech=(0.034, 0.066), push=2.6, peak=-2.0),
    "shotgun": dict(blast=2.8, body=0.085, thump=(120, 40, 0.13, 1.25), bright=6200, rec=("2", 0.9, 0.9), mech=(), push=3.8, peak=-0.8),
    "sniper": dict(blast=2.3, body=0.075, thump=(135, 44, 0.12, 1.15), bright=10500, rec=("1", 0.82, 0.9), mech=(), push=4.0, peak=-0.6),
    "lmg": dict(blast=1.9, body=0.060, thump=(135, 47, 0.095, 1.1), bright=8800, rec=("1", 0.9, 0.8), mech=(0.042, 0.080, 0.098), push=3.5, peak=-1.0),
    "suppressed": dict(blast=0.7, body=0.030, thump=(165, 70, 0.04, 0.5), bright=3200, rec=("4", 0.8, 0.18), mech=(0.026, 0.054), push=1.5, peak=-7.0),
}


def transients(x, count=6):
    """Recorta cada disparo de uma gravação com vários."""
    env = np.convolve(np.abs(x), np.ones(64) / 64, "same")
    cuts, env = [], env.copy()
    for _ in range(count):
        i = int(np.argmax(env))
        if env[i] < 0.12 * np.max(np.abs(x)) and cuts:
            break
        start = max(0, i - n(0.002))
        cut = x[start:start + n(0.3)]
        if len(cut) > n(0.1):
            cuts.append(norm(cut * np.minimum(1, np.arange(len(cut)) / 20), 0))
        env[max(0, i - n(0.15)):i + n(0.25)] = 0
    return cuts


def muzzle(ms, seconds=0.06):
    """Onda de Friedlander: o pico de pressão e a sucção depois dele, mais o reflexo no chão."""
    time = t(seconds) * 1000
    wave = (1 - time / ms) * np.exp(-1.1 * time / ms)
    back = n(rng.uniform(0.0035, 0.0055))
    out = wave.copy()
    out[back:] -= 0.55 * band(wave, None, 2600)[:len(wave) - back]
    return out


def clack(bright=1.0):
    f = np.array([1180, 1930, 2840, 4120, 5630]) * bright * rng.uniform(0.94, 1.06)
    ring = modal(0.07, f, [0.012, 0.010, 0.008, 0.006, 0.004], [0.5, 0.8, 0.7, 0.5, 0.3], 0.03)
    return ring + band(noise(0.07), 1800, 9000) * decay(0.07, 0.005) * 0.35


def dry(spec, recs):
    length = 0.42
    time = t(length)
    grit = noise(length)
    crack = band(grit, 1500, spec["bright"]) * np.exp(-time / (spec["body"] * 0.22))
    body = band(grit, 260, 1900) * np.exp(-time / spec["body"]) * (1 + 0.5 * band(noise(length), None, 90) * 8)
    low = band(noise(length), 60, 320) * np.exp(-time / (spec["body"] * 1.7))
    f0, f1, tau, gain = spec["thump"]
    thump = sweep(length, f0, f1, 0.022, tau)
    x = mix(length, (muzzle(spec["blast"] * rng.uniform(0.92, 1.08)), 0, 1.9), (crack, 0, 0.5), (body, 0.0006, 1.5), (low, 0.001, 2.6), (thump, 0.001, gain))
    number, pitch, amount = spec["rec"]
    take = recs[number][rng.integers(len(recs[number]))]
    take = shift(take, pitch * rng.uniform(0.96, 1.04))
    x += mix(length, (band(take, 180), 0, amount * 1.3))
    x = drive(x, spec["push"] * 0.55)
    for at in spec["mech"]:
        x += mix(length, (clack(rng.uniform(0.9, 1.1)), at + rng.uniform(-0.002, 0.002), 0.085))
    x = band(x, 32)
    return trim(norm(x * np.minimum(1, (length - time) / 0.1), spec["peak"]), -55)


def make(out, recordings):
    recs = {k: transients(v) for k, v in recordings.items()}
    for name, spec in GUNS.items():
        takes = [dry(spec, recs) for _ in range(5)]
        for i, x in enumerate(takes):
            save(out, f"shot_{name}_{i + 1}", x)
        quiet = name == "suppressed"
        source = takes[0]
        for i in range(2):
            tail = conv(source, yard(2.6, 26 if not quiet else 12), 2.8)
            tail = band(tail, 45, 4200) * np.minimum(1, t(2.8) / 0.03)
            save(out, f"tail_out_{name}_{i + 1}", trim(loud(norm(tail), -20 if not quiet else -30, -3), -50, 0.2), True, 3)
        tail = conv(source, room(0.9, 0.55, 3500, 500), 1.0) * np.minimum(1, t(1.0) / 0.008)
        save(out, f"tail_room_{name}", trim(loud(norm(tail), -19 if not quiet else -29, -3), -50, 0.1), True, 3)
        tail = conv(source, room(2.6, 2.1, 2400, 320, 0.02), 2.9) * np.minimum(1, t(2.9) / 0.02)
        save(out, f"tail_hall_{name}", trim(loud(norm(tail), -20 if not quiet else -30, -3), -50, 0.2), True, 3)
        # De longe o ar come os agudos e a terra embola as reflexões.
        for i in range(2):
            far = conv(band(takes[i + 1], 50, 1100, 1), yard(1.5, 14, (0.0, 0.45)), 1.7)
            far = far + mix(1.7, (band(takes[i + 1], 60, 1500), 0, 0.5))
            save(out, f"far_{name}_{i + 1}", trim(norm(band(far, 40, 2200), -3), -48, 0.15), True, 3)
    for i in range(4):  # projétil supersônico passando perto
        whip = muzzle(0.25, 0.02) * 0.9
        hiss = band(noise(0.22), 2400, 9000) * np.hanning(n(0.22)) ** 2 * 0.25
        save(out, f"whiz_{i + 1}", trim(norm(mix(0.25, (whip, 0.02, 1.0), (hiss, 0.0, 1.0)), -3)))

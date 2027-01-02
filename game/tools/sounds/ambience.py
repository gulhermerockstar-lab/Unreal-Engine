"""Laços de ambiente em estéreo e trovões."""
import os

import numpy as np
from dsp import *
from foley import grains


def drops(seconds, rate, low, high, tau, tonal=0.0):
    """Gotas uma a uma, em volta do laço, com posição estéreo própria."""
    size = n(seconds)
    out = np.zeros((size, 2))
    for _ in range(int(rate * seconds)):
        f = np.exp(rng.uniform(np.log(low), np.log(high)))
        life = tau * rng.uniform(0.5, 1.6)
        time = t(life * 6)
        g = (1 - tonal) * band(rng.standard_normal(len(time) + 8), f * 0.7, f * 1.4)[:len(time)] + tonal * np.sin(2 * np.pi * f * time)
        g = g * np.exp(-time / life) * np.minimum(1, time / 0.0004) * rng.pareto(2.6) * 0.3
        g = np.clip(g, -3, 3)
        pan = rng.uniform(0, np.pi / 2)
        where = (rng.integers(size) + np.arange(len(g))) % size
        out[where, 0] += g * np.cos(pan)
        out[where, 1] += g * np.sin(pan)
    return out


def bed(seconds, low, high, motion=0.15):
    """Ruído que emenda: feito no espectro, então é periódico por construção."""
    size = n(seconds)
    f = np.fft.rfftfreq(size, 1 / SR)
    shape = 1 / np.sqrt(1 + (low / np.maximum(f, 1)) ** 4) / np.sqrt(1 + (f / high) ** 4)
    out = np.zeros((size, 2))
    for c in range(2):
        out[:, c] = np.fft.irfft(np.fft.rfft(rng.standard_normal(size)) * shape, size)
    out /= np.std(out)
    time = np.arange(size) / size * 2 * np.pi
    swell = 1 + motion * (np.sin(3 * time + 1) + 0.6 * np.sin(7 * time) + 0.4 * np.sin(11 * time + 2))
    return out * swell[:, None]


def wrap(x, ir_l, ir_r, wet):
    return x + np.stack([circular(x[:, 0], ir_l), circular(x[:, 1], ir_r)], 1) * wet


def widen(mono, seconds):
    """Uma gravação mono vira estéreo com a outra orelha deslocada no laço."""
    x = seamless(mono, 1.0)
    m = n(seconds)
    x = np.tile(x, int(np.ceil(m / len(x))))
    return x


def thunder(i):
    length = 7.0
    time = t(length)
    env = np.zeros_like(time)
    for _ in range(rng.integers(4, 8)):
        at = rng.uniform(0.0, 2.4)
        env += rng.uniform(0.3, 1.0) * np.exp(-np.maximum(time - at, 0) / rng.uniform(0.35, 1.1)) * np.clip((time - at) / 0.05, 0, 1)
    rumble = band(noise(length), 24, 130) * env * 5 + band(noise(length), 110, 600, 1) * env ** 2 * 1.1
    if i % 2 == 0:  # raio perto: o rasgo chega antes do ronco
        tear = band(noise(0.7), 700, 9000) * np.abs(band(noise(0.7), None, 60)) * 14 * np.exp(-t(0.7) / 0.2)
        rumble = mix(length, (rumble, 0.1, 1), (tear, 0, 1.6))
    wet = [conv(rumble, yard(2.5, 22, (0.05, 1.6)), length) for _ in range(2)]
    x = np.stack([rumble * 0.6 + w * 0.5 * np.std(rumble) / np.std(w) for w in wet], 1)
    return x * np.minimum(1, (length - time) / 1.5)[:, None]


def make(out, pack):
    folder = os.path.join(pack, "opengameart")
    real_rain, real_wind = read(os.path.join(folder, "rain-1.mp3")), read(os.path.join(folder, "wind-4.mp3"))
    real_rain, real_wind = seamless(real_rain[n(0.1):-n(0.1)], 1.5), seamless(real_wind[n(0.1):-n(0.1)], 1.5)

    def stereo(real):
        x = np.stack([real, np.roll(real, len(real) // 2)], 1)
        return x / np.std(x)

    rain = stereo(real_rain)
    secs = len(real_rain) / SR
    x = rain * 0.75 + bed(secs, 500, 7000, 0.05) * 0.5 + drops(secs, 420, 900, 7500, 0.004) * 1.5
    save(out, "amb_rain", loud(x, -24, -4), True, 4)
    roof = bed(secs, 180, 1700, 0.06) * 0.55 + drops(secs, 520, 420, 2900, 0.014, 0.75) * 1.6 + drops(secs, 50, 210, 520, 0.03, 0.9) * 1.4
    hall = [room(1.6, 1.3, 2600, 350) for _ in range(2)]
    save(out, "amb_rain_roof", loud(wrap(roof, *hall, 0.5), -25, -4), True, 4)
    wind = stereo(real_wind)
    secs = len(real_wind) / SR
    save(out, "amb_wind", loud(wind * 0.5 + bed(secs, 70, 420, 0.35) * 0.9 + bed(secs, 400, 1300, 0.45) * 0.14, -26, -5), True, 4)

    secs = 12.0
    time = t(secs)
    hum = sum(g * np.sin(2 * np.pi * f * time + p) for f, g, p in ((60, 0.5, 0), (120, 1, 1), (180, 0.25, 2), (240, 0.45, 0.4), (360, 0.2, 1.3), (480, 0.1, 2.2), (600, 0.06, 0.2)))
    buzz = np.sign(np.sin(2 * np.pi * 120 * time)) * 0.12
    buzz = np.fft.irfft(np.fft.rfft(buzz) * (np.fft.rfftfreq(len(buzz), 1 / SR) > 1500), len(buzz))
    wobble = 1 + 0.08 * np.sin(2 * np.pi * time / secs * 5) + 0.05 * np.sin(2 * np.pi * time / secs * 13)
    save(out, "amb_hum", loud(hum * wobble * 0.3 + buzz + bed(secs, 200, 1500)[:, 0] * 0.02, -26, -8), True, 3)

    secs = 24.0
    x = np.zeros((n(secs), 2))
    for _ in range(17):
        f = rng.uniform(650, 1700)
        size = 0.09
        plink = np.sin(2 * np.pi * np.cumsum(f * (1 + 1.1 * t(size) / size)) / SR) * decay(size, 0.016, 0.001) + band(noise(size), 2000, 7000) * decay(size, 0.003) * 0.2
        where = (rng.integers(len(x)) + np.arange(len(plink))) % len(x)
        pan, gain = rng.uniform(0.1, 1.4), rng.uniform(0.15, 1)
        x[where, 0] += plink * np.cos(pan) * gain
        x[where, 1] += plink * np.sin(pan) * gain
    tunnel = [room(3.0, 2.6, 3200, 300, 0.02) for _ in range(2)]
    x = wrap(x, *tunnel, 1.3) + bed(secs, 40, 160, 0.3) * 0.02
    save(out, "amb_drips", loud(x, -32, -6), True, 4)
    for i in range(4):
        save(out, f"thunder_{i + 1}", loud(norm(thunder(i)), -18 if i % 2 == 0 else -21, -1.5), True, 4)

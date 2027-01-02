"""Blocos de síntese usados pelos scripts de som. Tudo em 44,1 kHz, ponto flutuante."""
import os
import subprocess
import tempfile

import numpy as np
from scipy import signal
from scipy.io import wavfile

SR = 44100
rng = np.random.default_rng(20260731)


def n(seconds):
    return int(round(seconds * SR))


def t(seconds):
    return np.arange(n(seconds)) / SR


def noise(seconds):
    return rng.standard_normal(n(seconds))


def band(x, low=None, high=None, order=2):
    nyquist = SR / 2 * 0.98
    if low and high:
        sos = signal.butter(order, [low, min(high, nyquist)], "band", fs=SR, output="sos")
    elif low:
        sos = signal.butter(order, low, "high", fs=SR, output="sos")
    else:
        sos = signal.butter(order, min(high, nyquist), "low", fs=SR, output="sos")
    return signal.sosfilt(sos, x, axis=0)


def decay(seconds, tau, attack=0.0005):
    time = t(seconds)
    return np.exp(-time / tau) * np.minimum(1.0, time / attack)


def modal(seconds, freqs, taus, gains, detune=0.01):
    """Corpo rígido batido: soma de modos que morrem cada um no seu tempo."""
    time = t(seconds)
    out = np.zeros_like(time)
    for f, tau, g in zip(freqs, taus, gains):
        f = f * (1 + rng.uniform(-detune, detune))
        out += g * np.sin(2 * np.pi * f * time + rng.uniform(0, 0.6)) * np.exp(-time / tau)
    return out * np.minimum(1.0, time / 0.0004)


def sweep(seconds, f0, f1, tau, amp_tau):
    time = t(seconds)
    f = f1 + (f0 - f1) * np.exp(-time / tau)
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-time / amp_tau)


def mix(seconds, *parts):
    """Cada parte é (som, começo em segundos, ganho)."""
    out = np.zeros(n(seconds))
    for sound, start, gain in parts:
        i = n(start)
        m = min(len(sound), len(out) - i)
        if m > 0:
            out[i:i + m] += sound[:m] * gain
    return out


def conv(x, ir, length=None):
    y = signal.fftconvolve(x, ir)
    if length is None:
        return y
    y = y[:n(length)]
    return np.pad(y, (0, n(length) - len(y)))


def circular(x, ir):
    """Reverberação de um laço: a cauda do fim cai no começo, então ele emenda sem estalo."""
    size = len(x)
    folded = np.zeros(size)
    for i in range(0, len(ir), size):
        part = ir[i:i + size]
        folded[:len(part)] += part
    return np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(folded), size)


def room(seconds, rt60, bright, dark, predelay=0.004, early=8):
    """Resposta de sala: reflexões iniciais e cauda densa que perde agudos com o tempo."""
    time = t(seconds)
    env = 10 ** (-3 * time / rt60)
    x = noise(seconds)
    high, mid, low = band(x, bright), band(x, dark, bright), band(x, None, dark)
    out = high * env ** 2.6 * 0.5 + mid * env ** 1.3 + low * env * 1.2
    fade = np.minimum(1.0, time / max(predelay * 4, 0.004))
    out *= fade
    for _ in range(early):
        i = n(rng.uniform(predelay, predelay * 9))
        if i < len(out):
            out[i] += rng.choice([-1, 1]) * rng.uniform(2, 5) * env[i]
    return out / np.sqrt(np.sum(out ** 2))


def yard(seconds, echoes, spread=(0.05, 0.9)):
    """Pátio aberto: ecos soltos de fachadas, cada vez mais abafados, sobre um ronco difuso."""
    time = t(seconds)
    out = band(noise(seconds), 90, 900) * np.exp(-time / 0.38) * 0.02 * np.minimum(1, time / 0.03)
    for _ in range(echoes):
        at = spread[0] + (spread[1] - spread[0]) * rng.beta(1.1, 2.0)
        size = n(rng.uniform(0.006, 0.03) + at * 0.03)
        burst = rng.standard_normal(size) * np.hanning(size)
        padded = np.concatenate([burst, np.zeros(400)])
        burst = band(padded, None, 3800 * np.exp(-at * 2.1) + 260)
        burst /= np.sqrt(np.sum(burst ** 2)) + 1e-9
        i = n(at)
        m = min(len(burst), len(out) - i)
        out[i:i + m] += burst[:m] * np.exp(-at / 0.3) * rng.uniform(0.4, 1.0)
    return out / np.sqrt(np.sum(out ** 2))


def drive(x, amount):
    return np.tanh(x * amount) / np.tanh(amount)


def norm(x, peak_db=-1.0):
    top = np.max(np.abs(x))
    return x if top == 0 else x / top * 10 ** (peak_db / 20)


def loud(x, rms_db, ceiling_db=-1.0):
    """Nível por energia, com teto suave: nada corta."""
    x = x * (10 ** (rms_db / 20) / (np.sqrt(np.mean(x ** 2)) + 1e-9))
    top = 10 ** (ceiling_db / 20)
    return np.tanh(x / top * 0.9) * top if np.max(np.abs(x)) > top else x


def trim(x, db=-62, fade=0.012):
    """Corta o silêncio do fim e fecha em zero."""
    level = np.max(np.abs(x)) * 10 ** (db / 20)
    keep = np.nonzero(np.abs(x) > level)[0]
    x = x[:min(len(x), keep[-1] + n(fade))] if len(keep) else x
    m = min(n(fade), len(x))
    x = x.copy()
    x[-m:] *= np.linspace(1, 0, m)
    return x


def seamless(x, cross=0.8):
    """Laço: o fim se mistura ao começo com potência constante."""
    m = n(cross)
    ramp = np.linspace(0, 1, m)
    if x.ndim > 1:
        ramp = ramp[:, None]
    head = x[:m] * np.sqrt(ramp) + x[-m:] * np.sqrt(1 - ramp)
    return np.concatenate([head, x[m:-m]])


def shift(x, ratio):
    """Muda tom e duração juntos, como uma fita."""
    return signal.resample(x, max(8, int(len(x) / ratio)))


def read(path):
    """Qualquer formato que o ffmpeg abra, em mono."""
    with tempfile.NamedTemporaryFile(suffix=".wav") as out:
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", path, "-ac", "1", "-ar", str(SR), out.name], check=True)
        return wavfile.read(out.name)[1] / 32768.0


def save(folder, name, x, ogg=False, quality=4):
    assert np.isfinite(x).all() and np.max(np.abs(x)) <= 1.0, name
    data = (x * 32767).astype(np.int16)
    path = os.path.join(folder, name + ".wav")
    wavfile.write(path, SR, data)
    if ogg:
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", path, "-c:a", "libvorbis", "-q:a", str(quality),
                        "-map_metadata", "-1", "-fflags", "+bitexact", path[:-4] + ".ogg"], check=True)
        os.remove(path)

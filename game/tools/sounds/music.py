"""Trilha original em ré menor. Tensão e combate têm o mesmo andamento e tamanho: tocam juntas e só o volume troca."""
import numpy as np
from dsp import *

NOTES = {"C": 0, "C#": 1, "D": 2, "Eb": 3, "E": 4, "F": 5, "F#": 6, "G": 7, "Ab": 8, "A": 9, "Bb": 10, "B": 11}


def hz(name):
    return 440.0 * 2 ** ((NOTES[name[:-1]] + 12 * (int(name[-1]) + 1) - 69) / 12)


class Track:
    """Linha de tempo circular em estéreo: o que passa do fim volta ao começo."""

    def __init__(self, seconds):
        self.x = np.zeros((n(seconds), 2))

    def add(self, sound, at, gain=1.0, pan=0.0):
        where = (n(at) + np.arange(len(sound))) % len(self.x)
        angle = (pan + 1) * np.pi / 4
        if sound.ndim == 1:
            sound = np.stack([sound * np.cos(angle), sound * np.sin(angle)], 1)
        np.add.at(self.x, where, sound * gain)

    def space(self, seconds, rt60, bright, wet):
        for c in range(2):
            ir = room(seconds, rt60, bright, 300, 0.02)
            self.x[:, c] += circular(self.x[:, c], ir) * wet
        return self

    def low_cut(self, f=28):
        spectrum = np.fft.rfft(self.x, axis=0)
        freq = np.fft.rfftfreq(len(self.x), 1 / SR)
        self.x = np.fft.irfft(spectrum * (1 / np.sqrt(1 + (f / np.maximum(freq, 0.1)) ** 6))[:, None], len(self.x), axis=0)
        return self


def strings(f, seconds, bright=900, attack=1.2, release=1.5):
    """Naipe: várias serras desafinadas com vibrato próprio, filtradas."""
    time = t(seconds + release)
    out = np.zeros((len(time), 2))
    for i in range(7):
        rate, depth = rng.uniform(4.2, 5.8), rng.uniform(0.0015, 0.004)
        tune = f * 2 ** (rng.uniform(-9, 9) / 1200)
        phase = np.cumsum(tune * (1 + depth * np.sin(2 * np.pi * rate * time + rng.uniform(0, 6)))) / SR + rng.uniform()
        saw = np.zeros_like(time)
        for k in range(1, int(min(14, 5000 / f)) + 1):
            saw += np.sin(2 * np.pi * k * phase) / k
        pan = rng.uniform(0.15, 1.4)
        out += np.stack([saw * np.cos(pan), saw * np.sin(pan)], 1)
    env = np.clip(time / attack, 0, 1) ** 1.4 * np.clip((seconds + release - time) / release, 0, 1) ** 1.4
    bow = band(rng.standard_normal(len(time)), 1500, 5000) * 0.05
    return (band(out, None, bright) + bow[:, None]) * env[:, None] / 7


def piano(f, tau=2.2, seconds=4.0, hard=0.5):
    time = t(seconds)
    out = np.zeros_like(time)
    for k in range(1, 11):
        fk = f * k * np.sqrt(1 + 0.0004 * k * k)
        if fk < 9000:
            for d in (-0.6, 0.7):
                out += np.sin(2 * np.pi * fk * 2 ** (d / 1200) * time) * np.exp(-time * (0.6 + 0.45 * k) / tau) * (0.55 + hard * 0.2) ** k
    felt = band(noise(seconds), 200, 1200) * np.exp(-time / 0.012) * 0.25
    return (out + felt) * np.minimum(1, time / 0.004) * np.minimum(1, (seconds - time) / 0.5)


def drum(f=52, tau=0.38, skin=0.5):
    x = mix(1.4, (sweep(1.4, f * 2.1, f, 0.028, tau), 0, 1), (sweep(1.0, f * 3.4, f * 1.62, 0.02, tau * 0.4), 0, 0.35),
            (band(noise(0.3), 180, 1500) * decay(0.3, 0.035, 0.001), 0, skin))
    return drive(x, 1.4)


def metal_hit(f):
    return modal(2.2, [f, f * 1.47, f * 2.09, f * 2.76, f * 4.1], [0.9, 0.7, 0.5, 0.3, 0.15], [0.7, 1, 0.6, 0.5, 0.3], 0.01)


def pulse(f, seconds=0.22, bright=700):
    time = t(seconds)
    x = sum(np.sin(2 * np.pi * f * k * time) / k for k in range(1, 12))
    return band(x, None, bright) * np.exp(-time / (seconds * 0.35)) * np.minimum(1, time / 0.003) * np.minimum(1, (seconds - time) / 0.02)


def menu():
    bar = 4.0
    chords = [("D2", "A2", "D3", "F3"), ("Bb1", "F2", "D3", "F3"), ("G1", "D2", "Bb2", "D3"), ("A1", "E2", "A2", "D3"),
              ("D2", "A2", "F3", "A3"), ("Bb1", "F2", "D3", "G3"), ("G1", "D2", "Bb2", "F3"), ("A1", "E2", "A2", "C#3")]
    track = Track(bar * len(chords) * 1.5)
    step = bar * 1.5
    melody = [("A4", 0.0), ("F4", 2.2), ("D4", 4.0), ("F4", 6.5), ("E4", 9.0), ("D4", 13.2), ("Bb3", 15.0), ("A3", 18.6), ("D4", 20.5),
              ("A4", 24.3), ("C5", 26.4), ("A4", 28.4), ("G4", 31.0), ("F4", 33.2), ("D4", 37.0), ("F4", 39.5), ("E4", 43.0), ("C#4", 45.4)]
    for i, chord in enumerate(chords):
        for j, note in enumerate(chord):
            track.add(strings(hz(note), step, 520 + 120 * j, 2.2, 2.6), i * step, 0.34 if j else 0.42)
        track.add(drum(36, 0.9, 0.06), i * step, 0.45 if i % 2 == 0 else 0.25)
    for note, at in melody:
        track.add(piano(hz(note), 2.6, 5.0, 0.2), at, 0.17, rng.uniform(-0.3, 0.3))
        track.add(piano(hz(note) / 2, 2.6, 5.0, 0.1), at + 0.01, 0.07, 0.1)
    for at in (11.0, 35.0):
        track.add(metal_hit(196), at, 0.035, 0.5)
    return track.space(4.0, 3.6, 2600, 0.9).low_cut().x


BEAT = 60 / 100
BARS = 16


def tension():
    track = Track(BARS * 4 * BEAT)
    for bar in range(0, BARS, 4):
        low = ("D2", "D2", "Bb1", "C2")[bar // 4]
        track.add(strings(hz(low), 16 * BEAT, 320, 2.5, 2.5), bar * 4 * BEAT, 0.5)
        track.add(strings(hz("A3") * (1.0 if bar < 8 else 2 ** (1 / 12)), 14 * BEAT, 900, 5.0, 3.0), bar * 4 * BEAT, 0.07)
    for i in range(BARS * 4):
        track.add(pulse(hz("D2"), 0.3, 260), i * BEAT, 0.16 if i % 4 else 0.26)
        track.add(band(noise(0.05), 5000, 11000) * decay(0.05, 0.006), i * BEAT + BEAT / 2, 0.035, 0.4 if i % 2 else -0.4)
    for bar in (3, 7, 11, 15):
        track.add(metal_hit(rng.uniform(150, 240)), (bar * 4 + 2) * BEAT, 0.06, rng.uniform(-0.7, 0.7))
        track.add(drum(40, 0.7, 0.1), bar * 4 * BEAT, 0.5)
    return track.space(3.5, 3.0, 2400, 0.8).low_cut().x


def combat():
    track = Track(BARS * 4 * BEAT)
    hits = [0, 0.75, 1.5, 2, 2.75, 3.5]
    riff = ["D2", "D2", "D2", "F2", "D2", "D2", "C2", "D2"]
    for bar in range(BARS):
        at = bar * 4 * BEAT
        root = ("D", "D", "Bb", "C")[(bar // 2) % 4]
        for i, h in enumerate(hits):
            track.add(drum(50 if i % 3 else 42, 0.3, 0.6), at + h * BEAT + rng.uniform(-0.004, 0.004), 0.62 if i in (0, 3) else 0.34, -0.25 if i % 2 else 0.25)
        for beat in (1, 3):
            snap = mix(0.5, (drum(95, 0.1, 1.4), 0, 0.8), (band(noise(0.25), 900, 6000) * decay(0.25, 0.05), 0, 0.5))
            track.add(snap, at + beat * BEAT, 0.28)
        for i in range(16):
            track.add(band(noise(0.05), 6500, 13000) * decay(0.05, 0.010), at + i * BEAT / 4, 0.045 if i % 4 else 0.075, 0.5 if i % 2 else -0.5)
        for i in range(8):
            f = hz(riff[i]) * (hz(root + "2") / hz("D2") if root != "D" else 1)
            track.add(pulse(f, 0.26, 850), at + i * BEAT / 2, 0.30)
            track.add(pulse(f * 2.002, 0.2, 1500), at + i * BEAT / 2, 0.12, 0.3 if i % 2 else -0.3)
        if bar % 2 == 0:
            chord = {"D": ("D3", "A3", "F4"), "Bb": ("Bb2", "F3", "D4"), "C": ("C3", "G3", "E4")}[root]
            for note in chord:
                track.add(strings(hz(note), 7 * BEAT, 1700, 0.15, 0.5), at, 0.13)
        if bar % 4 == 3:
            for i in range(6):
                track.add(drum(70 - i * 4, 0.16, 0.9), at + (2.5 + i * 0.25) * BEAT, 0.3 + i * 0.05, -0.6 + i * 0.24)
    return track.space(1.8, 1.4, 3200, 0.35).low_cut(32).x


def ending(win):
    track = Track(14.0)
    chords = [("Bb1", "F2", "D3", "F3"), ("C2", "G2", "E3", "G3"), ("D2", "A2", "F#3", "A3")] if win else [("G1", "D2", "Bb2", "D3"), ("Eb2", "Bb2", "D3", "G3"), ("D2", "A2", "D3", "E3")]
    for i, chord in enumerate(chords):
        at = (0.0, 2.4, 4.8)[i]
        long = 2.5 if i < 2 else 4.2
        for note in chord:
            track.add(strings(hz(note), long, 1300 if win else 600, 0.5, 2.2), at, 0.28)
        track.add(drum(40, 0.8, 0.3), at, 0.8 if win else 0.4)
    for i, note in enumerate(("F4", "G4", "A4") if win else ("D4", "Bb3", "A3")):
        track.add(piano(hz(note), 2.6, 4.5, 0.4), (0.0, 2.4, 4.8)[i], 0.22)
    x = track.space(2.5, 2.4, 3000, 0.6).low_cut().x
    x[-n(2.0):] *= np.linspace(1, 0, n(2.0))[:, None] ** 2
    return x


def make(out):
    for name, x, level in (("menu", menu(), -20), ("tension", tension(), -23), ("combat", combat(), -18), ("victory", ending(True), -19), ("defeat", ending(False), -21)):
        save(out, "music_" + name, loud(x, level, -1.5), True, 4)

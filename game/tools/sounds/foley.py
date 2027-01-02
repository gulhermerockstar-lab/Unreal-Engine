"""Passos, impactos, portas, recargas, explosões, corpo e interface."""
import os

import numpy as np
from dsp import *


def grains(seconds, count, low, high, tau, shape=2.0):
    """Muitos estalos pequenos: brita, cacos, areia, respingo."""
    out = np.zeros(n(seconds))
    for _ in range(count):
        at = rng.beta(1.3, shape) * seconds * 0.8
        f = np.exp(rng.uniform(np.log(low), np.log(high)))
        size = tau * rng.uniform(0.4, 1.6)
        g = band(noise(size * 5), f * 0.75, f * 1.35) * decay(size * 5, size, 0.0003)
        g *= rng.uniform(0.2, 1.0) ** 2 / (np.max(np.abs(g)) + 1e-9)
        i = n(at)
        m = min(len(g), len(out) - i)
        out[i:i + m] += g[:m]
    return out


def steps(out, pack):
    def rec(kind, i):
        return norm(read(os.path.join(pack, "impact-sounds", f"footstep_{kind}_{i % 5:03d}.mp3")), 0)

    def heel(f, gain):
        return (sweep(0.14, f * 1.7, f, 0.015, 0.035), 0.0, gain)

    for i in range(6):
        c, w, g, s, k = (rec(x, i) for x in ("concrete", "wood", "grass", "snow", "carpet"))
        v = rng.uniform(0.9, 1.1)
        grit = lambda amount, lo=1800, hi=7500: (grains(0.2, 40, lo, hi, 0.003), 0.015, amount)
        plate = modal(0.45, [188 * v, 421 * v, 733 * v, 1167 * v, 1893 * v], [0.12, 0.10, 0.07, 0.05, 0.03], [0.5, 1, 0.8, 0.5, 0.35], 0.04)
        kinds = {
            "concrete": mix(0.35, (c, 0, 0.9), heel(72, 0.55), grit(0.22)),
            "metal": mix(0.5, (c, 0, 0.45), heel(95, 0.4), (plate, 0.002, 0.34), (plate, 0.055 * v, 0.14)),
            "wood": mix(0.35, (w, 0, 0.9), heel(88, 0.6), (modal(0.2, [142 * v, 263 * v, 387 * v], [0.05, 0.04, 0.03], [1, 0.6, 0.4]), 0.003, 0.22)),
            "dirt": mix(0.35, (band(s, None, 2600), 0, 0.8), (k, 0, 0.5), heel(62, 0.5), grit(0.12, 900, 3500)),
            "grass": mix(0.4, (g, 0, 0.9), heel(60, 0.3), (band(noise(0.3), 2500, 8000) * np.hanning(n(0.3)) ** 1.5, 0.02, 0.05)),
            "gravel": mix(0.42, (grains(0.36, 130, 700, 6500, 0.006, 1.8), 0, 1.0), (band(c, None, 900), 0, 0.5), heel(66, 0.4)),
            "glass": mix(0.45, (c, 0, 0.5), (grains(0.4, 34, 3200, 9500, 0.012, 2.2), 0.01, 0.55), heel(72, 0.3)),
            "water": mix(0.55, (band(grains(0.5, 150, 350, 3800, 0.012, 1.6), 250), 0, 0.9), (band(noise(0.4), 300, 2500) * decay(0.4, 0.06, 0.012), 0, 0.3), heel(70, 0.35)),
            "plaster": mix(0.35, (c, 0, 0.6), (k, 0, 0.4), heel(70, 0.45), grit(0.35, 1500, 6000)),
        }
        for kind, x in kinds.items():
            save(out, f"step_{kind}_{i + 1}", trim(loud(norm(x), -21, -4), -50))


def impacts(out, pack):
    folder = os.path.join(pack, "impact-sounds")

    def rec(kind, i):
        return norm(read(os.path.join(folder, f"impact{kind}_{i % 5:03d}.mp3")), 0)

    for i in range(5):
        slap = band(noise(0.05), 1200, 9000) * decay(0.05, 0.004)
        ricochet = np.zeros(1)
        if i % 2:
            time = t(0.5)
            f = rng.uniform(2200, 3600) * np.exp(-time * rng.uniform(1.2, 2.4))
            ricochet = np.sin(2 * np.pi * np.cumsum(f) / SR + 2.5 * np.sin(2 * np.pi * 38 * time)) * np.exp(-time / 0.11)
        kinds = {
            "concrete": mix(0.5, (rec("Mining", i), 0, 0.6), (slap, 0, 0.9), (grains(0.45, 60, 900, 5500, 0.005, 3), 0.02, 0.4)),
            "metal": mix(0.7, (rec("Metal_heavy", i), 0, 0.7), (slap, 0, 0.9), (rec("Plate_medium", i), 0.001, 0.35), (ricochet, 0.015, 0.2)),
            "wood": mix(0.4, (rec("Wood_heavy", i), 0, 0.8), (slap, 0, 0.5), (grains(0.3, 26, 500, 3000, 0.006, 3), 0.01, 0.35)),
            "dirt": mix(0.4, (rec("Soft_heavy", i), 0, 0.8), (band(slap, None, 3000), 0, 0.7), (grains(0.35, 50, 500, 2800, 0.006, 2.5), 0.02, 0.35)),
            "gravel": mix(0.5, (rec("Mining", i + 1), 0, 0.4), (slap, 0, 0.6), (grains(0.45, 90, 800, 6000, 0.006, 2.5), 0.005, 0.7)),
            "glass": mix(0.6, (rec("Glass_heavy", i), 0, 0.8), (slap, 0, 0.5), (grains(0.55, 40, 3000, 9500, 0.016, 2), 0.02, 0.35)),
            "water": mix(0.5, (band(grains(0.45, 130, 300, 4200, 0.014, 1.8), 220), 0, 0.9), (sweep(0.2, 320, 90, 0.04, 0.05), 0, 0.5)),
            "flesh": mix(0.3, (rec("Punch_heavy", i), 0, 0.8), (band(noise(0.2), 150, 1100) * decay(0.2, 0.03), 0, 0.7)),
            "plaster": mix(0.45, (rec("Generic_light", i), 0, 0.5), (slap, 0, 0.8), (grains(0.4, 70, 1200, 5000, 0.005, 2.5), 0.015, 0.5)),
            "grass": mix(0.3, (rec("Soft_medium", i), 0, 0.8), (band(slap, None, 4000), 0, 0.5), (grains(0.25, 30, 1500, 6000, 0.004, 2), 0.01, 0.3)),
        }
        for kind, x in kinds.items():
            save(out, f"impact_{kind}_{i + 1}", trim(loud(norm(x), -20, -2), -50))
        if i < 3:
            shards = mix(1.5, (rec("Glass_heavy", i), 0, 1), (rec("Glass_medium", i), 0.03, 0.8), (rec("Glass_heavy", i + 2), 0.09, 0.6),
                         (grains(1.4, 150, 2600, 10500, 0.022, 2.6), 0.03, 0.55), (rec("Glass_light", i), 0.32, 0.4), (rec("Glass_light", i + 1), 0.48, 0.3))
            save(out, f"glass_break_{i + 1}", trim(loud(norm(shards), -19, -1), -50, 0.1))
            split = mix(0.9, (rec("Wood_heavy", i), 0, 1), (rec("Plank_medium", i), 0.025, 0.8), (rec("Wood_medium", i + 1), 0.1, 0.5),
                        (grains(0.8, 70, 350, 3800, 0.008, 2.4), 0.0, 0.6), (rec("Wood_light", i), 0.3, 0.3))
            save(out, f"wood_break_{i + 1}", trim(loud(norm(split), -18, -1), -50))
            clang = mix(1.6, (rec("Metal_heavy", i), 0, 0.9), (modal(1.5, [163, 389, 611, 977, 1523, 2311], [0.5, 0.42, 0.33, 0.25, 0.16, 0.1], [0.6, 1, 0.7, 0.5, 0.4, 0.3], 0.05), 0.001, 0.22))
            save(out, f"metal_clang_{i + 1}", trim(loud(norm(clang), -19, -1), -50, 0.1))
            save(out, f"land_{i + 1}", trim(loud(norm(mix(0.4, (rec("Soft_heavy", i), 0, 0.9), (rec("Punch_medium", i), 0.01, 0.3), (sweep(0.25, 110, 48, 0.03, 0.07), 0, 0.9))), -18, -2)))
            cloth = band(noise(0.22), 700, 5200) * np.hanning(n(0.22)) ** 2 * (1 + band(noise(0.22), None, 40) * 6)
            save(out, f"jump_{i + 1}", trim(loud(norm(cloth), -29, -6)))
            tick = modal(0.05, [2300, 3650], [0.006, 0.004], [0.6, 0.4], 0.04)
            save(out, f"aim_{i + 1}", trim(loud(norm(mix(0.24, (cloth, 0, 0.5), (tick, 0.12, 0.35))), -31, -8)))


def clicks(seconds, *hits):
    """Mecânica de arma: cada golpe é (instante, grave do modo, força, sobra)."""
    out = np.zeros(n(seconds))
    for at, f, gain, ring in hits:
        f *= rng.uniform(0.95, 1.05)
        x = modal(0.16, [f, f * 1.63, f * 2.41, f * 3.57, f * 4.9], np.array([1, 0.8, 0.6, 0.45, 0.3]) * ring, [0.6, 1, 0.7, 0.45, 0.25], 0.03)
        x += band(noise(0.16), f * 1.1, 9500) * decay(0.16, 0.0045) * 0.9
        x += sweep(0.16, 260, 120, 0.01, 0.018) * 0.5
        out += mix(seconds, (x, at, gain))
    return out


def slide(seconds, low, high):
    return band(noise(seconds), low, high) * np.hanning(n(seconds)) * (1 + 7 * band(noise(seconds), None, 70))


def weapon_handling(out, pack):
    def rec(i):
        return norm(read(os.path.join(pack, "opengameart", f"reload-{i}.mp3")), 0)

    for i in range(3):
        v = rng.uniform(0.95, 1.05)
        mag_out = mix(0.5, (clicks(0.5, (0.0, 1500, 0.5, 0.008), (0.05, 820, 0.8, 0.016)), 0, 1), (slide(0.18, 900, 4800), 0.07, 0.35), (shift(rec(3), 0.85 * v), 0.0, 0.35))
        mag_in = mix(0.5, (slide(0.14, 800, 4200), 0, 0.3), (clicks(0.4, (0.0, 640, 1.0, 0.02), (0.035, 1350, 0.55, 0.01)), 0.13, 1), (shift(rec(3), 0.7 * v), 0.13, 0.55))
        bolt = mix(0.6, (clicks(0.5, (0.0, 980, 0.8, 0.014), (0.16, 760, 1.0, 0.022), (0.19, 1700, 0.4, 0.01)), 0.0, 1), (slide(0.15, 1300, 6500), 0.01, 0.35), (shift(rec(1 if i % 2 else 4), v), 0.0, 0.3))
        for name, x in (("reload_out", mag_out), ("reload_in", mag_in), ("bolt", bolt)):
            save(out, f"{name}_{i + 1}", trim(loud(norm(x), -21, -3), -50))
        save(out, f"dry_{i + 1}", trim(loud(norm(clicks(0.15, (0.0, 1900, 1.0, 0.007), (0.012, 3100, 0.3, 0.004))), -24, -6)))
        pin = mix(0.5, (modal(0.3, [3900, 5600, 7400], [0.05, 0.04, 0.03], [1, 0.7, 0.4], 0.03), 0.0, 0.5), (slide(0.1, 1500, 6000), 0.0, 0.3), (slide(0.25, 300, 1800), 0.2, 0.5))
        save(out, f"grenade_throw_{i + 1}", trim(loud(norm(pin), -25, -6)))
        bounce = mix(0.3, (modal(0.25, [690, 1480, 2650], [0.03, 0.025, 0.015], [1, 0.6, 0.4], 0.06), 0, 0.6), (sweep(0.1, 180, 90, 0.01, 0.02), 0, 0.6))
        save(out, f"grenade_bounce_{i + 1}", trim(loud(norm(bounce), -21, -5)))
        shell = mix(0.5, *[(modal(0.12, [3300 * v, 5200 * v, 7900 * v], [0.022, 0.016, 0.01], [1, 0.7, 0.4], 0.04), at * v, g) for at, g in ((0, 1), (0.11, 0.55), (0.18, 0.3), (0.22, 0.15))])
        save(out, f"casing_{i + 1}", trim(loud(norm(shell), -26, -8)))
        swing = band(noise(0.3), 250, 1900) * np.hanning(n(0.3)) ** 3
        save(out, f"melee_{i + 1}", trim(loud(norm(swing), -25, -6)))


def doors(out, pack):
    folder = os.path.join(pack, "rpg-audio")
    for i in range(2):
        time = t(0.9)
        # Dobradiça: prende e solta, então é um trem de pulsos irregular passando por ressonâncias.
        rate = 42 + 30 * np.sin(2 * np.pi * 0.9 * time + i) + band(noise(0.9), None, 9) * 260
        phase = np.cumsum(np.abs(rate)) / SR
        pulses = np.diff(np.floor(phase), prepend=0)
        creak = sum(band(pulses, f * 0.97, f * 1.03) * g for f, g in ((610, 1), (1240, 0.8), (2130, 0.6), (3320, 0.3))) * np.hanning(len(time))
        handle = norm(read(os.path.join(folder, f"doorOpen_{i + 1}.mp3")), 0)
        shut = norm(read(os.path.join(folder, f"doorClose_{i + 1}.mp3")), 0)
        save(out, f"door_open_{i + 1}", trim(loud(norm(mix(1.3, (handle, 0, 0.9), (norm(creak, 0), 0.18, 0.28))), -22, -3), -50))
        save(out, f"door_close_{i + 1}", trim(loud(norm(mix(1.0, (norm(creak[::2], 0), 0, 0.12), (shut, 0.1, 1.0), (sweep(0.3, 120, 52, 0.03, 0.08), 0.12, 0.8))), -20, -2), -50))


def blasts(out, pack):
    deep = [norm(read(os.path.join(pack, "sci-fi-sounds", f"lowFrequency_explosion_{i:03d}.mp3")), 0) for i in (0, 1)]
    for i in range(3):
        length = 4.2
        time = t(length)
        boom = mix(length, (sweep(1.6, 130, 27, 0.05, 0.42), 0, 1.5), (band(noise(length), 30, 260) * np.exp(-time / 0.5), 0, 5.0),
                   (band(noise(length), 250, 2400) * np.exp(-time / 0.16), 0, 1.7), (band(noise(0.2), 2000, 11000) * decay(0.2, 0.018), 0, 1.3), (deep[i % 2], 0, 0.7))
        boom = drive(boom, 1.7)
        boom = boom + conv(boom[:n(0.8)], yard(3.0, 30, (0.08, 1.4)), length) * 0.5
        rubble = grains(3.0, 190, 300, 4200, 0.011, 2.0) * np.minimum(1, t(3.0) / 0.25)
        boom = boom + mix(length, (rubble, 0.35, 0.16))
        save(out, f"explosion_{i + 1}", trim(loud(norm(boom), -13, -0.8), -50, 0.4), True, 4)
    far = conv(boom[:n(1.2)], yard(2.6, 24, (0.02, 1.2)), 4.0)
    save(out, "explosion_far_1", trim(loud(norm(band(far, 28, 700)), -15, -2), -48, 0.4), True, 3)


def body(out, pack):
    folder = os.path.join(pack, "opengameart")
    punch = [norm(read(os.path.join(pack, "impact-sounds", f"impactPunch_heavy_{i:03d}.mp3")), 0) for i in range(3)]
    for i in range(3):
        save(out, f"hurt_{i + 1}", trim(loud(norm(mix(0.4, (punch[i], 0, 1), (sweep(0.3, 95, 40, 0.03, 0.08), 0, 0.9))), -17, -2)))
        air = lambda s, lo, hi: band(noise(s), lo, hi) * np.hanning(n(s)) ** 1.4
        v = rng.uniform(0.9, 1.1)
        breath = mix(1.6, (air(0.55, 700 * v, 2600 * v), 0, 1.0), (air(0.7, 380 * v, 1500 * v), 0.72, 1.2))
        save(out, f"breath_{i + 1}", trim(loud(norm(breath), -27, -8)))
    beat = lambda f: sweep(0.3, f * 1.8, f, 0.02, 0.06)
    save(out, "heartbeat_1", trim(loud(norm(band(mix(0.75, (beat(46), 0, 1), (beat(40), 0.26, 0.7)), None, 320)), -18, -4)))
    save(out, "hit_1", trim(loud(norm(mix(0.08, (modal(0.07, [1650, 2480], [0.010, 0.007], [1, 0.5]), 0, 0.8), (band(noise(0.03), 2500, 8000) * decay(0.03, 0.003), 0, 0.6))), -21, -7)))
    save(out, "hit_head_1", trim(loud(norm(mix(0.16, (modal(0.15, [2350, 3520, 5290], [0.03, 0.022, 0.012], [1, 0.5, 0.3]), 0, 0.8), (band(noise(0.03), 3000, 9000) * decay(0.03, 0.003), 0, 0.6))), -21, -7)))
    save(out, "kill_1", trim(loud(norm(mix(0.3, (modal(0.1, [1240, 1860], [0.02, 0.014], [1, 0.5]), 0, 0.7), (sweep(0.25, 210, 82, 0.03, 0.06), 0.012, 1.0), (modal(0.1, [930, 1395], [0.03, 0.02], [1, 0.5]), 0.07, 0.6))), -19, -5)))


def interface(out):
    def tone(f, tau, gain=1.0, seconds=0.5):
        return modal(seconds, [f, f * 2.0, f * 3.01], [tau, tau * 0.5, tau * 0.25], [gain, 0.22 * gain, 0.08 * gain], 0.0005)

    wood = lambda f: modal(0.08, [f, f * 2.7], [0.010, 0.005], [1, 0.4], 0.0)
    thud = sweep(0.12, 190, 95, 0.012, 0.025)
    ir = room(0.5, 0.4, 4000, 500)
    wet = lambda x, a: x + conv(x, ir)[:len(x)] * a
    save(out, "ui_focus_1", trim(loud(norm(wood(1150)), -32, -14)))
    save(out, "ui_click_1", trim(loud(norm(mix(0.25, (wood(820), 0, 1), (thud, 0, 0.9))), -25, -9)))
    save(out, "ui_back_1", trim(loud(norm(mix(0.25, (wood(560), 0, 1), (thud, 0.004, 0.7))), -26, -10)))
    save(out, "ui_error_1", trim(loud(norm(mix(0.3, (wood(330), 0, 1), (wood(300), 0.09, 1))), -24, -9)))
    save(out, "ui_start_1", trim(loud(norm(wet(mix(1.6, (sweep(1.2, 120, 46, 0.05, 0.32), 0, 1), (tone(220, 0.5), 0.02, 0.18), (tone(330, 0.5), 0.02, 0.1)), 0.5)), -20, -5), -50, 0.2))
    save(out, "ui_objective_1", trim(loud(norm(wet(mix(1.0, (tone(392, 0.16), 0, 0.7), (tone(587, 0.22), 0.13, 0.7)), 0.6)), -25, -9), -50, 0.1))
    save(out, "ui_level_1", trim(loud(norm(wet(mix(2.0, (tone(293.7, 0.35), 0, 0.7), (tone(440, 0.4), 0.14, 0.7), (tone(587.3, 0.6, 1, 1.5), 0.28, 0.8), (thud, 0.28, 0.6)), 0.8)), -22, -6), -50, 0.2))


def make(out, pack):
    steps(out, pack)
    impacts(out, pack)
    weapon_handling(out, pack)
    doors(out, pack)
    blasts(out, pack)
    body(out, pack)
    interface(out)

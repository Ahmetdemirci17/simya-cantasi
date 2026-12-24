#!/usr/bin/env python3
"""
Synthesize 12 dark atmospheric royalty-free WAV sound effects for
"Simya Çantası — Kara İmbik" (22050Hz, 16-bit mono).
"""

import math
import os
import random
import struct
import wave

OUT_DIR = "/home/antigravity/simya_cantasi/assets/audio"
os.makedirs(OUT_DIR, exist_ok=True)
SR = 22050


def save_wav(name: str, samples: list[float]) -> None:
    peak = max((abs(s) for s in samples), default=1.0)
    gain = 0.84 / peak if peak > 0.84 else 1.0
    path = os.path.join(OUT_DIR, name)
    with wave.open(path, "w") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(SR)
        buf = bytearray()
        for s in samples:
            v = max(-1.0, min(1.0, s * gain))
            buf += struct.pack("<h", int(v * 32767))
        wf.writeframes(bytes(buf))


def synth_select() -> list[float]:
    n = int(SR * 0.14)
    out = []
    for i in range(n):
        t = i / SR
        env = math.exp(-t * 28.0) * (1.0 - math.exp(-t * 360.0))
        sig = 0.65 * math.sin(2 * math.pi * 1046.5 * t) + 0.3 * math.sin(2 * math.pi * 2093.0 * t)
        out.append(sig * env * 0.55)
    return out


def synth_brew_chain() -> list[float]:
    n = int(SR * 0.28)
    out = []
    for i in range(n):
        t = i / SR
        f = 420.0 + 380.0 * math.sin(min(1.0, t / 0.24) * math.pi * 0.5)
        bub = 0.7 + 0.3 * math.sin(2 * math.pi * 26.0 * t)
        env = math.exp(-t * 10.0) * (1.0 - math.exp(-t * 160.0))
        out.append(math.sin(2 * math.pi * f * t) * bub * env * 0.65)
    return out


def synth_steam() -> list[float]:
    n = int(SR * 0.42)
    rng = random.Random(101)
    out = []
    prev = 0.0
    for i in range(n):
        t = i / SR
        env = math.sin(min(1.0, t / 0.05) * math.pi / 2) * math.exp(-t * 5.2)
        noise = rng.random() * 2 - 1
        hp = noise - 0.72 * prev
        prev = noise
        out.append(hp * env * 0.6)
    return out


def synth_acid() -> list[float]:
    n = int(SR * 0.38)
    rng = random.Random(202)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / SR
        env = math.exp(-t * 6.5) * (1.0 - math.exp(-t * 140.0))
        noise = rng.random() * 2 - 1
        lp = 0.3 * noise + 0.7 * lp
        fizz = math.sin(2 * math.pi * (280 + 210 * math.sin(2 * math.pi * 34 * t)) * t)
        out.append((lp * 0.65 + fizz * 0.35) * env * 0.7)
    return out


def synth_lightning() -> list[float]:
    n = int(SR * 0.34)
    rng = random.Random(303)
    out = []
    for i in range(n):
        t = i / SR
        env = math.exp(-t * 11.0)
        crack = (rng.random() * 2 - 1) * math.exp(-t * 18.0)
        zap = math.sin(2 * math.pi * (1400 * math.exp(-t * 16.0) + 120) * t)
        out.append((crack * 0.7 + zap * 0.45) * env * 0.85)
    return out


def synth_frost() -> list[float]:
    n = int(SR * 0.34)
    out = []
    for i in range(n):
        t = i / SR
        env = math.exp(-t * 9.5) * (1.0 - math.exp(-t * 250.0))
        sig = (
            0.45 * math.sin(2 * math.pi * 1567.98 * t)
            + 0.3 * math.sin(2 * math.pi * 2349.32 * t)
            + 0.25 * math.sin(2 * math.pi * 3135.96 * t)
        )
        out.append(sig * env * 0.6)
    return out


def synth_void() -> list[float]:
    n = int(SR * 0.46)
    out = []
    for i in range(n):
        t = i / SR
        env = math.sin(min(1.0, t / 0.08) * math.pi / 2) * math.exp(-t * 4.2)
        f = 196.0 * (1.0 - 0.35 * t)
        mod = math.sin(2 * math.pi * 6.5 * t) * 14.0
        sig = 0.6 * math.sin(2 * math.pi * (f + mod) * t) + 0.3 * math.sin(2 * math.pi * (f * 1.5) * t)
        out.append(sig * env * 0.75)
    return out


def synth_merge() -> list[float]:
    notes = [523.25, 659.25, 783.99, 1046.5]
    n = int(SR * 0.56)
    out = [0.0] * n
    for idx, f in enumerate(notes):
        s = int(idx * 0.075 * SR)
        for i in range(s, n):
            t = (i - s) / SR
            env = math.exp(-t * 8.5) * (1.0 - math.exp(-t * 200.0))
            out[i] += (0.58 * math.sin(2 * math.pi * f * t) + 0.22 * math.sin(2 * math.pi * f * 2 * t)) * env * 0.45
    return out


def synth_magnum() -> list[float]:
    notes = [196.0, 293.66, 392.0, 587.33, 783.99]
    n = int(SR * 0.85)
    out = [0.0] * n
    for idx, f in enumerate(notes):
        s = int(idx * 0.08 * SR)
        for i in range(s, n):
            t = (i - s) / SR
            env = math.exp(-t * 3.8) * (1.0 - math.exp(-t * 140.0))
            out[i] += (0.5 * math.sin(2 * math.pi * f * t) + 0.25 * math.sin(2 * math.pi * f * 1.5 * t)) * env * 0.4
    return out


def synth_enemy_hit() -> list[float]:
    n = int(SR * 0.22)
    rng = random.Random(404)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / SR
        env = math.exp(-t * 16.0)
        thud = math.sin(2 * math.pi * (150.0 * math.exp(-t * 12.0) + 42.0) * t)
        noise = rng.random() * 2 - 1
        lp = 0.28 * noise + 0.72 * lp
        out.append((thud * 0.75 + lp * 0.55) * env * 0.85)
    return out


def synth_win() -> list[float]:
    notes = [(392.0, 0.0), (493.88, 0.12), (587.33, 0.24), (783.99, 0.36)]
    n = int(SR * 0.92)
    out = [0.0] * n
    for f, st in notes:
        s = int(st * SR)
        for i in range(s, n):
            t = (i - s) / SR
            env = math.exp(-t * 3.8) * (1.0 - math.exp(-t * 180.0))
            out[i] += (0.6 * math.sin(2 * math.pi * f * t) + 0.25 * math.sin(2 * math.pi * f * 2 * t)) * env * 0.4
    return out


def synth_lose() -> list[float]:
    notes = [(293.66, 0.0), (277.18, 0.18), (261.63, 0.36), (220.0, 0.54)]
    n = int(SR * 1.05)
    out = [0.0] * n
    for f, st in notes:
        s = int(st * SR)
        for i in range(s, n):
            t = (i - s) / SR
            env = math.exp(-t * 3.2) * (1.0 - math.exp(-t * 100.0))
            out[i] += (0.6 * math.sin(2 * math.pi * f * t) + 0.25 * math.sin(2 * math.pi * f * 1.5 * t)) * env * 0.42
    return out


def synth_splash() -> list[float]:
    n = int(SR * 0.36)
    rng = random.Random(505)
    out = []
    lp = 0.0
    for i in range(n):
        t = i / SR
        env = math.sin(min(1.0, t / 0.03) * math.pi / 2) * math.exp(-t * 6.8)
        noise = rng.random() * 2 - 1
        lp = 0.38 * noise + 0.62 * lp
        plop = math.sin(2 * math.pi * (240 + 460 * math.exp(-t * 14.0)) * t) * math.exp(-t * 12.0)
        out.append((lp * 0.62 + plop * 0.45) * env * 0.78)
    return out


def synth_extinguish() -> list[float]:
    n = int(SR * 0.44)
    rng = random.Random(606)
    out = []
    prev = 0.0
    for i in range(n):
        t = i / SR
        env = math.exp(-t * 5.0) * (1.0 - math.exp(-t * 90.0))
        noise = rng.random() * 2 - 1
        hp = noise - 0.80 * prev
        prev = noise
        droop = math.sin(2 * math.pi * (320.0 * math.exp(-t * 3.5) + 95.0) * t) * 0.28
        out.append((hp * 0.72 + droop) * env * 0.72)
    return out


def synth_shatter() -> list[float]:
    n = int(SR * 0.42)
    rng = random.Random(707)
    shards = [
        (0.0, 2100.0),
        (0.02, 2840.0),
        (0.045, 3420.0),
        (0.07, 1780.0),
        (0.11, 2610.0),
        (0.15, 3910.0),
    ]
    out = [0.0] * n
    for i in range(n):
        t = i / SR
        crack = (rng.random() * 2 - 1) * math.exp(-t * 24.0) * 0.65
        out[i] += crack
    for st, freq in shards:
        s = int(st * SR)
        for i in range(s, n):
            t = (i - s) / SR
            env = math.exp(-t * 18.0)
            out[i] += (
                0.42 * math.sin(2 * math.pi * freq * t)
                + 0.22 * math.sin(2 * math.pi * freq * 1.41 * t)
            ) * env * 0.45
    return out


def synth_bgm_dungeon() -> list[float]:
    """12-second seamless looping dark Victorian cellar drone + baroque organ fifth + gentle drips."""
    dur = 12.0
    n = int(SR * dur)
    rng = random.Random(909)
    out = [0.0] * n
    # Loop-aligned frequencies (multiples of 1/12 Hz) for click-free seamless looping
    # D2 (~73.42), A2 (~110.0), D3 (~146.83), F3 (~174.61), A3 (~220.0)
    drone_freqs = [
        (73.4167, 0.24, 0.25),
        (110.0, 0.14, 0.3333),
        (146.8333, 0.09, 0.1667),
        (174.5833, 0.055, 0.5),
        (220.0, 0.04, 0.25),
    ]
    # Sparse baroque low melody notes (D minor / Phrygian dark mood)
    melody = [
        (0.5, 293.66, 2.2, 0.11),   # D4
        (3.0, 261.63, 2.0, 0.09),   # C4
        (5.5, 233.08, 2.4, 0.10),   # Bb3
        (8.5, 220.00, 2.8, 0.11),   # A3
    ]
    # Subtle cellar water drips
    drips = [(2.1, 1320.0), (6.4, 1480.0), (10.2, 1210.0)]

    lp = 0.0
    for i in range(n):
        t = i / SR
        val = 0.0
        for f, amp, lfo_hz in drone_freqs:
            lfo = 0.72 + 0.28 * math.sin(2 * math.pi * lfo_hz * t)
            val += math.sin(2 * math.pi * f * t) * amp * lfo
        # Soft hearth ember rumble
        noise = rng.random() * 2 - 1
        lp = 0.04 * noise + 0.96 * lp
        val += lp * 0.18
        out[i] = val * 0.55

    for st, f, length, amp in melody:
        s = int(st * SR)
        e = min(n, int((st + length) * SR))
        for i in range(s, e):
            t = (i - s) / SR
            env = math.sin(min(1.0, t / 0.35) * math.pi / 2) * math.exp(-t * 1.15)
            tone = 0.7 * math.sin(2 * math.pi * f * t) + 0.3 * math.sin(2 * math.pi * f * 2 * t)
            out[i] += tone * env * amp

    for st, f in drips:
        s = int(st * SR)
        e = min(n, int((st + 0.22) * SR))
        for i in range(s, e):
            t = (i - s) / SR
            env = math.exp(-t * 24.0)
            freq = f * (1.0 + 0.45 * (1.0 - math.exp(-t * 32.0)))
            out[i] += math.sin(2 * math.pi * freq * t) * env * 0.14

    return out


def main() -> None:
    effects = {
        "sfx_select.wav": synth_select,
        "sfx_brew_chain.wav": synth_brew_chain,
        "sfx_steam.wav": synth_steam,
        "sfx_acid.wav": synth_acid,
        "sfx_lightning.wav": synth_lightning,
        "sfx_frost.wav": synth_frost,
        "sfx_void.wav": synth_void,
        "sfx_merge.wav": synth_merge,
        "sfx_magnum.wav": synth_magnum,
        "sfx_enemy_hit.wav": synth_enemy_hit,
        "sfx_win.wav": synth_win,
        "sfx_lose.wav": synth_lose,
        "sfx_splash.wav": synth_splash,
        "sfx_extinguish.wav": synth_extinguish,
        "sfx_shatter.wav": synth_shatter,
        "bgm_dungeon.wav": synth_bgm_dungeon,
    }
    for fname, fn in effects.items():
        save_wav(fname, fn())
        print(f"Synthesized {fname}")


if __name__ == "__main__":
    main()

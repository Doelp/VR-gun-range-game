"""Generate the placeholder sound effects in assets/audio/ (no third-party assets).

Run: python3 tools/make_sfx.py
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"


def write(name, samples):
    OUT.mkdir(parents=True, exist_ok=True)
    peak = max(1e-9, max(abs(s) for s in samples))
    with wave.open(str(OUT / name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(32000 * s / peak)) for s in samples))


def shot():
    rng = random.Random(1)
    out, lp = [], 0.0
    for i in range(int(RATE * 0.5)):
        t = i / RATE
        noise = rng.uniform(-1, 1)
        lp += 0.25 * (noise - lp)  # darken the noise
        body = lp * math.exp(-t * 14)
        crack = noise * math.exp(-t * 180)
        thump = math.sin(2 * math.pi * 70 * t) * math.exp(-t * 25)
        out.append(0.6 * body + 0.5 * crack + 0.5 * thump)
    return out


def click(freq, length, decay, seed):
    rng = random.Random(seed)
    return [
        (0.6 * math.sin(2 * math.pi * freq * i / RATE) + 0.4 * rng.uniform(-1, 1))
        * math.exp(-(i / RATE) * decay)
        for i in range(int(RATE * length))
    ]


def suppressed():
    rng = random.Random(5)
    out, lp = [], 0.0
    for i in range(int(RATE * 0.22)):
        t = i / RATE
        lp += 0.08 * (rng.uniform(-1, 1) - lp)
        out.append(lp * math.exp(-t * 28) * 3 + 0.3 * math.sin(2 * math.pi * 140 * t) * math.exp(-t * 60))
    return out


def heavy():
    rng = random.Random(6)
    out, lp = [], 0.0
    for i in range(int(RATE * 0.9)):
        t = i / RATE
        noise = rng.uniform(-1, 1)
        lp += 0.12 * (noise - lp)
        out.append(1.2 * lp * math.exp(-t * 7) + 0.6 * noise * math.exp(-t * 120)
                   + 0.8 * math.sin(2 * math.pi * 52 * t) * math.exp(-t * 12))
    return out


def ring(freqs, length, decay):
    return [
        sum(math.sin(2 * math.pi * f * i / RATE) / (k + 1) for k, f in enumerate(freqs))
        * math.exp(-(i / RATE) * decay)
        for i in range(int(RATE * length))
    ]


def swish():
    rng = random.Random(12)
    out, lp = [], 0.0
    for i in range(int(RATE * 0.35)):
        t = i / RATE
        noise = rng.uniform(-1, 1)
        lp += 0.3 * (noise - lp)
        out.append((noise - lp) * math.sin(math.pi * t / 0.35) * math.exp(-t * 6))
    return out


def buzzer():
    return [
        (1.0 if math.sin(2 * math.pi * 1100 * i / RATE) > 0 else -1.0) * 0.6
        for i in range(int(RATE * 0.3))
    ]


if __name__ == "__main__":
    write("pistol_shot.wav", shot())
    write("dry_fire.wav", click(2400, 0.06, 120, 2))
    write("mag_in.wav", click(900, 0.12, 50, 3) + click(1500, 0.05, 140, 4))
    write("suppressed_shot.wav", suppressed())
    write("heavy_shot.wav", heavy())
    write("steel_ding.wav", ring([1250, 2870, 4310], 1.2, 4.5))
    write("casing.wav", ring([3900, 5650], 0.18, 30))
    write("rack.wav", click(700, 0.07, 70, 7) + [0.0] * 1200 + click(1100, 0.09, 60, 8))
    write("buzzer.wav", buzzer())
    write("dart_thunk.wav", click(260, 0.09, 55, 9))
    write("ball_bounce.wav", click(120, 0.14, 32, 10))
    write("swish.wav", swish())
    write("bumper.wav", ring([880, 1320, 2640], 0.25, 18))
    write("flipper.wav", click(420, 0.05, 110, 11))
    print("wrote", OUT)

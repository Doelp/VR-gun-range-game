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


if __name__ == "__main__":
    write("pistol_shot.wav", shot())
    write("dry_fire.wav", click(2400, 0.06, 120, 2))
    write("mag_in.wav", click(900, 0.12, 50, 3) + click(1500, 0.05, 140, 4))
    print("wrote", OUT)

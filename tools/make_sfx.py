"""Synthesise the sound effects in assets/audio/ (no third-party assets).

Run: python3 tools/make_sfx.py
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 44100
OUT = Path(__file__).resolve().parent.parent / "assets" / "audio"


def write(name, samples, level=0.97):
    OUT.mkdir(parents=True, exist_ok=True)
    peak = max(1e-9, max(abs(s) for s in samples))
    with wave.open(str(OUT / name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(b"".join(struct.pack("<h", int(32767 * level * s / peak)) for s in samples))


def samples(length):
    return [i / RATE for i in range(int(RATE * length))]


def noise(length, seed):
    rng = random.Random(seed)
    return [rng.uniform(-1, 1) for _ in samples(length)]


def lowpass(signal, cutoff):
    a, y, out = 1.0 - math.exp(-2 * math.pi * cutoff / RATE), 0.0, []
    for x in signal:
        y += a * (x - y)
        out.append(y)
    return out


def highpass(signal, cutoff):
    return [x - l for x, l in zip(signal, lowpass(signal, cutoff))]


def shaped(signal, attack, decay):
    return [x * min(1.0, (i / RATE) / attack) * math.exp(-(i / RATE) * decay) for i, x in enumerate(signal)]


def sweep(length, start, end, fall, decay):
    """A sine whose pitch drops from start to end: the chest thump."""
    phase, out = 0.0, []
    for t in samples(length):
        phase += 2 * math.pi * (end + (start - end) * math.exp(-t * fall)) / RATE
        out.append(math.sin(phase) * math.exp(-t * decay))
    return out


def mix(*layers):
    out = [0.0] * max(len(signal) + int(delay * RATE) for signal, _, delay in layers)
    for signal, gain, delay in layers:
        start = int(delay * RATE)
        for i, x in enumerate(signal):
            out[start + i] += gain * x
    return out


def drive(signal, amount):
    """Soft clipping, which is what makes a bang sound loud."""
    peak = max(abs(s) for s in signal)
    return [math.tanh(amount * s / peak) for s in signal]


def gun(seed, length, crack, body_cut, body_decay, thump, tail, push):
    """Crack, body, thump, then the first reflections off the range walls."""
    blast = mix(
        (shaped(highpass(noise(0.05, seed), 2500), 0.0002, 140), crack, 0.0),
        (shaped(lowpass(noise(length, seed + 1), body_cut), 0.0005, body_decay), 2.2, 0.0),
        (sweep(length, thump[0], thump[1], 30, thump[2]), thump[3], 0.0),
    )
    blast = drive(blast, push)
    echoes = [(blast, 1.0, 0.0)]
    for k, delay in enumerate((0.041, 0.097, 0.163, 0.251)):
        echoes.append((lowpass(blast, 2600 - 450 * k), tail * 0.62 ** k, delay))
    return mix(*echoes)


def click(freq, length, decay, seed):
    """A metal-on-metal tick: a few damped partials and a burst of grit."""
    partials = [sum(math.sin(2 * math.pi * freq * m * t) / m for m in (1.0, 2.76, 5.4)) * math.exp(-t * decay)
                for t in samples(length)]
    return mix((partials, 0.7, 0.0), (shaped(highpass(noise(length, seed), 3000), 0.0002, decay * 2.5), 0.6, 0.0))


def ring(freqs, length, decay):
    return [
        sum(math.sin(2 * math.pi * f * t) * math.exp(-t * decay * (1 + 0.6 * k)) / (k + 1)
            for k, f in enumerate(freqs))
        for t in samples(length)
    ]


def swish():
    hiss = highpass(noise(0.35, 12), 1800)
    return [x * math.sin(math.pi * i / len(hiss)) * math.exp(-(i / RATE) * 6) for i, x in enumerate(hiss)]


def buzzer():
    return [(1.0 if math.sin(2 * math.pi * 1100 * t) > 0 else -1.0) * 0.6 for t in samples(0.3)]


def ambience():
    """Ventilation: rumble, airflow and a mains hum, made to loop."""
    length, fade = 6.0, 0.5
    raw = mix(
        (lowpass(lowpass(noise(length + fade, 20), 180), 180), 9.0, 0.0),
        (highpass(lowpass(noise(length + fade, 21), 1400), 500), 0.12, 0.0),
        ([math.sin(2 * math.pi * 100 * t) for t in samples(length + fade)], 0.05, 0.0),
    )
    n, f = int(length * RATE), int(fade * RATE)
    # cross-fade the extra tail into the start so the seam is silent
    return [raw[i] * (i / f) + raw[n + i] * (1 - i / f) if i < f else raw[i] for i in range(n)]


if __name__ == "__main__":
    write("pistol_shot.wav", gun(1, 0.45, 1.1, 2600, 22, (190, 60, 28, 1.1), 0.34, 2.6))
    write("rifle_shot.wav", gun(30, 0.55, 1.5, 3400, 17, (160, 50, 20, 1.2), 0.42, 3.0))
    write("shotgun_shot.wav", gun(40, 0.8, 0.8, 1500, 9, (120, 38, 11, 1.7), 0.45, 3.2))
    write("heavy_shot.wav", gun(6, 1.0, 1.6, 2000, 7.5, (130, 34, 9, 1.8), 0.55, 3.5))
    write("suppressed_shot.wav", mix(
        (shaped(lowpass(noise(0.22, 5), 1100), 0.002, 30), 2.0, 0.0),
        (sweep(0.15, 170, 90, 30, 45), 0.5, 0.0),
        (click(1900, 0.05, 130, 6), 0.35, 0.012)), 0.7)
    write("dry_fire.wav", click(2100, 0.06, 130, 2), 0.6)
    write("mag_in.wav", mix((click(620, 0.1, 60, 3), 0.8, 0.0), (click(1250, 0.09, 75, 4), 1.0, 0.075),
                            (lowpass(noise(0.07, 13), 900), 0.25, 0.0)))
    write("rack.wav", mix((shaped(highpass(noise(0.07, 7), 1200), 0.01, 30), 0.5, 0.0), (click(800, 0.08, 70, 7), 0.8, 0.055),
                          (shaped(highpass(noise(0.05, 8), 1500), 0.008, 40), 0.45, 0.12), (click(1150, 0.11, 55, 8), 1.0, 0.16)))
    write("steel_ding.wav", mix((ring([1180, 1973, 2870, 4310, 5590], 1.4, 3.6), 1.0, 0.0),
                                (shaped(highpass(noise(0.02, 14), 3000), 0.0002, 250), 0.8, 0.0)), 0.9)
    write("casing.wav", mix((ring([3900, 5650, 8100], 0.14, 34), 1.0, 0.0), (ring([4150, 6020], 0.12, 40), 0.55, 0.11),
                            (ring([4000, 5800], 0.08, 55), 0.3, 0.17)), 0.5)
    write("impact_wall.wav", mix((shaped(lowpass(noise(0.18, 15), 1900), 0.0005, 32), 1.6, 0.0),
                                 (sweep(0.1, 260, 90, 40, 45), 0.8, 0.0),
                                 (shaped(highpass(noise(0.25, 16), 2500), 0.02, 16), 0.18, 0.03)), 0.8)
    write("impact_paper.wav", mix((shaped(highpass(noise(0.08, 17), 900), 0.0003, 75), 1.0, 0.0),
                                  (sweep(0.07, 320, 140, 50, 60), 0.5, 0.0)), 0.7)
    write("ui_click.wav", click(1500, 0.04, 140, 18), 0.45)
    write("ambience.wav", ambience(), 0.5)
    write("buzzer.wav", buzzer())
    write("dart_thunk.wav", click(260, 0.09, 55, 9))
    write("ball_bounce.wav", mix((sweep(0.16, 210, 95, 35, 28), 1.0, 0.0),
                                 (shaped(lowpass(noise(0.05, 10), 1500), 0.0005, 90), 0.7, 0.0)))
    write("swish.wav", swish())
    write("bumper.wav", ring([880, 1320, 2640], 0.25, 18))
    write("flipper.wav", click(420, 0.05, 110, 11))
    print("wrote", OUT)

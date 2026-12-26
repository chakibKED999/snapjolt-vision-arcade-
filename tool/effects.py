"""Generate short, original non-musical UI effects with synthetic transients."""

import math
import random
import struct
import wave
from pathlib import Path

RATE = 44100
OUT = Path(__file__).resolve().parents[1] / "assets" / "sounds"
RANDOM = random.Random(23)


def chirp(t, duration, low, high):
    if not 0 <= t < duration:
        return 0
    x = t / duration
    volume = (1 - x) ** 2 * min(1, t / 0.003)
    return volume * math.sin(2 * math.pi * (low * t + 0.5 * (high - low) * t * x))


def noise(t, duration):
    return 0 if not 0 <= t < duration else (1 - t / duration) ** 2 * RANDOM.uniform(-1, 1)


def sound(name, duration, shape):
    with wave.open(str(OUT / (name + ".wav")), "wb") as data:
        data.setparams((1, 2, RATE, 0, "NONE", "not compressed"))
        for i in range(round(duration * RATE)):
            level = math.tanh(shape(i / RATE)) * 0.8
            data.writeframesraw(struct.pack("<h", round(level * 32767)))


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    sound(
        "win",
        0.34,
        lambda t: (
            chirp(t, 0.15, 530, 1570)
            + 0.8 * chirp(t - 0.08, 0.25, 950, 2060)
            + 0.1 * noise(t, 0.04)
        ),
    )
    sound(
        "miss",
        0.31,
        lambda t: chirp(t, 0.3, 245, 66) + 0.3 * chirp(t, 0.22, 270, 70) + 0.08 * noise(t, 0.12),
    )
    sound("draw", 0.16, lambda t: chirp(t, 0.15, 520, 410) + 0.23 * chirp(t, 0.12, 1200, 580))
    sound("tick", 0.08, lambda t: chirp(t, 0.07, 1280, 600) + 0.1 * noise(t, 0.02))
    sound(
        "finish",
        0.58,
        lambda t: (
            0.6 * chirp(t, 0.37, 295, 1940)
            + 0.16 * noise(t - 0.08, 0.44)
            + sum(
                0.28 * chirp(t - d, 0.12, f, f + 1200)
                for d, f in [
                    (0.14, 950),
                    (0.17, 1350),
                    (0.21, 1910),
                    (0.30, 1310),
                    (0.36, 2300),
                    (0.45, 1600),
                ]
            )
        ),
    )

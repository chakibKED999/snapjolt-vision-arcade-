"""Generate short, original non-musical UI effects with synthetic transients."""
import math
from pathlib import Path
import random
import struct
import wave

RATE = 44100
OUT = Path(__file__).resolve().parents[1] / "assets" / "sounds"
RANDOM = random.Random(23)


def chirp(t, duration, low, high):
    if not 0 <= t < duration:
        return 0
    x = t/duration
    volume = (1-x)**2 * min(1,t/.003)
    return volume * math.sin(2 * math.pi * (low*t + .5*(high-low)*t*x))


def noise(t, duration):
    return 0 if not 0 <= t < duration else (1-t/duration)**2 * RANDOM.uniform(-1, 1)


def sound(name, duration, shape):
    with wave.open(str(OUT / (name + ".wav")), "wb") as data:
        data.setparams((1,2,RATE,0,"NONE","not compressed"))
        for i in range(round(duration*RATE)):
            level = math.tanh(shape(i / RATE)) * .8
            data.writeframesraw(struct.pack("<h",round(level*32767)))


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    sound("win", .34, lambda t: chirp(t,.15,530,1570) +
          .8*chirp(t-.08,.25,950,2060)+.1*noise(t,.04))
    sound("miss", .31, lambda t: chirp(t,.3,245,66)+.3*chirp(t,.22,270,70)+.08*noise(t,.12))
    sound("draw",.16,lambda t: chirp(t,.15,520,410)+.23*chirp(t,.12,1200,580))
    sound("tick",.08,lambda t: chirp(t,.07,1280,600)+.1*noise(t,.02))
    sound("finish",.58, lambda t: .6*chirp(t,.37,295,1940)+.16*noise(t-.08,.44)
          +sum(.28*chirp(t-d,.12,f,f+1200) for d,f in
               [(.14,950),(.17,1350),(.21,1910),(.30,1310),(.36,2300),(.45,1600)]))

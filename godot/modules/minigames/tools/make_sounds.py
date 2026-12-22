"""미니게임 소리를 계산으로 만든다. 녹음이나 남의 소리를 쓰지 않는다. 표준 라이브러리만 쓴다.
    python modules/minigames/tools/make_sounds.py
"""
import math
import random
import struct
import wave
from pathlib import Path

RATE = 32000
OUT = Path(__file__).resolve().parent.parent / 'assets' / 'sounds'


def tone(seconds, parts, attack=0.002):
    """parts: [(진동수, 크기, 반으로 줄어드는 시간)]"""
    n = int(RATE * seconds)
    out = [0.0] * n
    for hz, loud, half in parts:
        for i in range(n):
            t = i / RATE
            out[i] += loud * math.sin(2 * math.pi * hz * t) * 0.5 ** (t / half) * min(1.0, t / attack)
    return out


def hiss(seconds, low, high, shape, seed=1):
    """low~high 사이만 남긴 잡음. shape(t)는 0~1의 크기"""
    rng = random.Random(seed)
    n = int(RATE * seconds)
    a, b = math.exp(-2 * math.pi * high / RATE), math.exp(-2 * math.pi * low / RATE)
    x = y = 0.0
    out = []
    for i in range(n):
        w = rng.uniform(-1, 1)
        x = a * x + (1 - a) * w
        y = b * y + (1 - b) * w
        out.append((x - y) * shape(i / RATE))
    return out


def mix(*tracks):
    out = [0.0] * max(int(at * RATE) + len(t) for at, t in tracks)
    for at, track in tracks:
        start = int(at * RATE)
        for i, v in enumerate(track):
            out[start + i] += v
    return out


def save(name, samples, peak):
    top = max(abs(v) for v in samples) or 1.0
    fade = int(RATE * 0.012)
    data = bytearray()
    for i, v in enumerate(samples):
        v = v / top * peak * min(1.0, (len(samples) - i) / fade)
        data += struct.pack('<h', int(max(-1.0, min(1.0, v)) * 32767))
    OUT.mkdir(parents=True, exist_ok=True)
    with wave.open(str(OUT / f'{name}.wav'), 'wb') as f:
        f.setnchannels(1)
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes(bytes(data))
    print(f'{name}.wav {len(samples) / RATE:.2f}s')


def decay(half):
    return lambda t: 0.5 ** (t / half)


# 얇은 금속 캔이 맞닿는 소리: 맞아떨어지지 않는 여러 진동수와 짧은 잡음
can = [(912, 1.0, .040), (1734, .7, .032), (2489, .55, .022), (3817, .35, .014), (5230, .2, .008), (410, .5, .030)]
save('clink', mix((0, tone(.32, can)), (0, hiss(.03, 1500, 7000, decay(.006)))), .62)
save('fall', mix(*[(at, [v * k for v in tone(.4, [(hz * p, loud, half * 1.3) for hz, loud, half in can])]) for at, k, p in ((0, 1, .92), (.11, .7, 1.06), (.2, .5, .98), (.27, .35, 1.12), (.33, .22, 1.04))]), .6)
save('tick', mix((0, tone(.06, [(1480, .8, .008), (2960, .25, .005)])), (0, hiss(.012, 2000, 8000, decay(.003)))), .35)
save('paper', hiss(.17, 1400, 6500, lambda t: math.sin(math.pi * min(1, t / .17)) ** 1.6 * (.6 + .4 * math.sin(t * 210) ** 2), 3), .4)
save('pencil', hiss(.085, 2200, 7500, lambda t: math.sin(math.pi * min(1, t / .085)) ** 1.2, 5), .22)
save('curtain', mix((0, hiss(.62, 500, 3800, lambda t: math.sin(math.pi * min(1, t / .62)) ** 1.3, 7)), *[(.07 * i, tone(.05, [(2600 + 90 * i, .10, .008)])) for i in range(8)]), .4)
# 맞았을 때: 부드러운 두 음(솔, 도). 아니었을 때: 낮고 짧은 한 음. 놀라게 하지 않는다
save('good', mix((0, tone(.5, [(783.99, 1, .10), (1567.98, .22, .05), (2351.97, .08, .03)], .006)), (.11, tone(.75, [(1046.5, 1, .16), (2093, .2, .07), (3139.5, .07, .04)], .006))), .42)
save('soft', tone(.24, [(329.63, 1, .05), (494.44, .35, .035)], .008), .34)

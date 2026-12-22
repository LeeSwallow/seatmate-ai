"""입 모양 시험용 소리. 사람 목소리가 아니라 톱니파를 포먼트로 거른 모음이다(아, 이, 쉼). python -I make_vowels.py 나갈.wav"""
import math, random, struct, sys, wave
RATE = 24000
random.seed(3)
def reson(x, f, bw):
    r = math.exp(-math.pi * bw / RATE); a = 2 * r * math.cos(2 * math.pi * f / RATE); b = -r * r; g = 1 - a - b
    y1 = y2 = 0.0; out = []
    for v in x:
        y = g * v + a * y1 + b * y2; y2 = y1; y1 = y; out.append(y)
    return out
VOWEL = {"a": [(850, 90, 1.0), (1300, 110, 0.6), (2800, 160, 0.12)], "i": [(300, 60, 0.5), (2500, 130, 1.0), (3200, 170, 0.8)]}
sound = []
for v, length in [("a", .35), ("", .12), ("a", .25), ("i", .35), ("", .5), ("i", .4), ("a", .45), ("", .3), ("a", .12), ("", .08), ("a", .12), ("", .08), ("a", .12), ("", .4)]:
    n = int(length * RATE)
    if not v:
        sound += [0.0] * n; continue
    phase, src = 0.0, []
    for k in range(n):
        phase += 230 * (1 + 0.03 * math.sin(k / RATE * 34)) / RATE
        src.append((phase % 1.0) * 2 - 1 + random.uniform(-.05, .05))
    parts = [[g * y for y in reson(src, f, bw)] for f, bw, g in VOWEL[v]]
    mix = [sum(c) for c in zip(*parts)]
    top = max(map(abs, mix))
    sound += [m / top * 0.6 * min(1, k / 480, (n - k) / 900) for k, m in enumerate(mix)]
with wave.open(sys.argv[1], "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
    w.writeframes(b"".join(struct.pack("<h", int(max(-1, min(1, s)) * 32767)) for s in sound))
print(len(sound) / RATE)

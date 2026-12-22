"""바닥, 벽, 천장의 이어 붙는 그림. 이음매가 없도록 끝과 끝이 맞는 잡음만 쓴다.

uv run --with pillow --with numpy python tiles.py
"""
import os

import numpy as np
from PIL import Image

OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../../assets/campus/textures'))
rng = np.random.default_rng(7)


def noise(size, cx, cy, octaves=3, fall=0.5):
    """끝이 이어지는 부드러운 잡음. 0~1"""
    out, weight, total = np.zeros((size, size), np.float32), 1.0, 0.0
    for _ in range(octaves):
        grid = rng.random((cy, cx)).astype(np.float32)
        y, x = np.mgrid[0:size, 0:size].astype(np.float32)
        x, y = x / size * cx, y / size * cy
        i, j = x.astype(int), y.astype(int)
        u, v = x - i, y - j
        u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
        a, b, c, d = grid[j % cy, i % cx], grid[j % cy, (i + 1) % cx], grid[(j + 1) % cy, i % cx], grid[(j + 1) % cy, (i + 1) % cx]
        out += ((a * (1 - u) + b * u) * (1 - v) + (c * (1 - u) + d * u) * v) * weight
        total += weight
        weight *= fall
        cx, cy = min(cx * 2, size), min(cy * 2, size)
    return out / total


def rgb(text):
    return np.array([int(text[i:i + 2], 16) for i in (1, 3, 5)], np.float32) / 255


def normal(height, strength):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    n = np.dstack([-dx, dy, np.ones_like(dx)])  # 그림은 위에서 아래로 쌓이므로 초록은 뒤집힌다(OpenGL)
    return n / np.linalg.norm(n, axis=2, keepdims=True) * 0.5 + 0.5


def save(name, albedo, height, strength, ao, rough):
    for kind, data in (('albedo', albedo), ('normal', normal(height, strength)), ('orm', np.dstack([ao, rough, np.zeros_like(ao)]))):
        Image.fromarray((np.clip(data, 0, 1) * 255 + 0.5).astype(np.uint8)).save(f'{OUT}/campus_{name}_{kind}.png')


def floor(size=1024):
    """타일 카펫. 2m에 네 장, 한 장이 50cm이고 결 방향이 번갈아 돈다"""
    albedo = np.zeros((size, size, 3), np.float32)
    height = np.zeros((size, size), np.float32)
    t = size // 4
    along, across = noise(size, 256, 18, 2), noise(size, 18, 256, 2)
    fine = noise(size, 256, 256, 2)
    wash = noise(size, 5, 6, 3)
    accents = {(0, 2): '#6f979b', (2, 1): '#6f979b', (3, 3): '#b9b4a8'}
    for j in range(4):
        for i in range(4):
            part = np.s_[j * t:(j + 1) * t, i * t:(i + 1) * t]
            color = rgb(accents.get((i, j), '#a5a7ae')) * (1 + rng.uniform(-0.035, 0.035))
            grain = (along if (i + j) % 2 else across)[part]
            albedo[part] = color * (1 + (grain - 0.5) * 0.20 + (fine[part] - 0.5) * 0.10)[..., None]
            height[part] = grain * 0.6 + fine[part] * 0.4
    albedo *= (1 + (wash - 0.5) * 0.10)[..., None]
    edge = np.minimum(np.arange(size) % t, t - 1 - np.arange(size) % t).astype(np.float32)
    groove = np.clip(np.minimum(edge[None, :], edge[:, None]) / 2.5, 0, 1)
    albedo *= (0.86 + 0.14 * groove)[..., None]
    height = height * 0.5 + groove * 1.2
    save('floor', albedo, height, 0.9, 0.8 + 0.2 * groove, np.full((size, size), 0.93, np.float32) + (fine - 0.5) * 0.06)


def wall(size=1024):
    """넓은 붓으로 두 번 칠한 흰 벽. 3m"""
    wash, dry, peel = noise(size, 4, 3, 3), noise(size, 9, 22, 3), noise(size, 128, 128, 2)
    albedo = rgb('#f0eeea') * (1 + (wash - 0.5) * 0.050 + (dry - 0.5) * 0.028)[..., None]
    albedo *= 1 + (wash - 0.5)[..., None] * np.array([0.012, 0.0, -0.016], np.float32)
    save('wall', albedo, peel, 0.45, np.ones((size, size), np.float32), 0.86 + (wash - 0.5) * 0.10)


def ceiling(size=1024):
    """구멍이 숭숭 난 흡음 천장판. 2.4m에 네 장, 한 장이 60cm"""
    t = size // 4
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    marks = np.zeros((size, size), np.float32)
    for _ in range(5200):  # 벌레 먹은 듯한 짧은 홈
        cx, cy, a, n = rng.integers(0, size), rng.integers(0, size), rng.uniform(0, 6.28), rng.integers(1, 7)
        for k in range(n):
            a += rng.uniform(-0.5, 0.5)
            cx, cy = cx + np.cos(a) * 1.2, cy + np.sin(a) * 1.2
            marks[int(cy) % size, int(cx) % size] = 1
    edge_x, edge_y = np.minimum(x % t, t - 1 - x % t), np.minimum(y % t, t - 1 - y % t)
    edge = np.minimum(edge_x, edge_y)
    bar = (edge < 5).astype(np.float32)
    marks *= 1 - bar
    wash = noise(size, 5, 5, 3)
    tone = np.kron(rng.uniform(-0.012, 0.012, (4, 4)).astype(np.float32), np.ones((t, t), np.float32))
    albedo = rgb('#f3f1ec') * (1 + (wash - 0.5) * 0.03 + tone - marks * 0.16 + bar * 0.02)[..., None]
    seam = ((edge >= 5) & (edge < 7)).astype(np.float32)
    albedo *= (1 - seam * 0.13)[..., None]
    save('ceiling', albedo, bar * 1.6 - marks * 0.8 - seam * 0.6, 0.8, 1 - marks * 0.35 - seam * 0.3, np.full((size, size), 0.92, np.float32))


if __name__ == '__main__':
    floor()
    wall()
    ceiling()
    print('이어 붙는 그림 저장:', OUT)

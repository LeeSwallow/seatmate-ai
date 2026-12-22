"""창밖의 캠퍼스. 2층 세미나실에서 내다보는 언덕 위 광장, 시계탑 본관, 도서관, 강의동.

blender.exe --background --factory-startup --python outside.py -- [--fast]

1. 건물 한 칸씩을 촘촘하게 만들어 그림 한 장(campus_outside)에 굽는다.
2. 그 그림을 입힌 낮은 폴리곤 건물과 땅을 한 덩어리로 만든다.
3. 빛을 세 갈래로 굽는다(campus_outside_light): R 해, G 하늘, B 밤의 등불. 색은 게임에서 시각에 맞춰 입힌다.
4. 나무, 사람, 가로등은 하나만 만들어 여러 번 놓는다(outside.json).
"""
import json
import math
import os
import random
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.dirname(HERE)]
sys.dont_write_bytecode = True

import bmesh  # noqa: E402
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Euler, Matrix, Vector  # noqa: E402

import kit  # noqa: E402
from kit import Look, Prop  # noqa: E402
from kit.bake import bake_set, pixels, save_png  # noqa: E402
from kit.shapes import UP, tube  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, '../../../assets/campus')).replace('\\', '/')
ART = os.path.join(HERE, 'art').replace('\\', '/')
FAST = '--fast' in sys.argv
PI = math.pi

BRICK = Look('#bd7a62', rough=0.9, kind='brick', color2='#d8c0ac', scale=0.40, paint=0.03, grad=0.0, edge=0.0)
BRICK_DARK = Look('#a96650', rough=0.9, kind='brick', color2='#c9ad99', scale=0.40, paint=0.03, grad=0.0, edge=0.0)
STONE = Look('#eadfce', rough=0.85, paint=0.04, grad=0.0, edge=0.10)
FRAME = Look('#f3ece0', rough=0.7, paint=0.02, grad=0.0, edge=0.10)
FRAME_DARK = Look('#5b6472', rough=0.6, paint=0.02, grad=0.0, edge=0.10)
PANE = Look('#86a9c4', rough=0.2, paint=0.10, grad=0.25, edge=0.0, emit=0.85)
PANE_DEEP = Look('#6d8fae', rough=0.2, paint=0.10, grad=0.25, edge=0.0, emit=0.6)
CURTAIN = Look('#f2e8d8', rough=0.9, paint=0.05, grad=0.1, edge=0.0, emit=1.0)
PANEL = Look('#e6e4de', rough=0.8, paint=0.04, grad=0.0, edge=0.06)
DOOR = Look('#7a5a48', rough=0.7, paint=0.05, grad=0.0, edge=0.10)

# 그림 한 장을 4×4칸으로 나눈다. 칸 이름: (열, 행, 너비 칸 수), 실제 크기
CELLS = {
    'lecture': (0, 0, 1, 4, 4), 'lecture_ground': (1, 0, 1, 4, 4), 'library': (2, 0, 1, 4, 4), 'hall': (3, 0, 1, 4, 4),
    'modern': (0, 1, 1, 4, 4), 'shaft': (1, 1, 1, 4, 4), 'clock': (2, 1, 1, 4, 4), 'brick': (3, 1, 1, 4, 4),
    'entrance': (0, 2, 2, 8, 4), 'paving': (2, 2, 1, 4, 4), 'roof': (3, 2, 1, 4, 4),
    'lawn': (0, 3, 1, 4, 4), 'stone': (1, 3, 1, 4, 4), 'words': (2, 3, 1, 4, 4), 'far': (3, 3, 1, 4, 4),
}
PAD = 3 / 2048


def rect(name):
    c, r, n, _, _ = CELLS[name]
    return c / 4 + PAD, 1 - (r + 1) / 4 + PAD, (c + n) / 4 - PAD, 1 - r / 4 - PAD


# ---------- 1. 건물 한 칸 ----------
class Module(Prop):
    """한 칸. 촘촘한 모델은 그대로 만들고, 가벼운 쪽은 네모 한 장이다. 그림의 자리는 정해져 있다"""

    def __init__(self, cell, base=BRICK):
        super().__init__('m_' + cell, extrude=0.6, lod1=0)
        self.cell = cell
        _, _, _, w, h = CELLS[cell]
        self.w, self.h = w, h
        if base:
            self.box(w, h, 0.10, base, (0, 0, -0.05), bevel=0, low=False)

    def _low(self):
        me = bpy.data.meshes.new(self.name)
        w, h = self.w / 2, self.h / 2
        me.from_pydata([(-w, 0, -h), (w, 0, -h), (w, 0, h), (-w, 0, h)], [], [(0, 1, 2, 3)])
        u0, v0, u1, v1 = rect(self.cell)
        layer = me.uv_layers.new(name='uv')
        for i, uv in enumerate(((u0, v0), (u1, v0), (u1, v1), (u0, v1))):
            layer.data[i].uv = uv
        self.low = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(self.low)

    def explode(self, on):
        pass

    def window(self, x, y, w, h, pane=PANE, frame=FRAME, bars=(1, 2), lintel=True, curtain=0.0, deep=0.16):
        """벽에 뚫린 창 하나. 파인 깊이는 어두운 테로, 유리는 안쪽 면으로 흉내 낸다"""
        self.box(w + 0.16, h + 0.16, 0.02, Look('#6b5a58', paint=0, grad=0, edge=0), (x, y, 0.004), bevel=0, low=False)
        self.box(w, h, 0.02, pane, (x, y, 0.012), bevel=0, low=False)
        if curtain:
            self.box(w * curtain, h * 0.94, 0.02, CURTAIN, (x - w * (1 - curtain) / 2, y, 0.020), bevel=0, low=False)
        for side in (1, -1):
            self.box(0.09, h + 0.18, deep, frame, (x + side * (w / 2 + 0.045), y, deep / 2), bevel=0.01, low=False)
            self.box(w + 0.18, 0.09, deep, frame, (x, y + side * (h / 2 + 0.045), deep / 2), bevel=0.01, low=False)
        for i in range(1, bars[0] + 1):
            self.box(0.055, h, 0.09, frame, (x - w / 2 + w * i / (bars[0] + 1), y, 0.05), bevel=0.008, low=False)
        for i in range(1, bars[1]):
            self.box(w, 0.055, 0.09, frame, (x, y - h / 2 + h * i / bars[1], 0.05), bevel=0.008, low=False)
        if lintel:
            self.box(w + 0.5, 0.17, 0.26, STONE, (x, y - h / 2 - 0.17, 0.10), bevel=0.02, low=False)
            self.box(w + 0.34, 0.20, 0.20, STONE, (x, y + h / 2 + 0.19, 0.08), bevel=0.02, low=False)
        return self

    def arch(self, x, y, w, h, pane=PANE, door=False):
        """위가 둥근 창이나 문"""
        n = 14
        top = [(math.cos(a) * w / 2, h / 2 - w / 2 + math.sin(a) * w / 2) for a in [i / n * PI for i in range(n + 1)]]
        shape = [(-w / 2, -h / 2), (w / 2, -h / 2)] + top
        grow = lambda k: [(px * (1 + k * 2 / w), py + (k if py > 0 else -k * 0.4) * (0.7 if py > 0 else 1)) for px, py in shape]
        self.prism(grow(0.24), 0.24, STONE, (x, y, 0.06), bevel=0.015, low=False)
        self.prism(grow(0.05), 0.04, Look('#6b5a58', paint=0, grad=0, edge=0), (x, y, 0.166), bevel=0, low=False)
        self.prism(shape, 0.04, pane, (x, y, 0.172), bevel=0, low=False)
        self.box(0.06, h - 0.04, 0.05, FRAME, (x, y, 0.205), bevel=0.008, low=False)
        for t in ((0.10,) if door else (-0.25, 0.15)):
            self.box(w - 0.04, 0.06, 0.05, FRAME, (x, y + h * t, 0.205), bevel=0.008, low=False)
        if door:
            for s in (1, -1):
                self.box(w / 2 - 0.08, h * 0.56, 0.05, DOOR, (x + s * w / 4, y - h * 0.20, 0.21), bevel=0.01, low=False)
                self.box(w / 2 - 0.42, h * 0.30, 0.03, PANE, (x + s * w / 4, y - h * 0.12, 0.23), bevel=0.0, low=False)
        return self


def modules():
    out = []
    # 강의동: 벽돌에 두 짝 창, 층마다 돌띠
    m = Module('lecture')
    m.window(-0.98, 0.10, 1.25, 2.20, curtain=0.32).window(0.98, 0.10, 1.25, 2.20)
    m.box(4, 0.20, 0.30, STONE, (0, -1.90, 0.10), bevel=0.02, low=False)
    out.append(m)
    m = Module('lecture_ground')
    m.arch(0, -0.10, 2.30, 3.10)
    m.box(4, 0.50, 0.20, STONE, (0, -1.75, 0.06), bevel=0.02, low=False)
    for s in (1, -1):
        m.box(0.44, 4, 0.22, BRICK_DARK, (s * 1.78, 0, 0.10), bevel=0.01, low=False)
    out.append(m)
    # 도서관: 넓은 유리 뒤로 책장이 보인다
    m = Module('library', Look('#7f95a4', paint=0.04, grad=0.15, edge=0, emit=0.25))
    colors = ['#c96f58', '#f3ead8', '#3f7477', '#e0b252', '#5a6b92', '#8fae8b', '#efe6e0', '#9a5a50']
    r = random.Random(8)
    for j in range(3):
        y = -1.55 + j * 0.86
        m.box(3.7, 0.07, 0.10, Look('#c9a67c', edge=0, emit=0.7), (0, y - 0.05, 0.02), bevel=0, low=False)
        x = -1.82
        while x < 1.75:
            w, h = r.uniform(0.07, 0.16), r.uniform(0.44, 0.66)
            if r.random() > 0.10:
                m.box(w, h, 0.08, Look(r.choice(colors), paint=0, grad=0, edge=0, emit=0.62), (x + w / 2, y + h / 2, 0.03), bevel=0, low=False)
            x += w + 0.012
    m.box(4, 0.75, 0.10, Look('#dfe9ee', paint=0.05, grad=0.2, edge=0, emit=1.0), (0, 1.48, 0.03), bevel=0, low=False)
    for x in (-2, -0.667, 0.667, 2):
        m.box(0.13, 4, 0.34, FRAME_DARK, (x, 0, 0.17), bevel=0.015, low=False)
    for y in (-1.92, 1.06, 1.92):
        m.box(4, 0.16, 0.28, FRAME_DARK if y < 1.5 else STONE, (0, y, 0.15), bevel=0.015, low=False)
    out.append(m)
    # 본관: 높고 둥근 창
    m = Module('hall')
    m.arch(0, 0.05, 1.70, 3.00)
    for s in (1, -1):
        m.box(0.34, 4, 0.26, STONE, (s * 1.83, 0, 0.12), bevel=0.02, low=False)
    m.box(4, 0.22, 0.30, STONE, (0, -1.89, 0.10), bevel=0.02, low=False)
    out.append(m)
    # 새 강의동: 흰 판과 띠 창
    m = Module('modern', PANEL)
    m.window(0, 0.25, 3.9, 1.70, pane=PANE_DEEP, frame=FRAME_DARK, bars=(3, 1), lintel=False, curtain=0.24, deep=0.12)
    for y in (-0.95, -1.35, -1.75, 1.55):
        m.box(4, 0.025, 0.03, Look('#b9b8b2', edge=0, paint=0), (0, y, 0.008), bevel=0, low=False)
    m.box(0.30, 4, 0.20, BRICK, (-1.85, 0, 0.12), bevel=0.0, low=False)
    out.append(m)
    # 시계탑의 몸통과 시계
    m = Module('shaft')
    for x in (-0.62, 0.62):
        m.arch(x, 0.0, 0.62, 2.5)
    for s in (1, -1):
        for k in range(8):
            m.box(0.46 if k % 2 else 0.30, 0.47, 0.18, STONE, (s * (2 - (0.23 if k % 2 else 0.15)), -1.75 + k * 0.5, 0.06), bevel=0.02, low=False)
    out.append(m)
    m = Module('clock')
    m.box(3.55, 3.55, 0.16, STONE, (0, 0, 0.04), bevel=0.04, low=False)
    m.box(3.15, 3.15, 0.10, BRICK, (0, 0, 0.09), bevel=0.0, low=False)
    m.cyl(1.46, 0.20, STONE, (0, 0, 0.08, PI / 2, 0, 0), bevel=0.05, low=False)
    m.cyl(1.28, 0.20, Look('#fffaf0', paint=0, grad=0, edge=0, emit=0.75), (0, 0, 0.10, PI / 2, 0, 0), bevel=0, low=False)
    for i in range(12):
        t, long = i / 12 * math.tau, 0.34 if i % 3 == 0 else 0.20
        far = 1.14 - long / 2
        m.box(0.11 if i % 3 == 0 else 0.07, long, 0.03, Look('#3c4457', paint=0, grad=0, edge=0), (math.sin(t) * far, math.cos(t) * far, 0.31, 0, 0, -t), bevel=0, low=False)
    for s in (1, -1):
        m.box(0.30, 4, 0.20, STONE, (s * 1.86, 0, 0.07), bevel=0.02, low=False)
    out.append(m)
    out.append(Module('brick'))
    # 도서관 입구
    m = Module('entrance', PANEL)
    for i in range(5):
        x = -2.4 + i * 1.2
        m.box(1.14, 2.5, 0.03, Look('#a9c3cf', paint=0.08, grad=0.2, edge=0, emit=1.0), (x, -0.72, 0.03), bevel=0, low=False)
        m.box(0.07, 2.5, 0.14, FRAME_DARK, (x + 0.6, -0.72, 0.07), bevel=0.01, low=False)
        m.box(0.03, 0.5, 0.05, STONE, (x + 0.45, -0.95, 0.07), bevel=0.01, low=False)
    m.box(0.07, 2.5, 0.14, FRAME_DARK, (-3.0, -0.72, 0.07), bevel=0.01, low=False)
    m.box(7.7, 0.24, 0.55, FRAME_DARK, (0, 0.70, 0.27), bevel=0.02, low=False)
    m.quad(5.6, 0.70, Look(kind='image', image=f'{ART}/out_library.png', paint=0, grad=0, edge=0, emit=0.5), (0, 1.28, 0.06), low=False)
    m.box(5.7, 0.80, 0.04, FRAME_DARK, (0, 1.28, 0.02), bevel=0, low=False)
    for s in (1, -1):
        m.box(0.8, 4, 0.30, BRICK, (s * 3.6, 0, 0.12), bevel=0, low=False)
    out.append(m)
    # 바닥 돌, 지붕, 잔디, 돌
    m = Module('paving', Look('#a89f93', paint=0.02, grad=0, edge=0))
    tones = [Look(c, rough=0.9, paint=0.05, grad=0, edge=0.05) for c in ('#d9cfc0', '#d2c6b5', '#dcd4c8', '#cdbfae')]
    for i in range(8):
        for j in range(8):
            m.box(0.485, 0.485, 0.03, tones[(i * 3 + j * 5 + i * j) % 4], (-1.75 + i * 0.5, -1.75 + j * 0.5, 0.012), bevel=0.012, low=False)
    out.append(m)
    m = Module('roof', Look('#4d6f6e', paint=0.04, grad=0, edge=0))
    r = random.Random(2)
    for j in range(10):
        for i in range(-1, 9):
            tone = Look(r.choice(['#5f8482', '#668b87', '#587b7a', '#6d918c']), paint=0.03, grad=0, edge=0.10)
            m.box(0.49, 0.44, 0.05, tone, (-1.75 + i * 0.5 + (j % 2) * 0.25, -1.8 + j * 0.4, 0.02, -0.08, 0, 0), bevel=0.02, low=False)
    out.append(m)
    m = Module('lawn', Look('#8fae72', rough=1, paint=0.10, grad=0, edge=0, kind='speck', color2='#7b9c62', scale=0.05))
    out.append(m)
    out.append(Module('stone', STONE))
    # 글자: 위 1/4은 학교 이름, 아래는 깃발 두 장과 차양
    m = Module('words', PANEL)
    art = lambda f: Look(kind='image', image=f'{ART}/{f}.png', paint=0, grad=0, edge=0)
    m.quad(4, 1, art('out_sign'), (0, 1.5, 0.02), low=False)
    m.quad(1.2, 3, art('out_banner_a'), (-1.4, -0.5, 0.02), low=False)
    m.quad(1.2, 3, art('out_banner_b'), (-0.2, -0.5, 0.02), low=False)
    for i in range(8):
        m.box(0.2, 1.4, 0.02, Look('#d9705a' if i % 2 else '#fbf3e4', paint=0.02, grad=0.1, edge=0), (0.5 + i * 0.2, 0.3, 0.02), bevel=0, low=False)
    m.box(1.6, 1.5, 0.02, Look('#a9805c', kind='wood', color2='#8a6546', scale=0.5, paint=0.05, grad=0, edge=0), (1.2, -1.25, 0.02), bevel=0, low=False)
    out.append(m)
    m = Module('far', Look('#c08c78', rough=1, paint=0.05, grad=0, edge=0))
    for i in range(6):
        for j in range(5):
            m.box(0.36, 0.42, 0.02, Look('#9bb2c4', paint=0.05, grad=0, edge=0, emit=0.8 if (i * 7 + j * 3) % 5 < 2 else 0.0), (-1.67 + i * 0.667, -1.6 + j * 0.8, 0.012), bevel=0, low=False)
    out.append(m)
    return out


# ---------- 2. 땅과 건물 ----------
class City:
    def __init__(self):
        self.bm = bmesh.new()
        self.uv, self.uv2 = self.bm.loops.layers.uv.new('uv'), self.bm.loops.layers.uv.new('uv2')
        self.color = self.bm.loops.layers.float_color.new('Color')
        self.dice = random.Random(41)

    def face(self, corner, u, v, cell, part=(0, 0, 1, 1)):
        corner, u, v = Vector(corner), Vector(u), Vector(v)
        u0, v0, u1, v1 = rect(cell)
        f = self.bm.faces.new([self.bm.verts.new(p) for p in (corner, corner + u, corner + u + v, corner + v)])
        for loop, (a, b) in zip(f.loops, ((part[0], part[1]), (part[2], part[1]), (part[2], part[3]), (part[0], part[3]))):
            loop[self.uv].uv = (u0 + (u1 - u0) * a, v0 + (v1 - v0) * b)
        for loop, p in zip(f.loops, ((0, 0), (u.length, 0), (u.length, v.length), (0, v.length))):
            loop[self.uv2].uv = p
        # 정점색: R 불이 켜지는 차례, G 밤의 밝기. 도서관은 늘 켜져 있고 강의실은 드문드문 켜진다
        when, on = self.dice.random(), self.dice.random()
        glow = 1.0 if cell in ('library', 'entrance') else 0.62 if cell == 'clock' else 0.0 if on > 0.52 else self.dice.uniform(0.45, 1.0)
        for loop in f.loops:
            loop[self.color] = (when, glow, 0, 1)

    def spread(self, corner, u, v, cell):
        """넓은 면을 4m 칸으로 나눠 그림을 되풀이한다"""
        corner, u, v = Vector(corner), Vector(u), Vector(v)
        n, m = max(1, math.ceil(u.length / 4 - 0.01)), max(1, math.ceil(v.length / 4 - 0.01))
        for i in range(n):
            for j in range(m):
                a, b = u.normalized() * 4, v.normalized() * 4
                w, h = min(1, u.length / 4 - i), min(1, v.length / 4 - j)
                self.face(corner + a * i + b * j, a * w, b * h, cell, (0, 0, w, h))

    def block(self, spot, w, h, d, cell, y=0.0, sides='fblrt'):
        """상자. spot은 바닥 가운데의 자리(행렬), 앞은 +z"""
        o = lambda x, yy, z: spot @ Vector((x, yy + y, z))
        way = lambda x, yy, z: spot.to_3x3() @ Vector((x, yy, z))
        if 'f' in sides:
            self.spread(o(-w / 2, 0, d / 2), way(w, 0, 0), way(0, h, 0), cell)
        if 'b' in sides:
            self.spread(o(w / 2, 0, -d / 2), way(-w, 0, 0), way(0, h, 0), cell)
        if 'l' in sides:
            self.spread(o(-w / 2, 0, -d / 2), way(0, 0, d), way(0, h, 0), cell)
        if 'r' in sides:
            self.spread(o(w / 2, 0, d / 2), way(0, 0, -d), way(0, h, 0), cell)
        if 't' in sides:
            self.spread(o(-w / 2, h, d / 2), way(w, 0, 0), way(0, 0, -d), cell)

    def facade(self, spot, bays, floors, depth, pick, y=0.0, tall=4.0):
        """칸을 늘어놓은 건물. pick(층, 칸, 면)이 칸 이름을 정한다"""
        w = bays * 4
        o = lambda x, yy, z: spot @ Vector((x, yy + y, z))
        way = lambda x, yy, z: spot.to_3x3() @ Vector((x, yy, z))
        side = round(depth / 4)
        for f in range(floors):
            i = 0
            while i < bays:
                cell = pick(f, i, 'f')
                n = CELLS[cell][3] // 4
                self.face(o(-w / 2 + i * 4, f * tall, depth / 2), way(4 * n, 0, 0), way(0, tall, 0), cell)
                i += n
            for i in range(side):
                self.face(o(-w / 2, f * tall, -depth / 2 + i * 4), way(0, 0, 4), way(0, tall, 0), pick(f, i, 's'))
                self.face(o(w / 2, f * tall, depth / 2 - i * 4), way(0, 0, -4), way(0, tall, 0), pick(f, i, 's'))

    def roof(self, spot, w, d, y, rise, inset, cell='roof'):
        """네 방향으로 기운 지붕"""
        o = lambda x, yy, z: spot @ Vector((x, yy + y, z))
        a, b, tx, tz = w / 2, d / 2, w / 2 - inset, max(0.0, d / 2 - inset)
        low = [(-a, b), (a, b), (a, -b), (-a, -b)]
        top = [(-tx, tz), (tx, tz), (tx, -tz), (-tx, -tz)]
        u0, v0, u1, v1 = rect(cell)
        for i in range(4):
            j = (i + 1) % 4
            pts = [o(low[i][0], 0, low[i][1]), o(low[j][0], 0, low[j][1]), o(top[j][0], rise, top[j][1]), o(top[i][0], rise, top[i][1])]
            long = (pts[1] - pts[0]).length
            n = max(1, round(long / 6))
            for k in range(n):
                s, t = k / n, (k + 1) / n
                quad = [pts[0].lerp(pts[1], s), pts[0].lerp(pts[1], t), pts[3].lerp(pts[2], t), pts[3].lerp(pts[2], s)]
                if (quad[2] - quad[3]).length < 1e-4:
                    quad.pop()
                f = self.bm.faces.new([self.bm.verts.new(p) for p in quad])
                for loop, uv in zip(f.loops, ((u0, v0), (u1, v0), (u1, v1), (u0, v1))):
                    loop[self.uv].uv = uv
                for loop, p in zip(f.loops, ((s * long, 0), (t * long, 0), (t * long, 6), (s * long, 6))):
                    loop[self.uv2].uv = p
                    loop[self.color] = (0, 0, 0, 1)
        if tz > 0.01:
            self.spread(o(-tx, rise, tz), spot.to_3x3() @ Vector((2 * tx, 0, 0)), spot.to_3x3() @ Vector((0, 0, -2 * tz)), 'stone')


def at(x, y, z, turn=0.0):
    return Matrix.Translation((x, y, z)) @ Euler((0, math.radians(turn), 0)).to_matrix().to_4x4()


LOW, PLAZA = -3.6, -1.0  # 우리 건물 앞 땅과 광장의 높이. 광장이 높아서 창턱 너머로도 사람이 보인다
STEP0, STEP1 = -26.0, -31.2


def city():
    c = City()
    # 우리 건물 앞: 길과 잔디
    c.spread((-72, LOW, -3.0), (144, 0, 0), (0, 0, -7), 'paving')
    c.spread((-72, LOW, -10), (144, 0, 0), (0, 0, STEP0 + 10), 'lawn')
    c.spread((-6, LOW + 0.02, -10), (16, 0, 0), (0, 0, STEP0 + 10), 'paving')
    # 넓은 계단과 양옆의 비탈
    n = 13
    rise, run = (PLAZA - LOW) / n, (STEP0 - STEP1) / n
    for i in range(n):
        z, y = STEP0 - i * run, LOW + i * rise
        c.spread((-14, y, z), (32, 0, 0), (0, rise, 0), 'stone')
        c.spread((-14, y + rise, z), (32, 0, 0), (0, 0, -run), 'paving')
    slope = Vector((0, PLAZA - LOW, STEP1 - STEP0))
    c.spread((-72, LOW, STEP0), (57.2, 0, 0), slope, 'lawn')
    c.spread((18.8, LOW, STEP0), (53.2, 0, 0), slope, 'lawn')
    for x in (-14.4, 18.4):  # 계단 옆 난간벽
        c.block(at(x, LOW, (STEP0 + STEP1) / 2), 0.8, PLAZA - LOW + 0.55, STEP0 - STEP1 + 0.8, 'stone', sides='flrt')
    # 광장: 가운데 큰길과 양옆 잔디, 잔디 사이를 지나는 길
    c.spread((-14, PLAZA, STEP1), (32, 0, 0), (0, 0, -56), 'paving')
    for x, w in ((-72, 58), (18, 54)):
        c.spread((x, PLAZA, STEP1), (w, 0, 0), (0, 0, -7), 'paving')
        c.spread((x, PLAZA + 0.05, STEP1 - 7), (w, 0, 0), (0, 0, -15), 'lawn')
        c.spread((x, PLAZA, STEP1 - 22), (w, 0, 0), (0, 0, -34), 'paving')
    c.spread((-72, PLAZA - 0.02, STEP1 - 56), (144, 0, 0), (0, 0, -40), 'lawn')
    # 학교 이름을 새긴 돌
    spot = at(-7.6, PLAZA, -34.6, 6)
    c.block(spot, 7.4, 0.34, 1.6, 'stone', sides='flrt')
    c.block(spot, 6.8, 1.74, 0.7, 'stone', y=0.30, sides='flrt')
    c.face(spot @ Vector((-3.24, 0.36, 0.36)), spot.to_3x3() @ Vector((6.48, 0, 0)), spot.to_3x3() @ Vector((0, 1.62, 0)), 'words', (0, 0.75, 1, 1))

    # 본관과 시계탑
    hall = at(3, PLAZA, -92)
    c.block(hall, 58, 0.9, 13.4, 'stone', sides='flrt')
    for s in (-1, 1):
        wing = at(3 + s * 15.0, PLAZA + 0.9, -92)
        c.facade(wing, 6, 2, 12, lambda f, i, side: 'lecture_ground' if f == 0 else 'hall')
        c.block(wing, 25.0, 0.55, 13.0, 'stone', y=8, sides='fblr')
        c.roof(wing, 25.6, 13.6, 8.55, 2.8, 5.6)
    tower = at(3, PLAZA + 0.9, -87.5)
    slim = tower @ Matrix.Diagonal((1.2, 1, 1.2, 1))  # 한 변 4.8m. 시계가 동그랗도록 시계 칸의 높이도 같다
    c.facade(slim, 1, 1, 4, lambda f, i, side: 'lecture_ground', tall=4.4)
    c.block(tower, 5.5, 0.5, 5.5, 'stone', y=4.4, sides='flrt')
    c.facade(slim, 1, 1, 4, lambda f, i, side: 'shaft', y=4.9, tall=4.4)
    c.block(tower, 5.2, 0.4, 5.2, 'stone', y=9.3, sides='flrt')
    c.facade(slim, 1, 1, 4, lambda f, i, side: 'clock', y=9.7, tall=4.8)
    c.block(tower, 5.8, 0.55, 5.8, 'stone', y=14.5, sides='fblr')
    c.roof(tower, 6.0, 6.0, 15.05, 4.9, 3.0)
    c.block(tower, 0.14, 1.6, 0.14, 'stone', y=19.6, sides='fblr')

    # 도서관: 유리 벽, 넓은 처마
    library = at(-43, PLAZA, -58, 24)
    c.block(library, 38, 0.8, 18, 'stone', sides='flrt')
    c.block(library, 14, 0.4, 22, 'stone', sides='flrt')
    c.facade(library, 8, 3, 16, lambda f, i, side: 'entrance' if f == 0 and i == 3 and side == 'f' else 'brick' if (i in (0, 7) and side == 'f') or (side == 's' and i in (0, 3)) else 'library', y=0.8)
    c.block(library, 35.5, 0.7, 19.6, 'stone', y=12.8, sides='fblrt')
    c.block(library, 12, 2.4, 8, 'modern', y=13.5, sides='flr')
    c.block(library, 12.8, 0.35, 8.8, 'stone', y=15.9, sides='flrt')

    # 강의동 둘
    right = at(42, PLAZA, -50, -24)
    c.block(right, 33.4, 0.7, 13.4, 'stone', sides='flrt')
    c.facade(right, 8, 3, 12, lambda f, i, side: 'lecture_ground' if f == 0 else 'lecture', y=0.7)
    c.block(right, 32.8, 0.7, 12.8, 'stone', y=12.7, sides='fblrt')
    left = at(-50, LOW, -20, 62)
    c.facade(left, 7, 3, 12, lambda f, i, side: 'modern', y=0)
    c.block(left, 28.8, 0.6, 12.8, 'stone', y=12, sides='fblrt')
    near = at(47, LOW, -17, -64)
    c.facade(near, 6, 3, 12, lambda f, i, side: 'modern', y=0)
    c.block(near, 24.8, 0.6, 12.8, 'stone', y=12, sides='fblrt')

    # 광장의 작은 카페
    cafe = at(20.5, PLAZA, -72, -16)
    c.block(cafe, 9, 3.1, 5, 'library', sides='flr')
    c.block(cafe, 10, 0.4, 6.4, 'stone', y=3.1, sides='flrt')
    c.face(cafe @ Vector((-4.5, 2.35, 4.0)), cafe.to_3x3() @ Vector((9, 0, 0)), cafe.to_3x3() @ Vector((0, 0.9, -1.4)), 'words', (0.60, 0.40, 1.0, 0.75))

    # 먼 건물
    for x, z, w, h, turn in ((-30, -128, 30, 16, 4), (38, -126, 36, 20, -6), (-74, -110, 26, 18, 18), (78, -96, 28, 17, -24), (8, -150, 40, 18, 0)):
        c.block(at(x, PLAZA - 2, z, turn), w, h, 14, 'far', sides='flrt')
    return c


def finish(c, name):
    c.bm.transform(UP)
    me = bpy.data.meshes.new(name)
    c.bm.to_mesh(me)
    c.bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    me.materials.append(bpy.data.materials.new('campus_outside'))
    return o


# ---------- 3. 나무, 사람, 가로등 ----------
def trees_at():
    """나무를 심는 자리: (종류, x, y, z, 크기)"""
    r, out = random.Random(17), []

    def plant(kind, x, y, z, size):
        out.append(dict(kind=kind, at=[round(x, 2), round(y, 2), round(z, 2)], turn=r.randint(0, 359), size=round(size * r.uniform(0.9, 1.12), 3)))
    for i in range(6):  # 큰길 양옆의 은행나무
        z = -39.5 - i * 8.2
        plant('ginkgo', -11.6, PLAZA, z, 1.0)
        plant('ginkgo', 15.6, PLAZA, z, 1.0)
    for x, z in ((-26, -47), (-34, -42), (27, -40), (34, -44), (-22, -72), (-30, -78), (30, -78)):
        plant('zelkova', x, PLAZA, z, 1.0)
    for x, z in ((-19.5, -30), (-27, -29), (-36, -28), (23.5, -29.5), (31, -29), (40, -27)):  # 비탈의 벚나무
        plant('cherry', x, PLAZA - 1.3 if z > -31 else PLAZA, z, 1.0)
    for x, z in ((-14.5, -16.5), (17.5, -15.5), (-30, -15), (30, -13.5), (-23, -21)):  # 창 가까이. 우듬지만 보인다
        plant('evergreen', x, LOW, z, 0.80)
    for x, z in ((-16, -88), (-24, -92), (26, -89), (34, -92), (-64, -46), (-68, -36), (62, -40), (56, -62), (48, -70), (-58, -84), (-46, -92), (52, -88)):
        plant('evergreen', x, PLAZA, z, 1.15)
    return out


def canopy(kind, seed, cards):
    """잎 덩어리. 안쪽은 불투명한 덩어리로 채우고 겉에 잎 그림을 붙인다. 정점색: R 그늘, G 흔들림, B 무늬"""
    shapes = {  # (가운데 x, y, z, 반지름 x, y)
        'ginkgo': [(0, 5.3, 0, 1.9, 1.9), (0.3, 7.3, 0.2, 1.45, 1.6), (-0.2, 9.0, 0, 0.9, 1.2), (-0.8, 4.4, 0.6, 1.3, 1.1), (0.9, 4.5, -0.5, 1.3, 1.1)],
        'zelkova': [(0, 7.0, 0, 2.6, 1.8), (-1.9, 6.1, 0.5, 1.9, 1.5), (1.9, 6.2, -0.4, 1.9, 1.5), (0.2, 6.0, 1.7, 1.8, 1.4), (0.3, 6.1, -1.8, 1.8, 1.4), (0.5, 8.3, 0.2, 1.6, 1.1)],
        'cherry': [(0, 4.2, 0, 2.3, 1.2), (-2.0, 3.7, 0.4, 1.7, 1.0), (2.1, 3.8, -0.2, 1.7, 1.0), (0.2, 3.7, 1.8, 1.6, 0.95), (-0.3, 3.8, -1.8, 1.6, 0.95)],
        'evergreen': [(0, 4.4, 0, 2.7, 2.3), (-1.6, 3.6, 0.8, 1.9, 1.6), (1.7, 3.8, -0.5, 1.9, 1.7), (0.4, 6.0, 0.2, 1.9, 1.5), (0.2, 3.4, 1.7, 1.7, 1.4)],
    }[kind]
    r = random.Random(seed)
    bm = bmesh.new()
    uv, color = bm.loops.layers.uv.new('uv'), bm.loops.layers.float_color.new('Color')
    lo = min(s[1] - s[4] for s in shapes)
    hi = max(s[1] + s[4] for s in shapes)
    normals = {}
    shade = lambda p: max(0.0, min(1.0, (p.y - lo) / (hi - lo)))
    area = [s[3] * s[4] for s in shapes]
    for s, a in zip(shapes, area):
        middle, size = Vector(s[:3]), Vector((s[3], s[4], s[3]))
        ball = bmesh.ops.create_icosphere(bm, subdivisions=1, radius=1)
        for v in ball['verts']:
            d = v.co.normalized()
            v.co = middle + Vector((d.x * size.x, d.y * size.y, d.z * size.z)) * 0.80
            normals[v] = d
        for f in {f for v in ball['verts'] for f in v.link_faces}:
            for loop in f.loops:
                loop[uv].uv = (0.25 + r.uniform(-0.03, 0.03), 0.75)
                loop[color] = (shade(loop.vert.co) * 0.55, 0.0, 0.0, 1)
        for _ in range(int(cards * a / sum(area))):
            d = Vector((r.gauss(0, 1), r.gauss(0.18, 1), r.gauss(0, 1))).normalized()
            p = middle + Vector((d.x * size.x, d.y * size.y, d.z * size.z)) * r.uniform(0.80, 1.02)
            half = r.uniform(0.62, 0.92) * (0.75 if kind == 'ginkgo' else 1.0)
            face = (d + Vector((r.uniform(-0.5, 0.5), r.uniform(-0.3, 0.5), r.uniform(-0.5, 0.5)))).normalized()
            side = face.cross(Vector((0, 1, 0))).normalized()
            up = side.cross(face)
            twist = r.uniform(-0.6, 0.6)
            side, up = side * math.cos(twist) + up * math.sin(twist), up * math.cos(twist) - side * math.sin(twist)
            q = r.randrange(4)
            box = ((q % 2) * 0.5 + 0.01, (q // 2) * 0.5 + 0.01, (q % 2) * 0.5 + 0.49, (q // 2) * 0.5 + 0.49)
            vs = []
            tone = r.random()
            for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                v = bm.verts.new(p + side * a * half + up * b * half)
                normals[v] = (d * 0.75 + (v.co - middle).normalized() * 0.25).normalized()
                vs.append(v)
            f = bm.faces.new(vs)
            for loop, (u, w) in zip(f.loops, ((box[0], box[1]), (box[2], box[1]), (box[2], box[3]), (box[0], box[3]))):
                loop[uv].uv = (u, w)
                loop[color] = (0.35 + 0.65 * shade(loop.vert.co), r.uniform(0.4, 1.0), tone, 1)
    bm.verts.index_update()
    order = [normals[v] for v in bm.verts]
    bm.transform(UP)
    me = bpy.data.meshes.new(f'leaf_{kind}_LOD0')
    bm.to_mesh(me)
    bm.free()
    me.normals_split_custom_set_from_vertices([(UP.to_3x3() @ n) for n in order])
    return _object(me, 'campus_leaf')


def _object(me, material):
    o = bpy.data.objects.new(me.name, me)
    bpy.context.scene.collection.objects.link(o)
    me.materials.append(bpy.data.materials.get(material) or bpy.data.materials.new(material))
    return o


def _paint(bm, faces, color, uv=(0, 0)):
    """사람과 가로등은 그림 없이 정점색으로 칠한다. uv.x: 옷 색을 갈아입히는 곳, uv.y: 다리(왼쪽 1, 오른쪽 -1)"""
    layer = bm.loops.layers.float_color.get('Color') or bm.loops.layers.float_color.new('Color')
    u = bm.loops.layers.uv.get('uv') or bm.loops.layers.uv.new('uv')
    from kit.core import linear
    c = (*linear(color), 1)
    for f in faces:
        for loop in f.loops:
            loop[layer] = c
            loop[u].uv = uv


def _merge(bm, make, spot, color, uv=(0, 0)):
    part = make('low')
    part.transform(spot if isinstance(spot, Matrix) else Matrix.Translation(spot))
    for name in list(part.loops.layers.uv.keys()):
        part.loops.layers.uv.remove(part.loops.layers.uv[name])
    me = bpy.data.meshes.new('t')
    part.to_mesh(me)
    part.free()
    before = set(bm.faces)
    bm.from_mesh(me)
    bpy.data.meshes.remove(me)
    _paint(bm, [f for f in bm.faces if f not in before], color, uv)


def stick(bm, points, thick, sides, color):
    """끝으로 갈수록 가는 막대. 마디마다 같은 점을 나눠 쓴다"""
    rings = []
    for i, p in enumerate(points):
        way = (points[min(i + 1, len(points) - 1)] - points[max(i - 1, 0)]).normalized()
        side = way.cross(Vector((0.3, 0.1, 1))).normalized()
        up = side.cross(way)
        size = thick * (1 - 0.5 * i / (len(points) - 1))
        rings.append([bm.verts.new(p + (side * math.cos(k / sides * math.tau) + up * math.sin(k / sides * math.tau)) * size) for k in range(sides)])
    faces = [bm.faces.new((a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k])) for a, b in zip(rings, rings[1:]) for k in range(sides)]
    _paint(bm, faces, color)


def trunk(kind, seed):
    """줄기와 가지. 겨울에는 이것만 남으므로 잔가지까지 만든다"""
    r = random.Random(seed)
    bm = bmesh.new()
    bark = {'ginkgo': '#8d7f72', 'zelkova': '#8a7668', 'cherry': '#7a5f58', 'evergreen': '#75655a'}[kind]
    tall = {'ginkgo': 4.2, 'zelkova': 3.0, 'cherry': 1.7, 'evergreen': 2.2}[kind]
    spread = {'ginkgo': 0.42, 'zelkova': 0.52, 'cherry': 0.85, 'evergreen': 0.60}[kind]
    _merge(bm, tube([(0, -0.3, 0), (0.04, tall * 0.5, 0.03), (0, tall, 0)], 0.17 if kind != 'cherry' else 0.19, sides=6, bend=0.3, steps=2), (0, 0, 0), bark)

    last = 1 if kind == 'evergreen' else 3  # 늘푸른나무는 가지가 잎에 가린다

    def branch(p, way, length, thick, deep):
        q = p + way * length
        bow = p.lerp(q, 0.5) + Vector((r.uniform(-1, 1), r.uniform(0, 1), r.uniform(-1, 1))) * length * 0.08
        stick(bm, [p, bow, q] if deep < 2 else [p, q], thick, 4 if deep == 0 else 3, bark)
        if deep >= last:
            return
        for k in range(3 if deep < 2 else 2):
            a = r.uniform(0, math.tau)
            turn = Vector((math.cos(a), r.uniform(-0.1, 0.5), math.sin(a))) * spread
            branch(q if k else p.lerp(q, 0.7), (way + turn).normalized(), length * r.uniform(0.60, 0.78), thick * 0.58, deep + 1)
    top = Vector((0, tall, 0))
    for k in range(4):
        a = k / 4 * math.tau + r.uniform(-0.4, 0.4)
        lift = {'ginkgo': 1.7, 'zelkova': 1.25, 'cherry': 0.55, 'evergreen': 1.0}[kind]
        branch(top - Vector((0, 0.25 * k * (tall / 4), 0)), Vector((math.cos(a), lift, math.sin(a))).normalized(), {'ginkgo': 1.9, 'zelkova': 2.1, 'cherry': 1.6, 'evergreen': 1.5}[kind], 0.085, 0)
    bm.transform(UP)
    me = bpy.data.meshes.new(f'trunk_{kind}_LOD0')
    bm.to_mesh(me)
    bm.free()
    me.shade_smooth()
    return _object(me, 'campus_prop')


def person(name, pose):
    """멀리 보이는 사람. 앞은 +z. 옷은 자리마다 다른 색을 입힌다"""
    from kit.shapes import box, lathe, sheet
    bm = bmesh.new()
    skin, dark = '#f0c9ae', '#4a4452'
    sit = pose == 'sit'
    hip = 0.46 if sit else 0.84
    for s in (1, -1):
        if sit:
            _merge(bm, box(0.13, 0.13, 0.44, 0.03), (s * 0.085, hip + 0.02, 0.20), dark)
            _merge(bm, box(0.11, 0.46, 0.11, 0.03), (s * 0.085, 0.24, 0.40), dark)
        else:
            _merge(bm, box(0.125, 0.82, 0.13, 0.03, taper=1.15), (s * 0.075, 0.43, 0), dark, (0, s))
            _merge(bm, box(0.105, 0.07, 0.23, 0.02), (s * 0.075, 0.035, 0.04), '#6b5b55', (0, s))
    coat = [(0.165, -0.22), (0.175, -0.05), (0.155, 0.18), (0.185, 0.42), (0.155, 0.54), (0.06, 0.60)] if not sit else [(0.17, 0.0), (0.155, 0.18), (0.185, 0.42), (0.155, 0.54), (0.06, 0.60)]
    _merge(bm, lathe(coat, 8), Matrix.Translation((0, hip, 0)) @ Matrix.Diagonal((1.12, 1, 0.78, 1)), '#ffffff', (1, 0))
    for s in (1, -1):
        lean = Euler((-0.55 if pose == 'phone' and s > 0 or sit else 0.0, 0, s * 0.13)).to_matrix().to_4x4()
        _merge(bm, box(0.095, 0.56, 0.11, 0.03), Matrix.Translation((s * 0.215, hip + 0.52, 0)) @ lean @ Matrix.Translation((0, -0.27, 0)), '#ffffff', (0.85, 0))
    _merge(bm, lathe([(0.0, -0.115), (0.075, -0.09), (0.105, 0.0), (0.085, 0.09), (0.0, 0.12)], 8), (0, hip + 0.73, 0.012), skin)
    hair = '#3d2c2b' if name != 'person_c' else '#5e4334'
    long = pose != 'walk'
    _merge(bm, lathe([(0.10 if long else 0.085, -0.17 if long else -0.05), (0.122, 0.0), (0.105, 0.10), (0.0, 0.145)], 8), (0, hip + 0.745, -0.026), hair)
    if pose != 'sit':
        _merge(bm, box(0.27, 0.36, 0.14, 0.04), (0, hip + 0.30, -0.19), '#c98a5c' if pose == 'phone' else '#5d7f86')
    if pose == 'phone':
        _merge(bm, box(0.07, 0.13, 0.015, 0.004), (0.20, hip + 0.42, 0.28), '#39405a')
    bm.transform(UP)
    me = bpy.data.meshes.new(f'{name}_LOD0')
    bm.to_mesh(me)
    bm.free()
    me.shade_smooth()
    me.set_sharp_from_angle(angle=0.9)
    return _object(me, 'campus_prop')


def lamp_post():
    from kit.shapes import box, cyl, lathe
    bm = bmesh.new()
    metal = '#4b5563'
    _merge(bm, cyl(0.13, 0.35, 0.09, 0.02, 8), (0, 0, 0), metal)
    _merge(bm, cyl(0.055, 4.3, 0.045, 0.0, 6), (0, 0.3, 0), metal)
    _merge(bm, lathe([(0.05, 0.0), (0.16, 0.06), (0.20, 0.34), (0.16, 0.40)], 8), (0, 4.6, 0), '#fff4d8', (0, 0.5))  # uv.y 0.5는 밤에 켜지는 유리
    _merge(bm, lathe([(0.25, 0.0), (0.20, 0.07), (0.05, 0.13), (0.0, 0.20)], 8), (0, 4.99, 0), metal)
    for y in (2.35, 4.05):
        _merge(bm, box(0.80, 0.035, 0.035, 0.0, low_seg=0), (0.42, y, 0), metal)
    bm.transform(UP)
    me = bpy.data.meshes.new('lamp_post_LOD0')
    bm.to_mesh(me)
    bm.free()
    me.shade_smooth()
    me.set_sharp_from_angle(angle=0.8)
    return _object(me, 'campus_prop')


def banner(which):
    """가로등에 다는 깃발. 양면이다"""
    u0, v0, u1, v1 = rect('words')
    x0, x1 = (0.0, 0.3) if which == 'a' else (0.3, 0.6)
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new('uv')
    for s in (1, -1):
        rows = []
        for j in range(5):
            t = j / 4
            z = math.sin(t * 5) * 0.03
            rows.append([bm.verts.new((x * s + 0.44, 2.38 + 1.62 * t, z + 0.012 * s)) for x in (-0.33, 0.33)])
        for j in range(4):
            f = bm.faces.new((rows[j][0], rows[j][1], rows[j + 1][1], rows[j + 1][0]))
            for loop, (a, b) in zip(f.loops, ((x0, j), (x1, j), (x1, j + 1), (x0, j + 1))):
                loop[uv].uv = (u0 + (u1 - u0) * a, v0 + (v1 - v0) * 0.75 * b / 4)
    bm.transform(UP)
    me = bpy.data.meshes.new(f'banner_{which}_LOD0')
    bm.to_mesh(me)
    bm.free()
    return _object(me, 'campus_banner')


def bench():
    from kit.shapes import box
    bm = bmesh.new()
    for k in range(3):
        _merge(bm, box(1.8, 0.05, 0.14, 0.01), (0, 0.44, -0.17 + k * 0.17), '#b98d66')
    for x in (-0.7, 0.7):
        _merge(bm, box(0.08, 0.42, 0.46, 0.01), (x, 0.21, 0), '#5a6472')
    bm.transform(UP)
    me = bpy.data.meshes.new('bench_LOD0')
    bm.to_mesh(me)
    bm.free()
    return _object(me, 'campus_prop')


def parasol():
    from kit.shapes import cyl, lathe
    bm = bmesh.new()
    _merge(bm, cyl(0.03, 2.4, 0.03, 0, 5), (0, 0, 0), '#e9e2d6')
    _merge(bm, lathe([(1.35, 0.0), (0.7, 0.32), (0.0, 0.52)], 8, caps=False), (0, 1.95, 0), '#ffffff', (1, 0))
    _merge(bm, cyl(0.42, 0.05, 0.42, 0.01, 10), (0, 0.72, 0), '#f3ece0')
    for a in range(3):
        t = a / 3 * math.tau
        _merge(bm, cyl(0.17, 0.45, 0.17, 0.02, 6), (math.cos(t) * 0.72, 0, math.sin(t) * 0.72), '#8b6a52')
    bm.transform(UP)
    me = bpy.data.meshes.new('parasol_LOD0')
    bm.to_mesh(me)
    bm.free()
    return _object(me, 'campus_prop')


def hedge():
    """네모나게 다듬은 울타리. 색은 늘 푸르다"""
    r = random.Random(3)
    bm = bmesh.new()
    uv, color = bm.loops.layers.uv.new('uv'), bm.loops.layers.float_color.new('Color')
    from kit.shapes import box
    for q in range(1):
        part = box(3.9, 0.78, 0.86, 0.10)('low')
        me = bpy.data.meshes.new('t')
        part.to_mesh(me)
        part.free()
        bm.from_mesh(me)
        bpy.data.meshes.remove(me)
    for v in bm.verts:
        v.co.y += 0.40
    for f in bm.faces:
        for loop in f.loops:
            loop[uv].uv = (0.25 + r.uniform(-0.04, 0.04), 0.75)
            loop[color] = (0.25 + loop.vert.co.y * 0.4, 0, 0, 1)
    for _ in range(46):
        x, top = r.uniform(-1.9, 1.9), r.random() > 0.45
        p = Vector((x, 0.80, r.uniform(-0.4, 0.4))) if top else Vector((x, r.uniform(0.25, 0.7), 0.44 * r.choice((1, 1, -1))))
        way = Vector((0, 1, 0.25)).normalized() if top else Vector((0, 0.2, 1 if p.z > 0 else -1)).normalized()
        side = Vector((1, 0, 0))
        up = way.cross(side)
        half, q = r.uniform(0.24, 0.36), r.randrange(4)
        b = ((q % 2) * 0.5 + 0.01, (q // 2) * 0.5 + 0.01, (q % 2) * 0.5 + 0.49, (q // 2) * 0.5 + 0.49)
        f = bm.faces.new([bm.verts.new(p + way * 0.03 + side * a * half + up * c * half) for a, c in ((-1, -1), (1, -1), (1, 1), (-1, 1))])
        for loop, (u, w) in zip(f.loops, ((b[0], b[1]), (b[2], b[1]), (b[2], b[3]), (b[0], b[3]))):
            loop[uv].uv = (u, w)
            loop[color] = (0.5 + p.y * 0.5, 0.15, r.random(), 1)
    bm.normal_update()
    bm.transform(UP)
    me = bpy.data.meshes.new('hedge_LOD0')
    bm.to_mesh(me)
    bm.free()
    return _object(me, 'campus_leaf')


def fallen():
    """나무 밑에 떨어진 잎. 은행나무와 벚나무 둘레에만 깐다"""
    r = random.Random(31)
    bm = bmesh.new()
    uv, color = bm.loops.layers.uv.new('uv'), bm.loops.layers.float_color.new('Color')
    for tree in trees_at():
        if tree['kind'] not in ('ginkgo', 'cherry'):
            continue
        x, y, z = tree['at']
        for _ in range(9):
            a, d = r.uniform(0, math.tau), abs(r.gauss(0, 1.7))
            half, q, t = r.uniform(0.5, 0.95), r.randrange(4), r.uniform(0, math.tau)
            p = Vector((x + math.cos(a) * d, y + 0.07, z + math.sin(a) * d))
            if tree['kind'] == 'cherry':
                if z > STEP1:
                    p.y = LOW + (PLAZA - LOW) * (STEP0 - p.z) / (STEP0 - STEP1) + 0.08
            b = ((q % 2) * 0.5 + 0.01, (q // 2) * 0.5 + 0.01, (q % 2) * 0.5 + 0.49, (q // 2) * 0.5 + 0.49)
            pts = [p + Vector((math.cos(t + k * PI / 2 + PI / 4), 0, -math.sin(t + k * PI / 2 + PI / 4))) * half for k in range(4)]
            if tree['kind'] == 'cherry' and z > STEP1:
                for v in pts:
                    v.y = LOW + (PLAZA - LOW) * (STEP0 - v.z) / (STEP0 - STEP1) + 0.08
            f = bm.faces.new([bm.verts.new(v) for v in pts])
            for loop, (u, w) in zip(f.loops, ((b[0], b[1]), (b[2], b[1]), (b[2], b[3]), (b[0], b[3]))):
                loop[uv].uv = (u, w)
                loop[color] = (0.72, 0.0, 0.0 if tree['kind'] == 'ginkgo' else 1.0, 1)
    bm.normal_update()
    bm.transform(UP)
    me = bpy.data.meshes.new('fallen_LOD0')
    bm.to_mesh(me)
    bm.free()
    return _object(me, 'campus_leaf')


# ---------- 4. 빛 굽기 ----------
def shadows(trees):
    """빛을 구울 때 그림자를 드리울 나무. 덩어리로 충분하다"""
    out = []
    for t in trees:
        o = bpy.data.objects[f"leaf_{t['kind']}_LOD0"]
        for source in (o, bpy.data.objects[f"trunk_{t['kind']}_LOD0"]):
            n = bpy.data.objects.new('shadow', source.data)
            spot = at(*t['at'], t['turn']) @ Matrix.Scale(t['size'], 4)
            n.matrix_world = UP @ spot @ UP.inverted()
            bpy.context.scene.collection.objects.link(n)
            out.append(n)
    return out


def light_map(ground, trees, lamps, size):
    scene = bpy.context.scene
    bpy.ops.object.select_all(action='DESELECT')
    ground.select_set(True)
    bpy.context.view_layer.objects.active = ground
    ground.data.uv_layers.active = ground.data.uv_layers['uv2']
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.pack_islands(rotate=True, rotate_method='CARDINAL', scale=True, margin_method='FRACTION', margin=1.6 / size, shape_method='AABB')
    bpy.ops.object.mode_set(mode='OBJECT')
    white = bpy.data.materials.new('white')
    white.use_nodes = True
    t = white.node_tree
    t.nodes.clear()
    diffuse, end = t.nodes.new('ShaderNodeBsdfDiffuse'), t.nodes.new('ShaderNodeOutputMaterial')
    diffuse.inputs[0].default_value = (0.7, 0.7, 0.7, 1)
    t.links.new(diffuse.outputs[0], end.inputs[0])
    aim = t.nodes.new('ShaderNodeTexImage')
    t.nodes.active = aim
    ground.data.materials[0] = white
    others = shadows(trees)
    for name in ('leaf_', 'trunk_'):
        for o in bpy.data.objects:
            if o.name.startswith(name):
                o.hide_render = True
                o.data.materials[0] = white
    world = scene.world
    world.use_nodes = True
    back = world.node_tree.nodes.get('Background') or world.node_tree.nodes.new('ShaderNodeBackground')
    end = world.node_tree.nodes.get('World Output') or world.node_tree.nodes.new('ShaderNodeOutputWorld')
    world.node_tree.links.new(back.outputs[0], end.inputs[0])
    back.inputs[0].default_value = (1, 1, 1, 1)
    # 해는 오른쪽 앞에서 비스듬히 든다. 건물 앞면이 반쯤 밝아 모양이 읽히고 그림자가 길을 가로지른다
    sun = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN'))
    sun.data.energy, sun.data.angle = PI, 0.02
    sun.matrix_world = UP @ (Euler((-math.radians(36), math.radians(62), 0), 'YXZ').to_matrix().to_4x4())
    way = Vector((math.sin(math.radians(58)) * math.cos(math.radians(36)), math.sin(math.radians(36)), math.cos(math.radians(58)) * math.cos(math.radians(36))))
    sun.rotation_euler = (UP.to_3x3() @ way).to_track_quat('Z', 'Y').to_euler()
    scene.collection.objects.link(sun)
    points = []
    for x, y, z in lamps:
        p = bpy.data.objects.new('lamp', bpy.data.lights.new('lamp', 'POINT'))
        p.data.energy, p.data.shadow_soft_size = 330, 0.25
        p.location = UP @ Vector((x, y + 4.75, z))
        scene.collection.objects.link(p)
        points.append(p)
    b = scene.render.bake
    b.use_selected_to_active, b.margin, b.margin_type = False, 2, 'EXTEND'
    b.use_pass_color = False
    out = []
    for name, power, sky, on, samples in (('sun', PI, 0.0, False, 24), ('sky', 0.0, 1.0, False, 96), ('lamp', 0.0, 0.0, True, 32)):
        sun.data.energy = power
        sun.hide_render = power == 0
        back.inputs[1].default_value = sky
        for p in points:
            p.hide_render = not on
        img = bpy.data.images.new(name, size, size, float_buffer=True)
        img.colorspace_settings.name = 'Non-Color'
        aim.image = img
        scene.cycles.samples = 8 if FAST else samples
        scene.cycles.diffuse_bounces = 2 if name == 'sky' else 1
        b.use_pass_direct, b.use_pass_indirect = True, name == 'sky'
        bpy.ops.object.bake(type='DIFFUSE', uv_layer='uv2')
        a = pixels(img)[..., 0].copy()
        if name == 'sky':  # 잡티만 살짝 누른다
            a = (a * 4 + np.roll(a, 1, 0) + np.roll(a, -1, 0) + np.roll(a, 1, 1) + np.roll(a, -1, 1)) / 8
        out.append(np.clip(a, 0, 1))
        kit.log(f'빛 {name} 굽기 끝. 평균 {a.mean():.3f}')
    save_png(f'{OUT}/textures/campus_outside_light.png', np.dstack(out))
    ground.data.materials[0] = bpy.data.materials['campus_outside']
    for o in others + points + [sun]:
        bpy.data.objects.remove(o)


# ---------- 5. 놓을 자리 ----------
def spots(trees):
    r = random.Random(77)
    lamps = [(x, PLAZA, z) for z in (-37.0, -47.5, -58.0, -68.5, -79.0) for x in (-8.6, 12.8)] + [(-24, PLAZA, -56), (28, PLAZA, -56)]
    coats = ['#e8dcc6', '#5f7ea8', '#d9826b', '#6f8f6d', '#efe9df', '#4d5670', '#e2b861', '#a97c9b', '#87a9ac', '#c0594e']
    people = []

    def stand(kind, x, z, turn, y=PLAZA, walk=0.0):
        people.append(dict(kind=kind, at=[round(x, 2), round(y, 3), round(z, 2)], turn=turn, size=round(r.uniform(0.94, 1.05), 3), coat=r.choice(coats), walk=walk))
    for x, z, turn in ((-3.5, -52, 0), (0.6, -60, 180), (5.5, -47, 0), (8.4, -56, 180), (2.8, -69, 0), (-5.6, -64, 180), (6.8, -75, 180), (-1.8, -44, 180), (10.2, -66, 0)):
        stand('person_a' if r.random() < 0.6 else 'person_b', x + r.uniform(-0.4, 0.4), z, turn, walk=22.0)
    for x, z, turn in ((-22, -56.4, 90), (-30, -54.8, -90), (24, -57, 90), (32, -55, -90), (-18, -36.2, 90), (22, -35.6, -90)):
        stand('person_a', x, z, turn, walk=16.0)
    # 이야기하는 무리, 전화를 보는 사람, 계단에 앉은 사람
    for x, z in ((3.2, -41.0), (-4.4, -57.5), (9.6, -50.4), (-20.4, -52.2), (15.4, -68.8)):
        for k in range(r.choice((2, 3))):
            a = k * 2.2 + r.random()
            stand(r.choice(('person_b', 'person_a', 'person_b')), x + math.cos(a) * 0.62, z + math.sin(a) * 0.62, round(math.degrees(-a) - 90), walk=0.0)
    n = 13
    for x, k in ((-9.5, 12), (-8.7, 12), (6.9, 11), (13.6, 12), (14.4, 12), (1.4, 12)):
        stand('person_c', x, STEP0 - (k + 0.55) * (STEP0 - STEP1) / n, r.choice((0, 10, -12)), LOW + (k + 1) * (PLAZA - LOW) / n)
    stand('person_c', -6.4, -45.3, 90)
    benches = [dict(at=[x, PLAZA, z], turn=t) for x, z, t in ((-6.6, -45.3, 90), (-6.6, -55.6, 90), (10.8, -45.3, -90), (10.8, -61.0, -90))]
    parasols = [dict(at=[x, PLAZA, z], coat=c) for x, z, c in ((14.4, -66.4, '#d9705a'), (18.2, -65.2, '#f3ead8'), (22.2, -64.6, '#d9705a'), (12.6, -69.6, '#5f8d92'))]
    hedges = [dict(at=[x, PLAZA + 0.05, -38.9], turn=0) for x in [-16.5 - i * 4.2 for i in range(9)] + [20.6 + i * 4.2 for i in range(8)]]
    hedges += [dict(at=[x, LOW, -10.6], turn=0) for x in [-8.6 - i * 4.2 for i in range(8)] + [12.6 + i * 4.2 for i in range(7)]]
    data = dict(ground=LOW, plaza=PLAZA, trees=trees, people=people, benches=benches, parasols=parasols, hedges=hedges,
                lamps=[dict(at=list(p), banner='a' if i % 4 in (0, 3) else 'b', turn=0 if p[0] < 0 else 180) for i, p in enumerate(lamps)])
    with open(f'{OUT}/outside.json', 'w', encoding='utf-8', newline='\n') as f:
        json.dump(data, f, ensure_ascii=False, indent=1)
    return lamps


def export(path, objects):
    bpy.ops.object.select_all(action='DESELECT')
    for o in objects:
        o.hide_render = False
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True, export_animations=False,
                              export_materials='EXPORT', export_extras=False, export_vertex_color='NAME', export_vertex_color_name='Color', export_all_vertex_colors=False)
    kit.log(os.path.basename(path), ', '.join(f'{o.name} {kit.tri_count(o)}' for o in objects))


if __name__ == '__main__':
    kit.start(threads=4)
    size = 1024 if FAST else 2048
    if '--keep-facade' not in sys.argv:
        parts = modules()
        for p in parts:
            p.build()
        bake_set('campus_outside', parts, f'{OUT}/textures', size=size, ao_samples=12 if FAST else 64, ao_reach=0.8, emission=True, dirt=0.75, tint=(0.52, 0.46, 0.55), margin=3)
        for kind in ('normal', 'orm'):  # 멀리 있고 빛을 따로 구우므로 쓰지 않는다
            os.remove(f'{OUT}/textures/campus_outside_{kind}.png')
    kit.start(threads=4)
    trees = trees_at()
    ground = finish(city(), 'outside_LOD0')
    leaves = [canopy(k, i + 1, {'ginkgo': 190, 'zelkova': 240, 'cherry': 210, 'evergreen': 230}[k]) for i, k in enumerate(('ginkgo', 'zelkova', 'cherry', 'evergreen'))]
    trunks = [trunk(k, i + 5) for i, k in enumerate(('ginkgo', 'zelkova', 'cherry', 'evergreen'))]
    lamps = spots(trees)
    light_map(ground, trees, lamps, size)
    ground.data.uv_layers.active = ground.data.uv_layers['uv']
    export(f'{OUT}/models/outside.glb', [ground])
    export(f'{OUT}/models/outside_trees.glb', leaves + trunks + [hedge(), fallen()])
    export(f'{OUT}/models/outside_life.glb', [person('person_a', 'walk'), person('person_b', 'phone'), person('person_c', 'sit'), lamp_post(), banner('a'), banner('b'), bench(), parasol()])

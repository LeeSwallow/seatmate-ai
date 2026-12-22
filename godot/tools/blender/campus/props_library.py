"""책과 짐: 책장, 졸업 논문, 학술지, 파일, 화분 교수님, 가방, 외투, 뒷자리에 놓인 물건."""
import math
import os
import random
from math import pi

import bmesh
from mathutils import Euler, Matrix, Vector

from kit import Look, Prop

from palette import ASH, BLACK, CAMEL, CANVAS, CHROME, CORAL, CREAM, INK, LEATHER, MUSTARD, NAVY, RUBBER, STEEL, STEEL_GRAY, WHITE

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'art')
SPINES = Look(kind='image', image=f'{ART}/spines.png', rough=0.55, paint=0.0, grad=0.0, edge=0.0)
SHEET = Look('#f7f4ec', rough=0.9, paint=0.02, grad=0.03, edge=0.0)
LEAF = Look('#6f9f6a', rough=0.5, kind='wood', color2='#4f8258', scale=1.6, paint=0.08, grad=-0.10, edge=0.25)
SOIL = Look('#6b5446', rough=0.95, kind='speck', color2='#4a3a31', scale=1.4, paint=0.08, edge=0)


def _thick(bm, t):
    """얇은 면에 두께를 준다. 바깥 면과 안쪽 면을 만들고 가장자리를 잇는다"""
    bm.normal_update()
    faces, rim = list(bm.faces), [e for e in bm.edges if len(e.link_faces) == 1]
    inner = {v: bm.verts.new(v.co - v.normal * t) for v in list(bm.verts)}
    for f in faces:
        bm.faces.new([inner[v] for v in reversed(f.verts)])
    for e in rim:
        a, b = next((loop.vert, loop.link_loop_next.vert) for loop in e.link_faces[0].loops if loop.edge == e)
        bm.faces.new((b, a, inner[a], inner[b]))


def _slim(w, h, depth, ends):
    """꽂힌 책 한 권. 옆 책에 가려지는 옆면은 앞쪽 3cm만 남긴다. ends는 끝 책이라 옆면이 다 보이는 쪽"""
    def make(level):
        bm = bmesh.new()
        bm.faces.layers.float.new('edge')
        x, y, z = w / 2, h / 2, depth / 2

        def face(*pts):
            bm.faces.new([bm.verts.new(p) for p in pts])
        face((-x, -y, z), (x, -y, z), (x, y, z), (-x, y, z))
        face((-x, y, z), (x, y, z), (x, y, -z), (-x, y, -z))
        for s in (1, -1):
            back = -z if s in ends else z - 0.03
            pts = [(s * x, -y, z), (s * x, -y, back), (s * x, y, back), (s * x, y, z)]
            face(*(pts if s > 0 else pts[::-1]))
        return bm
    return make


def _books(name, items, depth, sink=0.02):
    """items: (너비, 높이, 표지 칠, 책등 그림의 자리). 책등이 +z를 본다. 왼쪽 아래가 원점"""
    p = Prop(name, extrude=0.003, lod1=0)
    r = random.Random(name)
    x = 0.0
    for i, (w, h, look, art) in enumerate(items):
        z = -r.uniform(0, sink)
        spot = (x + w / 2, h / 2, z - depth / 2)
        p.add(_slim(w - 0.001, h, depth, [s for s, last in ((-1, i == 0), (1, i == len(items) - 1)) if last]), look, spot, high=False, dens=2.0)
        p.box(w - 0.001, h, depth, look, spot, bevel=0.0018, seg=2, low=False)
        p.quad(w - 0.004, h - 0.003, SPINES, (x + w / 2, h / 2, z + 0.0003), art=art, low=False)
        p.box(w - 0.006, 0.003, depth - 0.006, SHEET, (x + w / 2, h - 0.0008, z - depth / 2 - 0.004), bevel=0, low_seg=0, low=False)
        x += w
    return p


def theses():
    """졸업 논문. 해마다 두 권씩 꽂혀 있다"""
    colors = ['#23283a', '#23283a', '#2b3c66', '#23283a', '#2d4a45', '#23283a', '#5a2f3a', '#23283a']
    return _books('theses', [(0.0245, 0.302, Look(colors[i % 8], rough=0.6, edge=0.12), (i / 32, 0.5, (i + 1) / 32, 1)) for i in range(16)], 0.215, 0.012)


def journals():
    colors = ['#e9e4d6', '#dfe7ee', '#f1ddd3']
    return _books('journals', [(0.0160, 0.258, Look(colors[i // 8], rough=0.6), ((1024 + i * 40) / 2048, 0.5, (1064 + i * 40) / 2048, 1)) for i in range(24)], 0.185, 0.010)


def files():
    colors = ['#7fa9ad', '#e8a08f', '#efcf83', '#a9b7d6', '#9fc09a']
    return _books('files', [(0.076, 0.318, Look(colors[i % 5], rough=0.7), (i * 102 / 2048, 0, (i + 1) * 102 / 2048, 0.5)) for i in range(5)], 0.235, 0.010)


def novels():
    colors = [('#c96f58'), ('#f3ead8'), ('#3f7477'), ('#e0b252'), ('#39405a'), ('#8fae8b'), ('#efe6e0'), ('#6f88ad')]
    items, x, r = [], 1024, random.Random(3)
    for i in range(18):
        w = 52 if i % 3 else 64
        if i < 14:
            items.append((w / 52 * 0.0250, r.choice([0.188, 0.210, 0.215, 0.232]), Look(colors[(i * 5) % 8], rough=0.6), (x / 2048, 0, (x + w) / 2048, 0.5)))
        x += w
    return _books('novels', items, 0.145, 0.018)


def low_shelf():
    """창 아래 낮은 책장. 세 칸 두 줄"""
    p = Prop('low_shelf', extrude=0.005, ground=True, lod1=0)
    w, h, d, t = 1.27, 0.80, 0.30, 0.020
    p.box(w + 0.02, 0.026, d + 0.015, ASH, (0, h - 0.013, 0.004), bevel=0.004, dens=0.9)
    p.box(t, h - 0.026, d, STEEL, [(x, (h - 0.026) / 2, 0) for x in (-w / 2 + t / 2, w / 2 - t / 2)], bevel=0.003, dens=0.6, cut='-y +y')
    p.box(t, h - 0.08, d - 0.01, STEEL, [(x, (h - 0.026) / 2, 0) for x in (-0.205, 0.205)], bevel=0.003, dens=0.6, cut='-y +y')
    p.box(w - 0.02, t, d - 0.006, STEEL, [(0, 0.405, 0), (0, 0.050, 0)], bevel=0.003, dens=0.6)
    p.box(w - 0.02, 0.05, 0.012, INK, (0, 0.022, d / 2 - 0.03), bevel=0.002, dens=0.3)
    p.box(w - 0.02, h - 0.04, 0.008, STEEL_GRAY, (0, h / 2, -d / 2 + 0.008), bevel=0.001, dens=0.4, cut='-z')
    p.collide(w, h, d, (0, h / 2, 0))
    return p


def tall_shelf():
    """복도 쪽 벽에 세우는 철제 책장"""
    p = Prop('tall_shelf', extrude=0.005, ground=True, lod1=0)
    w, h, d, t = 0.88, 1.92, 0.31, 0.022
    p.box(t, h, d, STEEL_GRAY, [(x, h / 2, 0) for x in (-w / 2 + t / 2, w / 2 - t / 2)], bevel=0.003, dens=0.45, cut='-y')
    p.box(w - 2 * t, t, d - 0.006, STEEL_GRAY, [(0, y, 0) for y in (0.42, 0.06, 0.79, 1.16, 1.53, h - 0.013)], bevel=0.003, dens=0.5)
    p.box(w - 2 * t, h - 0.05, 0.008, STEEL, (0, h / 2, -d / 2 + 0.006), bevel=0.001, dens=0.35, cut='-z')
    p.box(w - 0.03, 0.05, 0.012, INK, (0, 0.025, d / 2 - 0.03), bevel=0.002, dens=0.3)
    p.collide(w, h, d, (0, h / 2, 0))
    return p


def _leaf(length, width, lean, curl):
    """화분에서 솟는 두툼한 잎 하나"""
    def make(level):
        n, m = (14, 6) if level == 'high' else (5, 2)
        bm = bmesh.new()
        bm.faces.layers.float.new('edge')
        rows = []
        for i in range(n + 1):
            t = i / n
            a = lean + curl * t * t
            y = length * (t - 0.10 * t * t * math.sin(a))
            out = math.sin(a) * length * t * 0.92
            half = width * (0.55 + 0.9 * t) * (1 - t ** 2.6) + 0.0006
            rows.append([bm.verts.new((k * half, y * math.cos(a * 0.45), out + abs(k) ** 1.6 * half * 0.55)) for k in [j / m * 2 - 1 for j in range(m + 1)]])
        for a, b in zip(rows, rows[1:]):
            for i in range(m):
                bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
        _thick(bm, 0.0022)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return bm
    return make


def professor():
    """창턱의 화분. 이름은 교수님이다. 이름표는 pack에서 prints의 plant를 붙인다"""
    p = Prop('professor', extrude=0.003, ground=True, lod1=0.5, swing=70)
    pot = Look('#f0e3cf', rough=0.65, paint=0.06, grad=0.05, edge=0.14)
    p.lathe([(0.0, 0.0), (0.050, 0.0), (0.056, 0.006), (0.071, 0.100), (0.077, 0.102), (0.078, 0.122), (0.072, 0.124), (0.068, 0.108), (0.0, 0.106)], pot, sides=18, dens=1.0)
    p.cyl(0.067, 0.012, SOIL, (0, 0.100, 0), sides=12, bevel=0.002, dens=0.5)
    r = random.Random(12)
    for ring, (count, length, lean, curl) in enumerate(((5, 0.215, 0.10, 0.22), (7, 0.200, 0.38, 0.55), (7, 0.165, 0.75, 0.80))):
        spots = [(math.sin(a) * (0.006 + ring * 0.007), 0.106, math.cos(a) * (0.006 + ring * 0.007), 0, a, 0) for a in [k / count * math.tau + ring * 0.5 + r.uniform(-0.12, 0.12) for k in range(count)]]
        # 줄마다 두 가지 길이를 섞는다
        p.add(_leaf(length, 0.0175, lean, curl), LEAF, spots[::2], dens=1.2, grain='y')
        p.add(_leaf(length * 0.84, 0.0165, lean * 1.15, curl * 1.2), LEAF, spots[1::2], dens=1.1, grain='y')
    return p


def _loft(rows, sides, high_sides, close=True):
    """rows(t)로 고리의 점을 만드는 함수와 층의 수를 받아 겉면을 잇는다."""
    ring, count, fine = rows

    def make(level):
        n, m = (high_sides, fine) if level == 'high' else (sides, count)
        bm = bmesh.new()
        bm.faces.layers.float.new('edge')
        uv = bm.loops.layers.uv.new('uv')
        layers = [[bm.verts.new(ring(i / m, k / n * math.tau)) for k in range(n)] for i in range(m + 1)]
        girth = sum((layers[m // 2][k].co - layers[m // 2][k - 1].co).length for k in range(n))
        tall = sum((layers[i + 1][0].co - layers[i][0].co).length for i in range(m))
        for i in range(m):
            for k in range(n):
                q = (k + 1) % n
                f = bm.faces.new((layers[i][k], layers[i + 1][k], layers[i + 1][q], layers[i][q]))
                for loop, (a, b) in zip(f.loops, ((k, i), (k, i + 1), (k + 1, i + 1), (k + 1, i))):
                    loop[uv].uv = (a / n * girth, b / m * tall)
        if close:
            for ring_verts, at in ((layers[0], -4), (layers[-1], -6)):
                f = bm.faces.new(ring_verts)
                for loop in f.loops:
                    loop[uv].uv = (at + loop.vert.co.x, loop.vert.co.z)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return bm
    make.own_uv = True
    return make


def coat():
    """옷걸이에 건 외투. 고리에 거는 목 뒤가 원점, 벽은 -z 쪽"""
    p = Prop('coat', extrude=0.010, lod1=0.45, swing=80)

    def body(t, a):
        half = 0.085 + 0.145 * min(1, t / 0.13) ** 0.6 + 0.035 * t
        deep = 0.050 + 0.045 * min(1, t / 0.2) + 0.020 * t
        fold = 1 + (0.03 + 0.16 * t) * math.sin(a * 5 + 0.7) * (0.5 + 0.5 * math.sin(a)) + 0.05 * t * math.sin(a * 9)
        z = math.sin(a) * deep * fold
        return Vector((math.cos(a) * half * (1 + 0.04 * math.sin(a * 5) * t), -0.02 - t * 0.92 - 0.035 * abs(math.cos(a)) * min(1, t / 0.1), 0.085 + max(-0.072, z)))
    p.add(_loft((body, 9, 40), 20, 96), CAMEL, dens=0.7, grain='y')

    def sleeve(s):
        def ring(t, a):
            r = 0.030 + 0.030 * min(1, t / 0.12) - 0.012 * t + 0.004 * math.sin(t * 24)
            x = s * (0.150 + 0.085 * math.sin(min(1, t * 2.2) * 1.5))
            return Vector((x + math.cos(a) * r * 0.85, -0.045 - t * 0.60 - 0.02 * (1 - t) * abs(math.cos(a)), 0.090 + 0.035 * t + math.sin(a) * r))
        return _loft((ring, 6, 30), 9, 40)
    p.add(sleeve(1), CAMEL, dens=0.6, grain='y')
    p.add(sleeve(-1), CAMEL, dens=0.6, grain='y')
    # 깃
    p.tube([(-0.075, -0.005, 0.060), (-0.105, -0.060, 0.150), (-0.030, -0.240, 0.198)], 0.026, CAMEL, bend=0.05, sides=7, flat=0.45, dens=1.0)
    p.tube([(0.075, -0.005, 0.060), (0.105, -0.060, 0.150), (0.030, -0.240, 0.198)], 0.026, CAMEL, bend=0.05, sides=7, flat=0.45, dens=1.0)
    p.tube([(-0.08, 0.000, 0.055), (0.0, 0.012, 0.030), (0.08, 0.000, 0.055)], 0.024, CAMEL, bend=0.04, sides=7, dens=0.7)
    for y in (-0.34, -0.48, -0.62):
        p.cyl(0.013, 0.006, LEATHER, (0.035, y, 0.194 + (-0.34 - y) * 0.06, pi / 2, 0, 0), sides=9, bevel=0.002, minor=True)
    # 목도리
    scarf = Look('#c9584c', rough=0.95, kind='fabric', color2='#a8443b', scale=0.5, paint=0.08, grad=0.04, edge=0.06, bump=0.7)
    p.tube([(-0.065, -0.56, 0.205), (-0.075, -0.12, 0.185), (0.0, 0.020, 0.095), (0.075, -0.12, 0.185), (0.060, -0.44, 0.212)], 0.030, scarf, bend=0.08, sides=8, steps=5, flat=0.35, dens=0.9)
    return p


def coat_chair():
    """의자 등에 걸쳐 둔 남색 겉옷. 의자와 원점이 같다"""
    p = Prop('coat_chair', extrude=0.010, lod1=0.45, swing=80)

    def make(level):
        cols, rows = (60, 80) if level == 'high' else (12, 16)
        bm = bmesh.new()
        bm.faces.layers.float.new('edge')
        grid = []
        front, back, top = 0.30, 0.50, 0.965
        total = front + back + 0.09
        for j in range(rows + 1):
            s = j / rows * total
            line = []
            for i in range(cols + 1):
                u = i / cols * 2 - 1
                x = u * (0.235 + 0.02 * math.sin(j / rows * 5))
                tilt = -0.14
                if s < front:  # 등 앞으로 늘어진 쪽
                    k = (front - s) / front
                    y, z = top - 0.03 - (front - s), -0.205 + 0.018 * k
                elif s < front + 0.09:  # 등 위를 넘는 곳
                    a = (s - front) / 0.09 * pi
                    y, z = top - 0.03 + math.sin(a) * 0.022, -0.2395 + math.cos(a) * 0.0345
                else:
                    k = (s - front - 0.09) / back
                    y, z = top - 0.03 - k * back, -0.274 - 0.020 * k
                fold = 0.013 * k if s < front or s > front + 0.09 else 0.0
                wave = math.sin(u * 7.5 + 0.8) + 0.5 * math.sin(u * 13 + 2)
                z += wave * fold + u * u * 0.035
                y += (0.018 * math.sin(u * 4 + 1) * (k if s < front or s > front + 0.09 else 0)) - abs(u) ** 3 * 0.016
                z += (y - 0.80) * tilt * 0.35
                line.append(bm.verts.new((x, y, z)))
            grid.append(line)
        for a, b in zip(grid, grid[1:]):
            for i in range(cols):
                bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
        _thick(bm, 0.012)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return bm
    p.add(make, NAVY, dens=0.8, grain='y')

    def sleeve(s):
        def ring(t, a):
            r = 0.050 - 0.010 * t + 0.003 * math.sin(t * 22)
            return Vector((s * (0.205 + 0.03 * t) + math.cos(a) * r, 0.90 - t * 0.50, -0.300 - 0.030 * math.sin(t * 2.6) + math.sin(a) * r * 0.55))
        return _loft((ring, 6, 30), 8, 36)
    p.add(sleeve(1), NAVY, dens=0.8, grain='y')
    p.add(sleeve(-1), NAVY, dens=0.8, grain='y')
    p.tube([(-0.12, 0.945, -0.300), (0.0, 0.968, -0.316), (0.12, 0.945, -0.300)], 0.026, NAVY, bend=0.08, sides=7, flat=0.6, dens=0.8)
    return p


def backpack():
    """책상이나 바닥에 세워 둔 배낭. 앞은 +z"""
    p = Prop('backpack', extrude=0.008, ground=True, lod1=0.45, swing=70)
    cloth = Look('#4d6384', rough=0.92, kind='fabric', color2='#3a4d6b', scale=0.7, paint=0.08, grad=0.07, edge=0.10, bump=0.5)
    dark = Look('#2f3b52', rough=0.85, kind='fabric', color2='#232d40', scale=0.7, paint=0.06, grad=0.05, edge=0.12, bump=0.4)

    def body(t, a):
        # 둥근 네모꼴 단면. 위로 갈수록 좁고 앞으로 숙는다
        c, s = math.cos(a), math.sin(a)
        square = (abs(c) ** 3.6 + abs(s) ** 3.6) ** (-1 / 3.6)
        k = math.sin(min(1, t * 1.02) * pi) ** 0.34 if 0 < t < 1 else 0.0
        half, deep = 0.152 * (0.30 + 0.70 * k) * (1 - 0.12 * t), 0.088 * (0.34 + 0.66 * k) * (1 - 0.22 * t)
        return Vector((c * square * half * 0.98, 0.004 + t * 0.425, s * square * deep + 0.006 * math.sin(a * 3 + t * 5) * k - 0.012 * t))
    p.add(_loft((body, 9, 44), 18, 80), cloth, dens=1.0, grain='y')
    p.box(0.232, 0.205, 0.062, cloth, (0, 0.135, 0.092), bevel=0.026)
    p.box(0.215, 0.006, 0.006, CREAM, (0, 0.205, 0.121), bevel=0.002, low=False)
    p.box(0.190, 0.030, 0.110, dark, (0, 0.016, 0.004), bevel=0.012, dens=0.5, cut='-y')
    p.box(0.054, 0.036, 0.006, LEATHER, (0, 0.318, 0.066, -0.10, 0, 0), bevel=0.002, dens=1.0)
    p.tube([(-0.105, 0.300, 0.050), (-0.100, 0.385, 0.030), (0.100, 0.385, 0.030), (0.105, 0.300, 0.050)], 0.004, INK, bend=0.05, sides=5, dens=0.6)
    p.tube([(-0.030, 0.415, -0.020), (-0.030, 0.462, -0.024), (0.030, 0.462, -0.024), (0.030, 0.415, -0.020)], 0.008, dark, bend=0.022, sides=6, flat=0.6)
    strap = [(0.060, 0.400, -0.070), (0.085, 0.330, -0.135), (0.100, 0.150, -0.125), (0.105, 0.035, -0.070)]
    p.tube(strap, 0.017, dark, bend=0.07, sides=7, steps=4, flat=0.42)
    p.tube([(-x, y, z) for x, y, z in strap], 0.017, dark, bend=0.07, sides=7, steps=4, flat=0.42)
    # 지퍼에 단 별 모양 열쇠고리
    star = [(math.sin(i * pi / 5) * (0.017 if i % 2 == 0 else 0.0078), math.cos(i * pi / 5) * (0.017 if i % 2 == 0 else 0.0078)) for i in range(10)]
    p.tube([(0.080, 0.205, 0.122), (0.082, 0.180, 0.128)], 0.0015, CHROME, bend=0, sides=4, dens=0.5, minor=True)
    p.prism(star, 0.006, MUSTARD, (0.083, 0.163, 0.129, -0.05, 0, 0.15), bevel=0.0015, minor=True)
    return p


def tote():
    """책을 넣은 천 가방. 의자나 바닥에 둔다"""
    p = Prop('tote', extrude=0.008, ground=True, lod1=0.5, swing=75)

    def body(t, a):
        c, s = math.cos(a), math.sin(a)
        square = (abs(c) ** 3 + abs(s) ** 3) ** (-1 / 3)
        half = 0.178 + 0.012 * math.sin(t * 3) + 0.008 * t
        deep = 0.060 * (1 - 0.55 * t) + 0.004
        return Vector((c * square * half, 0.004 + t * 0.345, s * square * deep + 0.007 * math.sin(c * 7 + t * 4) * t))
    p.add(_loft((body, 6, 36), 18, 72), CANVAS, dens=1.0, grain='y')
    # 동아리 무늬
    p.cyl(0.056, 0.004, Look('#3f7477', rough=0.95, edge=0), (0, 0.170, 0.0490, pi / 2 - 0.096, 0, 0), bevel=0.0004, low=False)
    p.box(0.060, 0.034, 0.003, CREAM, (0, 0.166, 0.0545, -0.096, 0, 0), bevel=0.0004, low=False)
    p.tube([(-0.075, 0.300, 0.034), (-0.080, 0.440, 0.040), (0.080, 0.440, 0.040), (0.075, 0.300, 0.034)], 0.012, CANVAS, bend=0.06, sides=6, flat=0.3, dens=0.8)
    p.tube([(-0.075, 0.300, -0.034), (-0.082, 0.400, -0.075), (0.082, 0.400, -0.075), (0.075, 0.300, -0.034)], 0.012, CANVAS, bend=0.06, sides=6, flat=0.3, dens=0.8)
    p.box(0.150, 0.215, 0.020, CORAL, (-0.045, 0.262, 0.011), bevel=0.003, dens=0.5, cut='-y')
    p.box(0.165, 0.235, 0.016, INK, (0.005, 0.262, -0.010), bevel=0.003, dens=0.5, cut='-y')
    return p


def draft():
    """집게로 집은 논문 초고. 빨간 펜 자국이 있다"""
    p = Prop('draft', extrude=0.004, ground=True, lod1=0)
    p.box(0.210, 0.016, 0.297, SHEET, (0, 0.008, 0), bevel=0.0012, low_seg=0, cut='-y')
    line = Look('#8a90a0', rough=0.9, paint=0, grad=0, edge=0)
    red = Look('#cf4b45', rough=0.7, paint=0, grad=0, edge=0)
    p.box(0.110, 0.0006, 0.007, INK, (0, 0.0162, -0.095), bevel=0, low_seg=0, low=False)
    r = random.Random(2)
    for i in range(17):
        w = 0.156 if i % 6 != 5 else 0.09
        p.box(w, 0.0004, 0.0022, line, (-(0.156 - w) / 2, 0.0162, -0.070 + i * 0.0112), bevel=0, low_seg=0, low=False)
    p.tube([(-0.060, 0.0163, -0.016), (0.020, 0.0163, -0.013)], 0.0011, red, bend=0, low=False)
    p.tube([(math.cos(a) * 0.030 + 0.045, 0.0163, math.sin(a) * 0.010 + 0.052) for a in [i / 14 * math.tau for i in range(15)]], 0.0011, red, bend=0, low=False)
    p.box(0.045, 0.024, 0.020, BLACK, (0, 0.010, -0.143), bevel=0.003, dens=1.0)
    p.tube([(-0.012, 0.022, -0.140), (-0.010, 0.026, -0.112), (0.010, 0.026, -0.112), (0.012, 0.022, -0.140)], 0.0012, CHROME, bend=0.006, sides=4, minor=True)
    return p


def library_books():
    """도서관에서 빌린 책 세 권. 등이 +z를 본다"""
    p = Prop('library_books', extrude=0.004, ground=True, lod1=0)
    y = 0.0
    r = random.Random(6)
    for w, h, d, color, art in ((0.250, 0.030, 0.180, '#3f7477', 2), (0.235, 0.024, 0.168, '#e0b252', 7), (0.215, 0.027, 0.150, '#c96f58', 0)):
        look = Look(color, rough=0.6, paint=0.05, edge=0.14)
        turn = r.uniform(-0.16, 0.16)
        x = 1024 + sum(52 if i % 3 else 64 for i in range(art))
        width = 52 if art % 3 else 64
        p.box(w, h, d, look, (0, y + h / 2, 0, 0, turn, 0), bevel=0.003, low_seg=1, cut='-y')
        p.box(w - 0.006, h - 0.007, d - 0.006, SHEET, (0.0042 * math.cos(turn), y + h / 2, -0.0042, 0, turn, 0), bevel=0.001, low=False)
        # 등 그림을 눕혀 붙인다
        spot = Matrix.Translation((0, y + h / 2, 0)) @ Euler((0, turn, 0)).to_matrix().to_4x4() @ Matrix.Translation((0, 0, d / 2 + 0.0004)) @ Euler((0, 0, pi / 2)).to_matrix().to_4x4()
        p.quad(h - 0.003, w - 0.004, SPINES, spot, art=(x / 2048, 0, (x + width) / 2048, 0.5), low=False)
        y += h
    return p


def paper_cup():
    """학내 카페의 종이컵"""
    p = Prop('paper_cup', extrude=0.003, ground=True, lod1=0)
    p.lathe([(0.0, 0.0), (0.029, 0.0), (0.038, 0.100)], CREAM, sides=14, caps=False)
    p.lathe([(0.0322, 0.030), (0.0340, 0.032), (0.0378, 0.074), (0.0362, 0.076)], Look('#b98a5f', rough=0.9, edge=0.05), sides=14, caps=False)
    p.lathe([(0.0402, 0.097), (0.0408, 0.103), (0.0372, 0.106), (0.0360, 0.114), (0.0300, 0.115), (0.0290, 0.110), (0.0, 0.110)], INK, sides=14, caps=False)
    p.cyl(0.011, 0.0012, CORAL, (0, 0.052, 0.0355, pi / 2 - 0.09, 0, 0), bevel=0.0003, low=False)
    return p


def laptop():
    """뒷자리에 닫아 둔 노트북"""
    p = Prop('laptop', extrude=0.003, ground=True, lod1=0)
    body = Look('#b7bdc8', rough=0.4, metal=0.5, paint=0.03, grad=0.0, edge=0.16)
    p.box(0.312, 0.009, 0.218, body, (0, 0.006, 0), bevel=0.0035, cut='-y')
    p.box(0.312, 0.006, 0.218, body, (0, 0.0142, 0), bevel=0.0028)
    for x, z, turn, look in ((-0.090, 0.040, 0.2, CORAL), (0.070, -0.050, -0.15, MUSTARD), (0.105, 0.055, 0.1, Look('#5f8d92', rough=0.6))):
        p.cyl(0.021, 0.0004, look, (x, 0.0172, z), bevel=0.0001, low=False)
        p.box(0.024, 0.0004, 0.009, CREAM, (x, 0.0177, z, 0, turn, 0), bevel=0, low=False)
    return p


ALL = [theses, journals, files, novels, low_shelf, tall_shelf, professor, coat, coat_chair, backpack, tote, draft, library_books, paper_cup, laptop]

"""오려 쓰는 그림: 전나무 가지, 호랑가시 잎, 종이 눈꽃, 그리고 유리에 끼는 성에.

가지와 잎은 바늘잎을 하나하나 세운 촘촘한 모델을 위에서 똑바로 찍어 만든다.
그림 한 변이 0.5m라서 1024픽셀이면 1m에 2048픽셀이다. 자리는 CELLS에 [왼쪽, 아래, 오른쪽, 위] 비율로 적었다.
"""
import math
import os
import random

import bpy
import numpy as np
from mathutils import Vector

from kit import log, save_png
from kit.bake import pixels, to_srgb
from kit.core import linear

SIDE = 0.5
CELLS = {
    'bough_a': (0.000, 0.445, 0.400, 1.000),
    'bough_b': (0.400, 0.445, 0.800, 1.000),
    'sprig': (0.800, 0.720, 1.000, 1.000),
    'tuft': (0.800, 0.445, 1.000, 0.720),
    'holly': (0.000, 0.340, 0.220, 0.440),
    'flake_0': (0.000, 0.000, 0.333, 0.333),
    'flake_1': (0.333, 0.000, 0.667, 0.333),
    'flake_2': (0.667, 0.000, 1.000, 0.333),
}


class Drawing:
    """점과 면과 색을 모아 물체 하나로 만든다. z가 보는 사람 쪽이다"""

    def __init__(self):
        self.verts, self.faces, self.colors = [], [], []

    def needle(self, root, way, length, width, dark, light, lift=0.0):
        """밑동에서 끝으로 가늘어지는 세모 기둥"""
        way = way.normalized()
        side = way.cross(Vector((0, 0, 1))).normalized()
        up = side.cross(way).normalized()
        n = len(self.verts)
        body = root + way * length * 0.35
        w = width / 2
        self.verts += [root - side * w * 0.5, root + side * w * 0.5, root + up * w * 0.6, body - side * w, body + side * w, body + up * w * 0.95, root + way * length + up * lift]
        self.colors += [dark, dark, dark, dark.lerp(light, 0.35), dark.lerp(light, 0.35), dark.lerp(light, 0.5), light]
        self.faces += [(n, n + 3, n + 5, n + 2), (n + 4, n + 1, n + 2, n + 5), (n + 3, n + 6, n + 5), (n + 6, n + 4, n + 5)]

    def stick(self, points, radius, color):
        n = len(self.verts)
        count = len(points)
        for i, p in enumerate(points):
            t = (points[min(i + 1, count - 1)] - points[max(i - 1, 0)]).normalized()
            side = t.cross(Vector((0, 0, 1))).normalized() * radius * (1 - 0.7 * i / count)
            self.verts += [p - side, p + Vector((0, 0, side.length)), p + side]
            self.colors += [color] * 3
        for i in range(count - 1):
            a = n + i * 3
            self.faces += [(a, a + 1, a + 4, a + 3), (a + 1, a + 2, a + 5, a + 4)]

    def object(self, name):
        me = bpy.data.meshes.new(name)
        me.from_pydata([tuple(v) for v in self.verts], [], self.faces)
        layer = me.color_attributes.new('col', 'FLOAT_COLOR', 'POINT')
        layer.data.foreach_set('color', [c for v in self.colors for c in (*v, 1.0)])
        o = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(o)
        return o


def tone(rng, dark='#33584a', light='#8cb383', warm=0.0):
    """바늘잎마다 조금씩 다른 초록"""
    k = rng.uniform(-0.12, 0.12)
    a, b = Vector(linear(dark)), Vector(linear(light))
    b = b.lerp(Vector(linear('#b9c98a')), warm + rng.uniform(0, 0.18))
    return a * (1 + k), b * (1 + k * 1.4)


def leafy(d, rng, points, reach, gap=0.0021, open_=0.95, front=0.35):
    """줄기를 따라 바늘잎을 양옆과 앞쪽으로 심는다."""
    run = [0.0]
    for a, b in zip(points, points[1:]):
        run.append(run[-1] + (b - a).length)
    total = run[-1]
    at = 0.004
    while at < total:
        k = next(i for i in range(1, len(run)) if run[i] >= at)
        a, b = points[k - 1], points[k]
        p = a.lerp(b, (at - run[k - 1]) / (run[k] - run[k - 1]))
        way = (b - a).normalized()
        t = at / total
        size = reach * (0.62 + 0.38 * math.sin(min(1.0, t * 1.5 + 0.12) * math.pi * 0.62)) * rng.uniform(0.85, 1.12)
        for side in (-1, 1, 0):
            if side == 0 and rng.random() > front:
                continue
            spread = open_ * (1 - 0.42 * t) * rng.uniform(0.85, 1.15)
            across = way.cross(Vector((0, 0, 1))).normalized() * (side or rng.uniform(-0.5, 0.5))
            go = way * math.cos(spread) + across * math.sin(spread) + Vector((0, 0, rng.uniform(0.0, 0.35) if side else 0.75))
            dark, light = tone(rng)
            dark = dark.lerp(light, 0.18 * t)
            d.needle(p + Vector((0, 0, 0.001 + 0.002 * rng.random())), go, size * (1.0 if side else 0.7), 0.0024, dark, light, 0.001)
        at += gap * rng.uniform(0.8, 1.2)
    dark, light = tone(rng, warm=0.4)
    for a in (-0.3, 0.0, 0.3):
        way = (points[-1] - points[-2]).normalized()
        across = way.cross(Vector((0, 0, 1))).normalized()
        d.needle(points[-1], way * math.cos(a) + across * math.sin(a) + Vector((0, 0, 0.15)), reach * 0.8, 0.0024, dark, light)


def curve(start, way, length, bend, count=9, rise=0.0):
    """시작점에서 조금씩 휘며 나아가는 줄기"""
    out, p, angle = [start.copy()], start.copy(), math.atan2(way.y, way.x)
    for i in range(count):
        angle += bend / count
        p = p + Vector((math.cos(angle), math.sin(angle), 0)) * length / count
        q = p.copy()
        q.z = start.z + rise * math.sin((i + 1) / count * math.pi * 0.5)
        out.append(q)
    return out


def bough(cell, seed, pairs, wide):
    rng = random.Random(seed)
    d = Drawing()
    x0, y0, x1, y1 = [v * SIDE for v in CELLS[cell]]
    root = Vector(((x0 + x1) / 2, y0 + 0.004, 0))
    length = (y1 - y0) - 0.030
    stem = curve(root, Vector((rng.uniform(-0.04, 0.04), 1, 0)), length, rng.uniform(-0.12, 0.12), 14, 0.012)
    brown = Vector(linear('#6d5546'))
    d.stick(stem, 0.0030, brown)
    leafy(d, rng, stem, 0.0170)
    for i in range(pairs):
        t = 0.10 + 0.74 * i / (pairs - 1)
        for side in (-1, 1):
            k = min(len(stem) - 2, int((t + rng.uniform(-0.025, 0.025)) * (len(stem) - 1)))
            p = stem[k].copy()
            p.z -= 0.004 * rng.random()
            lean = math.radians(rng.uniform(48, 58) - 14 * t) * side
            grow = wide * (0.50 + 0.50 * math.sin(min(1.0, 0.30 + t) * math.pi * 0.86)) * (1 - 0.42 * t) * rng.uniform(0.92, 1.05)
            twig = curve(p, Vector((math.sin(lean), math.cos(lean), 0)), grow, side * rng.uniform(0.15, 0.45), 8, 0.006)
            d.stick(twig, 0.0020, brown)
            leafy(d, rng, twig, 0.0150)
            if grow > 0.055:
                for s2 in (-1, 1):
                    q = twig[4]
                    a = lean + s2 * 0.75
                    small = curve(q.copy(), Vector((math.sin(a), math.cos(a), 0)), grow * 0.36, 0.15 * s2, 5, 0.004)
                    leafy(d, rng, small, 0.0135)
    return d.object(cell)


def sprig(cell, seed, fan, reach):
    rng = random.Random(seed)
    d = Drawing()
    x0, y0, x1, y1 = [v * SIDE for v in CELLS[cell]]
    root = Vector(((x0 + x1) / 2, y0 + 0.004, 0))
    for a, k in fan:
        way = Vector((math.sin(a), math.cos(a), 0))
        twig = curve(root + Vector((0, 0, 0.004 * k)), way, (y1 - y0 - 0.026) * k, -a * 0.35, 8, 0.008)
        d.stick(twig, 0.0018, Vector(linear('#6d5546')))
        leafy(d, rng, twig, reach)
    return d.object(cell)


def holly(cell):
    """뾰족한 잎 두 장. 가운데 줄을 따라 접혀 있다"""
    d = Drawing()
    x0, y0, x1, y1 = [v * SIDE for v in CELLS[cell]]
    dark, light, vein = Vector(linear('#2f5444')), Vector(linear('#5c9068')), Vector(linear('#a9c79a'))
    for side in (-1, 1):
        root = Vector(((x0 + x1) / 2, (y0 + y1) / 2 - 0.004, 0))
        way = Vector((side, 0.16, 0)).normalized()
        across = Vector((-way.y, way.x, 0))
        length, count = 0.050, 40
        middle, left, right = [], [], []
        for i in range(count + 1):
            t = i / count
            p = root + way * length * t + across * 0.004 * math.sin(t * math.pi)
            body = 0.0135 * math.sin(min(1.0, t * 1.03) * math.pi) ** 0.75
            spike = abs(((t * 4.0 + 0.5) % 1) - 0.5) * 2
            w = max(0.0002, body * (0.66 + 0.55 * spike ** 2.2))
            middle.append(p + Vector((0, 0, 0.0010)))
            left.append(p + across * w + Vector((0, 0, 0.0055 * w / 0.0135)))
            right.append(p - across * w + Vector((0, 0, 0.0055 * w / 0.0135)))
        n = len(d.verts)
        for m, l, r in zip(middle, left, right):
            d.verts += [l, l.lerp(m, 0.93), m, r.lerp(m, 0.93), r]
            d.colors += [light, dark.lerp(light, 0.5), vein, dark.lerp(light, 0.3), light * 0.9]
        for i in range(count):
            for k in range(4):
                a = n + i * 5 + k
                d.faces.append((a, a + 1, a + 6, a + 5))
    return d.object(cell)


# ---------- 찍기 ----------
def _emit(name, build):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t = m.node_tree
    t.nodes.clear()
    out, e = t.nodes.new('ShaderNodeOutputMaterial'), t.nodes.new('ShaderNodeEmission')
    t.links.new(e.outputs[0], out.inputs[0])
    t.links.new(build(t), e.inputs[0])
    return m


def _shoot(size, samples, material, folder):
    scene = bpy.context.scene
    bpy.context.view_layer.material_override = material
    scene.cycles.samples = samples
    path = f'{folder}/shot.exr'
    scene.render.filepath = path
    bpy.ops.render.render(write_still=True)
    img = bpy.data.images.load(path, check_existing=False)
    img.colorspace_settings.name = 'Non-Color'
    out = pixels(img).copy()
    bpy.data.images.remove(img)
    os.remove(path)
    return out


def render_foliage(size, folder):
    scene = bpy.context.scene
    scene.render.resolution_x = scene.render.resolution_y = size
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = 'OPEN_EXR'
    scene.render.image_settings.color_mode = 'RGBA'
    scene.render.image_settings.color_depth = '32'
    scene.render.filter_size = 1.1
    cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam'))
    cam.data.type = 'ORTHO'
    cam.data.ortho_scale = SIDE
    cam.location = (SIDE / 2, SIDE / 2, 1)
    scene.collection.objects.link(cam)
    scene.camera = cam

    bough('bough_a', 3, 7, 0.094)
    bough('bough_b', 11, 6, 0.098)
    sprig('sprig', 5, [(0.0, 1.0), (0.42, 0.62), (-0.44, 0.60)], 0.0155)
    sprig('tuft', 8, [(0.0, 0.92), (0.34, 0.80), (-0.34, 0.82), (0.72, 0.50), (-0.72, 0.48)], 0.0155)
    holly('holly')

    def color(t):
        n = t.nodes.new('ShaderNodeAttribute')
        n.attribute_name = 'col'
        return n.outputs[0]

    def normal(t):
        g, k = t.nodes.new('ShaderNodeNewGeometry'), t.nodes.new('ShaderNodeVectorMath')
        k.operation = 'MULTIPLY_ADD'
        k.inputs[1].default_value = k.inputs[2].default_value = (0.5, 0.5, 0.5)
        t.links.new(g.outputs['Normal'], k.inputs[0])
        return k.outputs[0]

    def shade(t):
        n = t.nodes.new('ShaderNodeAmbientOcclusion')
        n.inputs['Distance'].default_value = 0.012
        n.samples = 12
        return n.outputs[0]
    got = [_shoot(size, n, _emit(name, make), folder) for name, make, n in (('col', color, 24), ('nor', normal, 24), ('occ', shade, 24))]
    log('가지 찍기 끝')
    return got


def _spread(rgb, alpha):
    """빈 곳을 가까운 색으로 채운다. 멀리서 작아질 때 가장자리에 검은 테가 생기지 않게 한다"""
    levels = [(rgb * alpha[..., None], alpha)]
    while levels[-1][1].shape[0] > 1:
        c, a = levels[-1]
        h = a.shape[0] // 2
        levels.append((c.reshape(h, 2, h, 2, -1).mean((1, 3)), a.reshape(h, 2, h, 2).mean((1, 3))))
    fill = levels[-1][0] / np.maximum(levels[-1][1], 1e-6)[..., None]
    for c, a in levels[-2::-1]:
        fill = fill.repeat(2, 0).repeat(2, 1)
        k = np.clip(a, 0, 1)[..., None]
        own = c / np.maximum(a, 1e-6)[..., None]
        fill = own * k + fill * (1 - k)
    return fill


# ---------- 종이 눈꽃 ----------
def flake(size, kind):
    """여섯 번 접어 오린 종이. 알파와 접힌 자국의 노말을 돌려준다"""
    n = size * 3
    y, x = np.mgrid[0:n, 0:n]
    x, y = (x + 0.5) / n * 2 - 1, (y + 0.5) / n * 2 - 1
    r, a = np.hypot(x, y), np.arctan2(x, y)
    wedge = np.pi / 6
    part = np.floor(a / wedge)
    f = a - part * wedge
    f = np.where(part % 2 == 0, f, wedge - f)       # 접은 종이 한 겹 안의 각도
    u, v = r * np.sin(f), r * np.cos(f)             # v는 접힌 줄을 따라, u는 거기서 떨어진 거리

    def spot(cu, cv, ru, rv=None, turn=0.0):
        du, dv = u - cu, v - cv
        c, s = math.cos(turn), math.sin(turn)
        return np.hypot((du * c + dv * s) / ru, (-du * s + dv * c) / (rv or ru)) - 1

    def dart(cv, deep, half):
        """접힌 줄에서 안쪽으로 파낸 마름모"""
        return u / deep + np.abs(v - cv) / half - 1

    def slit(cv, deep, half):
        """반대쪽 접힌 줄에서 파낸 마름모"""
        w = r * np.sin(wedge - f)
        q = r * np.cos(wedge - f)
        return w / deep + np.abs(q - cv) / half - 1
    if kind == 0:
        edge = 0.93 - 0.20 * f / wedge - 0.05 * np.abs(np.sin(f / wedge * np.pi * 2.0))
        cuts = [dart(0.20, 0.050, 0.075), dart(0.47, 0.105, 0.105), dart(0.74, 0.070, 0.085), slit(0.36, 0.070, 0.085), slit(0.62, 0.085, 0.090), spot(0.215, 0.665, 0.030), spot(0.060, 0.330, 0.018)]
    elif kind == 1:
        edge = 0.95 - 0.33 * (f / wedge) ** 0.8
        edge = np.maximum(edge, 0.64 + 0.0 * f)
        cuts = [spot(0.0, 0.17, 0.045, 0.060), dart(0.40, 0.085, 0.120), spot(0.0, 0.60, 0.055, 0.045), dart(0.80, 0.055, 0.060), slit(0.27, 0.050, 0.070), slit(0.52, 0.100, 0.075), spot(0.170, 0.520, 0.024, 0.050, 0.5), spot(0.115, 0.735, 0.020, 0.040, -0.6)]
    else:
        edge = 0.80 + 0.13 * np.cos(f / wedge * np.pi)
        cuts = [dart(0.26, 0.060, 0.100), dart(0.58, 0.120, 0.080), slit(0.20, 0.035, 0.045), slit(0.44, 0.080, 0.105), slit(0.70, 0.050, 0.060), spot(0.090, 0.420, 0.024), spot(0.185, 0.600, 0.022), spot(0.075, 0.760, 0.030, 0.022), spot(0.0, 0.0, 0.050)]
    alpha = (r < edge) & np.all([c > 0 for c in cuts], axis=0)
    # 접힌 줄이 산과 골로 번갈아 솟는다
    slope = np.where(part % 2 == 0, 1.0, -1.0) * 0.30
    tx, ty = np.cos(a), -np.sin(a)
    normal = np.stack([tx * slope, ty * slope, np.ones_like(tx)], -1)
    normal /= np.linalg.norm(normal, axis=-1, keepdims=True)
    small = lambda q: q.reshape(size, 3, size, 3, *q.shape[2:]).mean((1, 3))
    return small(alpha.astype(np.float32)), small(normal.astype(np.float32))


def bake_cutout(folder, size=1024):
    os.makedirs(folder, exist_ok=True)
    color, normal, occ = render_foliage(size, folder)
    alpha = np.clip(color[..., 3], 0, 1)
    safe = np.maximum(alpha, 1e-4)[..., None]
    rgb, nor, ao = color[..., :3] / safe, normal[..., :3] / safe, (occ[..., :1] / safe)[..., 0]
    ao = np.where(alpha > 0.01, np.clip(ao, 0, 1), 1.0)
    rough = np.full_like(ao, 0.62)
    x0, y0, x1, y1 = [round(v * size) for v in CELLS['holly']]
    rough[y0:y1, x0:x1] = 0.34
    for k in range(3):
        x0, y0, x1, y1 = [round(v * size) for v in CELLS[f'flake_{k}']]
        n = min(x1 - x0, y1 - y0)
        a, q = flake(n, k)
        alpha[y0:y0 + n, x0:x0 + n] = a
        rgb[y0:y0 + n, x0:x0 + n] = linear('#f8f7f4')
        nor[y0:y0 + n, x0:x0 + n] = q * 0.5 + 0.5
        rough[y0:y0 + n, x0:x0 + n] = 0.85
    # 속은 어둡고 끝은 밝게. 그늘을 색에도 섞어 그림처럼 보이게 한다
    shade = (1 - ao)[..., None] * 0.62
    rgb = rgb * (1 - shade + shade * np.array((0.42, 0.52, 0.60), dtype=np.float32))
    rgb = _spread(np.clip(rgb, 0, 1), alpha)
    nor = _spread(np.clip(nor, 0, 1), alpha)
    save_png(f'{folder}/xmas_cutout_albedo.png', to_srgb(rgb), alpha)
    save_png(f'{folder}/xmas_cutout_normal.png', nor)
    orm = np.stack([ao, rough, np.zeros_like(ao)], -1)
    half = size // 2
    save_png(f'{folder}/xmas_cutout_orm.png', orm.reshape(half, 2, half, 2, 3).mean((1, 3)))
    log(f'오려 쓰는 그림 저장 (칠해진 자리 {100 * (alpha > 0.5).mean():.0f}%)')


# ---------- 성에 ----------
def bake_frost(folder, size=1024):
    """창 한 칸의 성에. R,G=노말의 x,y, B=두께, A=자라는 순서(가장자리가 먼저다)"""
    rng = random.Random(12)
    n = size * 2
    thick = np.zeros((n, n), np.float32)
    when = np.full((n, n), 1.0, np.float32)

    def draw(ax, ay, bx, by, wide, power, t):
        pad = wide * 2.2
        x0, x1 = int(max(0, min(ax, bx) - pad)), int(min(n, max(ax, bx) + pad + 1))
        y0, y1 = int(max(0, min(ay, by) - pad)), int(min(n, max(ay, by) + pad + 1))
        if x1 <= x0 or y1 <= y0:
            return
        yy, xx = np.mgrid[y0:y1, x0:x1].astype(np.float32)
        dx, dy = bx - ax, by - ay
        k = np.clip(((xx - ax) * dx + (yy - ay) * dy) / max(1e-6, dx * dx + dy * dy), 0, 1)
        d = np.hypot(xx - ax - k * dx, yy - ay - k * dy) / wide
        v = power * np.clip(1 - d, 0, 1) ** 0.8
        spot = thick[y0:y1, x0:x1]
        fresh = v > spot
        spot[fresh] = v[fresh]
        time = when[y0:y1, x0:x1]
        early = (v > 0.02) & (t < time)
        time[early] = t

    def fern(x, y, angle, length, wide, power, t, depth):
        """휘며 자라는 얼음 잎. 마디마다 두 갈래로 갈라진다"""
        steps = max(4, int(length / (9 if depth == 0 else 7)))
        bend = rng.uniform(-0.9, 0.9) / steps * (1.0 if depth == 0 else 0.5)
        pace = length / steps
        for i in range(steps):
            k = i / steps
            nx, ny = x + math.cos(angle) * pace, y + math.sin(angle) * pace
            w = wide * (1 - 0.75 * k)
            draw(x, y, nx, ny, max(1.2, w), power * (1 - 0.35 * k), min(0.98, t))
            x, y = nx, ny
            angle += bend + rng.uniform(-0.03, 0.03)
            t += pace / n * 1.5
            if depth < 2 and i > 0 and i % (2 if depth == 0 else 3) == 0:
                for s in (-1, 1):
                    if rng.random() < 0.88:
                        fern(x, y, angle + s * rng.uniform(0.80, 1.05), length * (0.34 if depth == 0 else 0.30) * (1 - 0.65 * k) * rng.uniform(0.7, 1.2), wide * 0.55, power * 0.86, t, depth + 1)
    # 아래쪽과 모서리에 많이, 가운데로는 드물게 뻗는다
    for i in range(74):
        side = rng.choices((0, 1, 2, 3), (6, 3, 3, 1))[0]
        q = rng.random()
        corner = abs(q - 0.5) * 2
        size_ = n * (0.07 + 0.20 * corner ** 1.6 + 0.05 * rng.random()) * (1.0 if side == 0 else 0.8)
        x, y, a = ((q * n, 0, math.pi / 2), (0, q * n, 0.0), (n, q * n, math.pi), (q * n, n, -math.pi / 2))[side]
        fern(x, y, a + rng.uniform(-0.7, 0.7), size_, 5.0, rng.uniform(0.6, 0.95), 0.02 + 0.1 * rng.random(), 0)
    # 가장자리의 뽀얀 살얼음
    yy, xx = np.mgrid[0:n, 0:n].astype(np.float32) / n
    border = np.minimum(np.minimum(xx, 1 - xx) * 1.25, np.minimum(yy * 0.75, (1 - yy) * 1.9))
    noise = _noise(n, 26, 5) * 0.6 + _noise(n, 90, 6) * 0.4
    haze = np.clip(1 - border / (0.095 + 0.10 * noise), 0, 1) ** 1.3
    grain = _noise(n, 420, 7)
    film = haze * (0.50 + 0.35 * grain)
    level = np.maximum(thick, film)
    when = np.minimum(when, np.where(haze > 0.01, np.clip(border * 3.2, 0, 1), 1.0))
    small = lambda q: q.reshape(size, 2, size, 2).mean((1, 3))
    height = small(level * 0.7 + thick * 0.5)
    level, when = small(level), small(when)
    # 먼저 자란 자리의 순서를 둘레로 조금 번지게 해서 얼음이 끊겨 자라지 않게 한다
    gy, gx = np.gradient(height)
    nx, ny = -gx * 7.0, -gy * 7.0
    k = np.sqrt(nx * nx + ny * ny + 1)
    out = np.stack([nx / k * 0.5 + 0.5, ny / k * 0.5 + 0.5, np.clip(level, 0, 1)], -1)
    save_png(f'{folder}/xmas_frost.png', out.astype(np.float32), np.clip(when, 0, 1).astype(np.float32))
    log(f'성에 저장 (덮인 자리 {100 * (level > 0.08).mean():.0f}%)')


def _noise(n, cells, seed):
    """부드러운 얼룩. 0~1"""
    g = np.random.default_rng(seed).random((cells + 2, cells + 2), dtype=np.float32)
    at = np.linspace(0, cells, n, endpoint=False, dtype=np.float32)
    i = at.astype(int)
    f = at - i
    f = f * f * (3 - 2 * f)
    a = g[i][:, i] * (1 - f)[None] + g[i][:, i + 1] * f[None]
    b = g[i + 1][:, i] * (1 - f)[None] + g[i + 1][:, i + 1] * f[None]
    return a * (1 - f)[:, None] + b * f[:, None]

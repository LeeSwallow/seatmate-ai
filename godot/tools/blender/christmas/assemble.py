"""바늘잎 카드와 구워 둔 장식을 모아 나무, 책상 나무, 리스, 가랜드를 짠다.

- 카드의 노말은 나무 바깥쪽으로 눕혀, 낱장이 보이지 않고 한 덩어리로 부드럽게 빛을 받게 한다
- 정점 색은 속으로 갈수록 어두워지는 그늘이다. 둘째 UV의 x는 흔들리는 정도, y는 잎마다 다른 색이다
- 전구 자리는 props.json의 lights에 적어 두고, 전구는 Godot에서 한꺼번에 그린다
"""
import json
import math
import os
import random
import struct

import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

import kit
from kit.export import _outside_textures
from kit.shapes import UP

from cutout import CELLS, SIDE

CUTOUT, DESK, GIFTS = 'xmas_cutout', 'xmas_desk', 'xmas_gifts'


def turn(x=0.0, y=0.0, z=0.0):
    return Euler((x, y, z)).to_matrix().to_4x4()


def move(x, y, z):
    return Matrix.Translation((x, y, z))


class Bunch:
    """한 모델이 될 면을 모은다. 좌표는 y가 위인 게임 좌표다"""

    def __init__(self):
        self.verts, self.normals, self.colors, self.extra, self.faces, self.uvs, self.slots = [], [], [], [], [], [], []

    def card(self, cell, spot, length, wide=1.0, bend=0.0, fold=0.0, segs=3, normal=None, shade=None, hue=0.5, sway=1.0, flip=False):
        """줄기가 +y로 뻗는 카드. bend는 끝이 뒤(-z)로 휘는 정도, fold는 가운데 줄을 따라 접힌 정도"""
        u0, v0, u1, v1 = CELLS[cell]
        w = (u1 - u0) / (v1 - v0) * length * wide
        inset = 0.003
        u0, u1, v1 = u0 + inset, u1 - inset, v1 - inset
        if flip:
            u0, u1 = u1, u0
        n = len(self.verts)
        flat = (spot.to_3x3() @ Vector((0, 0, 1))).normalized()
        for i in range(segs + 1):
            t = i / segs
            a = bend * t
            y = length * (math.sin(a) / bend if abs(bend) > 1e-4 else t)
            z = -length * ((1 - math.cos(a)) / bend if abs(bend) > 1e-4 else 0.0)
            for k in (-1, 0, 1):
                p = spot @ Vector((k * w / 2, y, z - abs(k) * fold * w / 2))
                self.verts.append(p)
                self.normals.append((normal(p, flat) if normal else flat).normalized())
                self.colors.append(shade(p, t) if shade else 1.0)
                self.extra.append((sway * t, hue))
        for i in range(segs):
            for k in (0, 1):
                a = n + i * 3 + k
                self.faces.append((a, a + 1, a + 4, a + 3))
                self.uvs.append([(u0 + (u1 - u0) * (kk / 2), v0 + (v1 - v0) * (ii / segs)) for kk, ii in ((k, i), (k + 1, i), (k + 1, i + 1), (k, i + 1))])
                self.slots.append(CUTOUT)

    def solid(self, source, spot, slot, scale=1.0):
        """구워 둔 장식을 옮겨 붙인다."""
        me = source.data
        where = spot @ Matrix.Scale(scale, 4) @ UP.inverted() @ source.matrix_world
        turn3 = where.to_3x3().normalized()
        uv = me.uv_layers['uv'].data
        corner = me.corner_normals
        for poly in me.polygons:
            n = len(self.verts)
            for i in poly.loop_indices:
                self.verts.append(where @ me.vertices[me.loops[i].vertex_index].co)
                self.normals.append((turn3 @ Vector(corner[i].vector)).normalized())
                self.colors.append(1.0)
                self.extra.append((0.0, 0.5))
            self.faces.append(tuple(range(n, n + len(poly.loop_indices))))
            self.uvs.append([tuple(uv[i].uv) for i in poly.loop_indices])
            self.slots.append(slot)

    def object(self, name):
        me = bpy.data.meshes.new(name)
        me.from_pydata([tuple(UP @ v) for v in self.verts], [], self.faces)
        layer = me.uv_layers.new(name='uv')
        layer.data.foreach_set('uv', [c for face in self.uvs for uv in face for c in uv])
        more = me.uv_layers.new(name='extra')
        more.data.foreach_set('uv', [c for face in self.faces for i in face for c in self.extra[i]])
        color = me.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT')
        color.data.foreach_set('color', [c for v in self.colors for c in (v, v, v, 1.0)])
        me.color_attributes.active_color = color
        slots = []
        for s in self.slots:
            if s not in slots:
                slots.append(s)
                me.materials.append(bpy.data.materials.get(s) or bpy.data.materials.new(s))
        me.polygons.foreach_set('material_index', [slots.index(s) for s in self.slots])
        me.shade_smooth()
        me.normals_split_custom_set_from_vertices([tuple(UP.to_3x3() @ n) for n in self.normals])
        o = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(o)
        weld(o)
        return o


def weld(o):
    """장식의 떨어진 점을 도로 붙인다. 노말과 UV가 같은 점만 합쳐진다(내보낼 때 다시 갈라진다)"""
    o.data.validate(clean_customdata=False)


def export(path, objects):
    bpy.ops.object.select_all(action='DESELECT')
    used = {m.name for o in objects for m in o.data.materials}
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=path, export_format='GLB', use_selection=True, export_yup=True, export_animations=False, export_materials='EXPORT',
                              export_tangents=False, export_extras=False, export_vertex_color='ACTIVE', export_all_vertex_colors=False)
    _outside_textures(path, {name: (f'../textures/{name}', False) for name in used})
    _masked(path)
    kit.log(os.path.basename(path) + ': ' + ', '.join(f'{o.name} {kit.tri_count(o)}' for o in objects))


def _masked(path):
    """오려 쓰는 재질에 알파와 양면 표시를 한다"""
    with open(path, 'rb') as f:
        data = f.read()
    size = struct.unpack('<I', data[12:16])[0]
    doc = json.loads(data[20:20 + size])
    for m in doc['materials']:
        if m['name'] == CUTOUT:
            m.update(alphaMode='MASK', alphaCutoff=0.4, doubleSided=True)
    text = json.dumps(doc, separators=(',', ':')).encode()
    text += b' ' * (-len(text) % 4)
    rest = data[20 + size:]
    with open(path, 'wb') as f:
        f.write(struct.pack('<III', 0x46546C67, 2, 20 + len(text) + len(rest)) + struct.pack('<II', len(text), 0x4E4F534A) + text + rest)


def load(cache):
    """구워 둔 장식. 이름 → [LOD0, LOD1]"""
    out = {}
    for name in ('gifts', 'desk'):
        with bpy.data.libraries.load(f'{cache}/{name}.blend') as (source, target):
            target.objects = [o for o in source.objects if '_LOD' in o]
        for o in target.objects:
            base, level = o.name.rsplit('_LOD', 1)
            out.setdefault(base, {})[int(level[0])] = o
            o.name = o.data.name = 'source_' + o.name
    return {k: [v[0], v.get(1, v[0])] for k, v in out.items()}


# ---------- 나무 ----------
def tree(deco, level, *, seed, base, top, radius, rows, most, least, cells, leaf, balls, spin=0.0, pot, pot_slot, scale=1.0, star=1.0, lights=0, turns=5.0):
    rng = random.Random(seed)
    b = Bunch()
    segs = 3 if level == 0 else 1
    tall = top - base

    def width(y):
        k = max(0.0, min(1.0, (top - y) / tall))
        return radius * (k ** 0.86) * (0.96 + 0.04 * math.sin(k * 21))

    def normal(p, flat):
        out = Vector((p.x, 0, p.z))
        out = out.normalized() if out.length > 1e-5 else Vector((0, 1, 0))
        face = flat if flat.dot(out + Vector((0, 0.6, 0))) > 0 else -flat
        return out + Vector((0, 0.55, 0)) + face * 0.30

    def shade(p, t):
        near = math.hypot(p.x, p.z) / max(0.02, width(p.y))
        return max(0.30, min(1.0, 0.30 + 0.78 * near ** 1.25))
    for i in range(rows):
        t = i / (rows - 1)
        y = base + tall * (0.085 + 0.76 * t ** 0.92)
        # 겹마다 (뻗는 거리, 기운 각도, 개수, 높이). 옆에서 봐도 잎의 넓은 면이 보이게 바깥 겹은 아래로 드리운다
        for ring, (reach, lean, count_k, up) in enumerate(((1.0, -30, 1.0, 0.0), (0.88, -8, 0.8, 0.34), (0.64, 24, 0.55, 0.62))):
            y2 = y + up * tall / rows
            count = max(3, round((most + (least - most) * t) * count_k))
            for j in range(count):
                a = (j + 0.5 * (i % 2) + 0.31 * ring) / count * math.tau + rng.uniform(-0.14, 0.14) + i * 0.7
                pitch = math.radians(lean + 34 * t ** 1.4 + rng.uniform(-9, 9))
                low = y2 + 0.5 * width(y2) * math.sin(min(0.0, pitch))
                r = width(low) * reach * rng.uniform(0.92, 1.05)
                length = max(leaf[0], min(leaf[1], r * 0.94 / max(0.6, math.cos(pitch))))
                # +y가 줄기이므로 바깥쪽으로 눕힌다. 드리운 가지도 끝은 살짝 들린다
                spot = move(0, y2, 0) @ turn(0, math.pi / 2 - a, 0) @ move(0, 0, max(0.0, r - length * math.cos(pitch))) @ turn(math.pi / 2 - pitch, 0, 0) @ turn(0, rng.uniform(-0.35, 0.35) * (1 + ring), 0)
                b.card(rng.choice(cells), spot, length, rng.uniform(0.95, 1.15), bend=rng.uniform(-0.55, -0.20) if lean < 0 else rng.uniform(0.1, 0.3), fold=0.25, segs=segs, normal=normal, shade=shade, hue=rng.random(), flip=rng.random() < 0.5)
    b.solid(deco['core'][level], move(0, base + tall * 0.02, 0) @ Matrix.Diagonal((radius * 0.42, tall * 0.80, radius * 0.42, 1.0)), DESK)
    # 꼭대기의 어린 가지
    for j in range(7):
        a = j / 7 * math.tau * 2
        spot = move(0, top - tall * (0.17 - 0.012 * j), 0) @ turn(0, a, 0) @ turn(0.62 - 0.07 * j, 0, 0)
        b.card('sprig', spot, max(leaf[0], tall * 0.145), 0.95, bend=-0.15, fold=0.2, segs=1, normal=normal, shade=lambda p, t: 0.85, hue=rng.random())
    b.solid(deco[pot][level], Matrix(), pot_slot)

    # 장식은 황금각으로 돌려 놓아 어느 쪽에서 봐도 고르다
    kinds = balls['kinds']
    count = balls['count']
    for i in range(count):
        t = (i + 0.5) / count
        y = base + tall * (0.045 + 0.80 * (1 - math.sqrt(1 - t * 0.985)))
        a = i * 2.39996 + rng.uniform(-0.16, 0.16)
        r = width(y) * rng.uniform(0.86, 0.95)
        name = kinds[i % len(kinds)]
        size = balls['size'] * rng.uniform(0.90, 1.08) * (1 - 0.18 * t)
        spot = move(math.cos(a) * r, y, math.sin(a) * r) @ turn(0, math.pi / 2 - a + (rng.uniform(-0.3, 0.3)), 0)
        b.solid(deco[name][level], spot, DESK, size)
    if star: # 큰 트리의 별은 따로 단다. 하린과 함께 다는 이벤트가 있다
        b.solid(deco['topper'][level], move(0, top - 0.026 * star, 0) @ turn(0, spin, 0), DESK, star)

    # 전구 줄은 아래에서 위로 감아 올라간다
    path = []
    for i in range(lights):
        t = (i + 0.5) / max(1, lights)
        y = base + tall * (0.04 + 0.86 * (1 - math.sqrt(1 - t * 0.98)))
        a = t * turns * math.tau * (1.0) + 0.5
        r = width(y) * 0.985
        path.append([round(math.cos(a) * r, 4), round(y + 0.010 * math.sin(i * 1.7) * scale, 4), round(math.sin(a) * r, 4)])
    return b, path


def big_tree(deco, level):
    return tree(deco, level, seed=4, base=0.235, top=1.250, radius=0.385, rows=10, most=11, least=5, cells=('bough_a', 'bough_b'), leaf=(0.15, 0.36), pot='basket', pot_slot=GIFTS,
                balls=dict(count=46, size=1.0, kinds=['orn_red', 'orn_gold', 'orn_cream', 'orn_star', 'orn_teal', 'orn_red', 'orn_glitter', 'orn_drop', 'orn_band', 'orn_candy', 'orn_gold', 'orn_cream', 'pinecone']), star=0, lights=74, turns=6.5)


def desk_tree(deco, level):
    return tree(deco, level, seed=9, base=0.066, top=0.318, radius=0.098, rows=6, most=8, least=4, cells=('sprig', 'tuft'), leaf=(0.050, 0.100), pot='mini_pot', pot_slot=DESK,
                balls=dict(count=17, size=0.42, kinds=['orn_red', 'orn_gold', 'orn_cream', 'orn_red', 'orn_glitter', 'orn_teal']), scale=0.3, star=0.42, lights=24, turns=4.0)


# ---------- 리스 ----------
def wreath(deco, level):
    rng = random.Random(21)
    b = Bunch()
    ring = 0.125
    segs = 2 if level == 0 else 1

    def core(p):
        a = math.atan2(p.y, p.x)
        return Vector((math.cos(a) * ring, math.sin(a) * ring, 0.0))

    def normal(p, flat):
        out = p - core(p)
        return (out.normalized() if out.length > 1e-5 else Vector((0, 0, 1))) * 0.7 + Vector((0, 0.15, 0.9))

    def shade(p, t):
        return max(0.35, min(1.0, 0.42 + (p - core(p)).length / 0.075))
    count = 28
    for layer, (lean, lift, length, cell) in enumerate(((0.46, 0.22, 0.098, 'tuft'), (-0.42, 0.24, 0.084, 'tuft'), (0.04, 0.55, 0.096, 'sprig'))):
        for i in range(count if layer < 2 else count - 6):
            a = (i + 0.33 * layer) / (count if layer < 2 else count - 6) * math.tau
            at = Vector((math.cos(a) * ring, math.sin(a) * ring, 0.008 + 0.006 * layer))
            # 줄기가 둘레를 따라 돌면서 바깥이나 안쪽으로 벌어진다. 카드의 앞면은 +z를 본다
            spot = move(*at) @ turn(0, 0, a - lean + rng.uniform(-0.22, 0.22)) @ turn(lift + rng.uniform(-0.1, 0.12), 0, 0) @ turn(0, rng.uniform(-0.7, 0.7), 0)
            b.card(cell, spot, length * rng.uniform(0.82, 1.15), 1.0, bend=0.35, fold=0.18, segs=segs, normal=normal, shade=shade, hue=rng.random(), sway=0.2, flip=rng.random() < 0.5)
    front = lambda a, r, z: move(math.cos(a) * r, math.sin(a) * r, z)
    for a, r in ((2.35, 0.128), (0.62, 0.122), (-0.55, 0.128), (3.72, 0.126)):
        b.card('holly', front(a, r, 0.050) @ turn(0, 0, a + 0.9) @ move(0, -0.025, 0), 0.052, 1.05, segs=1, normal=lambda p, f: Vector((0, 0.3, 1)), hue=0.5, sway=0.0)
        b.solid(deco['berries'][level], front(a, r, 0.054) @ turn(0, 0, a), DESK, 1.15)
    for a, tilt in ((1.45, 0.5), (3.05, -0.4), (-0.02, 0.3)):
        b.solid(deco['pinecone'][level], front(a, 0.125, 0.052) @ turn(0.9, 0, a + tilt) @ move(0, 0.022, 0), DESK, 1.0)
    for a, name in ((1.02, 'orn_gold'), (2.75, 'orn_red'), (0.28, 'orn_red'), (1.95, 'orn_gold'), (3.40, 'orn_gold')):
        b.solid(deco[name][level], front(a, 0.127, 0.048) @ turn(0.5, 0, 0) @ move(0, 0.014, 0), DESK, 0.52)
    b.solid(deco['bow_big'][level], move(0, -ring - 0.002, 0.045), DESK, 1.18)
    return b, [[round(math.cos(a) * 0.128, 4), round(math.sin(a) * 0.128, 4), 0.056] for a in [math.tau * (i + 0.5) / 14 for i in range(14)] if abs(a - math.tau * 0.75) > 0.35]


# ---------- 가랜드 ----------
def garland(deco, level, sag, seed):
    """길이 1m. 양 끝이 이어지도록 끝까지 같은 굵기로 채운다. sag는 가운데가 처지는 깊이"""
    rng = random.Random(seed)
    b = Bunch()
    segs = 2 if level == 0 else 1
    drop = lambda x: -sag * (1 - (2 * x) ** 2)
    slope = lambda x: 8 * sag * x

    def normal(p, flat):
        x = max(-0.5, min(0.5, p.x))
        out = Vector((0, p.y - drop(x), p.z))
        return (out.normalized() if out.length > 1e-4 else Vector((0, 1, 0))) * 0.8 + Vector((0, 0.45, 0.35))

    def shade(p, t):
        x = max(-0.5, min(0.5, p.x))
        return max(0.35, min(1.0, 0.36 + math.hypot(p.y - drop(x), p.z) / 0.060))
    count = 23
    for i in range(count):
        x = -0.5 + (i + 0.5) / count
        for k in range(5):
            around = k / 5 * math.tau + i * 0.9 + rng.uniform(-0.25, 0.25)
            way = 1 if (i + k) % 2 else -1
            out = rng.uniform(0.45, 0.72)
            # 줄기를 따라 눕힌 다음, 둘레로 돌리고 바깥으로 조금 벌린다
            spot = move(x, drop(x), 0) @ turn(0, 0, math.atan(slope(x))) @ turn(around, 0, 0) @ turn(0, 0, -math.pi / 2 * way + out * way) @ turn(0, rng.uniform(-0.6, 0.6), 0)
            b.card(rng.choice(('sprig', 'tuft')), spot, rng.uniform(0.078, 0.102), 0.95, bend=0.25, fold=0.2, segs=segs, normal=normal, shade=shade, hue=rng.random(), sway=0.15, flip=rng.random() < 0.5)
    for x, name, size in ((-0.36, 'orn_red', 0.60), (-0.12, 'orn_gold', 0.55), (0.14, 'orn_cream', 0.55), (0.37, 'orn_red', 0.55)):
        b.solid(deco[name][level], move(x, drop(x) - 0.006, 0.042) @ turn(-0.25, 0, 0), DESK, size)
    for x in (-0.24, 0.25):
        b.card('holly', move(x, drop(x) + 0.006, 0.048) @ turn(-0.4, 0, 0.3) @ move(0, -0.022, 0), 0.046, 1.05, segs=1, normal=lambda p, f: Vector((0, 0.5, 1)), sway=0.0)
        b.solid(deco['berries'][level], move(x, drop(x) + 0.008, 0.052), DESK, 0.95)
    for x, a in ((0.02, 0.6), (-0.46, -0.5)):
        b.solid(deco['pinecone'][level], move(x, drop(x) + 0.004, 0.046) @ turn(0.4, 0, a) @ move(0, 0.02, 0), DESK, 0.85)
    return b, [[round(x, 4), round(drop(x) + 0.012 * math.sin(i * 2.1), 4), round(0.046 + 0.008 * math.cos(i * 1.3), 4)] for i, x in enumerate([-0.5 + (j + 0.5) / 12 for j in range(12)])]


MODELS = {
    'tree': big_tree,
    'desk_tree': desk_tree,
    'wreath': wreath,
    'garland': lambda deco, level: garland(deco, level, 0.0, 31),
    'garland_swag': lambda deco, level: garland(deco, level, 0.13, 47),
}
BOXES = {'tree': dict(size=[0.62, 1.25, 0.62], at=[0, 0.62, 0]), 'desk_tree': dict(size=[0.17, 0.35, 0.17], at=[0, 0.17, 0])}


def build_all(out, cache):
    deco = load(cache)
    facts = {}
    for name, make in MODELS.items():
        lods, path = [], []
        for level in (0, 1):
            bunch, path = make(deco, level)
            lods.append(bunch.object(f'{name}_LOD{level}'))
        export(f'{out}/models/{name}.glb', lods)
        facts[name] = dict(atlas=CUTOUT, triangles=[kit.tri_count(o) for o in lods], collision=[BOXES[name]] if name in BOXES else [], lights=path)
    # 매다는 장식 하나하나도 따로 쓸 수 있게 낸다(꾸미기 이벤트에서 손에 드는 것)
    for name in ('orn_red', 'orn_gold', 'orn_star', 'topper', 'bow_big'):
        lods = []
        for level in (0, 1):
            b = Bunch()
            b.solid(deco[name][level], Matrix(), DESK)
            lods.append(b.object(f'{name}_LOD{level}'))
        export(f'{out}/models/{name}.glb', lods)
        facts[name] = dict(atlas=DESK, triangles=[kit.tri_count(o) for o in lods], collision=[])
    return facts

"""모양 만들기. 좌표는 Godot과 같다(미터, y가 위, 앞이 +z).

조각마다 촘촘한 모델(굽는 용)과 가벼운 모델(게임용)을 같은 자리에 함께 만든다.
at에 자리를 여러 개 주면 첫째만 굽고 나머지는 같은 그림을 나눠 쓴다.
"""
import math
import random

import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

UP = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))  # y가 위인 좌표를 Blender 좌표로
AXES = {'+x': (1, 0, 0), '-x': (-1, 0, 0), '+y': (0, 1, 0), '-y': (0, -1, 0), '+z': (0, 0, 1), '-z': (0, 0, -1)}


def place(spec):
    if isinstance(spec, Matrix):
        return spec
    spec = tuple(spec) + (0,) * (6 - len(spec))
    return Matrix.Translation(spec[:3]) @ Euler(spec[3:6], 'XYZ').to_matrix().to_4x4()


def places(at):
    if isinstance(at, Matrix) or isinstance(at[0], (int, float)):
        return [place(at)]
    return [place(a) for a in at]


# ---------- 모양 함수. level은 'high' 또는 'low' ----------
def _edge_layer(bm):
    return bm.faces.layers.float.get('edge') or bm.faces.layers.float.new('edge')


def box(w, h, d, bevel=0.004, seg=4, taper=1.0, low_seg=1):
    def make(level):
        bm = bmesh.new()
        layer = _edge_layer(bm)
        bmesh.ops.create_cube(bm, size=1)
        for v in bm.verts:
            k = taper if v.co.y > 0 else 1.0
            v.co = Vector((v.co.x * w * k, v.co.y * h, v.co.z * d * k))
        r = min(bevel, w * 0.49, h * 0.49, d * 0.49)
        n = seg if level == 'high' else low_seg
        if n and r > 0:
            # 가벼운 쪽은 모서리를 한 번만 깎고, 둥근 느낌은 노말맵이 낸다
            out = bmesh.ops.bevel(bm, geom=list(bm.edges), offset=r if level == 'high' else r * 0.8, segments=n, profile=0.5, affect='EDGES')
            for f in out['faces']:
                f[layer] = 1.0
        return bm
    return make


def lathe(profile, sides=14, high_sides=48, caps=True):
    """[(반지름, 높이)...]를 돌려 만든다."""
    def make(level):
        bm = bmesh.new()
        _edge_layer(bm)
        uv = bm.loops.layers.uv.new('uv')
        n = high_sides if level == 'high' else sides
        rows, run = [], [0.0]
        for (a, b) in zip(profile, profile[1:]):
            run.append(run[-1] + math.dist(a, b))
        wide = max(r for r, _ in profile) * 2 * math.pi
        for r, y in profile:
            rows.append([bm.verts.new((math.cos(i / n * math.tau) * r, y, math.sin(i / n * math.tau) * r)) for i in range(n)] if r > 1e-6 else [bm.verts.new((0, y, 0))])
        for j, (lo, hi) in enumerate(zip(rows, rows[1:])):
            for i in range(n):
                k = (i + 1) % n
                a = [lo[i % len(lo)], hi[i % len(hi)], hi[k % len(hi)], lo[k % len(lo)]]
                at = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]
                keep = [q for q in range(4) if a[q] not in a[:q]]
                if len(keep) < 3:
                    continue
                f = bm.faces.new([a[q] for q in keep])
                for loop, q in zip(f.loops, keep):
                    loop[uv].uv = (at[q][0] / n * wide, run[at[q][1]])
        if caps:
            for row, flip in ((rows[0], False), (rows[-1], True)):
                if len(row) > 2:
                    f = bm.faces.new(row[::-1] if flip else row)
                    for loop in f.loops:
                        loop[uv].uv = (loop.vert.co.x - 9 - 3 * flip, loop.vert.co.z)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return bm
    make.own_uv = True
    return make


def cyl(r, h, r2=None, bevel=0.002, sides=14, high_sides=48):
    """바닥이 y=0인 원기둥"""
    r2 = r if r2 is None else r2
    b = min(bevel, h * 0.4, r * 0.4, r2 * 0.4)
    fine = [(r - b, 0)] + [(r - b + b * math.sin(a), b - b * math.cos(a)) for a in (0.5, 1.0, 1.57)] + [(r2 - b + b * math.cos(a), h - b + b * math.sin(a)) for a in (0, 0.5, 1.0)] + [(r2 - b, h)]
    rough = [(r - b, 0), (r, b), (r2, h - b), (r2 - b, h)] if b > 0 else [(r, 0), (r2, h)]
    high, low = lathe(fine, sides, high_sides), lathe(rough, sides, high_sides)

    def make(level):
        return (high if level == 'high' else low)(level)
    make.own_uv = True
    return make


def _round_path(points, bend, steps):
    pts = [Vector(p) for p in points]
    if bend <= 0 or len(pts) < 3:
        return pts
    out = [pts[0]]
    for a, b, c in zip(pts, pts[1:], pts[2:]):
        u, v = (a - b), (c - b)
        r = min(bend, u.length * 0.49, v.length * 0.49)
        p, q = b + u.normalized() * r, b + v.normalized() * r
        for i in range(steps + 1):
            t = i / steps
            out.append(p.lerp(b, t).lerp(b.lerp(q, t), t))
    out.append(pts[-1])
    return out


def tube(points, r, sides=8, bend=0.03, high_sides=20, closed=False, steps=3, flat=1.0):
    """점을 이은 관. bend는 꺾이는 곳의 둥글기, flat은 단면을 누르는 비율"""
    def make(level):
        bm = bmesh.new()
        _edge_layer(bm)
        uv = bm.loops.layers.uv.new('uv')
        n = high_sides if level == 'high' else sides
        path = _round_path(points, bend, 9 if level == 'high' else steps)
        path = [p for i, p in enumerate(path) if i == 0 or (p - path[i - 1]).length > 1e-5]
        count = len(path)
        tangent = []
        for i in range(count):
            ahead = path[(i + 1) % count] if closed or i < count - 1 else path[i]
            back = path[i - 1] if closed or i else path[i]
            tangent.append((ahead - back).normalized())
        side = tangent[0].cross(Vector((0, 1, 0))).normalized() if abs(tangent[0].y) < 0.9 else Vector((1, 0, 0))
        rings, run, length = [], [], 0.0
        for i, (p, t) in enumerate(zip(path, tangent)):
            side = (side - t * side.dot(t)).normalized()
            up = t.cross(side)
            rings.append([bm.verts.new(p + side * math.cos(k / n * math.tau) * r + up * math.sin(k / n * math.tau) * r * flat) for k in range(n)])
            length += (p - path[i - 1]).length if i else 0
            run.append(length)
        for i in range(count if closed else count - 1):
            j = (i + 1) % count
            top = run[j] if j else length + (path[0] - path[-1]).length
            for k in range(n):
                q = (k + 1) % n
                f = bm.faces.new((rings[i][k], rings[i][q], rings[j][q], rings[j][k]))
                for loop, (a, b) in zip(f.loops, ((k, run[i]), (k + 1, run[i]), (k + 1, top), (k, top))):
                    loop[uv].uv = (a / n * math.tau * r, b)
        if not closed:
            for ring, x in ((rings[0][::-1], -5), (rings[-1], -7)):
                f = bm.faces.new(ring)
                for i, loop in enumerate(f.loops):
                    loop[uv].uv = (x + math.cos(i / n * math.tau) * r, math.sin(i / n * math.tau) * r)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return bm
    make.own_uv = True
    return make


def sheet(w, h, thick, bend=lambda x, y: 0.0, corner=0.05, low=(6, 4), high=(36, 26), puff=0.0):
    """xy 평면에 선 얇은 판. bend로 휘게 하고 puff로 가운데를 도톰하게 한다. 앞은 +z"""
    def make(level):
        cols, rows = high if level == 'high' else low
        bm = bmesh.new()
        layer = _edge_layer(bm)
        r = min(corner, w * 0.49, h * 0.49)

        def limit(y):
            over = abs(y) - (h / 2 - r)
            return w / 2 if over <= 0 else w / 2 - r + math.sqrt(max(0.0, r * r - over * over))
        ys = [(-h / 2) + h * j / rows for j in range(rows + 1)]
        if level != 'high' and r > 0.012:
            # 모서리가 둥근 곳에 줄을 더 두어 적은 점으로도 둥글게 보이게 한다
            inner = max(1, rows - 2)
            curve = [r * k for k in ((0, 0.134, 0.5) if r > 0.03 else (0, 0.3))]
            ys = sorted({round(v, 6) for v in [s * (h / 2 - c) for c in curve for s in (1, -1)] + [(-h / 2 + r) + (h - 2 * r) * j / inner for j in range(inner + 1)]})
        grid = {}
        for side in (1, -1):
            for j, y in enumerate(ys):
                for i in range(cols + 1):
                    u = i / cols * 2 - 1
                    x = u * limit(y)
                    v = y / (h / 2)
                    fat = puff * max(0.0, (1 - abs(u) ** 3) * (1 - abs(v) ** 3)) if side > 0 else 0
                    grid[side, i, j] = bm.verts.new((x, y, bend(x, y) + side * thick / 2 + fat))
        last = len(ys) - 1
        for side in (1, -1):
            for j in range(last):
                for i in range(cols):
                    q = [grid[side, i, j], grid[side, i + 1, j], grid[side, i + 1, j + 1], grid[side, i, j + 1]]
                    bm.faces.new(q if side > 0 else q[::-1])
        rim = [(i, 0) for i in range(cols)] + [(cols, j) for j in range(last)] + [(i, last) for i in range(cols, 0, -1)] + [(0, j) for j in range(last, 0, -1)]
        for a, b in zip(rim, rim[1:] + rim[:1]):
            f = bm.faces.new((grid[(-1, *a)], grid[(-1, *b)], grid[(1, *b)], grid[(1, *a)]))
            f[layer] = 1.0
        return bm
    return make


def prism(outline, depth, bevel=0.003, seg=3):
    """xy 평면의 다각형을 z로 두껍게 만든다."""
    def make(level):
        bm = bmesh.new()
        layer = _edge_layer(bm)
        face = bm.faces.new([bm.verts.new((x, y, -depth / 2)) for x, y in outline])
        out = bmesh.ops.extrude_face_region(bm, geom=[face])
        bmesh.ops.translate(bm, verts=[v for v in out['geom'] if isinstance(v, bmesh.types.BMVert)], vec=(0, 0, depth))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        if bevel:
            sharp = [e for e in bm.edges if len(e.link_faces) == 2 and e.calc_face_angle(0) > 0.6]
            res = bmesh.ops.bevel(bm, geom=sharp, offset=bevel, segments=seg if level == 'high' else 1, profile=0.5, affect='EDGES')
            for f in res['faces']:
                f[layer] = 1.0
        return bm
    return make


def quad(w, h, art=(0, 0, 1, 1)):
    """그림을 붙이는 납작한 면. 앞은 +z"""
    def make(level):
        bm = bmesh.new()
        _edge_layer(bm)
        uv = bm.loops.layers.uv.new('art')
        f = bm.faces.new([bm.verts.new((x * w, y * h, 0)) for x, y in ((-0.5, -0.5), (0.5, -0.5), (0.5, 0.5), (-0.5, 0.5))])
        for loop, (u, v) in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
            loop[uv].uv = (art[0] + (art[2] - art[0]) * u, art[1] + (art[3] - art[1]) * v)
        return bm
    return make


def solid(high_object, low_object=None):
    """이미 만든 Blender 물체를 조각으로 쓴다(천 시늉으로 만든 외투 등). 물체는 Blender 좌표로 둔 그대로 쓴다"""
    def make(level):
        source = high_object if level == 'high' or low_object is None else low_object
        bm = bmesh.new()
        bm.from_mesh(source.data)
        bm.transform(UP.inverted() @ source.matrix_world)
        _edge_layer(bm)
        return bm
    return make


# ---------- 가벼운 모델의 UV ----------
def _box_uv(bm, density):
    uv = bm.loops.layers.uv.get('uv') or bm.loops.layers.uv.new('uv')
    for f in bm.faces:
        n = f.normal
        k = max(range(3), key=lambda i: abs(n[i]))
        s = 1 if n[k] > 0 else -1
        for loop in f.loops:
            c = loop.vert.co
            p = ((-c.z * s, c.y), (c.x, -c.z * s), (c.x * s, c.y))[k]
            # 면마다 멀리 떨어뜨려 놓아 서로 다른 섬이 되게 한다
            loop[uv].uv = ((p[0] + (k * 2 + (s > 0)) * 40) * density, p[1] * density)


class Prop:
    """물건 하나. 조각을 더한 다음 pack_uv, bake_set, export_glb로 넘긴다."""

    def __init__(self, name, extrude=0.006, ground=False, lod1=0.45, swing=50):
        self.name, self.extrude, self.ground, self.lod1, self.swing = name, extrude, ground, lod1, swing
        self.parts, self.boxes, self.high, self.low, self.lods = [], [], None, None, []
        self._home = {}
        self._rand = random.Random(name)

    def add(self, make, look, at=(0, 0, 0), dens=1.0, cut='', low=True, high=True, grain='x', minor=False):
        """dens: 그림을 얼마나 크게 쓸지, cut: 보이지 않아 버릴 면('-y +z'), low=False: 노말맵으로만 남길 잔 모양, minor: 멀리서 없앨 조각"""
        # 잔 모양은 바로 앞에 더한 조각 위에 얹힌 것으로 본다
        host = len(self.parts) if low or not self.parts else self.parts[-1]['host']
        self.parts.append(dict(make=make, look=look, at=places(at), dens=dens, cut=cut.split(), low=low, high=high, grain=grain, minor=minor, host=host))
        return self

    def box(self, w, h, d, look, at=(0, 0, 0), bevel=0.004, seg=4, taper=1.0, low_seg=1, **more):
        return self.add(box(w, h, d, bevel, seg, taper, low_seg), look, at, **more)

    def cyl(self, r, h, look, at=(0, 0, 0), r2=None, bevel=0.002, sides=14, **more):
        return self.add(cyl(r, h, r2, bevel, sides), look, at, **more)

    def lathe(self, profile, look, at=(0, 0, 0), sides=14, caps=True, **more):
        return self.add(lathe(profile, sides, caps=caps), look, at, **more)

    def tube(self, points, r, look, at=(0, 0, 0), sides=8, bend=0.03, closed=False, steps=3, flat=1.0, **more):
        return self.add(tube(points, r, sides, bend, closed=closed, steps=steps, flat=flat), look, at, **more)

    def sheet(self, w, h, thick, look, at=(0, 0, 0), bend=lambda x, y: 0.0, corner=0.05, low_grid=(6, 4), puff=0.0, **more):
        return self.add(sheet(w, h, thick, bend, corner, low_grid, puff=puff), look, at, **more)

    def prism(self, outline, depth, look, at=(0, 0, 0), bevel=0.003, **more):
        return self.add(prism(outline, depth, bevel), look, at, **more)

    def quad(self, w, h, look, at=(0, 0, 0), art=(0, 0, 1, 1), **more):
        return self.add(quad(w, h, art), look, at, **more)

    def collide(self, w, h, d, at):
        """누르거나 부딪힐 때 쓰는 단순한 상자. 가운데 자리를 적는다"""
        self.boxes.append(dict(size=[w, h, d], at=list(at[:3])))
        return self

    # ---------- 합치기 ----------
    def build(self):
        self._high()
        self._low()
        return self

    def _high(self):
        meshes = []
        for index, part in enumerate(self.parts):
            if not part['high']:
                continue
            source = part['make']('high')
            host = source.verts.layers.int.new('host')
            for v in source.verts:
                v[host] = part['host']
            spin = {'x': lambda c: c.copy(), 'y': lambda c: Vector((c.y, c.x, c.z)), 'z': lambda c: Vector((c.z, c.y, c.x))}[part['grain']]
            lp = source.verts.layers.float_vector.new('lp')
            for v in source.verts:
                v[lp] = spin(v.co)
            for k, spot in enumerate(part['at']):
                bm = source.copy()
                if k:
                    host = bm.verts.layers.int['host']
                    for v in bm.verts:
                        v[host] = -1  # 굽지 않는 나머지. 그늘만 드리운다
                seed = bm.verts.layers.float_vector.new('seed')
                off = Vector((self._rand.uniform(-9, 9), self._rand.uniform(-9, 9), self._rand.uniform(-9, 9)))
                for v in bm.verts:
                    v[seed] = off
                bm.transform(UP @ spot)
                me = bpy.data.meshes.new('part')
                bm.to_mesh(me)
                bm.free()
                me.materials.append(part['look'].material())
                meshes.append(me)
            source.free()
        o = _join(self.name + '_high', meshes)
        me = o.data
        zs = [v.co.z for v in me.vertices]
        lo, hi = min(zs), max(zs)
        gz = me.attributes.new('gz', 'FLOAT', 'POINT')
        gz.data.foreach_set('value', [(z - lo) / max(1e-4, hi - lo) for z in zs])
        me.shade_smooth()
        me.set_sharp_from_angle(angle=math.radians(38))
        self.high = o

    def _low(self):
        meshes = []
        for index, part in enumerate(self.parts):
            if not part['low']:
                continue
            bm = part['make']('low')
            bm.normal_update()
            if part['cut']:
                cuts = [Vector(AXES[c]) for c in part['cut']]
                bmesh.ops.delete(bm, geom=[f for f in bm.faces if any(f.normal.dot(c) > 0.9 for c in cuts)], context='FACES')
            if getattr(part['make'], 'own_uv', False):
                uv = bm.loops.layers.uv['uv']
                for f in bm.faces:
                    for loop in f.loops:
                        loop[uv].uv *= part['dens']
            else:
                _box_uv(bm, part['dens'])
            tag = bm.faces.layers.int.new('part')
            for f in bm.faces:
                f[tag] = index
            host = bm.verts.layers.int.new('host')
            for v in bm.verts:
                v[host] = part['host']
            bm.transform(UP @ part['at'][0])
            me = bpy.data.meshes.new('part')
            bm.to_mesh(me)
            bm.free()
            meshes.append(me)
        o = _join(self.name + '_low', meshes)
        for name in [layer.name for layer in o.data.uv_layers if layer.name != 'uv']:
            o.data.uv_layers.remove(o.data.uv_layers[name])
        finish_normals(o, self.swing)
        self.low = o

    def explode(self, on):
        """구울 때 조각을 서로 떼어 놓는다. 맞닿은 옆 조각의 색과 모양이 묻어나지 않는다. 그늘은 도로 붙여 놓고 굽는다."""
        for o in (self.high, self.low):
            me = o.data
            n = len(me.vertices)
            if self._home.get(o.name) is None:
                co = np.empty(n * 3, dtype=np.float32)
                me.vertices.foreach_get('co', co)
                self._home[o.name] = co
            co = self._home[o.name].copy()
            if on:
                host = np.empty(n, dtype=np.int32)
                me.attributes['host'].data.foreach_get('value', host)
                co[0::3] += (host + 1) * 5.0
            me.vertices.foreach_set('co', co)
            me.update()

    def spread(self):
        """그림을 나눠 쓰는 나머지 조각을 붙여 게임에 넣을 모델을 완성한다."""
        bm = bmesh.new()
        bm.from_mesh(self.low.data)
        tag = bm.faces.layers.int['part']
        for index, part in enumerate(self.parts):
            if not part['low'] or len(part['at']) < 2:
                continue
            faces = [f for f in bm.faces if f[tag] == index]
            first = (UP @ part['at'][0]).inverted()
            for spot in part['at'][1:]:
                verts = list({v for f in faces for v in f.verts})
                edges = list({e for f in faces for e in f.edges})
                out = bmesh.ops.duplicate(bm, geom=verts + edges + faces)['geom']
                bmesh.ops.transform(bm, matrix=UP @ spot @ first, verts=[g for g in out if isinstance(g, bmesh.types.BMVert)])
        me = bpy.data.meshes.new(self.name + '_LOD0')
        bm.to_mesh(me)
        self.lods = [self._object(me)]
        if self.lod1:
            minor = {i for i, p in enumerate(self.parts) if p['minor']}
            bmesh.ops.delete(bm, geom=[f for f in bm.faces if f[tag] in minor], context='FACES')
            me1 = bpy.data.meshes.new(self.name + '_LOD1')
            bm.to_mesh(me1)
            o = self._object(me1, finish=False)
            mod = o.modifiers.new('less', 'DECIMATE')
            mod.ratio = self.lod1
            bake_modifiers(o)
            finish_normals(o, self.swing)
            self.lods.append(o)
        bm.free()
        return self.lods

    def _object(self, me, finish=True):
        o = bpy.data.objects.new(me.name, me)
        bpy.context.scene.collection.objects.link(o)
        if finish:
            finish_normals(o, self.swing)
        return o


def bake_modifiers(o):
    graph = bpy.context.evaluated_depsgraph_get()
    graph.update()
    done = bpy.data.meshes.new_from_object(o.evaluated_get(graph), preserve_all_data_layers=True, depsgraph=graph)
    old = o.data
    name = old.name
    o.modifiers.clear()
    o.data = done
    bpy.data.meshes.remove(old)
    done.name = name


def finish_normals(o, swing):
    """넓은 면을 기준으로 노말을 눕혀, 한 번 깎은 모서리도 둥글게 보이게 한다."""
    o.data.shade_smooth()
    o.data.set_sharp_from_angle(angle=math.radians(swing))
    mod = o.modifiers.new('weighted', 'WEIGHTED_NORMAL')
    mod.keep_sharp = True
    mod.weight = 100
    bake_modifiers(o)


def _join(name, meshes):
    looks = []
    bm = bmesh.new()
    for me in meshes:
        before = len(bm.faces)
        bm.from_mesh(me)
        look = me.materials[0] if me.materials else None
        if look is not None:
            if look not in looks:
                looks.append(look)
            bm.faces.ensure_lookup_table()
            for i in range(before, len(bm.faces)):
                bm.faces[i].material_index = looks.index(look)
        bpy.data.meshes.remove(me)
    out = bpy.data.meshes.new(name)
    bm.to_mesh(out)
    bm.free()
    for look in looks:
        out.materials.append(look)
    o = bpy.data.objects.new(name, out)
    bpy.context.scene.collection.objects.link(o)
    return o

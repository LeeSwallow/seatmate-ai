"""모양을 만드는 도구. 치수는 밀리미터로 적고 메시로 바꿀 때 미터가 된다.

축은 Blender를 따른다: x 오른쪽, y 뒤(보는 사람에게서 먼 쪽), z 위. 내보내면 앞이 +Z가 된다.
면마다 두 가지 좌표를 적는다.
  UVMap: 실제 크기 그대로 펼친 좌표. 나중에 한꺼번에 묶음 그림 안에 채워 넣는다
  art: 0~1. 정밀한 모델에 그림을 입힐 때만 쓴다
"""
import math

import bpy
from mathutils import Matrix, Vector
from mathutils.geometry import tessellate_polygon

MM = 0.001


def rrect(w, d, r, n):
    """모서리가 둥근 네모의 둘레. 위에서 볼 때 반시계 방향. 점은 언제나 4(n+1)개다"""
    r = max(0.0005, min(r, w / 2 - 0.0005, d / 2 - 0.0005))
    out = []
    for sx, sy, a0 in ((1, 1, 0), (-1, 1, 90), (-1, -1, 180), (1, -1, 270)):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            out.append((sx * (w / 2 - r) + math.cos(a) * r, sy * (d / 2 - r) + math.sin(a) * r))
    return out


def round_profile(h, bottom, top, n):
    """옆면의 모습. (안으로 들어간 거리, 높이)를 아래에서 위로. bottom, top은 모서리를 깎는 크기나 (가로, 세로)"""
    out = []
    bx, bz = bottom if isinstance(bottom, tuple) else (bottom, bottom)
    tx, tz = top if isinstance(top, tuple) else (top, top)
    for i in range(n + 1):
        a = math.pi / 2 * i / n
        out.append((bx * (1 - math.sin(a)), bz * (1 - math.cos(a))))
    for i in range(n + 1):
        a = math.pi / 2 * i / n
        out.append((tx * (1 - math.cos(a)), h - tz * (1 - math.sin(a))))
    clean = [out[0]]
    for p in out[1:]:
        if math.dist(p, clean[-1]) > 1e-6:
            clean.append(p)
    return clean


class Part:
    """메시 하나. hi가 참이면 노말맵을 구울 때만 쓰는 정밀한 모델이다"""

    def __init__(self, name, hi=False):
        self.name, self.hi = name, hi
        self.verts, self.faces, self.uvs, self.arts, self.mats, self.names = [], [], [], [], [], []
        self.stack = [Matrix()]
        self.density = 1.0
        self.warp = None  # 다 만든 뒤 점마다 자리를 바꾸는 함수(밀리미터)

    def n(self, low, high):
        return high if self.hi else low

    # ---------- 자리 ----------
    def at(self, x=0, y=0, z=0, rx=0, ry=0, rz=0):
        m = Matrix.Translation((x, y, z)) @ Matrix.Rotation(math.radians(rz), 4, 'Z') @ Matrix.Rotation(math.radians(ry), 4, 'Y') @ Matrix.Rotation(math.radians(rx), 4, 'X')
        return _Placed(self, m)

    def dense(self, k):
        return _Dense(self, k)

    # ---------- 바탕 ----------
    def _mat(self, name):
        if name not in self.names:
            self.names.append(name)
        return self.names.index(name)

    def points(self, pts):
        m = self.stack[-1]
        start = len(self.verts)
        self.verts.extend(tuple(m @ Vector(p)) for p in pts)
        return list(range(start, len(self.verts)))

    def face(self, idx, uv, art, mat):
        self.faces.append(list(idx))
        k = self.density
        self.uvs.append([(u * k, v * k) for u, v in uv])
        self.arts.append(list(art))
        self.mats.append(self._mat(mat))

    def loft(self, rings, uv, art, mat, closed=True):
        """고리를 차례로 잇는다. uv(k, j), art(k, j)는 k번째 고리의 j번째 점. 닫힌 고리의 이음매는 j = 점의 수"""
        ids = [self.points(r) for r in rings]
        n = len(rings[0])
        for k in range(len(rings) - 1):
            for j in range(n if closed else n - 1):
                j2 = (j + 1) % n
                self.face((ids[k][j], ids[k][j2], ids[k + 1][j2], ids[k + 1][j]),
                          (uv(k, j), uv(k, j + 1), uv(k + 1, j + 1), uv(k + 1, j)),
                          (art(k, j), art(k, j + 1), art(k + 1, j + 1), art(k + 1, j)), mat)

    # ---------- 판 ----------
    def slab(self, w, d, h, r, bevel, mat, segs=(3, 1), side=None, under=None, cap=None, hole=None, bottom=True, under_density=None, art=None, profile=None, top=None):
        """둥근 네모 판. 바닥이 z=0. 윗면과 옆면은 한 조각으로 펼치고 바닥은 따로 뗀다.

        mat 윗면, side 옆면, under 바닥의 재질. cap(part, 둘레, uv)은 윗면을 직접 채운다. hole=(w, d, r)은 윗면에 낸 구멍
        top: 모서리 바깥쪽부터 윗면까지 재질을 바꾸고 싶을 때 (안으로 들어간 거리, 재질)
        """
        cn, bn = segs
        b0, b1 = bevel if isinstance(bevel, tuple) else (bevel, bevel)  # (아래, 위). 하나하나는 다시 (가로, 세로)일 수 있다
        prof = profile or round_profile(h, b0, b1, bn)
        side, under = side or mat, under or mat
        rings2 = [rrect(w - 2 * i, d - 2 * i, r - i, cn) for i, _ in prof]
        rings = [[(x, y, z) for x, y in ring] for ring, (_, z) in zip(rings2, prof)]
        planar = art or (lambda x, y: (x / w + 0.5, y / d + 0.5))
        # 바닥 조각은 아래를 보는 깎인 면까지
        low = 0
        while low < len(prof) - 2 and prof[low + 1][0] < prof[low][0] - 1e-6:
            low += 1
        run = [0.0]
        for a, b in zip(prof[::-1], prof[-2::-1]):
            run.append(run[-1] + math.dist(a, b))
        run = run[::-1]  # 윗면 가장자리에서 잰 길이
        cap_in = prof[-1][0]
        skirt = [rrect(w - 2 * cap_in + 2 * s, d - 2 * cap_in + 2 * s, max(0.001, r - cap_in) + s, cn) for s in run]
        n = len(rings[0])
        up = lambda k: (lambda i, j: skirt[k + i][j % n])
        around = _perimeter(rings2[min(range(len(prof)), key=lambda i: prof[i][0])])
        if len(prof) - 1 > low:
            for k in range(low, len(prof) - 1):
                flat = side == mat
                m = side
                if top and (prof[k][0] + prof[k + 1][0]) / 2 >= top[0] and prof[k + 1][1] > h / 2:
                    m, flat = top[1], True
                a = (lambda i, j, k=k: planar(*rings2[k + i][j % n])) if flat else (lambda i, j, k=k: (around[j], prof[k + i][1] / h))
                self.loft(rings[k:k + 2], up(k), a, m)
        if cap:
            cap(self, [(x, y) for x, y in rings2[-1]], prof[-1][1], planar)
        elif hole:
            ring = rrect(*hole, cn)
            self.loft([rings[-1], [(x, y, prof[-1][1]) for x, y in ring]], lambda i, j: (skirt[-1] if i == 0 else ring)[j % n], lambda i, j: planar(*(rings2[-1] if i == 0 else ring)[j % n]), (top or (0, mat))[1])
        elif prof[-1][0] < min(w, d) / 2 - 0.01:
            ids = self.points(rings[-1])
            self.face(ids, skirt[-1], [planar(*p) for p in rings2[-1]], mat)
        if bottom:
            keep = self.density
            self.density *= under_density or 1.0
            mirror = lambda x, y: (0.5 - x / w, y / d + 0.5)
            out = [0.0]
            for a, b in zip(prof[:low + 1], prof[1:low + 1]):
                out.append(out[-1] + math.dist(a, b))
            base = prof[0][0]
            sk = [rrect(w - 2 * base + 2 * s, d - 2 * base + 2 * s, max(0.001, r - base) + s, cn) for s in out]
            flip = lambda p: (-p[0], p[1])
            for k in range(low):
                self.loft(rings[k:k + 2], lambda i, j, k=k: flip(sk[k + i][j % n]), lambda i, j, k=k: mirror(*rings2[k + i][j % n]), under)
            ids = self.points(rings[0])
            self.face(ids[::-1], [flip(p) for p in sk[0]][::-1], [mirror(*p) for p in rings2[0]][::-1], under)
            self.density = keep

    def box(self, w, d, h, mat, bevel=0.0, **more):
        """작은 상자. 정밀할 때만 모서리를 여러 번 깎는다"""
        self.slab(w, d, h, max(bevel, 0.02), bevel or 0.0, mat, segs=self.n((1, 1), (5, 5)) if bevel else (1, 1), **more)

    # ---------- 돌려 만든 것 ----------
    def lathe(self, sections, n, start=180.0, squash=None):
        """옆모습을 세로축으로 돌린다. 아래 가운데에서 바깥, 위, 다시 가운데 차례로 적는다.

        sections: [{'p': [(반지름, 높이)...], 'mat': 이름, 'flat': 원판처럼 펼칠지, 'art': (아래 v, 위 v)}]
        """
        ang = [math.radians(start + 360 * j / n) for j in range(n)]
        sq = squash or (1.0, 1.0)
        for s in sections:
            pts, mat = s['p'], s['mat']
            rings = [[(math.cos(a) * r * sq[0], math.sin(a) * r * sq[1], z) for a in ang] for r, z in pts]
            run = [0.0]
            for a, b in zip(pts, pts[1:]):
                run.append(run[-1] + math.dist(a, b))
            keep = self.density
            self.density *= s.get('density', 1.0)
            if s.get('flat'):
                big = max(r for r, _ in pts)
                sign = 1 if pts[0][0] > pts[-1][0] else -1  # 위를 보는가, 아래를 보는가
                total = run[-1]
                far = [(big if pts[0][0] > pts[-1][0] else 0) + (-x if sign == 1 else x) for x in run]
                uv = lambda k, j: (math.cos(ang[j % n]) * far[k] * sq[0] * sign, math.sin(ang[j % n]) * far[k] * sq[1])
                art = lambda k, j: (0.5 + math.cos(ang[j % n]) * pts[k][0] / big / 2, 0.5 + math.sin(ang[j % n]) * pts[k][0] / big / 2)
                self._disc(rings, pts, uv, art, mat, n)
            else:
                mean = sum(r for r, _ in pts) / len(pts) * (sq[0] + sq[1]) / 2
                v0, v1 = s.get('art', (0.0, 1.0))
                self.loft(rings, lambda k, j: (j / n * 2 * math.pi * mean, run[k]), lambda k, j: (j / n, v0 + (v1 - v0) * run[k] / (run[-1] or 1)), mat)
            self.density = keep

    def _disc(self, rings, pts, uv, art, mat, n):
        """가운데가 한 점으로 모이는 원판"""
        first, last = pts[0][0] < 1e-6, pts[-1][0] < 1e-6
        body = rings[1 if first else 0:len(rings) - 1 if last else len(rings)]
        off = 1 if first else 0
        if len(body) > 1:
            self.loft(body, lambda k, j: uv(k + off, j), lambda k, j: art(k + off, j), mat)
        if first:
            ids = self.points(rings[1])
            self.face(ids[::-1], [uv(1, j) for j in range(n)][::-1], [art(1, j) for j in range(n)][::-1], mat)
        if last:
            k = len(rings) - 2
            ids = self.points(rings[k])
            self.face(ids, [uv(k, j) for j in range(n)], [art(k, j) for j in range(n)], mat)

    # ---------- 관 ----------
    def tube(self, pts, r, n, mat, closed=False, caps=True, piece=170.0, art_length=None):
        """점을 따라가는 둥근 관. r은 숫자이거나 점마다의 목록"""
        pts = [Vector(p) for p in pts]
        m = len(pts)
        radius = r if isinstance(r, (list, tuple)) else [r] * m
        frames = _frames(pts, closed)
        rings = []
        for p, (u, v), q in zip(pts, frames, radius):
            rings.append([tuple(p + (u * math.cos(2 * math.pi * j / n) + v * math.sin(2 * math.pi * j / n)) * q) for j in range(n)])
        run = [0.0]
        for a, b in zip(pts, pts[1:] + ([pts[0]] if closed else [])):
            run.append(run[-1] + (b - a).length)
        if closed:
            rings.append(rings[0])
        big = max(radius)
        total = run[-1] or 1
        piece_at = 0
        for k in range(len(rings) - 1):
            if run[k + 1] - piece_at * piece > piece and run[k] >= (piece_at + 1) * piece * 0.98:
                piece_at += 1
            shift = piece_at * (2 * math.pi * big + 5000)
            self.loft(rings[k:k + 2], lambda i, j, k=k, s=shift: (j / n * 2 * math.pi * big + s, run[k + i]), lambda i, j, k=k: (run[k + i] / (art_length or total), j / n), mat)
        if caps and not closed:
            for ring, flip in ((rings[0], True), (rings[-1], False)):
                ids = self.points(ring)
                q = [(math.cos(2 * math.pi * j / n) * big, math.sin(2 * math.pi * j / n) * big) for j in range(n)]
                a = [(0.5, 0.5)] * n
                self.face(ids[::-1] if flip else ids, q[::-1] if flip else q, a, mat)

    # ---------- 휜 면 ----------
    def grid(self, nu, nv, fn, size, mat, art=None, flip=False):
        """u, v가 0~1인 면. fn(u, v)가 자리를 준다. size는 펼친 크기"""
        art = art or (lambda u, v: (u, v))
        ids = self.points([fn(i / nu, j / nv) for j in range(nv + 1) for i in range(nu + 1)])
        for j in range(nv):
            for i in range(nu):
                a = j * (nu + 1) + i
                q = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
                f = [a, a + 1, a + nu + 2, a + nu + 1]
                if flip:
                    q, f = q[::-1], f[::-1]
                self.face([ids[k] for k in f], [((-1 if flip else 1) * x / nu * size[0], y / nv * size[1]) for x, y in q], [art(x / nu, y / nv) for x, y in q], mat)

    def dot(self, x, y, z, r, mat, n=16, ry=None):
        """평평한 점(정밀한 모델 전용)"""
        ry = ry or r
        pts = [(x + math.cos(2 * math.pi * j / n) * r, y + math.sin(2 * math.pi * j / n) * ry, z) for j in range(n)]
        flat = [(p[0], p[1]) for p in pts]
        self.face(self.points(pts), flat, [((p[0] - x) / r / 2 + 0.5, (p[1] - y) / ry / 2 + 0.5) for p in pts], mat)

    def tess(self, loops, z, mat, uv, art):
        """구멍 뚫린 평평한 면을 세모로 채운다. 첫 둘레가 바깥이다"""
        flat = [p for loop in loops for p in loop]
        ids = self.points([(x, y, z) for x, y in flat])
        for t in tessellate_polygon([[Vector((x, y, 0)) for x, y in loop] for loop in loops]):
            a, b, c = (flat[i] for i in t)
            area = (b[0] - a[0]) * (c[1] - a[1]) - (c[0] - a[0]) * (b[1] - a[1])
            if abs(area) < 1e-7:
                continue
            t = t if area > 0 else t[::-1]
            self.face([ids[i] for i in t], [uv(*flat[i]) for i in t], [art(*flat[i]) for i in t], mat)

    # ---------- 메시로 ----------
    def build(self, sharp=50.0):
        me = bpy.data.meshes.new(self.name)
        verts = self.verts
        if self.warp:
            verts = [self.warp(*v) for v in verts]
        me.from_pydata([(x * MM, y * MM, z * MM) for x, y, z in verts], [], self.faces)
        for layer, data in (('UVMap', self.uvs), ('art', self.arts)):
            uv = me.uv_layers.new(name=layer)
            uv.data.foreach_set('uv', [c for f in data for p in f for c in p])
        for name in self.names:
            me.materials.append(bpy.data.materials.get(name) or bpy.data.materials.new(name))
        me.polygons.foreach_set('material_index', self.mats)
        me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
        import bmesh
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-6)
        bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-6)
        bm.to_mesh(me)
        bm.free()
        me.set_sharp_from_angle(angle=math.radians(sharp))
        me.validate()
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        return ob


class _Placed:
    def __init__(self, part, m):
        self.part, self.m = part, m

    def __enter__(self):
        self.part.stack.append(self.part.stack[-1] @ self.m)
        return self.part

    def __exit__(self, *_):
        self.part.stack.pop()


class _Dense:
    def __init__(self, part, k):
        self.part, self.k = part, k

    def __enter__(self):
        self.keep = self.part.density
        self.part.density = self.keep * self.k
        return self.part

    def __exit__(self, *_):
        self.part.density = self.keep


def _perimeter(ring):
    run = [0.0]
    for a, b in zip(ring, ring[1:] + ring[:1]):
        run.append(run[-1] + math.dist(a, b))
    return [r / run[-1] for r in run]


def _frames(pts, closed):
    n = len(pts)
    tangents = []
    for i in range(n):
        a = pts[i - 1] if i or closed else pts[i]
        b = pts[(i + 1) % n] if i < n - 1 or closed else pts[i]
        tangents.append((b - a).normalized())
    first = Vector((0, 0, 1)) if abs(tangents[0].z) < 0.9 else Vector((1, 0, 0))
    u = (first - tangents[0] * first.dot(tangents[0])).normalized()
    out = []
    for t in tangents:
        u = (u - t * u.dot(t)).normalized()
        out.append((u, t.cross(u)))
    return out


def curve(pts, n, closed=False):
    """점을 부드럽게 이어 고르게 나눈다"""
    p = [Vector(q) for q in pts]
    m = len(p)
    dense = []
    for i in range(m if closed else m - 1):
        a, b, c, d = (p[(i - 1) % m], p[i], p[(i + 1) % m], p[(i + 2) % m]) if closed else (p[max(0, i - 1)], p[i], p[i + 1], p[min(m - 1, i + 2)])
        for j in range(24):
            t = j / 24
            dense.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    dense.append(p[0] if closed else p[-1])
    run = [0.0]
    for a, b in zip(dense, dense[1:]):
        run.append(run[-1] + (b - a).length)
    out, k = [], 0
    for i in range(n if closed else n + 1):
        want = run[-1] * i / n
        while k < len(run) - 2 and run[k + 1] < want:
            k += 1
        f = (want - run[k]) / max(1e-9, run[k + 1] - run[k])
        out.append(tuple(dense[k].lerp(dense[k + 1], f)))
    return out

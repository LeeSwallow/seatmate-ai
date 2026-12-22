"""공용 도구에 없는 모양: 도톰한 판(양말, 쿠키, 별), 리본, 눈사람 같은 덩어리.

모두 kit.Prop.add에 넣을 수 있는 make(level) 함수를 돌려준다. 좌표는 미터, y가 위, 앞이 +z다.
"""
import math

import bmesh
from mathutils import Vector
from mathutils.geometry import delaunay_2d_cdt

from kit import Prop as BaseProp
from kit.shapes import _edge_layer, lathe, places


def smooth_loop(points, step):
    """점을 이은 닫힌 곡선(캣멀롬)을 step 간격으로 다시 찍는다."""
    pts = [Vector((*p, 0)) if len(p) == 2 else Vector(p) for p in points]
    fine = []
    n = len(pts)
    for i in range(n):
        a, b, c, d = pts[i - 1], pts[i], pts[(i + 1) % n], pts[(i + 2) % n]
        for k in range(12):
            t = k / 12
            fine.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return resample(fine, step)


def resample(points, step, closed=True):
    pts = [Vector(p) for p in points]
    ring = pts + [pts[0]] if closed else pts
    total = sum((b - a).length for a, b in zip(ring, ring[1:]))
    count = max(5, round(total / step))
    out, want, run = [], 0.0, 0.0
    for a, b in zip(ring, ring[1:]):
        size = (b - a).length
        while size > 0 and want <= run + size + 1e-9 and len(out) < count + (0 if closed else 1):
            out.append(a.lerp(b, (want - run) / size))
            want += total / count
        run += size
    return out


def simplify(ring, slack):
    """곧은 곳의 점을 덜어 낸다. 뾰족한 끝과 둥근 모서리에는 점이 남는다"""
    def walk(points):
        if len(points) < 3:
            return points[:1]
        a, b = points[0], points[-1]
        line = b - a
        far, at = 0.0, 0
        for i in range(1, len(points) - 1):
            v = points[i] - a
            t = max(0.0, min(1.0, v.dot(line) / max(1e-12, line.length_squared)))
            d = (v - line * t).length
            if d > far:
                far, at = d, i
        return walk(points[:at + 1]) + walk(points[at:]) if far > slack else points[:1]
    # 가장 멀리 떨어진 두 점에서 둘로 나눠 시작한다
    k = max(range(len(ring)), key=lambda i: (ring[i] - ring[0]).length)
    return walk(ring[:k + 1]) + walk(ring[k:] + ring[:1])


def _split(ring, longest):
    out = []
    for a, b in zip(ring, ring[1:] + ring[:1]):
        n = max(1, math.ceil((b - a).length / longest))
        out += [a.lerp(b, i / n) for i in range(n)]
    return out


def polygon(points, step):
    """모서리를 살린 닫힌 다각형. 변마다 step 간격으로 점을 더한다"""
    pts = [Vector((*p, 0)) for p in points]
    out = []
    for a, b in zip(pts, pts[1:] + pts[:1]):
        n = max(1, round((b - a).length / step))
        out += [a.lerp(b, i / n) for i in range(n)]
    return out


def star(outer, inner, points=5, turn=0.0):
    out = []
    for i in range(points * 2):
        a = turn + math.pi / 2 + i * math.pi / points
        r = inner if i % 2 else outer
        out.append((math.cos(a) * r, math.sin(a) * r))
    return out


def faceted_star(outer, inner, deep, points=5):
    """가운데가 솟고 갈래마다 능선이 서는 별. 면이 몇 개 안 돼서 두 단계가 같은 모양이다"""
    ring = star(outer, inner, points)

    def make(level):
        bm = bmesh.new()
        layer = _edge_layer(bm)
        uv = bm.loops.layers.uv.new('uv')
        edge = [bm.verts.new((x, y, 0)) for x, y in ring]
        n = len(edge)
        for side in (1, -1):
            top = bm.verts.new((0, 0, side * deep / 2))
            for i in range(n):
                a, b = edge[i], edge[(i + 1) % n]
                f = bm.faces.new((a, b, top) if side > 0 else (b, a, top))
                for loop in f.loops:
                    loop[uv].uv = (loop.vert.co.x * side + (20 if side < 0 else 0), loop.vert.co.y)
        if level == 'high':
            out = bmesh.ops.bevel(bm, geom=list(bm.edges), offset=outer * 0.022, segments=2, profile=0.5, affect='EDGES')
            for f in out['faces']:
                f[layer] = 1.0
        return bm
    make.own_uv = True
    return make


def _distance(p, ring):
    best = 1e9
    for a, b in zip(ring, ring[1:] + ring[:1]):
        ab, ap = b - a, p - a
        t = max(0.0, min(1.0, ab.dot(ap) / max(1e-12, ab.length_squared)))
        best = min(best, (ap - ab * t).length)
    return best


def _inside(p, ring):
    hit = False
    for a, b in zip(ring, ring[1:] + ring[:1]):
        if (a.y > p.y) != (b.y > p.y) and p.x < (b.x - a.x) * (p.y - a.y) / (b.y - a.y) + a.x:
            hit = not hit
    return hit


def cushion(outline, thick, round_at=None, fine=0.004, rough=0.018, back=True, sharp=False, bend=None, ridge=0.0, slack=0.0007):
    """윤곽 안을 도톰하게 부풀린다. round_at은 가장자리에서 이만큼 들어오면 다 부푼다.

    fine/rough: 촘촘한 모델과 가벼운 모델의 칸 크기. sharp: 모서리를 살린다(별). ridge: 별처럼 가운데로 능선이 선다. back=False면 뒷면을 만들지 않는다. slack: 가벼운 윤곽이 벗어나도 되는 거리.
    """
    def make(level):
        size = fine if level == 'high' else rough
        ring = polygon(outline, size) if sharp else smooth_loop(outline, fine)
        far = max(_distance(Vector((x, y, 0)), ring) for x, y in _grid(ring, max(fine * 1.5, 0.002)) or [(0, 0)]) or size
        reach = min(round_at or 1e9, far)
        inner = [(x, y) for x, y in _grid(ring, size) if _distance(Vector((x, y, 0)), ring) > size * 0.55]
        if level != 'high' and not sharp:
            # 가벼운 쪽은 꼭 필요한 점만 남기고, 둥근 어깨에 점을 한 줄 더 둔다
            ring = _split(simplify(ring, slack), max(size * 1.7, reach * 1.6))
            deep_at = reach * 0.42
            shoulder = []
            for a, b, c in zip(ring[-1:] + ring[:-1], ring, ring[1:] + ring[:1]):
                way = (c - a).normalized()
                for sign in (1, -1):
                    p = b + Vector((-way.y, way.x, 0)) * sign * deep_at
                    if _inside(p, ring) and _distance(p, ring) > deep_at * 0.8 and all((p - q).length > deep_at * 0.7 for q in shoulder):
                        shoulder.append(p)
            inner = [(p.x, p.y) for p in shoulder] + [(x, y) for x, y in _grid(ring, size) if _distance(Vector((x, y, 0)), ring) > max(reach * 0.9, size * 0.4)]
        flat = [Vector((v.x, v.y)) for v in ring] + [Vector(p) for p in inner]
        edges = [(i, (i + 1) % len(ring)) for i in range(len(ring))]
        verts, _, faces, *_ = delaunay_2d_cdt(flat, edges, [], 1, 1e-6)
        bm = bmesh.new()
        layer = _edge_layer(bm)
        uv = bm.loops.layers.uv.new('uv')
        ring_count = len(ring)
        deep = []
        for v in verts:
            d = _distance(Vector((v.x, v.y, 0)), ring)
            k = min(1.0, d / reach)
            deep.append(k * thick / 2 if ridge else math.sqrt(max(0.0, 1 - (1 - k) ** 2)) * thick / 2)
        lift = bend or (lambda x, y: 0.0)
        front = [bm.verts.new((v.x, v.y, lift(v.x, v.y) + z)) for v, z in zip(verts, deep)]
        behind = [front[i] if deep[i] < 1e-6 else bm.verts.new((v.x, v.y, lift(v.x, v.y) - deep[i])) for i, v in enumerate(verts)] if back else []
        for one, sign in ((front, 1), (behind, -1)):
            if not one:
                continue
            for f in faces:
                order = [one[i] for i in f]
                if len(set(order)) < 3:
                    continue
                try:
                    face = bm.faces.new(order if sign > 0 else order[::-1])
                except ValueError:
                    continue
                near = min(deep[i] for i in f) < thick * 0.2
                face[layer] = 1.0 if near and level == 'high' and sharp else 0.0
                for loop in face.loops:
                    loop[uv].uv = (loop.vert.co.x * sign + (20 if sign < 0 else 0), loop.vert.co.y)
        bm.normal_update()
        _face_out(bm)
        return bm
    make.own_uv = True
    return make


def _face_out(bm):
    """앞면은 +z, 뒷면은 -z를 보게 한다."""
    uv = bm.loops.layers.uv['uv']
    wrong = [f for f in bm.faces if (f.normal.z < 0) == (f.loops[0][uv].uv.x < 10)]
    if wrong:
        bmesh.ops.reverse_faces(bm, faces=wrong)


def _grid(ring, size):
    xs, ys = [v.x for v in ring], [v.y for v in ring]
    out = []
    rows = int((max(ys) - min(ys)) / (size * 0.87)) + 1
    cols = int((max(xs) - min(xs)) / size) + 1
    for j in range(rows + 1):
        for i in range(cols + 1):
            p = Vector((min(xs) + (i + (j % 2) * 0.5) * size, min(ys) + j * size * 0.87, 0))
            if _inside(p, ring):
                out.append((p.x, p.y))
    return out


def strip(path, width, axis=(0, 0, 1), thick=0.0008, cup=0.0, low=8, fine=48, closed=False, narrow=None):
    """길을 따라가는 리본. axis는 폭의 방향, cup은 폭 가운데가 볼록한 정도, narrow(t)는 자리마다 폭의 비율"""
    wide = Vector(axis).normalized()

    def make(level):
        points = _curve([Vector(p) for p in path], fine if level == 'high' else low, closed)
        across = 8 if level == 'high' else 2
        bm = bmesh.new()
        _edge_layer(bm)
        uv = bm.loops.layers.uv.new('uv')
        n = len(points)
        run = [0.0]
        for a, b in zip(points, points[1:]):
            run.append(run[-1] + (b - a).length)
        layers = {}
        for side in (1, -1):
            for i, p in enumerate(points):
                ahead = points[(i + 1) % n] if closed or i < n - 1 else p
                behind = points[i - 1] if closed or i else p
                normal = wide.cross(ahead - behind).normalized()
                w = width * (narrow(i / (n - 1)) if narrow else 1.0)
                for k in range(across + 1):
                    s = k / across * 2 - 1
                    layers[side, i, k] = bm.verts.new(p + wide * s * w / 2 + normal * (side * thick / 2 + cup * (1 - s * s)))
        last = n if closed else n - 1
        for side in (1, -1):
            for i in range(last):
                j = (i + 1) % n
                top = run[j] if j else run[-1] + (points[0] - points[-1]).length
                for k in range(across):
                    q = [(i, k, run[i]), (j, k, top), (j, k + 1, top), (i, k + 1, run[i])]
                    f = bm.faces.new([layers[side, a, b] for a, b, _ in (q if side > 0 else q[::-1])])
                    for loop, (a, b, along) in zip(f.loops, q if side > 0 else q[::-1]):
                        loop[uv].uv = (along + (0 if side > 0 else 30), b / across * width)
        for i in range(last):
            j = (i + 1) % n
            for k, flip in ((0, True), (across, False)):
                q = [layers[1, i, k], layers[1, j, k], layers[-1, j, k], layers[-1, i, k]]
                f = bm.faces.new(q[::-1] if flip else q)
                for loop, at in zip(f.loops, ((0, 0), (1, 0), (1, 1), (0, 1))):
                    loop[uv].uv = (60 + run[i] + at[0] * 0.002, at[1] * 0.001)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return bm
    make.own_uv = True
    return make


def _curve(pts, count, closed=False):
    n = len(pts)
    fine = []
    spans = n if closed else n - 1
    for i in range(spans):
        a = pts[i - 1] if closed or i else pts[i] * 2 - pts[i + 1]
        b, c = pts[i], pts[(i + 1) % n]
        d = pts[(i + 2) % n] if closed or i + 2 < n else c * 2 - b
        for k in range(16):
            t = k / 16
            fine.append(0.5 * ((2 * b) + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    if not closed:
        fine.append(pts[-1])
    return _even(fine, count, closed)


def _even(fine, count, closed):
    ring = fine + [fine[0]] if closed else fine
    lengths = [0.0]
    for a, b in zip(ring, ring[1:]):
        lengths.append(lengths[-1] + (b - a).length)
    out = []
    for i in range(count):
        want = lengths[-1] * i / (count if closed else count - 1)
        k = next((j for j in range(1, len(lengths)) if lengths[j] >= want - 1e-9), len(lengths) - 1)
        span = lengths[k] - lengths[k - 1]
        out.append(ring[k - 1].lerp(ring[k], (want - lengths[k - 1]) / span if span else 0))
    return out


def ball(r, squash=1.0, low=(12, 8), fine=(40, 26), bumps=None):
    """공. bumps(방향 벡터)는 반지름에 곱하는 값"""
    def make(level):
        bm = bmesh.new()
        _edge_layer(bm)
        a, b = fine if level == 'high' else low
        bmesh.ops.create_uvsphere(bm, u_segments=a, v_segments=b, radius=1.0, calc_uvs=False)
        uv = bm.loops.layers.uv.new('uv')
        for v in bm.verts:
            d = v.co.normalized()
            d = Vector((d.x, d.z, -d.y))
            k = bumps(d) if bumps else 1.0
            v.co = Vector((d.x * r * k, d.y * r * squash * k, d.z * r * k))
        # 여섯 면으로 나눠 펴면 극점에서 무늬가 몰리지 않는다
        bm.normal_update()
        for f in bm.faces:
            up = f.calc_center_median().y >= 0
            for loop in f.loops:
                d = Vector((loop.vert.co.x, loop.vert.co.y / max(squash, 1e-3), loop.vert.co.z)).normalized()
                # 위아래 반구를 각각 둥글게 편다(면적이 고르게 되는 방식)
                k = math.sqrt(2 / (1 + abs(d.y)))
                loop[uv].uv = (d.x * k * r * 1.2 + (0 if up else 10), d.z * k * r * 1.2)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        return bm
    make.own_uv = True
    return make


def scales(tiers, petals):
    """솔방울의 비늘. tiers는 층마다 (반지름, 높이), petals는 한 층의 비늘 수. 아래로 갈수록 벌어진다"""
    def make(level):
        bm = bmesh.new()
        _edge_layer(bm)
        uv = bm.loops.layers.uv.new('uv')
        for i, (r, y) in enumerate(tiers):
            for j in range(petals):
                a = (j + 0.5 * (i % 2)) / petals * math.tau
                half = math.pi / petals * 0.98

                def at(angle, radius, up):
                    return bm.verts.new((math.cos(angle) * radius, y + up, math.sin(angle) * radius))
                root, left, right = at(a, r * 0.25, 0.0055), at(a - half, r * 0.80, 0.0030), at(a + half, r * 0.80, 0.0030)
                tip, under = at(a, r * 1.12, 0.0012), at(a, r * 0.55, -0.0045)
                for tri, shift in (((root, tip, left), 0), ((root, right, tip), 1), ((under, left, tip), 2), ((under, tip, right), 3)):
                    f = bm.faces.new(tri)
                    for loop in f.loops:
                        # 비늘은 모두 같은 그림을 쓴다
                        k = {root: (0.0, 0.0), left: (-0.004, 0.010), right: (0.004, 0.010), tip: (0.0, 0.016), under: (0.0, 0.002)}[loop.vert]
                        loop[uv].uv = (k[0] + 0.012 * (shift // 2) + 0.030 * j + i * 0.30, k[1])
        bm.normal_update()
        for f in bm.faces:
            c = f.calc_center_median()
            if f.normal.dot(Vector((c.x, 0, c.z))) < 0:
                f.normal_flip()
        return bm
    make.own_uv = True
    return make


def candy_cane(height, r, hook):
    """지팡이 사탕의 가운데 줄. 무늬는 색칠에서 낸다"""
    pts = [(0, 0, 0), (0, height * 0.5, 0), (0, height - hook, 0)]
    for i in range(1, 8):
        a = i / 7 * math.radians(200)
        pts.append((hook - math.cos(a) * hook, height - hook + math.sin(a) * hook, 0))
    return pts


class Prop(BaseProp):
    """공용 Prop에 두 가지를 더했다.

    - 잔 모양(low=False)을 여러 자리에 놓으면 모두 굽는다. 어느 조각 위에 얹힌 것인지 on=으로 고를 수 있다(part() 값)
    - 물레 모양의 위아래는 막지 않는 것이 기본이다. 속이 보이는 컵과 바구니가 많다
    """

    def add(self, make, look, at=(0, 0, 0), on=None, **more):
        if more.get('low', True):
            return super().add(make, look, at, **more)
        for spot in places(at):
            super().add(make, look, spot, **more)
            if on is not None:
                self.parts[-1]['host'] = on
        return self

    def part(self):
        """방금 더한 조각의 번호"""
        return len(self.parts) - 1

    def lathe(self, profile, look, at=(0, 0, 0), sides=14, caps=False, **more):
        return self.add(lathe(profile, sides, caps=caps), look, at, **more)

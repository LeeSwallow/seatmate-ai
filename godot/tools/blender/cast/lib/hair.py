"""머리카락을 가닥 단위로 만든다. 가닥 하나는 납작한 렌즈 모양의 관이고 끝이 뾰족하다."""
import math
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from .mesh import Patch, coords, smooth

C = np.array([0.0, 0.03, 1.47])


class Head:
    """머리 겉면을 방향(방위각, 높이각)으로 찾는다. 방위각 0은 앞, 90은 캐릭터의 왼쪽, 180은 뒤."""

    def __init__(self, objects, center=C):
        self.c = np.array(center, float)
        v, f = [], []
        for ob, keep in objects:
            me = ob.data
            p = coords(me)
            n = len(v)
            v += p.tolist()
            for q in me.polygons:
                # 팔과 어깨는 뺀다. 머리에서 먼 면에 가닥이 끌려가지 않게 한다
                if any(p[i][2] < 1.33 or abs(p[i][0]) > 0.125 for i in q.vertices):
                    continue
                if keep is None or q.material_index in keep:
                    f.append([i + n for i in q.vertices])
        self.tree = BVHTree.FromPolygons(v, f)

    def dir(self, az, el):
        a, e = math.radians(az), math.radians(el)
        return np.array([math.sin(a) * math.cos(e), -math.cos(a) * math.cos(e), math.sin(e)])

    def radius(self, d):
        # 바깥에서 안쪽으로 쏘아 가장 바깥 면을 찾는다
        o = Vector(self.c + d * 0.4)
        hit = self.tree.ray_cast(o, Vector(-d), 0.4)
        return 0.4 - hit[3] if hit[0] is not None else 0.085

    def at(self, az, el, off=0.0):
        d = self.dir(az, el)
        # 살짝 흔들어 평균을 내면 귀 같은 작은 굴곡에 가닥이 튀지 않는다
        r = np.mean([self.radius(self.dir(az + a, el + e)) for a, e in ((0, 0), (5, 0), (-5, 0), (0, 5), (0, -5))])
        return self.c + d * (r + off)


def glide(head, a, b, off, n=9, lift=0.0):
    """머리 겉면을 따라 방향 a에서 b까지 잇는 점들. off는 (시작, 가운데, 끝) 띄우는 높이다."""
    a, b = a / np.linalg.norm(a), b / np.linalg.norm(b)
    w = math.acos(np.clip(a.dot(b), -1, 1))
    out = []
    for t in np.linspace(0, 1, n):
        d = (math.sin((1 - t) * w) * a + math.sin(t * w) * b) / math.sin(w)
        o = np.interp(t, (0, 0.5, 1), off) + lift * math.sin(math.pi * t)
        rs = []
        for dx, dz in ((0, 0), (0.12, 0), (-0.12, 0), (0, 0.12), (0, -0.12)):
            q = d + np.array([dx * abs(d[1]), dx * abs(d[0]), dz])
            rs.append(head.radius(q / np.linalg.norm(q)))
        out.append(head.c + d * (np.mean(rs) + o))
    return out


def spline(points, n):
    """캣멀롬 곡선을 길이가 고른 n개의 점으로 나눈다."""
    p = np.asarray(points, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    out = []
    for i in range(1, len(p) - 2):
        for t in np.linspace(0, 1, 24, endpoint=False):
            a, b, c, d = p[i - 1:i + 3]
            out.append(0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    out.append(p[-2])
    out = np.array(out)
    s = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(out, axis=0), axis=1))])
    q = np.linspace(0, s[-1], n)
    return np.stack([np.interp(q, s, out[:, k]) for k in range(3)], 1), s[-1]


def strand(patch, points, width, thick, outward, weight, rows=14, u=(0.1, 0.5), v=(0.0, 1.0),
           cols=4, bulge=1.0, roll=0.0, mat=0, taper=None):
    """points: 지나갈 점. width: 가장 넓은 폭(m) 또는 t -> 폭 배율을 정하는 taper와 함께.
    outward(p, t): 바깥 방향. weight(p, t): 뼈 무게."""
    p, length = spline(points, rows)
    t = np.linspace(0, 1, rows)
    tan = np.gradient(p, axis=0)
    tan /= np.linalg.norm(tan, axis=1)[:, None]
    prof = taper(t) if taper is not None else np.minimum(smooth(-0.05, 0.25, t), 1 - smooth(0.55, 1.0, t) ** 1.2)
    verts, uvs, ws = [], [], []
    ring = cols + 1 + 1  # 바깥쪽 cols+1개, 안쪽 1개
    for i in range(rows):
        o = np.asarray(outward(p[i], t[i]), float)
        o -= tan[i] * o.dot(tan[i])
        o /= np.linalg.norm(o) + 1e-9
        side = np.cross(tan[i], o)
        if roll:
            r = roll(t[i]) if callable(roll) else roll
            o, side = o * math.cos(r) + side * math.sin(r), side * math.cos(r) - o * math.sin(r)
        w = max(width * prof[i], 0.0004) / 2
        h = thick * min(1.0, prof[i] * 1.5)
        for c in range(cols + 1):
            x = -1 + 2 * c / cols
            verts.append(p[i] + side * w * x + o * h * bulge * (1 - x * x))
            uvs.append((u[0] + (u[1] - u[0]) * c / cols, 1 - (v[0] + (v[1] - v[0]) * t[i])))
        verts.append(p[i] - o * h * 0.45)
        uvs.append(((u[0] + u[1]) / 2, 1 - (v[0] + (v[1] - v[0]) * t[i])))
        ws += [weight(p[i], t[i])] * ring
    faces = []
    for i in range(rows - 1):
        a, b = i * ring, (i + 1) * ring
        for c in range(cols):
            faces.append((a + c, a + c + 1, b + c + 1, b + c))
        faces.append((a + cols, a + cols + 1, b + cols + 1, b + cols))
        faces.append((a + cols + 1, a, b, b + cols + 1))
    patch.add(verts, faces, uvs, ws, mat)
    return length


def chain_weight(joints, root='J_Bip_C_Head', hold=0.12):
    """joints: [(뼈 이름, 시작점)]. 점이 사슬의 어디쯤인지에 따라 이웃한 두 뼈에 나눠 싣는다."""
    pos = np.array([j[1] for j in joints])

    def f(p, t):
        d = np.linalg.norm(pos - p, axis=1)
        k = int(np.argmin(d))
        a, b = max(k - 1, 0), min(k + 1, len(pos) - 1)
        other = a if d[a] < d[b] or b == k else b
        if other == k:
            return {joints[k][0]: 1.0}
        x = d[other] / (d[k] + d[other] + 1e-9)
        w = {joints[k][0]: x, joints[other][0]: 1 - x}
        if t < hold:
            h = 1 - t / hold
            w = {n: q * (1 - h) for n, q in w.items()}
            w[root] = w.get(root, 0) + h
        return w
    return f

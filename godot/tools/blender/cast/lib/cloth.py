"""옷을 격자 면으로 만든다. 몸에 광선을 쏘아 겉모양을 재고, 가장 튀어나온 곳을 따라 매끈하게 띄운다.
격자라서 그림 좌표가 네모반듯하고, 그림의 점마다 몸의 어디인지 알 수 있다."""
import math
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from .mesh import coords, smooth, weights_of

DROP = {'J_Sec_L_Bust1': 'J_Bip_C_UpperChest', 'J_Sec_L_Bust2': 'J_Bip_C_UpperChest',
        'J_Sec_R_Bust1': 'J_Bip_C_UpperChest', 'J_Sec_R_Bust2': 'J_Bip_C_UpperChest'}


def blur(a, k, axis, wrap=False):
    r = int(math.ceil(k * 2.5))
    if r < 1:
        return a
    w = np.exp(-0.5 * (np.arange(-r, r + 1) / k) ** 2)
    w /= w.sum()
    p = np.pad(a, [(r, r) if i == axis else (0, 0) for i in range(a.ndim)], mode='wrap' if wrap else 'edge')
    return np.apply_along_axis(lambda x: np.convolve(x, w, 'valid'), axis, p)


def widen(a, r, axis, wrap=False):
    p = np.pad(a, [(r, r) if i == axis else (0, 0) for i in range(a.ndim)], mode='wrap' if wrap else 'edge')
    return np.max([np.take(p, range(i, i + a.shape[axis]), axis) for i in range(2 * r + 1)], 0)


class BodyMap:
    def __init__(self, body, face=None):
        me = body.data
        self.P = coords(me)
        self.W = [self._fold(w) for w in weights_of(body)]
        skin = [i for i, m in enumerate(me.materials) if m and 'SKIN' in m.name]
        self.F = [tuple(p.vertices) for p in me.polygons if p.material_index in skin]
        self.tree = BVHTree.FromPolygons(self.P.tolist(), self.F)
        self.parts = {}
        P = self.P

        def part(name, test):
            f = [q for q in self.F if all(test(P[i]) for i in q)]
            self.parts[name] = BVHTree.FromPolygons(P.tolist(), f)
        part('torso', lambda p: abs(p[0]) < 0.122 and 0.76 < p[2] < 1.36 or (abs(p[0]) < 0.17 and 0.76 < p[2] < 1.1))
        part('neck', lambda p: abs(p[0]) < 0.075 and p[2] > 1.285 and p[2] < 1.42)
        for s, n in ((1, 'L'), (-1, 'R')):
            part('arm' + n, lambda p, s=s: p[0] * s > 0.076 and p[2] > 1.15)
            part('leg' + n, lambda p, s=s: p[0] * s > 0.0 and p[2] < 0.9)

    @staticmethod
    def _fold(w):
        out = {}
        for k, x in w.items():
            k = DROP.get(k, k)
            out[k] = out.get(k, 0) + x
        return out

    def ray(self, part, center, d, far=0.35, default=0.05):
        hit = self.parts[part].ray_cast(Vector(center + d * far), Vector(-d), far)
        return far - hit[3] if hit[0] is not None else default

    def weight(self, p, only=None):
        """가장 가까운 살갗의 뼈 무게를 세 점 사이에서 나눠 가져온다."""
        q, _, i, _ = self.tree.find_nearest(Vector(p))
        f = self.F[i]
        v = [self.P[k] for k in f]
        d = np.array([1 / (np.linalg.norm(q - Vector(x)) + 1e-4) for x in v])
        d /= d.sum()
        out = {}
        for k, a in zip(f, d):
            for b, x in self.W[k].items():
                out[b] = out.get(b, 0) + x * a
        if only:
            kept = {b: x for b, x in out.items() if only(b)}
            if kept:
                out = kept
        return dict(sorted(out.items(), key=lambda t: -t[1])[:4])


    def cloth(self, p, only=None):
        """겹쳐 입은 옷이 서로 뚫고 나오지 않게 하는 무게. 몸통 가운데는 팔을 따라가지 않고,
        손목 언저리는 어느 옷이든 같은 비율로 손을 따라간다."""
        x = abs(p[0])
        if x > 0.42:
            s = 'L' if p[0] > 0 else 'R'
            h = 0.5 * float(smooth(0.500, 0.552, x))
            return {f'J_Bip_{s}_LowerArm': 1 - h, f'J_Bip_{s}_Hand': h}
        w = self.weight(p, only)
        # 겉옷과 속옷의 같은 자리는 같은 살갗을 본다. 옷의 두께만큼 x가 달라도 무게가 어긋나지 않는다
        x = abs(self.tree.find_nearest(Vector(p))[0][0])
        k = float(smooth(0.066, 0.128, x))
        if k < 1 and p[2] > 0.95:
            cut = {b: (w0 * k if 'Arm' in b else w0 * (0.35 + 0.65 * k) if 'Shoulder' in b else w0) for b, w0 in w.items()}
            left = sum(w.values()) - sum(cut.values())
            if left > 0:
                cut['J_Bip_C_UpperChest'] = cut.get('J_Bip_C_UpperChest', 0) + left
            w = cut
        return w


class Sheet:
    """행×열의 점 격자. uv는 그림에서 차지하는 네모(u0, v0, u1, v1)이고 v는 위에서 아래로 센다."""

    def __init__(self, pts, uv, closed=False, flip=False):
        self.p = np.asarray(pts, float)
        self.uv, self.closed, self.flip = uv, closed, flip
        self.w = None

    def put(self, patch, weight, mat=0, relax=0):
        p = self.p
        r, c = p.shape[:2]
        ws = [weight(q) for q in p.reshape(-1, 3)] if self.w is None else self.w
        if relax:
            ws = relax_weights(ws, r, c, relax, self.closed)
        cols = c + 1 if self.closed else c
        q = np.concatenate([p, p[:, :1]], 1) if self.closed else p
        W = []
        for i in range(r):
            row = ws[i * c:(i + 1) * c]
            W += row + ([row[0]] if self.closed else [])
        u = np.linspace(self.uv[0], self.uv[2], cols)
        v = np.linspace(self.uv[1], self.uv[3], r)
        uv = np.stack([np.tile(u, r), 1 - np.repeat(v, cols)], 1)
        f = []
        for i in range(r - 1):
            for j in range(cols - 1):
                a, b, d, e = i * cols + j, i * cols + j + 1, (i + 1) * cols + j + 1, (i + 1) * cols + j
                f.append((a, e, d, b) if self.flip else (a, b, d, e))
        patch.add(q.reshape(-1, 3), f, uv, W, mat)
        self.full = q
        return self

    def texel(self, h, w):
        """그림 전체에서 이 격자가 차지하는 칸과, 그 칸의 점마다 몸의 좌표."""
        u0, v0, u1, v1 = self.uv
        x0, x1, y0, y1 = int(u0 * w), int(math.ceil(u1 * w)), int(v0 * h), int(math.ceil(v1 * h))
        q = self.full
        r, c = q.shape[:2]
        yy = np.linspace(0, r - 1, y1 - y0)
        xx = np.linspace(0, c - 1, x1 - x0)
        i, j = np.clip(yy.astype(int), 0, r - 2), np.clip(xx.astype(int), 0, c - 2)
        fy, fx = (yy - i)[:, None, None], (xx - j)[None, :, None]
        a = q[i][:, j] * (1 - fx) + q[i][:, j + 1] * fx
        b = q[i + 1][:, j] * (1 - fx) + q[i + 1][:, j + 1] * fx
        s = np.linspace(0, 1, y1 - y0)[:, None] * np.ones((1, x1 - x0))
        t = np.linspace(0, 1, x1 - x0)[None, :] * np.ones((y1 - y0, 1))
        return (slice(y0, y1), slice(x0, x1)), a * (1 - fy) + b * fy, s, t


def relax_weights(ws, r, c, times, closed):
    names = sorted({k for w in ws for k in w})
    a = np.zeros((r, c, len(names)))
    ix = {n: i for i, n in enumerate(names)}
    for k, w in enumerate(ws):
        t = sum(w.values()) or 1
        for n, x in w.items():
            a[k // c, k % c, ix[n]] = x / t
    for _ in range(times):
        b = np.pad(a, ((1, 1), (0, 0), (0, 0)), mode='edge')
        b = (b[:-2] + b[2:]) / 2
        d = np.pad(a, ((0, 0), (1, 1), (0, 0)), mode='wrap' if closed else 'edge')
        d = (d[:, :-2] + d[:, 2:]) / 2
        a = a * 0.4 + b * 0.3 + d * 0.3
    out = []
    for w in a.reshape(-1, len(names)):
        k = np.argsort(-w)[:4]
        out.append({names[i]: float(w[i]) for i in k if w[i] > 0.003})
    return out


class Torso:
    """몸통의 겉모양. s=0이 밑단, 1이 목둘레. 어깨 위는 가슴 가운데에서 비스듬히 위로 잰다."""
    Y, ZC, EL = 0.012, 1.185, 66

    def __init__(self, bm, hem, rows=44, cols=96, wide=(3, 2), fit=0.45, soft=1.6, waist=0.5):
        self.hem = hem
        self.rows, self.cols = rows, cols
        # 세로 간격이 고르도록 곧은 부분과 어깨 부분의 길이를 견준다
        self.split = (self.ZC - hem) / ((self.ZC - hem) + 0.17)
        S = np.linspace(0, 1, rows)
        A = np.linspace(0, 360, cols, endpoint=False)
        R = np.array([[bm.ray('torso', self.center(s), self.dir(a, s), default=np.nan) for a in A] for s in S])
        for i in range(rows):  # 구멍은 옆 각도 값으로 메운다
            bad = np.isnan(R[i])
            if bad.all():
                R[i] = R[i - 1]
            elif bad.any():
                R[i][bad] = np.interp(A[bad], A[~bad], R[i][~bad], period=360)
        self.raw = R.copy()
        E = widen(widen(R, wide[0], 1, True), wide[1], 0)
        # 가슴 아래로는 곧게 떨어지되 허리를 조금 살린다
        low = S < self.split
        if low.any():
            top = E[int(np.argmin(np.abs(S - self.split)))]
            z = hem + (self.ZC - hem) * S / self.split
            w = np.exp(-((z - 1.02) / 0.075) ** 2) * waist
            hang = top[None] * (1 - 0.10 * w[:, None])
            E = np.where(low[:, None], np.maximum(E, E * (1 - fit) + hang * fit), E)
        self.R = blur(blur(E, soft, 0), soft * 1.6, 1, True)
        self.S, self.A = S, A

    def center(self, s):
        if s < self.split:
            return np.array([0, self.Y, self.hem + (self.ZC - self.hem) * s / self.split])
        return np.array([0, self.Y, self.ZC])

    def dir(self, a, s):
        """a: 0이 앞, 90이 캐릭터의 왼쪽(+X)."""
        e = 0 if s < self.split else math.radians(self.EL * (s - self.split) / (1 - self.split))
        t = math.radians(a)
        return np.array([math.sin(t) * math.cos(e), -math.cos(t) * math.cos(e), math.sin(e)])

    def radius(self, a, s):
        y = np.clip(s, 0, 1) * (self.rows - 1)
        x = (a % 360) / 360 * self.cols
        i, j = min(int(y), self.rows - 2), int(x) % self.cols
        fy, fx = y - i, x - int(x)
        k = (j + 1) % self.cols
        return (self.R[i, j] * (1 - fx) + self.R[i, k] * fx) * (1 - fy) + (self.R[i + 1, j] * (1 - fx) + self.R[i + 1, k] * fx) * fy

    def at(self, a, s, off=0.0):
        return self.center(s) + self.dir(a, s) * (self.radius(a, s) + off)

    def s_of(self, z):
        return (z - self.hem) / (self.ZC - self.hem) * self.split

    def angle_for(self, x, s, off=0.0):
        """앞섶의 가로 위치 x에 놓이는 각도."""
        lo, hi = 0.0, 89.0
        for _ in range(24):
            m = (lo + hi) / 2
            if abs(self.at(m, s, off)[0]) < x:
                lo = m
            else:
                hi = m
        return lo


def limb(bm, part, axis, radius, seg=16, turns=0.0):
    """팔이나 다리를 감싸는 관. axis: 축의 점들, radius(i, 각도, 몸의 반지름) -> 옷의 반지름."""
    axis = np.asarray(axis, float)
    tan = np.gradient(axis, axis=0)
    tan /= np.linalg.norm(tan, axis=1)[:, None]
    out = np.zeros((len(axis), seg, 3))
    raw = np.zeros((len(axis), seg))
    frames = []
    for i in range(len(axis)):
        t = tan[i]
        ref = np.array([0, -1.0, 0]) if abs(t[1]) < 0.9 else np.array([0, 0, 1.0])
        a = ref - t * ref.dot(t)
        a /= np.linalg.norm(a)
        b = np.cross(t, a)
        frames.append((a, b))
        for j in range(seg):
            w = 2 * math.pi * j / seg + turns
            d = a * math.cos(w) + b * math.sin(w)
            raw[i, j] = bm.ray(part, axis[i], d, 0.16, np.nan)
    m = np.nanmedian(raw, axis=1)
    for i in range(len(axis)):
        raw[i][np.isnan(raw[i])] = m[i] if not np.isnan(m[i]) else np.nanmedian(m)
    env = blur(blur(widen(raw, 1, 1, True), 0.8, 0), 0.8, 1, True)
    for i in range(len(axis)):
        a, b = frames[i]
        for j in range(seg):
            w = 2 * math.pi * j / seg + turns
            out[i, j] = axis[i] + (a * math.cos(w) + b * math.sin(w)) * radius(i, w, env[i, j])
    return out


def shorts(body, bm):
    """바탕의 반바지를 점, 면, uv, 무게로 꺼내고 아랫단 두 고리를 찾는다. uv 이음매는 하나로 합친다."""
    me = body.data
    mi = [i for i, m in enumerate(me.materials) if m and m.name.startswith('Bottoms')][0]
    P, W = coords(me), weights_of(body)
    layer = me.uv_layers[0].data
    polys = [p for p in me.polygons if p.material_index == mi]
    key, v, w, f, uv = {}, [], [], [], []
    for p in polys:
        q = []
        for i in p.vertices:
            k = tuple(np.round(P[i], 5))
            if k not in key:
                key[k] = len(v)
                v.append(P[i])
                w.append(BodyMap._fold({b: x for b, x in W[i].items() if 'Tops' not in b}) or bm.weight(P[i]))
            q.append(key[k])
        if len(set(q)) == len(q):
            f.append(q)
            uv.append([tuple(layer[l].uv) for l in p.loop_indices])
    v = np.array(v)
    edges = {}
    for q in f:
        for a, b in zip(q, q[1:] + q[:1]):
            edges[(a, b)] = edges.get((a, b), 0) + 1
    rim = {b: a for (a, b) in edges if (b, a) not in edges}  # 새 면은 반대 방향으로 이어야 한다
    loops, seen = [], set()
    for s in list(rim):
        if s in seen:
            continue
        lp, x = [], s
        while x in rim and x not in seen:
            seen.add(x)
            lp.append(x)
            x = rim[x]
        loops.append(lp)
    hems = [l for l in loops if v[l][:, 2].mean() < 0.74 and len(l) > 8]
    return v, f, uv, w, hems


def nearest_uv(tex_px, size):
    return tex_px / size

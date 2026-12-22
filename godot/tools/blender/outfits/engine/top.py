"""윗옷의 틀. 티셔츠, 블라우스, 카디건, 재킷, 코트가 모두 이 틀에서 나온다.

상자 좌표 (i, j, k): i는 좌우(+가 하린의 오른쪽), j는 뒤(0)에서 앞(D), k는 밑단(0)에서 어깨(H).
"""
import numpy as np

from .body import Tree, inflate, shell
from .quads import boxes, cut

BODY, SLEEVE, HEM, CUFF = 0, 1, 2, 3


def lerp(a, b, t):
    return a + (b - a) * t


def curve(points, x):
    """[(위치, 값), ...]을 부드럽게 잇는다"""
    p = sorted(points)
    xs, ys = [a for a, _ in p], [np.asarray(b, float) for _, b in p]
    if x <= xs[0]:
        return ys[0]
    if x >= xs[-1]:
        return ys[-1]
    i = next(k for k in range(1, len(xs)) if x <= xs[k])
    t = (x - xs[i - 1]) / (xs[i] - xs[i - 1])
    return ys[i - 1] + (ys[i] - ys[i - 1]) * (t * t * (3 - 2 * t))


class Frame:
    """몸의 기준점"""

    def __init__(self, body):
        j = body.joint
        self.body = body
        self.shoulder, self.elbow, self.wrist = (j['Right' + n] for n in ('UpperArm', 'LowerArm', 'Hand'))
        self.hip = j['RightUpperLeg']
        self.mid = {}

    def center(self, z):
        """몸통 가운데의 앞뒤 자리"""
        k = round(z, 3)
        if k not in self.mid:
            t = self.body.tree
            zz = max(z, 0.845)
            f, b = t.outer((0.02, 0, zz), (0, 1, 0)), t.outer((0.02, 0, zz), (0, -1, 0))
            self.mid[k] = (f[1] + b[1]) / 2 if f is not None and b is not None else 0.0
        return self.mid[k]

    def arm(self, x):
        """팔 축의 자리. x는 늘 양수로 받는다"""
        s, e, w = self.shoulder, self.elbow, self.wrist
        if x < e[0]:
            return lerp(s, e, (x - s[0]) / (e[0] - s[0]))
        return lerp(e, w, (x - e[0]) / (w[0] - e[0]))


def torso_table(fr, z0, z1, ease, drop, rise, angles=64, step=0.01, exact=False):
    """높이와 방향마다 몸통 둘레까지의 거리. 천은 가슴에서 곧게 떨어지고(drop) 엉덩이에서 허리로 곧게 올라간다(rise)"""
    zs = np.arange(z0, z1 + 1e-6, step)
    th = np.arange(angles) * 2 * np.pi / angles
    R = np.zeros((len(zs), angles))
    for a, z in enumerate(zs):
        c = np.array([0, fr.center(z), z])
        for b, t in enumerate(th):
            h = fr.body.tree.outer(c, (np.cos(t), np.sin(t), 0), 0.3)
            R[a, b] = np.linalg.norm(h - c) if h is not None else 0.0
    # 다리 사이처럼 빈 곳은 옆의 값으로 메운다
    for a in range(len(zs)):
        ok = R[a] > 0
        if ok.any() and not ok.all():
            R[a] = np.interp(np.arange(angles), np.flatnonzero(ok), R[a][ok], period=angles)
    C = np.array([[0, fr.center(z)] for z in zs])
    dirs = np.stack([np.cos(th), np.sin(th)], 1)
    R = hullify(R, dirs)
    e = np.array([[ease(z, t) for t in th] for z in zs])
    R = R + e
    # 가운데가 앞뒤로 움직이므로, 거리는 몸의 가운데 선에서 다시 잰다
    for a in range(len(zs) - 2, -1, -1):
        R[a] = np.maximum(R[a], R[a + 1] - drop(zs[a]) * step - (C[a] - C[a + 1]) @ dirs.T)
    for a in range(1, len(zs)):
        R[a] = np.maximum(R[a], R[a - 1] - rise(zs[a]) * step - (C[a] - C[a - 1]) @ dirs.T)
    return zs, th, C, even(R, 6, exact)


def even(R, times, exact=False):
    """둘레를 고르게 한다. exact면 고르면서 줄어든 만큼 되돌린다"""
    def blur(R):
        for _ in range(times):
            R = (R + np.roll(R, 1, 1) + np.roll(R, -1, 1)) / 3
            R[1:-1] = (R[1:-1] * 2 + R[2:] + R[:-2]) / 4
        return R
    B = blur(R)
    return B + blur(R - B) * 1.0 if exact else B


def hullify(R, dirs):
    """천은 오목한 곳을 건너뛴다. 가로로 자른 모양을 볼록하게 만든다"""
    out = R.copy()
    for a in range(len(R)):
        P = R[a][:, None] * dirs
        # 방향 d로 갈 때 볼록 껍질까지의 거리 = 모든 면에 대한 최소. 지지 함수로 구한다
        sup = (P @ dirs.T).max(0)
        cosd = np.maximum(dirs @ dirs.T, 1e-6)
        ratio = np.where(dirs @ dirs.T > 0.05, sup[None] / cosd, np.inf)
        out[a] = ratio.min(1)
    return out


def tube_mesh(rings, cap=True):
    """고리들을 이은 막힌 관"""
    n = len(rings[0])
    V = [p for r in rings for p in r]
    F = [[a * n + b, a * n + (b + 1) % n, (a + 1) * n + (b + 1) % n, (a + 1) * n + b] for a in range(len(rings) - 1) for b in range(n)]
    if cap:
        for a, flip in ((0, True), (len(rings) - 1, False)):
            c = len(V)
            V.append(np.mean(rings[a], 0))
            for b in range(n):
                t = [a * n + b, a * n + (b + 1) % n, c]
                F.append(t[::-1] if flip else t)
    return np.array(V), F


def sleeve_mesh(fr, x0, x1, radius, sag=0.0, side=1, n=28, step=0.012):
    """소매 모양의 관. radius(x, 각도)는 팔 겉면에서 떨어진 거리"""
    rings = []
    xs = np.linspace(x0, x1, max(3, int((x1 - x0) / step)))
    for x in xs:
        c = fr.arm(x)
        ring = []
        for b in range(n):
            t = b * 2 * np.pi / n
            w = np.array([0, np.cos(t), np.sin(t)])
            h = fr.body.tree.outer(c, w, 0.09)
            r = np.linalg.norm(h - c) if h is not None else 0.03
            if x < 0.1:  # 몸통 속에서는 어깨 위쪽만 따른다
                r = min(r, 0.03 + 0.02 * max(0, np.sin(t)))
            r += radius(x, t)
            q = c + w * r
            q[2] -= sag * max(0.0, -np.sin(t)) * np.sin(np.pi * np.clip((x - x0) / (x1 - x0), 0, 1))
            q[0] *= side
            ring.append(q)
        rings.append(ring)
    v, f = tube_mesh(rings)
    if side < 0:
        f = [t[::-1] for t in f]
    return v, f


class Top:
    """spec에 적은 대로 윗옷 하나를 짓는다"""

    BASE = dict(
        a=6, D=4, R=4, n=2, rows=9, hem_rows=0, sleeve_rows=11, cuff_rows=0,
        hem_z=0.86, hem_h=0.03, armhole_z=1.172, shoulder_x=0.098, cuff_x=0.545, cuff_h=0.035,
        ease=0.016, sleeve=lambda x: 0.014, sag=0.0, drop=0.15, rise=0.4,
        neck=dict(front=24, side=46, back=54, shape='u'),
        front=None, shoulder_ease=0.007, hem_ease=None, cuff_r=0.004, voxel=0.005, soft=10,
    )

    def __init__(self, fr, **spec):
        self.fr = fr
        self.s = s = {**self.BASE, **spec}
        self.long = s['cuff_x'] > 0
        self.envelope()
        self.cage()

    # ---- 옷이 놓일 겉면 ----
    def envelope(self):
        s, fr = self.s, self.fr
        b = fr.body
        ease = s['ease'] if callable(s['ease']) else (lambda z, t: s['ease'])
        k = lambda v: v if callable(v) else (lambda z: v)
        zs, th, C, R = torso_table(fr, s['hem_z'] - 0.03, 1.2, ease, k(s['drop']), k(s['rise']))
        self.table = (zs, th, C, R)
        rings = [np.stack([C[a][0] + R[a] * np.cos(th), C[a][1] + R[a] * np.sin(th), np.full(len(th), zs[a])], 1) for a in range(len(zs))]
        parts = [tube_mesh(rings)]
        # 어깨, 가슴 위쪽, 목은 살갗을 부풀려 쓴다
        V, sh, sl = b.closed_v, s['shoulder_ease'], s['sleeve']
        neck = np.clip((V[:, 2] - 1.265) / 0.03, 0, 1)
        grow = np.where((V[:, 2] > 1.0) & (np.abs(V[:, 0]) < 0.2), sh * (1 - neck) + 0.0025 * neck, 0.0)
        parts.append((inflate(V, b.closed_f, grow), b.closed_f))
        far = min(s['cuff_x'], 0.55) + 0.012

        def loose(x, t):
            w = np.clip((x - 0.06) / 0.05, 0, 1)
            return sh * (1 - w) + sl(x) * w
        for side in (1, -1):
            parts.append(sleeve_mesh(fr, 0.012, far, loose, s['sag'], side))
        self.env = shell(parts, s['voxel'], s['soft'])

    # ---- 네모 면의 틀 ----
    def cage(self):
        s = self.s
        a, D, R, n = s['a'], s['D'], s['R'], s['n']
        h, c = s['hem_rows'], s['cuff_rows']
        H = h + s['rows'] + R
        L = s['sleeve_rows'] + c
        self.dim = a, D, R, n, h, c, H, L
        cells = [(i, j, k) for i in range(-a, a) for j in range(D) for k in range(H)]
        cells += [(i, j, k) for i in list(range(a, a + L)) + list(range(-a - L, -a)) for j in range(D) for k in range(H - R, H)]

        def hole(c_, d):
            i, j, k = c_
            if d[2] == -1 and k == 0:
                return True
            if d[2] == 1 and -n <= i < n and k == H - 1:
                return True
            return (d[0] == 1 and i == a + L - 1) or (d[0] == -1 and i == -a - L)

        def zone(c_, d):
            i, j, k = c_
            if i >= a or i < -a:
                return CUFF if (i >= a + L - c or i < -a - L + c) else SLEEVE
            return HEM if k < h else BODY

        q = boxes(cells, hole, zone)
        if s['front']:
            q = cut(q, lambda p, r: p[0] == 0 == r[0] and p[1] == D == r[1])
            self._sides(q)
        else:
            self.side = np.sign(q.uvw[:, 0])
        q.seam = {e for e in map(tuple, q.edges()[0]) if self._seam(q.uvw[e[0]], q.uvw[e[1]])}
        spots = [self.place(u, sd) for u, sd in zip(q.uvw, self.side)]
        lost = [tuple(u) for u, p in zip(q.uvw, spots) if p is None]
        if lost:
            raise ValueError(f'자리를 찾지 못한 점: {lost[:8]}')
        q.P = np.array(spots)
        # 늘어난 곳을 고르게 편다. 밑단, 소매 끝, 목둘레는 정한 자리에 둔다
        keep = q.is_border().astype(float)
        U = np.abs(q.uvw)
        if h:
            keep[U[:, 2] <= h] = 1
        if c:
            keep[U[:, 0] >= a + L - c] = 1
        for _ in range(40):
            q.P = q.smooth(1, 0.5, keep)
            self.hug(q, keep < 1)
        self.q = q
        self.keep = keep

    @staticmethod
    def tree_of(q):
        return Tree(q.P, q.tris())

    def _sides(self, q):
        """앞을 자르면 가운데 점이 둘이 된다. 어느 쪽 앞판의 것인지 가린다"""
        side = np.sign(q.uvw[:, 0])
        for f in q.F:
            m = np.sign(q.uvw[f][:, 0].sum())
            for v in f:
                if q.uvw[v][0] == 0 and q.uvw[v][1] == self.dim[1]:
                    side[v] = m
        self.side = side

    def _seam(self, u, v):
        a, D, R, n, h, c, H, L = self.dim
        m = (u + v) / 2
        ax, both = abs(m[0]), lambda k, x: abs(abs(u[k]) - x) < 1e-6 and abs(abs(v[k]) - x) < 1e-6
        mid = both(1, D / 2)
        if mid and ax <= a and m[2] <= H - R and both(0, a):
            return True  # 옆선
        if mid and ax <= a and both(2, H):
            return True  # 어깨선
        if mid and ax >= a and both(2, H - R):
            return True  # 소매 밑선
        if both(0, a) and m[2] >= H - R:
            return True  # 소매를 단 자리
        if h and both(2, h) and ax <= a:
            return True
        return bool(c and both(0, a + L - c))

    def hug(self, q, move):
        ids = np.flatnonzero(move)
        q.P[ids] = self.env.near(q.P[ids])[0]

    def rim(self, z):
        """앞을 연 옷의 앞선. 높이마다 가운데에서 떨어진 거리"""
        return float(curve(self.s['front'], z)) if self.s['front'] else 0.0

    def place(self, u, side):
        s, fr = self.s, self.fr
        a, D, R, n, h, c, H, L = self.dim
        i, j, k = u
        sx = 1 if i > 0 or (i == 0 and side > 0) else -1
        ai = abs(i)
        w = 2 * j / D - 1  # 뒤 -1, 앞 +1
        za = s['armhole_z']
        if ai >= a and k >= H - R and not (ai == a and k == H - R and False):
            if ai > a:
                return self._arm(ai, w, k, sx)
        top = 1.262
        if k <= h:
            z = lerp(s['hem_z'], s['hem_z'] + s['hem_h'], k / h) if h else s['hem_z']
        elif k <= H - R:
            z = lerp(s['hem_z'] + (s['hem_h'] if h else 0), za, (k - h) / (H - R - h))
        else:
            z = lerp(za, top, (k - (H - R)) / R)
        if k == H and ai <= n and (ai == n or j in (0, D)):
            return self._neck(i / n, w, side)
        if k == H:  # 어깨 위
            t = (ai - n) / (a - n)
            nk = self._neck(sx, w, side)
            x = lerp(abs(nk[0]), s['shoulder_x'], t)
            y = lerp(nk[1], fr.arm(x)[1] + w * 0.03, t)
            p = self.env.cast((sx * x, y, 1.5), (0, 0, -1))
            return p if p is not None and p[2] > 1.2 else np.array([sx * x, y, 1.275])
        if k <= H - R:
            cy = fr.center(z)
            if j == D and s['front'] and w > 0:
                x0 = self.rim(z)
                zs, th, C, Rr = self.table
                wide = abs(self.env.outer((0, cy, z), (1, 0.95, 0), 0.4)[0])
                x = lerp(x0, wide, ai / a)
                p = self.env.cast((sx * x, 0.6, z), (0, -1, 0), 1.0)
                return p
            d = np.array([i / a, w * 0.95, 0])
            p = self.env.outer((0, cy, z), d, 0.4)
            if k < h and s['hem_ease'] is not None:
                q = fr.body.tree.outer((0, cy, z), d, 0.3)
            return p
        # 가슴과 등의 윗부분
        x0 = self.rim(z) if (s['front'] and j == D) else 0.0
        x = lerp(x0, s['shoulder_x'], ai / a) if j in (0, D) else s['shoulder_x']
        if j not in (0, D):
            return self._arm(ai, w, k, sx)
        p = self.env.cast((sx * x, 0.6 * np.sign(w), z), (0, -np.sign(w), 0), 1.0)
        return p if p is not None else np.array([sx * x, w * 0.05, z])

    def _arm(self, ai, w, k, sx):
        s, fr = self.s, self.fr
        a, D, R, n, h, c, H, L = self.dim
        m = ai - a
        x1 = s['cuff_x'] - (s['cuff_h'] if c else 0)
        x = lerp(s['shoulder_x'], x1, m / (L - c)) if m <= L - c else lerp(x1, s['cuff_x'], (m - (L - c)) / c)
        v = 2 * (k - (H - R)) / R - 1
        ctr = fr.arm(x)
        d = np.array([0, w, v])
        if c and m >= L - c:
            t = fr.body.tree.outer(ctr, d, 0.08)
            r = (np.linalg.norm(t - ctr) if t is not None else 0.016)
            d = d / np.linalg.norm(d)
            r = 0.55 * r + 0.45 * 0.0185  # 손목의 단은 둥글다
            p = ctr + d * (r + s['cuff_r'])
        else:
            p = self.env.outer(ctr, d, 0.12)
            if p is None:
                p = ctr + d / np.linalg.norm(d) * 0.04
        p = np.array(p)
        p[0] = x * sx
        return p

    def _neck(self, u, w, side):
        """목둘레. 목 밑의 한 점에서 방향과 올려다보는 각도로 자리를 정한다"""
        nk = self.s['neck']
        c = np.array([0, nk.get('y', -0.008), nk.get('z', 1.235)])
        az = np.arctan2(w * nk.get('wy', 1.0), u)
        f = max(0.0, np.sin(az))
        b = max(0.0, -np.sin(az))
        if nk['shape'] == 'v':
            f = f ** 1.0 if f < 1 else 1.0
            f = 1 - 2 * abs(az - np.pi / 2) / np.pi if az > 0 else 0.0
        else:
            f = f ** 1.4
        e = nk['side'] + (nk['front'] - nk['side']) * f + (nk['back'] - nk['side']) * b ** 1.4
        e = np.radians(e)
        d = np.array([np.cos(az) * np.cos(e), np.sin(az) * np.cos(e), np.sin(e)])
        if self.s['front'] and w > 0:
            # 앞을 연 옷: 목둘레가 앞선의 맨 위에서 끝난다
            z = nk['top_z']
            end = self.env.cast((side * self.rim(z), 0.6, z), (0, -1, 0), 1.0)
            if u == 0:
                return end
            way = end - c
            stop = np.arctan2(way[1], abs(way[0]))
            e1 = np.arctan2(way[2], np.hypot(way[0], way[1]))
            f = np.clip(np.arctan2(w, abs(u)) / (np.pi / 2), 0, 1)
            az, e = stop * f, np.radians(nk['side']) * (1 - f) + e1 * f
            d = np.array([np.cos(az) * np.cos(e) * np.sign(u), np.sin(az) * np.cos(e), np.sin(e)])
        return self.env.outer(c, d, 0.3)

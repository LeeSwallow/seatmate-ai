"""아래옷의 틀: 바지(Pants)와 치마(Skirt).

상자 좌표 (i, j, k): i는 좌우(+가 하린의 오른쪽), j는 뒤(0)에서 앞(D), k는 밑단(0)에서 허리(H).
바지는 가운데 두 칸(i -1..1)이 밑위이고, 그 바깥의 a칸씩이 다리다.
"""
import numpy as np

from .body import Tree
from .quads import boxes
from .top import even, hullify, lerp, torso_table

LEG, BAND, HEM = 0, 1, 2


def leg_table(body, side, z0, z1, ease, drop, rise, angles=48, step=0.01):
    """다리 하나의 둘레. ease(z, 각도), 각도 0은 바깥쪽, 90도는 앞"""
    i = body.bones.index(side + 'UpperLeg'), body.bones.index(side + 'LowerLeg'), body.bones.index(side + 'Foot'), body.bones.index(side + 'Toes')
    mine = body.skin_w[:, list(i)].sum(1) > 0.5
    tree = Tree(body.skin_v, body.skin_f, mine)
    s = 1 if side == 'Right' else -1
    zs = np.arange(z0, z1 + 1e-6, step)
    th = np.arange(angles) * 2 * np.pi / angles
    dirs = np.stack([np.cos(th), np.sin(th)], 1)
    C, R = np.zeros((len(zs), 2)), np.zeros((len(zs), angles))
    for a, z in enumerate(zs):
        c = leg_axis(body, side, z)
        C[a] = c[:2]
        for b, d in enumerate(dirs):
            h = tree.outer(c, (d[0] * s, d[1], 0), 0.13)
            R[a, b] = np.linalg.norm(h - c) if h is not None else 0
        ok = R[a] > 0
        if ok.any() and not ok.all():
            R[a] = np.interp(np.arange(angles), np.flatnonzero(ok), R[a][ok], period=angles)
        elif not ok.any():
            R[a] = R[a - 1]
    R = hullify(R, dirs)
    R += np.array([[ease(z, t) for t in th] for z in zs])
    D = dirs * (s, 1)
    for a in range(len(zs) - 2, -1, -1):
        R[a] = np.maximum(R[a], R[a + 1] - drop(zs[a]) * step - (C[a] - C[a + 1]) @ D.T)
    for a in range(1, len(zs)):
        R[a] = np.maximum(R[a], R[a - 1] - rise(zs[a]) * step - (C[a] - C[a - 1]) @ D.T)
    return zs, th, C, even(R, 4, True)


def leg_axis(body, side, z):
    h, k, f = (body.joint[side + n] for n in ('UpperLeg', 'LowerLeg', 'Foot'))
    if z > k[2]:
        c = lerp(k, h, (z - k[2]) / (h[2] - k[2]))
        c = c + np.array([0, 0.004, 0])
    else:
        c = lerp(f, k, max(0.0, (z - f[2]) / (k[2] - f[2])))
        c = c + np.array([0, -0.012 * np.sin(np.pi * np.clip((z - f[2]) / (k[2] - f[2]), 0, 1)), 0])
    return np.array([c[0], c[1], z])


def radius(table, z, t):
    zs, th, C, R = table
    a = np.clip((z - zs[0]) / (zs[1] - zs[0]), 0, len(zs) - 1.001)
    i, f = int(a), a - int(a)
    n = len(th)
    b = (t % (2 * np.pi)) / (2 * np.pi) * n
    j, g = int(b) % n, b - int(b)
    row = lambda r: r[j] * (1 - g) + r[(j + 1) % n] * g
    return row(R[i]) * (1 - f) + row(R[i + 1]) * f, C[i] * (1 - f) + C[i + 1] * f


class Pants:
    BASE = dict(a=4, D=4, leg_rows=14, hem_rows=0, seat_rows=4, band_rows=1, hem_z=0.10, hem_h=0.05, crotch=0.792, waist=0.975, band_h=0.03,
                ease=0.010, leg=lambda z, t: 0.012, drop=0.02, rise=0.6, leg_drop=0.0, leg_rise=0.3, gap=0.0035, waist_ease=0.004)

    def __init__(self, fr, **spec):
        self.fr = fr
        s = self.s = {**self.BASE, **spec}
        k = lambda v: v if callable(v) else (lambda z: v)
        e = s['ease'] if callable(s['ease']) else (lambda z, t: s['ease'] + (s['waist_ease'] - s['ease']) * np.clip((z - 0.90) / 0.06, 0, 1))
        self.hips = torso_table(fr, s['crotch'] - 0.02, s['waist'] + 0.02, e, k(s['drop']), k(s['rise']), exact=True)
        self.legs = {n: leg_table(fr.body, n, s['hem_z'] - 0.01, s['crotch'] + 0.05, s['leg'], k(s['leg_drop']), k(s['leg_rise'])) for n in ('Left', 'Right')}
        self.cage()

    def cage(self):
        s = self.s
        a, D, hr = s['a'], s['D'], s['hem_rows']
        C = hr + s['leg_rows']
        H = C + s['seat_rows'] + s['band_rows']
        self.dim = a, D, hr, C, H
        cells = [(i, j, k) for i in list(range(1, a + 1)) + list(range(-a - 1, -1)) for j in range(D) for k in range(C)]
        cells += [(i, j, k) for i in range(-a - 1, a + 1) for j in range(D) for k in range(C, H)]
        hole = lambda c, d: (d[2] == -1 and c[2] == 0) or (d[2] == 1 and c[2] == H - 1)
        zone = lambda c, d: HEM if c[2] < hr else BAND if c[2] >= H - s['band_rows'] else LEG
        q = boxes(cells, hole, zone)
        q.seam = {e for e in map(tuple, q.edges()[0]) if self._seam(q.uvw[e[0]], q.uvw[e[1]])}
        q.P = np.array([self.place(u) for u in q.uvw])
        keep = q.is_border().astype(float)
        far = np.abs(q.uvw[:, 2] - C)
        soft = np.clip(1.4 - far * 0.5, 0, 1) * np.clip(1.6 - np.abs(q.uvw[:, 0]) * 0.55, 0, 1) * (1 - keep)
        for _ in range(4):
            q.P = q.P + 0.5 * soft[:, None] * (q.average() - q.P)
        self.q = q.reach_out()

    def _seam(self, u, v):
        a, D, hr, C, H = self.dim
        m = (u + v) / 2
        on = lambda k, x: abs(abs(u[k]) - x) < 1e-6 and abs(abs(v[k]) - x) < 1e-6
        if on(0, a + 1) and on(1, D / 2):
            return True  # 바깥 옆선
        if on(0, 1) and on(1, D / 2) and m[2] < C:
            return True  # 안쪽 옆선
        if on(0, 0) and on(1, D) or on(0, 0) and u[1] == 0 == v[1] or on(0, 0) and u[2] == C == v[2]:
            return True  # 밑위
        if u[2] == C == v[2] and on(1, D / 2) and abs(m[0]) < 1:
            return True
        if self.s['band_rows'] and u[2] == v[2] == H - self.s['band_rows']:
            return True
        return bool(hr and u[2] == v[2] == hr)

    def height(self, k):
        s = self.s
        a, D, hr, C, H = self.dim
        if hr and k <= hr:
            return s['hem_z'] + s['hem_h'] * k / hr
        z0 = s['hem_z'] + (s['hem_h'] if hr else 0)
        if k <= C:
            return lerp(z0, s['crotch'], (k - hr) / (C - hr))
        top = s['waist'] - s['band_h']
        if k <= H - s['band_rows']:
            return lerp(s['crotch'], top, (k - C) / (H - s['band_rows'] - C))
        return lerp(top, s['waist'], (k - (H - s['band_rows'])) / s['band_rows'])

    def place(self, u):
        s = self.s
        a, D, hr, C, H = self.dim
        i, j, k = u
        z = self.height(k)
        w = 2 * j / D - 1
        sx = 1 if i > 0 else -1
        if k > C:
            d = np.array([i / (a + 1), w * 0.95])
            t = np.arctan2(d[1], d[0])
            r, c = radius(self.hips, z, t)
            return np.array([c[0] + r * np.cos(t), c[1] + r * np.sin(t), z])
        side = 'Right' if sx > 0 else 'Left'
        if abs(i) < 1.5 and k == C:  # 밑위의 바닥
            r1, c = radius(self.hips, z + 0.02, np.pi / 2)
            r0, _ = radius(self.hips, z + 0.02, -np.pi / 2)
            y = c[1] + (r1 if w > 0 else r0) * w
            lift = 0.028 * abs(w) ** 2
            if abs(w) == 1:  # 앞뒤 가운데
                p = np.array([0.012 * i, y, z + lift])
                return p
            return np.array([0.012 * i, y, z + lift - 0.004])
        ii = (abs(i) - 1) / a * 2 - 1
        t = np.arctan2(w, ii)
        r, c = radius(self.legs[side], z, t)
        x = abs(c[0]) + r * np.cos(t)
        x = max(x, s['gap'])
        p = np.array([sx * x, c[1] + r * np.sin(t), z])
        if k == C:  # 다리 앞뒤가 엉덩이와 이어지는 줄
            tt = np.arctan2(p[1] - self.fr.center(max(z, 0.845)), p[0])
            r, c = radius(self.hips, z, tt)
            h = np.array([c[0] + r * np.cos(tt), c[1] + r * np.sin(tt), z])
            p = p * 0.5 + h * 0.5
        return p


class Skirt:
    """i는 좌우, j는 앞뒤, k는 밑단에서 허리"""
    BASE = dict(a=6, D=4, rows=8, band_rows=1, hem_rows=0, hem_h=0.03, hem_z=0.55, waist=0.985, band_h=0.03, ease=0.012, flare=0.25, waist_ease=0.004, rise=0.6, wave=0.0, waves=8)

    def __init__(self, fr, **spec):
        self.fr = fr
        s = self.s = {**self.BASE, **spec}
        k = lambda v: v if callable(v) else (lambda z: v)
        e = lambda z, t: s['ease'] + (s['waist_ease'] - s['ease']) * np.clip((z - 0.90) / 0.07, 0, 1)
        # 엉덩이 아래로는 곧게 벌어진다
        self.table = torso_table(fr, 0.84, s['waist'] + 0.02, e, k(s['flare'] * -1.0), k(s['rise']), exact=True)
        a, D = s['a'], s['D']
        H = s['hem_rows'] + s['rows'] + s['band_rows']
        self.dim = a, D, s['hem_rows'], H
        cells = [(i, j, k_) for i in range(-a, a) for j in range(D) for k_ in range(H)]
        hole = lambda c, d: (d[2] == -1 and c[2] == 0) or (d[2] == 1 and c[2] == H - 1)
        zone = lambda c, d: HEM if c[2] < s['hem_rows'] else BAND if c[2] >= H - s['band_rows'] else LEG
        q = boxes(cells, hole, zone)
        q.seam = {tuple(x) for x in q.edges()[0] if self._seam(q.uvw[x[0]], q.uvw[x[1]])}
        q.P = np.array([self.place(u) for u in q.uvw])
        self.q = q.reach_out()

    def _seam(self, u, v):
        a, D, hr, H = self.dim
        if all(abs(p[0]) == a and p[1] == D / 2 for p in (u, v)):
            return True
        return u[2] == v[2] and u[2] in (hr if hr else -1, H - self.s['band_rows'])

    def height(self, k):
        s = self.s
        a, D, hr, H = self.dim
        z0 = s['hem_z'] + (s['hem_h'] if hr else 0)
        if hr and k <= hr:
            return lerp(s['hem_z'], z0, k / hr)
        top = s['waist'] - s['band_h']
        if k <= H - s['band_rows']:
            return lerp(z0, top, (k - hr) / (H - s['band_rows'] - hr))
        return lerp(top, s['waist'], (k - (H - s['band_rows'])) / s['band_rows'])

    def place(self, u):
        s = self.s
        a, D, hr, H = self.dim
        i, j, k = u
        z = self.height(k)
        w = 2 * j / D - 1
        t = np.arctan2(w * 0.95, i / a)
        r, c = radius(self.table, max(z, 0.855), t)
        if z < 0.855:
            r += (0.855 - z) * s['flare']
        return np.array([c[0] + r * np.cos(t), c[1] + r * np.sin(t), z])

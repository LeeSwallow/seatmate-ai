"""옷마다 되풀이되는 그리기: 옷감 칠하기, 바느질, 그늘."""
import numpy as np

from .paint import smooth


class Dress:
    """그림 네 장(색, 노멀, ORM, 물들일 자리)을 채운다"""

    def __init__(self, g, others=()):
        self.g = g
        c = self.c = g.canvas(others)
        n = len(c.zone)
        self.height, self.color, self.rough, self.metal = np.zeros(n), np.ones((n, 3)), np.full(n, 0.95), np.zeros(n)
        self.tint = np.zeros((n, 3))
        self.dark = np.ones(n)
        self.P, self.S, self.U, self.e, self.px = c.P, c.S, np.abs(c.uvw), c.edge_m, c.px

    def zone(self, *names):
        ids = [self.g.zone_ids[x] for x in names if x in self.g.zone_ids]
        return np.isin(self.c.zone, ids)

    def inside(self, d):
        """거리 d < 0인 자리를 덮는 정도(0~1). 가장자리의 한 점은 걸친 만큼만 칠해서 계단이 보이지 않게 한다"""
        return np.clip(0.5 - np.asarray(d) / self.px, 0, 1)

    def fill(self, m, fabric, slot=0, S=None, lift=0.0, **more):
        """m인 자리에 옷감을 칠한다. m은 참거짓이거나 덮는 정도(inside).
        slot: 물들이는 색(0 주색, 1 보조색, 2 강조색, None 그대로)"""
        a = np.asarray(m, float)
        m = a > 0
        a = a[m]
        S = self.S[m] if S is None else S[m]
        h, col, r = fabric(S, self.P[m], **more)
        self.height[m] += (h * 0.001 + lift - self.height[m]) * a
        self.color[m] += (np.asarray(col).reshape(-1, 1) - self.color[m]) * a[:, None]
        self.rough[m] += (r - self.rough[m]) * a
        self.dye(m, slot, a)

    def dye(self, m, slot, a=None):
        """m인 자리를 slot의 색으로 물들인다. m이 덮는 정도(inside)면 그만큼만 섞는다"""
        if a is None:
            a = np.asarray(m, float)
            m = a > 0
            a = a[m]
        to = np.zeros(3)
        if slot is not None:
            to[slot] = 1
        self.tint[m] += (to - self.tint[m]) * a[:, None]

    def seam(self, m, deep=0.0006, wide=0.0008, dark=0.32):
        g = np.exp(-(self.e / wide) ** 2) * m
        self.height -= deep * g
        self.dark *= 1 - dark * g

    def line(self, d, m=True, deep=0.0006, wide=0.0008, dark=0.35):
        """거리 d가 0인 자리에 골을 판다"""
        g = np.exp(-(d / wide) ** 2) * m
        self.height -= deep * g
        self.dark *= 1 - dark * g

    def hem(self, k, m=True, **more):
        """조각의 가장자리에서 k만큼 들어간 자리를 따라 박는다. 땀은 가장자리를 따라간 길이로 세어서 휜 곳에서도 고르다"""
        self.stitch(self.e - k, m, along=self.c.along, **more)

    def level(self, q):
        """q = 0인 선까지의 거리를 천 위에서 잰 값으로 고친다. 앞이나 위에서 내려다본 거리로 그리면 비탈에서 선이 굵어진다"""
        gx, gy = self.c.slope(q, self.c.pixel)
        return q / np.clip(np.hypot(gx, gy), 0.25, 4)

    def stitch(self, d, m=True, S=None, step=0.0042, slot=None, along=None):
        """거리 d가 0인 자리를 따라가는 실밥. along: 땀을 세는 길이(미터). 주지 않으면 d의 기울기에서 읽는다"""
        if along is None:
            S = self.S if S is None else S
            gx, gy = self.c.slope(d, self.c.pixel)
            n = np.maximum(np.hypot(gx, gy), 1e-6)
            along = (S[:, 0] * gy - S[:, 1] * gx) / n
        # 실은 적어도 한 점 굵기다. 더 가늘면 점과 점 사이에서 끊겨 보인다
        half = np.maximum(0.00065, 0.8 * self.px)
        line = smooth(half + 0.5 * self.px, half - 0.5 * self.px, np.abs(d)) * m
        dash = smooth(-0.6, -0.1, np.sin(along * 2 * np.pi / step))
        self.height += 0.00035 * line * dash - 0.0002 * line * (1 - dash)
        self.dark *= 1 - 0.10 * line - 0.12 * line * (1 - dash)
        if slot is not None:
            # 실 색은 가장자리를 부드럽게 섞는다. 참거짓으로 칠하면 점 하나 굵기의 계단이 보인다
            a = np.clip(smooth(0.15, 0.75, line * dash), 0, 1)
            hit = a > 0
            one = np.zeros(3)
            one[slot] = 1
            self.tint[hit] += (one - self.tint[hit]) * a[hit, None]
            self.color[hit] = self.color[hit] * (1 - a[hit, None]) + 0.95 * a[hit, None]

    def patch(self, d, lift=0.001, soft=0.0012):
        """거리 d < 0인 자리를 덧댄 천처럼 올린다"""
        self.height = np.where(d < 0, lift * smooth(0, -soft, d) + self.height, self.height)
        self.line(d, 1 - self.inside(d), 0.0003, 0.0009, 0.4)

    def crease(self, points, deep=0.0016, wide=0.007, dark=0.10, m=True):
        """옷에 잡힌 접힘 하나. points: 접힘이 지나는 점 셋(입기 전 자리). 골 한 줄 곁에 마루 한 줄이 서고, 양 끝으로 옅어진다"""
        a, b, c = (np.asarray(p, float) for p in points)
        t = np.linspace(0, 1, 17)[:, None]
        C = a * (1 - t) ** 2 + 2 * b * t * (1 - t) + c * t ** 2
        lo, hi = C.min(0) - wide * 3, C.max(0) + wide * 3
        k = np.flatnonzero(((self.P > lo) & (self.P < hi)).all(1) & np.broadcast_to(m, len(self.P)))
        if not len(k):
            return
        P = self.P[k]
        best, side, at = np.full(len(k), 1e9), np.zeros(len(k)), np.zeros(len(k))
        for i in range(16):
            d = C[i + 1] - C[i]
            s = np.clip(((P - C[i]) @ d) / (d @ d), 0, 1)
            v = P - C[i] - s[:, None] * d
            r = np.linalg.norm(v, axis=1)
            n = np.cross(d, self.c.N[k])
            near = r < best
            best[near] = r[near]
            side[near] = np.sign((v * n).sum(1))[near]
            at[near] = ((i + s) / 16)[near]
        fade = np.sin(np.pi * np.clip(at, 0, 1)) ** 0.7
        x = best * side / wide
        self.height[k] += deep * fade * (0.8 * np.exp(-(x - 0.9) ** 2 / 0.5) - np.exp(-x ** 2 / 0.45))
        self.dark[k] *= 1 - dark * fade * np.exp(-x ** 2 / 0.5)

    def save(self, folder, strength=1.0, fold=0.62, ridge=0.05, floor=0.0, **k):
        """fold: 주름 골의 그늘, ridge: 주름 마루를 밝히는 정도,
        floor: 그늘(ORM의 R)의 가장 낮은 값. 밝은 천은 높여야 주름 그늘이 얼룩처럼 보이지 않는다(점마다 줄 수 있다)"""
        c = self.c
        dent = smooth(0.05, 0.85, c.dent)
        top = smooth(0.05, 0.8, -c.dent)
        ao = (0.30 + 0.70 * smooth(0.15, 0.95, c.occ)) * (1 - fold * dent)
        ao = floor + (1 - np.asarray(floor)) * ao
        color = self.color * (self.dark * (1 + ridge * top)).reshape(-1, 1)
        self.g.save(folder, color, self.tint, self.g.normal_map(self.height, strength), np.clip(ao, 0, 1), self.rough, self.metal, **k)


def box(u, v, x, y, w, h, round_=0.0):
    """네모까지의 거리(안쪽이 음수)"""
    a, b = np.abs(u - x) - w + round_, np.abs(v - y) - h + round_
    return np.minimum(np.maximum(a, b), 0) + np.hypot(np.maximum(a, 0), np.maximum(b, 0)) - round_

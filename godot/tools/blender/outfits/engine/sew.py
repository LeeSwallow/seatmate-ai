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
        self.P, self.S, self.U, self.e = c.P, c.S, np.abs(c.uvw), c.edge_m

    def zone(self, *names):
        ids = [self.g.zone_ids[x] for x in names if x in self.g.zone_ids]
        return np.isin(self.c.zone, ids)

    def fill(self, m, fabric, slot=0, S=None, lift=0.0, **more):
        """m인 자리에 옷감을 칠한다. slot: 물들이는 색(0 주색, 1 보조색, 2 강조색, None 그대로)"""
        S = self.S[m] if S is None else S[m]
        h, col, r = fabric(S, self.P[m], **more)
        self.height[m] = h * 0.001 + lift
        self.color[m] = np.asarray(col).reshape(-1, 1)
        self.rough[m] = r
        self.dye(m, slot)

    def dye(self, m, slot):
        self.tint[m] = 0
        if slot is not None:
            self.tint[m, slot] = 1

    def seam(self, m, deep=0.0006, wide=0.0008, dark=0.32):
        g = np.exp(-(self.e / wide) ** 2) * m
        self.height -= deep * g
        self.dark *= 1 - dark * g

    def line(self, d, m=True, deep=0.0006, wide=0.0008, dark=0.35):
        """거리 d가 0인 자리에 골을 판다"""
        g = np.exp(-(d / wide) ** 2) * m
        self.height -= deep * g
        self.dark *= 1 - dark * g

    def stitch(self, d, m=True, S=None, step=0.0042, slot=None):
        """거리 d가 0인 자리를 따라가는 실밥"""
        S = self.S if S is None else S
        gx, gy = self.c.slope(d, self.c.pixel)
        n = np.maximum(np.hypot(gx, gy), 1e-6)
        along = (S[:, 0] * gy - S[:, 1] * gx) / n
        line = smooth(0.0009, 0.0004, np.abs(d)) * m
        dash = smooth(-0.6, -0.1, np.sin(along * 2 * np.pi / step))
        self.height += 0.00035 * line * dash - 0.0002 * line * (1 - dash)
        self.dark *= 1 - 0.10 * line - 0.12 * line * (1 - dash)
        if slot is not None:
            on = (line * dash) > 0.4
            self.dye(on, slot)
            self.color[on] = 0.95

    def patch(self, d, lift=0.001, soft=0.0012):
        """거리 d < 0인 자리를 덧댄 천처럼 올린다"""
        self.height = np.where(d < 0, lift * smooth(0, -soft, d) + self.height, self.height)
        self.line(d, d >= 0, 0.0003, 0.0009, 0.4)

    def save(self, folder, strength=1.0, fold=0.62, **k):
        c = self.c
        dent = smooth(0.05, 0.85, c.dent)
        ridge = smooth(0.05, 0.8, -c.dent)
        ao = (0.30 + 0.70 * smooth(0.15, 0.95, c.occ)) * (1 - fold * dent)
        color = self.color * (self.dark * (1 + 0.05 * ridge)).reshape(-1, 1)
        self.g.save(folder, color, self.tint, self.g.normal_map(self.height, strength), np.clip(ao, 0, 1), self.rough, self.metal, **k)


def box(u, v, x, y, w, h, round_=0.0):
    """네모까지의 거리(안쪽이 음수)"""
    a, b = np.abs(u - x) - w + round_, np.abs(v - y) - h + round_
    return np.minimum(np.maximum(a, b), 0) + np.hypot(np.maximum(a, 0), np.maximum(b, 0)) - round_

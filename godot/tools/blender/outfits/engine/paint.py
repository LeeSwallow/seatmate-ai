"""옷감 그리기. 그림의 점마다 옷의 어디인지 알고 색, 높이, 거칠기를 정한다."""
import numpy as np


class Canvas:
    """그림 한 장. 옷이 있는 점만 한 줄로 펴서 다룬다"""

    def __init__(self, size):
        self.size = size
        self.tri = np.full((size, size), -1, np.int64)
        self.bar = np.zeros((size, size, 3))
        self.count = 0

    def raster(self, UV, base):
        """UV: (세모, 3, 2) 0~1. 세모 번호에 base를 더해 적는다"""
        n = self.size
        P = UV * n - 0.5
        lo = np.maximum(np.floor(P.min(1)).astype(int), 0)
        hi = np.minimum(np.ceil(P.max(1)).astype(int), n - 1)
        for t in range(len(P)):
            a, b, c = P[t]
            x = np.arange(lo[t, 0], hi[t, 0] + 1)
            y = np.arange(lo[t, 1], hi[t, 1] + 1)
            d = (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
            if abs(d) < 1e-12 or not len(x) or not len(y):
                continue
            X, Y = x[None, :], y[:, None]
            v = ((X - a[0]) * (c[1] - a[1]) - (Y - a[1]) * (c[0] - a[0])) / d
            w = ((b[0] - a[0]) * (Y - a[1]) - (b[1] - a[1]) * (X - a[0])) / d
            u = 1 - v - w
            m = (u >= -1e-6) & (v >= -1e-6) & (w >= -1e-6)
            if not m.any():
                continue
            yy, xx = np.nonzero(m)
            self.tri[yy + y[0], xx + x[0]] = base + t
            self.bar[yy + y[0], xx + x[0]] = np.stack([u[m], v[m], w[m]], 1)

    def finish(self):
        self.at = np.flatnonzero(self.tri.ravel() >= 0)
        self.t = self.tri.ravel()[self.at]
        self.b = self.bar.reshape(-1, 3)[self.at]

    def read(self, corner):
        """세모의 꼭짓점 값(세모, 3, ...)을 점마다 섞어 읽는다"""
        c = corner[self.t]
        b = self.b.reshape(self.b.shape + (1,) * (c.ndim - 2))
        return (c * b).sum(1)

    def image(self, value, back=0.0):
        v = np.asarray(value, float)
        shape = v.shape[1:]
        out = np.full((self.size * self.size,) + shape, back, float)
        out[self.at] = v
        return out.reshape((self.size, self.size) + shape)

    def edge(self, island):
        """조각의 가장자리까지의 거리(점 단위). 한 칸씩 건너뛰며 가장 가까운 가장자리를 전한다"""
        n = self.size
        I = np.full((n, n), -1, np.int64)
        I.ravel()[self.at] = island[self.t]
        P = np.pad(I, 1, constant_values=-1)
        rim = (I >= 0) & ((P[:-2, 1:-1] != I) | (P[2:, 1:-1] != I) | (P[1:-1, :-2] != I) | (P[1:-1, 2:] != I))
        yy, xx = np.mgrid[0:n, 0:n]
        sy = np.where(rim, yy, -9999).astype(np.int32)
        sx = np.where(rim, xx, -9999).astype(np.int32)
        best = np.where(rim, 0.0, 1e12)
        step = 128
        while step:
            for dy in (-step, 0, step):
                for dx in (-step, 0, step):
                    if not dy and not dx:
                        continue
                    a = slice(max(0, dy), n + min(0, dy))
                    b = slice(max(0, dx), n + min(0, dx))
                    c = slice(max(0, -dy), n + min(0, -dy))
                    d = slice(max(0, -dx), n + min(0, -dx))
                    ny, nx = sy[a, b], sx[a, b]
                    dist = (yy[c, d] - ny) ** 2.0 + (xx[c, d] - nx) ** 2.0
                    same = I[a, b] == I[c, d]
                    m = (dist < best[c, d]) & same & (ny >= 0)
                    best[c, d] = np.where(m, dist, best[c, d])
                    sy[c, d] = np.where(m, ny, sy[c, d])
                    sx[c, d] = np.where(m, nx, sx[c, d])
            step //= 2
        r = np.sqrt(best)
        return np.where(r > 1e5, 1e5, r).ravel()[self.at]

    def slope(self, h, meter):
        """높이(미터)의 기울기. 조각 밖은 건너뛴다. meter: 1점의 길이"""
        H = self.image(h, np.nan)

        def diff(axis):
            f = np.roll(H, -1, axis) - H
            b = H - np.roll(H, 1, axis)
            both = np.where(np.isnan(f), b, np.where(np.isnan(b), f, (f + b) / 2))
            return np.nan_to_num(both) / meter
        return diff(1).ravel()[self.at], diff(0).ravel()[self.at]

    def bleed(self, img, times=6):
        """조각 바깥으로 색을 번지게 한다. 작게 줄인 그림에서 틈이 보이지 않게 한다"""
        full = np.zeros(self.size ** 2, bool)
        full[self.at] = True
        full = full.reshape(self.size, self.size)
        out = img.copy()
        for _ in range(times):
            s = np.zeros_like(out)
            c = np.zeros(full.shape)
            for dy, dx in ((0, 1), (0, -1), (1, 0), (-1, 0), (1, 1), (-1, -1), (1, -1), (-1, 1)):
                m = np.roll(full, (dy, dx), (0, 1))
                s += np.where(m[..., None], np.roll(out, (dy, dx), (0, 1)), 0)
                c += m
            new = ~full & (c > 0)
            out[new] = s[new] / c[new][:, None]
            full |= new
        # 남은 빈 곳은 평균색으로 채운다
        if (~full).any():
            out[~full] = out[full].mean(0)
        return out


# ---------- 무늬의 재료 ----------
def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def _hash(i, j, k, seed):
    h = (i * 374761393 + j * 668265263 + k * 2147483647 + seed * 1274126177) & 0xFFFFFFFF
    h = ((h ^ (h >> 13)) * 1274126177) & 0xFFFFFFFF
    return ((h ^ (h >> 16)) & 0xFFFF) / 65535.0


def noise(P, size, seed=0):
    """부드러운 얼룩. size는 얼룩 하나의 크기(미터). 0~1"""
    X = np.asarray(P) / size
    I = np.floor(X).astype(np.int64)
    f = X - I
    f = f * f * (3 - 2 * f)
    out = 0.0
    dim = X.shape[1]
    for c in range(2 ** dim):
        o = [(c >> d) & 1 for d in range(dim)]
        w = np.prod([f[:, d] if o[d] else 1 - f[:, d] for d in range(dim)], 0)
        ids = [I[:, d] + o[d] for d in range(dim)] + [np.zeros(len(X), np.int64)] * (3 - dim)
        out = out + w * _hash(*ids, seed)
    return out


def cells(S, size, seed=0):
    """가죽 알갱이처럼 갈라진 무늬. 갈라진 틈에서 0, 알갱이 가운데에서 1"""
    X = S / size
    I = np.floor(X).astype(np.int64)
    one, two = np.full(len(X), 9.0), np.full(len(X), 9.0)
    for a in (-1, 0, 1):
        for b in (-1, 0, 1):
            i, j = I[:, 0] + a, I[:, 1] + b
            z = np.zeros_like(i)
            d = np.hypot(i + _hash(i, j, z, seed) - X[:, 0], j + _hash(i, j, z, seed + 7) - X[:, 1])
            two = np.where(d < one, one, np.minimum(two, d))
            one = np.minimum(one, d)
    return np.clip((two - one) * 1.6, 0, 1)


# 옷감마다 (높이 mm, 색의 짙기, 거칠기). S는 미터, 가로와 세로
def rib(S, P, step=0.0046):
    a = np.abs(np.sin(np.pi * S[:, 0] / step)) ** 0.7
    v = 0.5 + 0.5 * np.sin(2 * np.pi * (S[:, 1] / 0.0032 + np.abs(((S[:, 0] / step) % 1) - 0.5) * 1.2))
    return a * 1.0 + v * a * 0.18, 0.72 + 0.28 * a, 0.95


def jersey(S, P):
    n = noise(P, 0.0016, 3)
    return n * 0.05, 0.97 + 0.03 * n, 0.9


def knit(S, P, step=0.0068):
    """겉뜨기. V자 코가 줄지어 있다"""
    u = S[:, 0] / step
    f = np.abs((u % 1) - 0.5) * 2          # 코의 가운데 0, 가장자리 1
    v = S[:, 1] / (step * 0.8) + f * 0.75
    g = v % 1
    leg = np.sin(np.pi * np.clip(f * 0.92 + 0.06, 0, 1)) ** 0.7
    row = np.sin(np.pi * g) ** 0.55
    h = leg * (0.45 + 0.55 * row)
    return h * 1.3, 0.70 + 0.30 * h, 0.97


def cable(S, P, at, wide=0.022, turn=0.055):
    """꽈배기. at: 꽈배기 가운데까지의 가로 거리"""
    w = wide / 2
    p = 2 * np.pi * S[:, 1] / turn
    a, b = np.sin(p) * w * 0.5, -np.sin(p) * w * 0.5
    front = np.cos(p) > 0
    r = w * 0.52
    ha = np.sqrt(np.clip(1 - ((at - a) / r) ** 2, 0, 1)) + front * 0.35
    hb = np.sqrt(np.clip(1 - ((at - b) / r) ** 2, 0, 1)) + ~front * 0.35
    ha = np.where(np.abs(at - a) < r, ha, 0)
    hb = np.where(np.abs(at - b) < r, hb, 0)
    return np.maximum(ha, hb)


def wool(S, P):
    n = noise(P, 0.0022, 5) * 0.5 + noise(P, 0.006, 9) * 0.5
    return n * 0.22, 0.93 + 0.07 * n, 1.0


def twill(S, P, step=0.0022):
    d = 0.5 + 0.5 * np.sin(2 * np.pi * (S[:, 0] + S[:, 1]) / step)
    n = noise(np.stack([S[:, 0] / 0.0012, S[:, 1] / 0.02], 1), 1.0, 2)
    return d * 0.12, 0.92 + 0.05 * d + 0.06 * (n - 0.5), 0.9


def leather(S, P):
    c = cells(S, 0.0042, 1)
    n = noise(P, 0.02, 4)
    return c * 0.22 + n * 0.1, 0.95 + 0.05 * c, 0.52 - 0.1 * c


def corduroy(S, P, step=0.0042):
    a = np.abs(np.sin(np.pi * S[:, 0] / step)) ** 0.6
    return a * 0.8, 0.76 + 0.24 * a, 0.95


def velvet(S, P):
    n = noise(P, 0.018, 6) * 0.6 + noise(P, 0.004, 8) * 0.4
    return n * 0.08, 0.95 + 0.05 * n, 0.85


def fleece(S, P):
    c = cells(S, 0.0065, 2) * 0.6 + cells(S + 0.003, 0.004, 5) * 0.4
    return c * 1.1, 0.84 + 0.16 * c, 1.0


def satin(S, P):
    return noise(P, 0.01, 2) * 0.03, np.ones(len(S)), 0.35


def rubber(S, P):
    return np.zeros(len(S)), np.ones(len(S)), 0.6

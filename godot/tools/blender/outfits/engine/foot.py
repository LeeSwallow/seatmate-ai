"""양말과 신발의 틀. 발 하나를 ㄴ자 상자로 감싸고, 반대쪽은 좌우를 뒤집어 만든다.

상자 좌표 (i, j, k): i는 안쪽(0)에서 바깥쪽(A), j는 뒤꿈치(0)에서 발끝(J), k는 바닥(0)에서 발목 위(H). 발목은 j < N인 칸이다.
"""
import numpy as np

from .body import Tree
from .lower import leg_axis
from .quads import Quads, boxes, sheet
from .top import lerp

UPPER, SHAFT, UNDER, CUFF = 0, 1, 2, 3


class Foot:
    BASE = dict(A=4, N=4, J=9, K=2, shaft_rows=3, cuff_rows=0, top=0.16, cuff_h=0.02, ease=0.0016, shaft=0.002, toe=0.0, toe_h=0.0, wide=0.0, floor=0.0, crown=0.010)

    def __init__(self, fr, **spec):
        s = self.s = {**self.BASE, **spec}
        self.fr, self.body = fr, fr.body
        b = fr.body
        want = [b.bones.index('Right' + n) for n in ('Foot', 'Toes', 'LowerLeg')]
        keep = b.skin_w[:, want].sum(1) > 0.5
        self.tree = Tree(b.skin_v, b.skin_f, keep)
        V = b.skin_v[(b.skin_w[:, want[:2]].sum(1) > 0.5)]
        V = V[V[:, 0] > 0]
        self.lo, self.hi = V.min(0), V.max(0)
        self.one = self.cage()

    def cage(self):
        s = self.s
        A, N, J, K = s['A'], s['N'], s['J'], s['K']
        H = K + s['shaft_rows'] + s['cuff_rows']
        self.dim = A, N, J, K, H
        cells = [(i, j, k) for i in range(A) for j in range(J) for k in range(K)]
        cells += [(i, j, k) for i in range(A) for j in range(N) for k in range(K, H)]
        hole = lambda c, d: d[2] == 1 and c[2] == H - 1
        zone = lambda c, d: UNDER if d[2] == -1 else CUFF if c[2] >= H - s['cuff_rows'] else SHAFT if c[2] >= K else UPPER
        q = boxes(cells, hole, zone)
        q.P = np.array([self.place(u) for u in q.uvw])
        U = q.uvw
        q.seam = {(int(x), int(y)) for x, y in q.edges()[0] if U[x][2] == 0 == U[y][2] and self._rim(U[x]) and self._rim(U[y]) and self._rim((U[x] + U[y]) / 2)
                  or U[x][0] == A / 2 == U[y][0] and U[x][1] == 0 == U[y][1]}
        # 발등이 고르게 이어지도록 편 뒤 겉면에 다시 붙인다
        keep = q.is_border().astype(float)
        keep[q.uvw[:, 2] == 0] = 0.7
        for _ in range(12):
            q.P = q.smooth(1, 0.5, keep)
            q.P = self.out(q.P, q.uvw)
        self.q0 = q.P.copy()
        return q.reach_out(2)

    def _rim(self, u):
        return u[0] in (0, self.s['A']) or u[1] in (0, self.s['J'])

    def out(self, P, U):
        """발에서 정한 만큼 떨어지게 민다"""
        s = self.s
        L, N, D = self.tree.near(P)
        gap = np.where(U[:, 2] > self.dim[3], s['shaft'], s['ease'])
        d = np.linalg.norm(P - L, axis=1)
        low = (D < gap) | (d < gap)
        P = P.copy()
        P[low] = L[low] + N[low] * gap[low, None]
        P[:, 2] = np.where(U[:, 2] == 0, s['floor'], P[:, 2])
        return P

    def place(self, u):
        s = self.s
        A, N, J, K, H = self.dim
        i, j, k = u
        lo, hi = self.lo, self.hi
        e = s['ease']
        if k > K:
            top = s['top'] - (s['cuff_h'] if s['cuff_rows'] else 0)
            z = lerp(0.075, top, (k - K) / s['shaft_rows']) if k <= H - s['cuff_rows'] else lerp(top, s['top'], (k - (H - s['cuff_rows'])) / s['cuff_rows'])
            c = leg_axis(self.body, 'Right', max(z, 0.095))
            c[2] = z
            if z < 0.095:
                c[1] = -0.030
            d = np.array([2 * i / A - 1, 2 * j / N - 1, 0])
            h = self.tree.outer(c, d, 0.12)
            r = np.linalg.norm(h - c) if h is not None else 0.03
            f = 1 + 0.0 * k
            return c + d / np.linalg.norm(d) * (r + s['shaft']) * f
        # 발: 뒤꿈치에서 발끝까지의 길이 방향으로 자른 단면
        y0, y1 = lo[1] - e, hi[1] + e + s['toe']
        t = j / J
        y = lerp(y0, y1, t)
        m = np.abs(self.body.skin_v[:, 1] - np.clip(y, lo[1] + 0.01, hi[1] - 0.012)) < 0.008
        m &= (self.body.skin_v[:, 0] > 0) & (self.body.skin_v[:, 2] < 0.09)
        X = self.body.skin_v[m]
        x0, x1, zt = X[:, 0].min(), X[:, 0].max(), X[:, 2].max()
        x0, x1 = x0 - e - s['wide'], x1 + e + s['wide']
        round_ = 1 - 0.42 * max(0, (t - 0.82) / 0.18) ** 2 - 0.30 * max(0, (0.14 - t) / 0.14) ** 2
        cx = (x0 + x1) / 2
        v = 2 * i / A - 1
        x = cx + v * (x1 - x0) / 2 * round_
        if k == 0:
            return np.array([x, lerp(y, (y0 + y1) / 2, 0.04), s['floor']])
        zt = min(zt + e, 0.075) if j > N else 0.075
        zt = zt + s['toe_h'] * np.clip((t - 0.6) / 0.3, 0, 1)
        if j == J:
            zt = zt * 0.8
        z = zt * k / K
        if k == K:  # 발등의 위는 가운데가 높고 양옆으로 내려간다(crown: 내려가는 높이)
            z -= s['crown'] * v * v
        return np.array([x, y, z])


def outsole(foot, high=0.018, out=0.002, heel=0.0, toe_lift=0.006, n=36, wall=0.0006, P=None, upper=None, snug=0.0):
    """밑창. 바닥이 z=0에 닿고 신발 둘레를 high만큼 감싼다. 신발은 이 안에 담겨 보인다.
    P: 밑창이 둘러쌀 점들. 주지 않으면 틀의 아래 두 줄이다. 다 지은 겉감의 아래쪽을 주면 겉감이 밑창 벽을 뚫고 나오지 않는다.
    snug: 0이면 볼록한 둘레, 1이면 겉감의 둘레를 그대로 따른다.
    upper: 겉감의 겉면(Tree). 주면 밑창의 윗면이 겉감에 닿을 때까지 안으로 이어져, 겉감과 밑창 벽 사이가 그릇처럼 비지 않는다"""
    q = foot.one
    if P is None:
        P = foot.q0[q.uvw[:, 2] <= 1]
    c = np.array([(P[:, 0].min() + P[:, 0].max()) / 2, (P[:, 1].min() + P[:, 1].max()) / 2])
    th = np.linspace(0, 2 * np.pi, n, endpoint=False)
    D = np.stack([np.cos(th), np.sin(th)], 1)
    sup = ((P[:, :2] - c) @ D.T).max(0)
    cosd = D @ D.T
    R = np.where(cosd > 0.05, sup[None] / np.maximum(cosd, 1e-6), np.inf).min(1)
    if snug:
        # 볼록한 둘레는 발의 오목한 허리(아치)에서 겉감과 멀어진다. 겉감의 실제 둘레 쪽으로 당긴다
        v = P[:, :2] - c
        a, r = np.arctan2(v[:, 1], v[:, 0]), np.hypot(*v.T)
        real = np.array([r[np.abs(np.angle(np.exp(1j * (a - t)))) < 0.14].max(initial=0) for t in th])
        R = R * (1 - snug) + np.where(real > 0, np.minimum(real, R), R) * snug
    def blur(X, times):
        for _ in range(times):
            X = (X * 2 + np.roll(X, 1) + np.roll(X, -1)) / 4
        return X
    if snug:
        # 고르면 앞코와 뒤꿈치처럼 뾰족한 곳이 줄어들어 겉감이 벽을 뚫는다. 줄어든 만큼 되돌린다
        S = blur(R, 6)
        R = S + blur(R - S, 6)
    else:
        R = blur(R, 3)
    R = R + out
    # 두 발은 나란히 붙어 서 있다. 밑창이 가운데(x=0)를 넘으면 두 짝이 한 덩이가 되므로 그 앞에서 멈춘다
    inward = -D[:, 0] * np.sign(c[0])
    R = np.where(inward > 1e-3, np.minimum(R, (abs(c[0]) - 0.0024) / np.maximum(inward, 1e-3)), R)
    E = c + D * R[:, None]
    ty = (E[:, 1] - E[:, 1].min()) / np.ptp(E[:, 1])
    rise = toe_lift * np.clip((ty - 0.72) / 0.28, 0, 1) ** 2
    top = high + heel * np.clip((0.55 - ty) / 0.35, 0, 1) + rise * 0.7
    ring = lambda r, z: np.column_stack([c + D * (R + r)[:, None], z])
    lip = [ring(-0.0050, top - 0.004), ring(-0.0010, top)]
    if upper is not None:
        # 안쪽 끝: 윗면을 겉감 쪽으로 조금 올리며 겉감 속까지 넣는다
        far = np.zeros(n)
        for i in range(n):
            hit = upper.outer((c[0], c[1], top[i] + 0.001), (D[i, 0], D[i, 1], 0), 0.2)
            far[i] = R[i] - np.linalg.norm(hit[:2] - c) if hit is not None else 0.004
        far = np.clip(far, 0.002, 0.02)
        for _ in range(2):
            far = np.maximum(far, (far * 2 + np.roll(far, 1) + np.roll(far, -1)) / 4)
        lip = [ring(-far - 0.0022, top + np.minimum(far * 0.55, 0.0030)), ring(-far * 0.5 - 0.0010, top + np.minimum(far * 0.35, 0.0018)), ring(-0.0014, top)]
    rows = lip + [ring(wall, top - 0.0012), ring(wall * 1.4, top * 0.5 + rise * 0.5), ring(wall, rise + 0.0012), ring(-0.0014, rise)]
    s = sheet(rows, 0, True)
    s.uvw = np.stack([np.repeat(np.arange(len(rows)), n), np.tile(np.arange(n), len(rows)), np.zeros(len(rows) * n)], 1).astype(float)
    at = len(lip) + 1  # 벽의 가운데 줄
    if (s.normals()[at * n:(at + 1) * n, :2] * D).sum() < 0:
        s.F = s.F[:, ::-1]
        s._edges = None
    # 바닥
    half = n // 2
    B = rows[-1]
    F = [[(k + n // 4) % n, (k + 1 + n // 4) % n, (n - k - 2 + n // 4) % n, (n - k - 1 + n // 4) % n] for k in range(half - 1)]
    b = Quads(B, F, np.column_stack([D, np.zeros(n)]), np.zeros(len(F)))
    if b.normals()[:, 2].sum() > 0:
        b = Quads(B, b.F[:, ::-1], b.uvw, b.zone)
    return s, b

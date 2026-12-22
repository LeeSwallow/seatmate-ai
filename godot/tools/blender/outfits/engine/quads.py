"""네모 면으로 된 옷본. 옷은 작은 상자를 쌓은 모양(T자, 바지 모양)에서 시작해 몸에 맞춘다.

상자 좌표를 끝까지 들고 다니므로, 어느 점이 소매 끝이고 어디가 옆선인지 언제나 알 수 있다.
"""
import numpy as np


class Quads:
    def __init__(self, P, F, uvw, zone, seam=()):
        self.P = np.asarray(P, float)      # 점의 자리(미터)
        self.F = np.asarray(F, int)        # 네모 면
        self.uvw = np.asarray(uvw, float)  # 상자 좌표
        self.zone = np.asarray(zone, int)  # 면이 속한 부분
        self.seam = {tuple(sorted(e)) for e in seam}  # 바느질 선
        self.pin = np.zeros(len(self.P))   # 1이면 천 계산에서 붙잡아 둔다
        self._edges = None

    def copy(self):
        q = Quads(self.P.copy(), self.F.copy(), self.uvw.copy(), self.zone.copy(), self.seam)
        q.pin = self.pin.copy()
        return q

    def edges(self):
        """(모서리, 모서리마다 붙은 면 수, 면의 네 모서리 번호)"""
        if self._edges is None:
            a = self.F
            e = np.stack([a, np.roll(a, -1, 1)], 2).reshape(-1, 2)
            key = np.sort(e, 1)
            u, inv, n = np.unique(key, axis=0, return_inverse=True, return_counts=True)
            self._edges = (u, n, inv.reshape(-1, 4))
        return self._edges

    def border(self):
        """열린 가장자리의 고리들. 점 번호를 차례로 담는다"""
        e, n, _ = self.edges()
        b = e[n == 1]
        near = {}
        for x, y in b:
            near.setdefault(int(x), []).append(int(y))
            near.setdefault(int(y), []).append(int(x))
        loops, seen = [], set()
        for s in near:
            if s in seen:
                continue
            loop = [s]
            seen.add(s)
            while True:
                nxt = [v for v in near[loop[-1]] if v not in seen]
                if not nxt:
                    break
                loop.append(nxt[0])
                seen.add(nxt[0])
            loops.append(loop)
        return loops

    def is_border(self):
        e, n, _ = self.edges()
        m = np.zeros(len(self.P), bool)
        m[e[n == 1].ravel()] = True
        return m

    def average(self, P=None, w=None):
        """이웃한 점들의 평균. 가장자리 점은 가장자리 이웃만 본다"""
        P = self.P if P is None else P
        e, n, _ = self.edges()
        rim = self.is_border()
        s = np.zeros((len(self.P),) + P.shape[1:])
        c = np.zeros(len(self.P))
        inner = ~rim
        for x, y in ((0, 1), (1, 0)):
            a, b = e[:, x], e[:, y]
            use = inner[a] | (n == 1)
            np.add.at(s, a[use], P[b[use]])
            np.add.at(c, a[use], 1)
        return s / np.maximum(c, 1).reshape((-1,) + (1,) * (P.ndim - 1))

    def smooth(self, times=1, amount=0.5, keep=None, P=None):
        out = (self.P if P is None else P).copy()
        for _ in range(times):
            d = self.average(out) - out
            if keep is not None:
                d *= (1 - keep).reshape((-1,) + (1,) * (out.ndim - 1))
            out += amount * d
        return out

    def normals(self, P=None):
        P = self.P if P is None else P
        a, b, c, d = (P[self.F[:, i]] for i in range(4))
        n = np.cross(c - a, d - b)
        out = np.zeros_like(P)
        for i in range(4):
            np.add.at(out, self.F[:, i], n)
        return out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-12)

    def split(self, round_=True):
        """면을 넷으로 나눈다. round_면 캣멀-클라크로 둥글게 한다"""
        P, F = self.P, self.F
        e, n, fe = self.edges()
        nv, ne, nf = len(P), len(e), len(F)

        def mix(X):
            fc = X[F].mean(1)
            mid = X[e].mean(1)
            return np.concatenate([X, mid, fc])

        Q = mix(P)
        if round_:
            fc = P[F].mean(1)
            ep = P[e].mean(1)
            fsum = np.zeros((ne, 3))
            np.add.at(fsum, fe.ravel(), np.repeat(fc, 4, 0))
            inner = n == 2
            hard = np.array([tuple(x) in self.hard for x in e]) if getattr(self, 'hard', None) else np.zeros(ne, bool)
            soft = inner & ~hard
            ep2 = ep.copy()
            ep2[soft] = (P[e[soft]].sum(1) + fsum[soft]) / 4
            val = np.bincount(e.ravel(), minlength=nv).astype(float)
            R = np.zeros((nv, 3))
            np.add.at(R, e[:, 0], ep)
            np.add.at(R, e[:, 1], ep)
            fv = np.zeros((nv, 3))
            fcnt = np.bincount(F.ravel(), minlength=nv).astype(float)
            np.add.at(fv, F.ravel(), np.repeat(fc, 4, 0))
            v = np.maximum(val, 1)[:, None]
            vp = (fv / np.maximum(fcnt, 1)[:, None] + 2 * R / v + (v - 3) * P) / v
            rim = np.zeros(nv, bool)
            rim[e[n == 1].ravel()] = True
            bsum = np.zeros((nv, 3))
            bcnt = np.zeros(nv)
            for x, y in ((0, 1), (1, 0)):
                np.add.at(bsum, e[n == 1][:, x], P[e[n == 1][:, y]])
                np.add.at(bcnt, e[n == 1][:, x], 1)
            ok = rim & (bcnt == 2)
            corner = rim & (fcnt == 1)
            vp[rim] = P[rim]
            vp[ok] = 0.75 * P[ok] + 0.125 * bsum[ok]
            vp[corner] = P[corner]
            Q = np.concatenate([vp, ep2, fc])
        vi = F
        ei = fe + nv
        fi = np.arange(nf) + nv + ne
        G = np.empty((nf, 4, 4), int)
        for k in range(4):
            G[:, k] = np.stack([vi[:, k], ei[:, k], fi, ei[:, k - 1]], 1)
        seam = set()
        idx = {tuple(x): i for i, x in enumerate(e)}
        for s in self.seam:
            m = idx.get(s)
            if m is not None:
                seam |= {tuple(sorted((s[0], m + nv))), tuple(sorted((s[1], m + nv)))}
        q = Quads(Q, G.reshape(-1, 4), mix(self.uvw), np.repeat(self.zone, 4), seam)
        q.pin = mix(self.pin)
        return q

    def reach_out(self, times=3):
        """둥글게 나누면 안으로 줄어든다. 나눈 뒤에 지금 자리를 지나도록 틀을 미리 부풀린다"""
        want, q = self.P.copy(), self.copy()
        for _ in range(times):
            q.P = q.P + (want - q.split().split().P[:len(want)])
        return q

    def tris(self):
        f = self.F
        return np.concatenate([f[:, [0, 1, 2]], f[:, [0, 2, 3]]])


def boxes(cells, skip, zone):
    """상자를 쌓은 모양의 겉면. skip(중심, 방향)이 참이면 그 면을 뺀다(구멍)"""
    cells = set(cells)
    ids, F, Z = {}, [], []

    def vid(c):
        return ids.setdefault(c, len(ids))

    # 방향마다 바깥에서 볼 때 시계 반대 방향인 네 꼭짓점
    faces = {
        (1, 0, 0): [(1, 0, 0), (1, 1, 0), (1, 1, 1), (1, 0, 1)],
        (-1, 0, 0): [(0, 1, 0), (0, 0, 0), (0, 0, 1), (0, 1, 1)],
        (0, 1, 0): [(1, 1, 0), (0, 1, 0), (0, 1, 1), (1, 1, 1)],
        (0, -1, 0): [(0, 0, 0), (1, 0, 0), (1, 0, 1), (0, 0, 1)],
        (0, 0, 1): [(0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1)],
        (0, 0, -1): [(0, 1, 0), (1, 1, 0), (1, 0, 0), (0, 0, 0)],
    }
    for c in sorted(cells):
        for d, corners in faces.items():
            if (c[0] + d[0], c[1] + d[1], c[2] + d[2]) in cells or skip(c, d):
                continue
            F.append([vid((c[0] + x, c[1] + y, c[2] + z)) for x, y, z in corners])
            Z.append(zone(c, d))
    uvw = np.array(sorted(ids, key=ids.get), float)
    return Quads(uvw.copy(), F, uvw, Z)


def cut(q, edge):
    """edge(점a, 점b)가 참인 모서리를 따라 가위로 자른다. 자른 자리의 점을 둘로 나눈다"""
    e, n, fe = q.edges()
    cutting = np.array([n[i] == 2 and edge(q.uvw[a], q.uvw[b]) for i, (a, b) in enumerate(e)])
    touch = {}
    for f, face in enumerate(q.F):
        for k, v in enumerate(face):
            touch.setdefault(int(v), []).append((f, k))
    P, uvw, pin, F = list(q.P), list(q.uvw), list(q.pin), q.F.copy()
    for v in np.unique(e[cutting].ravel()):
        # v 둘레의 면을 자른 선을 넘지 않고 이어지는 묶음으로 나눈다
        left = dict(touch[int(v)])
        groups = []
        while left:
            f0 = next(iter(left))
            group, todo = [], [f0]
            while todo:
                f = todo.pop()
                if f not in left:
                    continue
                k = left.pop(f)
                group.append((f, k))
                for m in (fe[f, k], fe[f, k - 1]):
                    if cutting[m]:
                        continue
                    todo += [g for g in list(left) if m in (fe[g, left[g]], fe[g, left[g] - 1])]
            groups.append(group)
        for group in groups[1:]:
            new = len(P)
            P.append(q.P[v]); uvw.append(q.uvw[v]); pin.append(q.pin[v])
            for f, k in group:
                F[f, k] = new
    r = Quads(P, F, uvw, q.zone, q.seam)
    r.pin = np.array(pin)
    return r


def join(parts):
    P, F, U, Z, S, pin, at = [], [], [], [], set(), [], 0
    for q in parts:
        P.append(q.P); F.append(q.F + at); U.append(q.uvw); Z.append(q.zone); pin.append(q.pin)
        S |= {(a + at, b + at) for a, b in q.seam}
        at += len(q.P)
    r = Quads(np.concatenate(P), np.concatenate(F), np.concatenate(U), np.concatenate(Z), S)
    r.pin = np.concatenate(pin)
    return r


def sheet(points, zone=0, close=False, param=None):
    """점의 격자(줄, 칸, 3)를 면으로 만든다. close면 칸의 양 끝을 잇는다"""
    G = np.asarray(points, float)
    r, c = G.shape[:2]
    F = []
    for i in range(r - 1):
        for k in range(c if close else c - 1):
            m = (k + 1) % c
            F.append([i * c + k, i * c + m, (i + 1) * c + m, (i + 1) * c + k])
    if param is None:
        param = np.stack(np.meshgrid(np.arange(r), np.arange(c), indexing='ij') + [np.zeros((r, c))], 2) if False else \
            np.dstack(list(np.meshgrid(np.arange(r, dtype=float), np.arange(c, dtype=float), indexing='ij')) + [np.zeros((r, c))])
    return Quads(G.reshape(-1, 3), F, np.asarray(param, float).reshape(-1, 3), np.full(len(F), zone))

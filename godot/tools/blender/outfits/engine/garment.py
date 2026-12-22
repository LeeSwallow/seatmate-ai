"""옷 한 벌을 모아 그림과 GLB로 낸다."""
import json
import os
import time

import bpy
import numpy as np
from mathutils import Vector

from . import paint, png, pose, skin, unwrap
from .body import Tree, mesh_object
from .quads import Quads, join, sheet


class Part:
    def __init__(self, low, high, zones, grain, fine, strip, twin=None):
        self.low, self.high, self.zones, self.grain, self.fine, self.strip, self.twin = low, high, zones, grain, fine, strip, twin


class Garment:
    """low는 게임에 쓰는 면, high는 low를 한 번 나눈 촘촘한 면(주름의 방향을 여기서 읽는다)"""

    def __init__(self, id, body):
        self.id, self.body = id, body
        self.parts, self.zone_ids = [], {}
        self.rigid = []     # (part 번호, 무게를 읽을 점): 단추처럼 모양이 변하지 않는 것
        self.springs = []   # 흔들리는 뼈
        self.extra_weight = None

    def zone(self, name):
        return self.zone_ids.setdefault(name, len(self.zone_ids))

    def add(self, low, zones, high=None, grain=None, fine=1.0, rigid=None, strip=False, twin=None):
        """zones: 면의 부분 번호 → 이름. grain(uvw) → 위로 갈수록 커지는 값. strip: 띠처럼 곧게 편다.
        twin: 좌우를 뒤집어 만든 짝의 번호. 짝의 그림을 함께 쓴다(mirror)"""
        low = low.copy()
        low.zone = np.array([self.zone(zones[int(z)]) for z in low.zone])
        if high is None:
            high = low.split()
        self.parts.append(Part(low, high, zones, grain or (lambda u: u[:, 2]), fine, strip, twin))
        if rigid is not None:
            self.rigid.append((len(self.parts) - 1, np.asarray(rigid, float)))
        return len(self.parts) - 1

    # ---- 테두리 ----
    def fold(self, part, loop, zone, thick=0.003, deep=0.012, close=True):
        """가장자리를 안으로 접어 두께가 보이게 한다"""
        q = self.parts[part].low
        n = q.normals()[loop]
        way = inward(q, loop)
        P = q.P[loop]
        rows = [P, P - n * thick * 0.5 - way * thick * 0.35, P - n * thick + way * 0.002, P - n * (thick + 0.0008) + way * deep]
        # 접힌 안쪽 끝이 굽은 겉감을 뚫고 나오지 않게 한다. 겉감에서 가장 가까운 자리를 찾아 늘 그 안쪽에 둔다
        near, _, _ = Tree(q.P, q.tris()).near(rows[3])
        N = q.normals()
        out = np.stack([N[np.argmin(((q.P - x) ** 2).sum(1))] for x in near])
        low = ((rows[3] - near) * out).sum(1) > -thick
        rows[3][low] = near[low] - out[low] * thick
        s = sheet(rows, 0, close)
        s.uvw = np.stack([np.repeat(np.arange(len(rows)), len(loop)), np.tile(np.arange(len(loop)), len(rows)), np.repeat([0, 1, 2, 3], len(loop))], 1).astype(float)
        self._face(s, n, 0)
        return self.add(s, {0: zone}, fine=0.6, strip=True)

    def _face(self, s, n, row):
        """면이 바깥을 보게 뒤집는다"""
        c = s.uvw[:, 0] == row
        m = s.normals()[c]
        if (m * n).sum() < 0:
            s.F = s.F[:, ::-1]
            s._edges = None

    # ---- 마무리 ----
    def build(self):
        low = join([p.low for p in self.parts])
        # 촘촘한 면의 가장자리를 맞닿은 면에 붙인다
        main = self.parts[0].high
        rim = np.flatnonzero(main.is_border())
        for p in self.parts[1:]:
            edge = np.flatnonzero(p.high.is_border())
            if not len(rim) or not len(edge):
                continue
            d = np.linalg.norm(p.high.P[edge][:, None] - main.P[rim][None], axis=2)
            k = d.argmin(1)
            ok = d[np.arange(len(edge)), k] < 0.0022
            p.high.P[edge[ok]] = main.P[rim[k[ok]]]
        high = join([p.high for p in self.parts])
        self.low, self.high = low, high
        # 짝(twin)은 따로 떨어진 물건이다. 자리가 겹쳐도 붙이지 않는다
        pair = lambda k: np.concatenate([np.full(len(getattr(p, k).P), p.twin is not None) for p in self.parts])
        self.group = weld(low.P, pair('low'))
        self.normal = grouped_normals(low, self.group)
        self.high_normal = grouped_normals(high, weld(high.P, pair('high')))
        self.part_of = np.concatenate([np.full(len(p.low.F), i) for i, p in enumerate(self.parts)])
        self.part_of_v = np.concatenate([np.full(len(p.low.P), i) for i, p in enumerate(self.parts)])
        return self

    def weigh(self, times=8, adjust=None, sharp=None):
        """뼈 무게를 정한다. 맞닿은 점은 같은 무게를 갖는다.
        sharp: (적은 횟수, f(점) → 0~1). f가 큰 곳은 무게를 적은 횟수만 고른다. 무릎처럼 꺾이는 곳이 둥근 통이 되지 않게 한다"""
        g = self.group
        first = np.zeros(g.max() + 1, int)
        first[g[::-1]] = np.arange(len(g))[::-1]
        w = Quads(self.low.P[first], g[self.low.F], np.zeros((len(first), 3)), self.low.zone)
        good = np.array([len(set(f)) == 4 for f in w.F])
        w = Quads(w.P, w.F[good], w.uvw, w.zone[good])
        W = self.body.weights(w.P)
        few = None
        for i in range(times):
            if sharp is not None and i == sharp[0]:
                few = W.copy()
            W = W + 0.5 * (w.average(W) - W)
        if few is not None:
            k = np.clip(sharp[1](w.P), 0, 1)[:, None]
            W = W * (1 - k) + few * k
        W = W[g]
        if adjust is not None:
            W = adjust(self, W)
        for part, at in self.rigid:
            W[self.part_of_v == part] = self._weight_at(at, W)
        self.W = skin.limit(self._own_side(W))
        return self

    def _own_side(self, W):
        """짝이 있는 물건(신발, 양말)은 자기 쪽 다리만 따른다. 두 발이 붙어 선 채로 무게를 재면 옆 발의 무게가 섞이고,
        발을 벌릴 때 두 짝이 엿가락처럼 이어진다"""
        W = W.copy()
        twins = {p.twin for p in self.parts if p.twin is not None}
        for i, p in enumerate(self.parts):
            if p.twin is None and i not in twins:
                continue
            m = self.part_of_v == i
            other = 'Left' if self.low.P[m][:, 0].mean() > 0 else 'Right'  # Blender에서 x > 0이 하린의 오른쪽
            W[np.ix_(m, [k for k, b in enumerate(self.body.bones) if b.startswith(other)])] = 0
        return W / np.maximum(W.sum(1, keepdims=True), 1e-9)

    def _weight_at(self, at, W):
        main = self.part_of_v == 0
        d = np.linalg.norm(self.low.P[main] - at, axis=1)
        near = np.argsort(d)[:4]
        k = 1 / (d[near] + 1e-4)
        return (W[main][near] * k[:, None]).sum(0) / k.sum()

    # ---- 그림 ----
    def layout(self, size=2048):
        U, isl, at, cut = [], [], 0, []
        for p in self.parts:
            if p.twin is not None:
                U.append(U[p.twin][:, ::-1])
                isl.append(isl[p.twin])
                continue
            up = p.grain(p.low.uvw)
            if p.strip:
                u, i, c = unwrap.strip(p.low)
            else:
                u, i, c = unwrap.flatten(p.low, lambda f, up=up: up)
            U.append(u)
            isl.append(i + at)
            cut += [p.fine] * c
            at += c
        self.metric = np.concatenate(U)
        self.island = np.concatenate(isl)
        self.uv, scale = unwrap.pack(self.metric, self.island, at, weight=cut)
        self.fineness = np.array(cut)[self.island]
        self.size = size
        self.pixel = 1 / (scale * size)  # 한 점의 길이(미터)
        used = sum(np.prod(self.uv[self.island == c].reshape(-1, 2).max(0) - self.uv[self.island == c].reshape(-1, 2).min(0)) for c in range(at))
        print(f'  그림 {size}: 조각 {at}, 한 점 {self.pixel * 1000:.2f}mm, 채움 {used * 100:.0f}%')
        return self

    def canvas(self, shade_with=()):
        """촘촘한 면을 그림 위에 펼치고 점마다 자리를 읽어 둔다"""
        t0 = time.time()
        c = self._canvas = paint.Canvas(self.size)
        UV = quarter(self.uv)
        F = self.high.F
        tri = np.array([[0, 1, 2], [0, 2, 3]])
        T = UV[:, tri].reshape(-1, 3, 2).copy()
        T[np.repeat(np.isin(self.part_of, [i for i, p in enumerate(self.parts) if p.twin is not None]), 8)] = 0  # 짝은 그리지 않는다
        c.raster(T, 0)
        c.finish()

        def corner(per_vertex):
            return per_vertex[F][:, tri].reshape((-1, 3) + per_vertex.shape[1:])

        def face(per_low_face):
            return np.repeat(per_low_face, 8)
        c.P = c.read(corner(self.high.P))
        c.N = c.read(corner(self.high_normal))
        c.N /= np.maximum(np.linalg.norm(c.N, axis=1, keepdims=True), 1e-9)
        c.uvw = c.read(corner(self.high.uvw))
        c.S = c.read(quarter(self.metric)[:, tri].reshape(-1, 3, 2))
        c.zone = face(self.low.zone)[c.t]
        c.part = face(self.part_of)[c.t]
        c.pixel = self.pixel
        c.px = self.pixel / face(self.fineness)[c.t]  # 점마다 한 점의 길이(미터)
        c.edge_m, c.along = self.rim_distance()
        occ, dent = self.occlusion(shade_with)
        c.occ = c.read(corner(occ))
        c.dent = c.read(corner(dent))
        print(f'  점 {len(c.at)}, {time.time() - t0:.1f}초')
        self.cv = c
        return c

    def rim_distance(self, want=None, reach=0.026):
        """조각의 가장자리까지의 거리와 가장자리를 따라간 길이(미터). want(uvw)가 참인 가장자리만 잴 수 있다(밑단만 등)"""
        c = self._canvas
        if not hasattr(self, '_rim'):
            twin = np.isin(self.part_of, [i for i, p in enumerate(self.parts) if p.twin is not None])
            f = np.flatnonzero(~twin)
            A = self.uv[f].reshape(-1, 2) * self.size - 0.5
            B = np.roll(self.uv[f], -1, 1).reshape(-1, 2) * self.size - 0.5
            U = self.low.uvw[self.low.F[f]]
            M = ((U + np.roll(U, -1, 1)) / 2).reshape(-1, 3)
            isl = np.repeat(self.island[f], 4)
            name = lambda P: (np.round(P * 16)).astype(np.int64)
            a, b = name(A), name(B)
            flip = (a[:, 0] > b[:, 0]) | ((a[:, 0] == b[:, 0]) & (a[:, 1] > b[:, 1]))
            key = np.column_stack([isl, np.where(flip[:, None], b, a), np.where(flip[:, None], a, b)])
            _, back, count = np.unique(key, axis=0, return_inverse=True, return_counts=True)
            alone = count[back.ravel()] == 1
            A, B, M, isl, a, b = (x[alone] for x in (A, B, M, isl, a, b))
            # 선분을 이어 가장자리를 따라간 길이를 잰다
            start = {}
            for i, k in enumerate(zip(isl, map(tuple, a))):
                start.setdefault(k, []).append(i)
            arc, done = np.zeros(len(A)), np.zeros(len(A), bool)
            for i in range(len(A)):
                s = 0.0
                while i is not None and not done[i]:
                    done[i], arc[i] = True, s
                    s += np.linalg.norm(B[i] - A[i])
                    i = next((k for k in start.get((isl[i], tuple(b[i])), []) if not done[k]), None)
            self._rim = A, B, M, isl, arc
        A, B, M, isl, arc = self._rim
        use = np.ones(len(A), bool) if want is None else want(np.abs(M))
        fine = self.pixel / np.array([self.fineness[self.island == k][0] for k in range(self.island.max() + 1)])
        d, s = c.edge(A[use], B[use], isl[use], arc[use], np.repeat(self.island, 8), reach / fine.min())
        return np.where(d < 1e8, d * c.px, 9.0), s * c.px

    def decal(self, at, zone, turn=0.0, face=None, upright=False):
        """천에 붙이는 그림의 좌표(미터). at: 붙일 자리(옷을 펼치기 전), 돌려준 값은 (가로, 세로, 그 조각 안인가)
        face: 이 방향(예: 앞 (0, 1, 0))을 보는 면에서만 고르고, 그 방향의 거리는 따지지 않는다.
              주지 않으면 at에 가장 가까운 점이라, 앞으로 튀어나온 앞섶 가장자리에 붙기 쉽다.
        upright: 세로(v)가 옷을 입었을 때의 위쪽, 가로(u)가 천을 마주 본 사람의 오른쪽을 향하게 돌린다(글자가 바로 읽힌다).
                 turn은 그 위에 더 돌린다"""
        c = self.cv
        m = np.flatnonzero(c.zone == self.zone_ids[zone])
        at = np.asarray(at, float)
        if face is None:
            k = m[np.argmin(((c.P[m] - at) ** 2).sum(1))]
        else:
            f = np.asarray(face, float) / np.linalg.norm(face)
            m = m[c.N[m] @ f > 0.5]
            d = c.P[m] - at
            d -= (d @ f)[:, None] * f
            k = m[np.argmin((d ** 2).sum(1))]
        isl = np.repeat(self.island, 8)[c.t]
        d = c.S - c.S[k]
        u, v = d[:, 0], d[:, 1]
        if upright:
            # 붙일 자리 둘레에서 펼친 좌표(S)와 입은 자리(P) 사이를 한 판으로 맞추고, 위(+z)와 오른쪽이 S에서 어느 쪽인지 읽는다
            near = np.flatnonzero((isl == isl[k]) & (((c.P - c.P[k]) ** 2).sum(1) < 0.025 ** 2))
            A = np.linalg.lstsq(d[near], c.P[near] - c.P[k], rcond=None)[0]  # (2, 3): S의 한 걸음이 P에서 가는 곳
            up = A[:, 2] / np.linalg.norm(A[:, 2])
            side = np.array([up[1], -up[0]])
            right = np.cross((0.0, 0.0, 1.0), c.N[k])  # 천을 마주 본 사람의 오른쪽
            if (side @ A) @ right < 0:
                side = -side
            u, v = d @ side, d @ up
        x, y = np.cos(turn), np.sin(turn)
        return u * x + v * y, -u * y + v * x, isl == isl[k]

    def occlusion(self, others=()):
        """가려진 정도와 주름의 오목함. 점마다 한 번만 재고 그림에서 잇는다"""
        h, N = self.high, self.high_normal
        parts = [(h.P, h.tris())] + [(t.V, t.F) for t in others]
        V, F, at = [], [], 0
        for v, f in parts:
            V.append(v); F.append(f + at); at += len(v)
        tree = Tree(np.concatenate(V), np.concatenate(F))
        rng = np.random.default_rng(1)
        D = rng.normal(size=(20, 3))
        D /= np.linalg.norm(D, axis=1, keepdims=True)
        far = 0.05
        occ = np.zeros(len(h.P))
        for i, (p, n) in enumerate(zip(h.P, N)):
            o = Vector(p + n * 0.0015)
            s = 0.0
            for d in D:
                w = d if d @ n > 0 else -d
                hit = tree.bvh.ray_cast(o, Vector(w), far)
                if hit[0] is not None:
                    s += (1 - hit[3] / far) * (w @ n) * 2
            occ[i] = s / len(D)
        occ = 1 - np.clip(occ, 0, 1)
        occ = h.smooth(2, 0.5, P=occ[:, None])[:, 0]
        # 오목함: 넓게 고른 면과의 높이 차이. 두 크기로 재서 큰 주름과 잔주름을 함께 남긴다
        dent = np.zeros(len(h.P))
        S, done = h.P.copy(), 0
        for times, size in ((4, 0.0016), (30, 0.0075)):
            S = h.smooth(times - done, 0.5, P=S)
            done = times
            d = ((S - h.P) * N).sum(1) / size
            dent += np.clip(d, -1, 1) * 0.6
        dent[h.is_border()] = 0
        dent = h.smooth(1, 0.5, P=dent[:, None])[:, 0]
        return occ, dent

    def tangent(self):
        """게임이 쓰는 것과 같은 방식(mikktspace)의 접선을 점마다 읽는다"""
        o = self.object('t')
        me = o.data
        me.calc_tangents()
        T, B, N = (np.empty(len(me.loops) * k) for k in (3, 1, 3))
        me.loops.foreach_get('tangent', T)
        me.loops.foreach_get('bitangent_sign', B)
        me.loops.foreach_get('normal', N)
        bpy.data.objects.remove(o)
        T, B, N = T.reshape(-1, 4, 3), B.reshape(-1, 4), N.reshape(-1, 4, 3)
        c = self.cv
        tri = np.array([[0, 1, 2], [0, 2, 3]])
        q = lambda X: quarter(X)[:, tri].reshape((-1, 3) + X.shape[2:])
        n = c.read(q(N))
        t = c.read(q(T))
        s = c.read(q(B[..., None]))[:, 0]
        b = np.cross(n, t) * np.sign(s)[:, None]
        return t, b, n

    def normal_map(self, height, strength=1.0):
        """주름(촘촘한 면)과 옷감의 결(height, 미터)을 한 장의 노멀맵으로 합친다"""
        c = self.cv
        t, b, n = self.tangent()
        x, y, z = ((c.N * k).sum(1) for k in (t, b, n))
        z = np.maximum(z, 0.15)
        gx, gy = c.slope(height, self.pixel)
        X = x / z - gx * strength
        Y = y / z - gy * strength
        m = np.stack([X, Y, np.ones(len(X))], 1)
        m /= np.linalg.norm(m, axis=1, keepdims=True)
        return m * 0.5 + 0.5

    def save(self, folder, color, tint, normal, ao, rough, metal, out_size=None):
        c = self.cv
        os.makedirs(folder, exist_ok=True)

        def put(name, A, back):
            img = c.bleed(c.image(A), 8)[::-1]
            if out_size and out_size[name] != self.size:
                k = self.size // out_size[name]
                img = img.reshape(img.shape[0] // k, k, img.shape[1] // k, k, -1).mean((1, 3))
            png.write(f'{folder}/{self.id}_{name}.png', img)
        put('albedo', np.clip(color, 0, 1), 0)
        put('normal', normal, 0)
        put('orm', np.stack([ao, rough, metal], 1), 0)
        put('tint', np.clip(tint, 0, 1), 0)

    # ---- GLB ----
    def object(self, name, P=None):
        o = mesh_object(name, self.low.P if P is None else P, self.low.F)
        me = o.data
        assert len(me.polygons) == len(self.low.F), '겹친 면이 있다'
        me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
        uv = me.uv_layers.new(name='uv')
        uv.data.foreach_set('uv', self.uv.reshape(-1))
        me.normals_split_custom_set_from_vertices([tuple(n) for n in self.normal])
        return o

    def size_of(self):
        return {'triangles': int(len(self.low.F) * 2), 'vertices': int(len(self.low.P))}


def quarter(C):
    """면의 꼭짓점 값(면, 4, ...)을 네 조각으로 나눈 값. Quads.split과 같은 차례"""
    m = C.mean(1)
    e = [(C[:, k] + C[:, (k + 1) % 4]) / 2 for k in range(4)]
    out = np.empty((len(C), 4) + C.shape[1:])
    for k in range(4):
        out[:, k] = np.stack([C[:, k], e[k], m, e[k - 1]], 1)
    return out.reshape((-1,) + C.shape[1:])


def weld(P, apart=None, near=2e-5):
    """같은 자리의 점을 한 무리로 묶는다. apart가 다르면 같은 자리여도 묶지 않는다"""
    apart = np.zeros(len(P)) if apart is None else np.asarray(apart, float)
    _, inv = np.unique(np.column_stack([np.round(P / near), apart]).astype(np.int64), axis=0, return_inverse=True)
    return inv.ravel()


def grouped_normals(q, g):
    a, b, c, d = (q.P[q.F[:, i]] for i in range(4))
    n = np.cross(c - a, d - b)
    out = np.zeros((g.max() + 1, 3))
    for i in range(4):
        np.add.at(out, g[q.F[:, i]], n)
    out /= np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-12)
    return out[g]


def mirror(q):
    """좌우를 뒤집은 짝"""
    o = q.copy()
    o.P = o.P * (-1, 1, 1)
    o.uvw = o.uvw * (-1, 1, 1)
    o.F = o.F[:, ::-1]
    o._edges = None
    return o


def inward(q, loop):
    """가장자리에서 옷 안쪽으로 가는 방향"""
    e, n, _ = q.edges()
    s = np.zeros_like(q.P)
    inner = e[n == 2]
    on = np.zeros(len(q.P), bool)
    on[loop] = True
    for x, y in ((0, 1), (1, 0)):
        m = on[inner[:, x]] & ~on[inner[:, y]]
        d = q.P[inner[m, y]] - q.P[inner[m, x]]
        np.add.at(s, inner[m, x], d / np.maximum(np.linalg.norm(d, axis=1, keepdims=True), 1e-9))
    v = s[loop]
    for _ in range(2):  # 모서리에서 방향이 튀지 않게 한다
        v = v + 0.5 * (np.roll(v, 1, 0) + np.roll(v, -1, 0))
    return v / np.maximum(np.linalg.norm(v, axis=1, keepdims=True), 1e-9)

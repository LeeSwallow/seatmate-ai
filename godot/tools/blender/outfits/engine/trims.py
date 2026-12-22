"""깃, 단추, 허리띠, 지퍼처럼 옷에 다는 것들."""
import numpy as np

from .garment import inward
from .quads import Quads, sheet

UP = np.array([0, 0, 1.0])


def unit(v):
    v = np.asarray(v, float)
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-12)


def path_of(q, want):
    """want(uvw)가 참인 가장자리 점들을 차례로 이은 길. (점 번호들, 닫혔는가)

    고른 점이 여러 덩이로 나뉘면(소매 끝의 한 마디가 함께 걸리는 등) 가장 긴 덩이를 쓴다"""
    ok = want(q.uvw) & q.is_border()
    e, n, _ = q.edges()
    near = {}
    for a, b in e[n == 1]:
        if ok[a] and ok[b]:
            near.setdefault(int(a), []).append(int(b))
            near.setdefault(int(b), []).append(int(a))
    lumps, seen = [], set()
    for v in near:
        if v in seen:
            continue
        lump, todo = [], [v]
        seen.add(v)
        while todo:
            x = todo.pop()
            lump.append(x)
            for y in near[x]:
                if y not in seen:
                    seen.add(y)
                    todo.append(y)
        lumps.append(lump)
    lump = set(max(lumps, key=len))
    ends = [v for v in lump if len(near[v]) == 1]
    start = min(ends, key=lambda v: q.P[v][0]) if ends else min(lump)
    path, seen = [start], {start}
    while True:
        nxt = [v for v in near[path[-1]] if v not in seen]
        if not nxt:
            return path, not ends
        path.append(nxt[0])
        seen.add(nxt[0])


def even(V, times):
    """닫힌 길을 따라 값을 고르게 한다. 작은 떨림만 없애고 둘레는 줄어들지 않게 한 번 줄이고 한 번 되돌린다"""
    for _ in range(times):
        for k in (0.5, -0.53):
            V = V + k * (0.5 * (np.roll(V, 1, 0) + np.roll(V, -1, 0)) - V)
    return V


def finer(V, n):
    """닫힌 길의 점 사이를 부드러운 곡선(Catmull-Rom)으로 n칸씩 나눈다. 첫 점과 그 사이의 점은 제자리를 지난다"""
    a, b, c, d = np.roll(V, 1, 0), V, np.roll(V, -1, 0), np.roll(V, -2, 0)
    out = [0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t ** 2 + (3 * b - a - 3 * c + d) * t ** 3) for t in np.arange(n) / n]
    return np.stack(out, 1).reshape(-1, V.shape[1])


def round_rim(q, path, times):
    """닫힌 가장자리(목둘레)를 매끈한 곡선으로 다듬는다. 천을 늘어뜨리면 가장자리의 점이 몇 mm씩 들쭉날쭉해진다"""
    q.P[path] = even(q.P[path], times)


def band(q, path, close, profile, lean=0.65, taper=None, lift=None, fine=1):
    """길을 따라 세우는 띠(깃, 목 단). profile: [(위로, 밖으로), ...] 미터

    lean: 1이면 똑바로 위로, 0이면 천이 이어지는 쪽으로 선다
    fine: 닫힌 띠의 칸을 이만큼 더 잘게 나누고, 서는 방향도 둘레를 따라 고르게 한다(1이면 그대로)
    """
    n = q.normals()[path]
    way = -inward(q, path)
    if not close:
        way[0], way[-1] = way[1], way[-2]
    u = unit(way * (1 - lean) + UP * lean)
    at = q.P[path]
    if close and fine > 1:
        at, u, n = finer(at, fine), unit(finer(even(u, 8), fine)), unit(finer(even(n, 8), fine))
    out = unit(n - u * (n * u).sum(1, keepdims=True))
    m = len(at)
    k = np.ones(m) if taper is None else np.array([taper(t) for t in np.linspace(0, 1, m)])
    rows = [at + u * (a * k)[:, None] + out * (b * np.where(a > 0, k, 1))[:, None] for a, b in profile]
    s = sheet(rows, 0, close)
    if (s.normals()[: m] * n).sum() < 0:
        s.F = s.F[:, ::-1]
        s._edges = None
    return s


def disc(center, normal, radius, height, dome=0.4, n=4, up=None):
    """단추. 네모 격자를 동그랗게 눌러 만든다. 앞면과 옆면"""
    z = unit(normal)
    x = unit(np.cross(UP if up is None else up, z))
    y = np.cross(z, x)
    g = np.linspace(-1, 1, n + 1)
    P, U = [], []
    for a in g:
        for b in g:
            u, v = a * np.sqrt(1 - b * b / 2), b * np.sqrt(1 - a * a / 2)
            r2 = min(1.0, u * u + v * v)
            h = height * (1 - dome * r2)
            P.append(center + (x * u + y * v) * radius * 0.93 + z * h)
            U.append((u, v, 1))
    F = [[i * (n + 1) + j, (i + 1) * (n + 1) + j, (i + 1) * (n + 1) + j + 1, i * (n + 1) + j + 1] for i in range(n) for j in range(n)]
    rim = [(i, 0) for i in range(n)] + [(n, j) for j in range(n)] + [(i, n) for i in range(n, 0, -1)] + [(0, j) for j in range(n, 0, -1)]
    at = [i * (n + 1) + j for i, j in rim]
    base = len(P)
    for i in at:
        u, v, _ = U[i]
        P.append(center + (x * u + y * v) * radius + z * height * 0.45)
        U.append((u, v, 0.5))
    for i in at:
        u, v, _ = U[i]
        P.append(center + (x * u + y * v) * radius)
        U.append((u, v, 0))
    m = len(at)
    for k in range(m):
        j = (k + 1) % m
        F.append([at[k], base + k, base + j, at[j]])
        F.append([base + k, base + m + k, base + m + j, base + j])
    q = Quads(P, F, U, np.zeros(len(F)))
    if (q.normals()[: (n + 1) ** 2] @ z).sum() < 0:
        q = Quads(P, q.F[:, ::-1], U, q.zone)
    return q

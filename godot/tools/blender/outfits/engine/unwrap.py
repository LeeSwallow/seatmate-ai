"""그림 펴기. 조각을 실제 크기(미터)로 펴고, 올이 선 방향을 맞춘 뒤 한 장에 채운다."""
import bpy
import numpy as np

from .body import mesh_object


def islands(q):
    """바느질 선과 가장자리로 나뉜 면의 묶음"""
    e, n, fe = q.edges()
    wall = np.array([n[i] != 2 or (int(a), int(b)) in q.seam for i, (a, b) in enumerate(e)])
    near = {}
    for f in range(len(q.F)):
        for k in range(4):
            if not wall[fe[f, k]]:
                near.setdefault(fe[f, k], []).append(f)
    link = {}
    for a in near.values():
        if len(a) == 2:
            link.setdefault(a[0], []).append(a[1])
            link.setdefault(a[1], []).append(a[0])
    out = np.full(len(q.F), -1)
    c = 0
    for f in range(len(q.F)):
        if out[f] >= 0:
            continue
        todo = [f]
        out[f] = c
        while todo:
            for g in link.get(todo.pop(), []):
                if out[g] < 0:
                    out[g] = c
                    todo.append(g)
        c += 1
    return out, c


def flatten(q, grain):
    """면의 네 꼭짓점마다 (가로, 세로) 미터. grain(면 번호들) → 점마다 '위로 갈수록 커지는 값'"""
    o = mesh_object('uv', q.P, q.F)
    me = o.data
    e = {tuple(sorted(x.vertices)): x for x in me.edges}
    for s in q.seam:
        if s in e:
            e[s].use_seam = True
    bpy.context.view_layer.objects.active = o
    for x in bpy.context.scene.objects:
        x.select_set(False)
    o.select_set(True)
    me.uv_layers.new(name='uv')
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    try:
        bpy.ops.uv.unwrap(method='MINIMUM_STRETCH', fill_holes=False, margin=0.0, iterations=60)
    except TypeError:
        bpy.ops.uv.unwrap(method='ANGLE_BASED', fill_holes=False, margin=0.0)
    bpy.ops.object.mode_set(mode='OBJECT')
    U = np.empty(len(me.loops) * 2)
    me.uv_layers[0].data.foreach_get('uv', U)
    U = U.reshape(-1, 4, 2)
    order = np.empty(len(me.loops), int)
    me.loops.foreach_get('vertex_index', order)
    assert (order.reshape(-1, 4) == q.F).all()
    bpy.data.objects.remove(o)
    isl, count = islands(q)
    for c in range(count):
        f = np.flatnonzero(isl == c)
        X, V = q.P[q.F[f]], U[f]
        d3 = np.linalg.norm(X - np.roll(X, 1, 1), axis=2).sum()
        d2 = np.linalg.norm(V - np.roll(V, 1, 1), axis=2).sum()
        V = V * (d3 / max(d2, 1e-9))
        up = grain(f)
        if up is not None:
            # 위쪽을 세로축에 맞춘다
            g = up[q.F[f]].ravel()
            A = np.column_stack([V.reshape(-1, 2), np.ones(len(g))])
            k = np.linalg.lstsq(A, g, rcond=None)[0][:2]
            if np.linalg.norm(k) > 1e-9:
                k = k / np.linalg.norm(k)
                V = V @ np.array([[k[1], k[0]], [-k[0], k[1]]])
        # 뒤집힌 조각은 바로 놓는다
        a = V[:, 1] - V[:, 0]
        b = V[:, 3] - V[:, 0]
        if (a[:, 0] * b[:, 1] - a[:, 1] * b[:, 0]).sum() < 0:
            V = V * (-1, 1)
        U[f] = V - V.reshape(-1, 2).min(0)
    return U, isl, count


def strip(q):
    """격자(줄, 칸)로 만든 띠를 곧게 편다. 칸 방향이 가로, 줄 방향이 세로"""
    r, c = (int(round(q.uvw[:, k].max())) + 1 for k in (0, 1))
    G = q.P.reshape(r, c, 3)
    along = np.linalg.norm(np.diff(np.concatenate([G, G[:, :1]], 1), axis=1), axis=2)
    step = np.median(along, 0)
    x = np.concatenate([[0], np.cumsum(step)])
    y = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(G, axis=0), axis=2).mean(1))])
    U = np.empty((len(q.F), 4, 2))
    for f, face in enumerate(q.F):
        k = face % c
        wrap = k.max() - k.min() > 1
        U[f] = np.stack([x[np.where(wrap & (k == 0), c, k)], y[face // c]], 1)
    a, b = U[0, 1] - U[0, 0], U[0, 3] - U[0, 0]
    if a[0] * b[1] - a[1] * b[0] < 0:  # 뒤집힌 띠는 가로를 뒤집는다
        U[..., 0] = x[-1] - U[..., 0]
    return U, np.zeros(len(q.F), int), 1


def pack(U, isl, count, gap=0.006, weight=None):
    """조각을 네모 한 장에 채운다. (0~1 좌표, 1미터가 몇인지) 를 돌려준다"""
    boxes = []
    for c in range(count):
        w, h = U[isl == c].reshape(-1, 2).max(0)
        k = weight[c] if weight is not None else 1.0
        boxes.append([w * k, h * k, c])

    def trial(size):
        spot, sky = {}, [(0.0, 0.0, size)]  # 하늘선 채우기: (왼쪽, 높이, 너비)
        for w, h, c in sorted(boxes, key=lambda b: -max(b[0], b[1])):
            best = None
            for turn in (False, True):
                bw, bh = ((h, w) if turn else (w, h))
                bw, bh = bw + gap, bh + gap
                for i in range(len(sky)):
                    x = sky[i][0]
                    if x + bw > size + 1e-9:
                        break
                    top, left, k = 0.0, bw, i
                    while left > 1e-9 and k < len(sky):
                        top = max(top, sky[k][1])
                        left -= sky[k][2]
                        k += 1
                    if top + bh > size + 1e-9:
                        continue
                    if best is None or (top + bh, x) < best[:2]:
                        best = (top + bh, x, top, bw, turn)
            if best is None:
                return None
            _, x, y, bw, turn = best
            spot[c] = (x, y, turn)
            new, end = [], x + bw
            for a, b, l in sky:
                if a + l <= x + 1e-12 or a >= end - 1e-12:
                    new.append((a, b, l))
                    continue
                if a < x:
                    new.append((a, b, x - a))
                if a + l > end:
                    new.append((end, b, a + l - end))
            new.append((x, best[0], bw))
            sky = sorted(new)
        return spot

    lo = np.sqrt(sum((w + gap) * (h + gap) for w, h, _ in boxes))
    size = lo
    while (spot := trial(size)) is None:
        size *= 1.02
    out = np.empty_like(U)
    for c in range(count):
        m = isl == c
        x, y, turn = spot[c]
        k = weight[c] if weight is not None else 1.0
        V = U[m] * k
        if turn:
            V = np.stack([V[..., 1], V[..., 0].max() - V[..., 0]], -1)
        out[m] = (V + (x + gap / 2, y + gap / 2)) / size
    return out, 1 / size

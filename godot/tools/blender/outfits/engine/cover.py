"""옷이 덮는 자리의 표. modules/wardrobe/core/body_map.gd와 같은 셈이다. 한쪽을 고치면 다른 쪽도 고친다."""
import numpy as np
from mathutils import Vector

from .body import Tree
from .pose import to_app

ROWS, COLS = 40, 16
PARTS = ['torso', 'arm_l', 'arm_r', 'leg_l', 'leg_r']
REACH = {'torso': (-0.6, 1.4), 'arm': (-0.2, 3.0), 'leg': (-0.2, 3.2)}


def part_of(bone):
    if bone == 'Head':
        return 5
    arm = any(w in bone for w in ('UpperArm', 'LowerArm', 'Hand'))
    leg = any(w in bone for w in ('Leg', 'Foot', 'Toe'))
    if arm or leg:
        return (1 if arm else 3) + (0 if bone.startswith('Left') else 1)
    return 0


def cells(body, P, W):
    """점(Blender 좌표)마다 칸 번호. 머리는 -1"""
    A = to_app(P)
    j = {b: to_app(p) for b, p in body.joint.items()}
    f = {s: to_app(p) for s, p in body.finger.items()}
    sums = np.zeros((len(P), 6))
    for i, b in enumerate(body.bones):
        sums[:, part_of(b)] += W[:, i]
    best = sums.argmax(1)
    t, a = np.zeros(len(P)), np.zeros(len(P))
    m = best == 0
    t[m] = (A[m, 1] - j['Hips'][1]) / (j['Neck'][1] - j['Hips'][1])
    a[m] = np.arctan2(A[m, 2] - j['Hips'][2], A[m, 0])
    lo, hi = np.zeros(len(P)), np.ones(len(P))
    lo[m], hi[m] = REACH['torso']
    for part, side in ((1, 'Left'), (2, 'Right')):
        m = best == part
        t[m], c = along(A[m], [j[side + 'UpperArm'], j[side + 'LowerArm'], j[side + 'Hand'], f[side]])
        a[m] = np.arctan2(A[m, 1] - c[:, 1], A[m, 2] - c[:, 2])
        lo[m], hi[m] = REACH['arm']
    for part, side in ((3, 'Left'), (4, 'Right')):
        m = best == part
        t[m], c = along(A[m], [j[side + 'UpperLeg'], j[side + 'LowerLeg'], j[side + 'Foot'], j[side + 'Toes']])
        a[m] = np.arctan2(A[m, 2] - c[:, 2], A[m, 0] - c[:, 0])
        lo[m], hi[m] = REACH['leg']
    row = np.clip(((t - lo) / (hi - lo) * ROWS).astype(int), 0, ROWS - 1)
    col = np.clip(((a + np.pi) / (2 * np.pi) * COLS).astype(int), 0, COLS - 1)
    out = (best * ROWS + row) * COLS + col
    out[best == 5] = -1
    return out


def along(P, X):
    best = np.full(len(P), 1e9)
    t, c = np.zeros(len(P)), np.zeros((len(P), 3))
    for i in range(3):
        d = X[i + 1] - X[i]
        k = (P - X[i]) @ d / (d @ d)
        if i > 0:
            k = np.maximum(k, 0)
        if i < 2:
            k = np.minimum(k, 1)
        q = X[i] + k[:, None] * d
        far = ((P - q) ** 2).sum(1)
        m = far < best
        best[m], t[m], c[m] = far[m], i + k[m], q[m]
    return t, c


def table(body, g, margin=0.022, reach=0.09, skip=()):
    """옷에 확실히 가려지는 칸. 열린 가장자리에서 margin 안쪽은 남긴다"""
    keep = ~np.isin(g.low.zone, [g.zone_ids[z] for z in skip if z in g.zone_ids])
    tree = Tree(g.low.P, np.concatenate([g.low.F[keep][:, [0, 1, 2]], g.low.F[keep][:, [0, 2, 3]]]))
    main = g.parts[0].low
    rim = main.P[main.is_border()]
    V, F = body.skin_v, body.skin_f
    n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    n /= np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-12)
    # 면 안쪽까지 촘촘히 본다
    pts, wts, nor = [], [], []
    for b in ((1, 0, 0), (0, 1, 0), (0, 0, 1), (1 / 3, 1 / 3, 1 / 3)):
        pts.append(sum(V[F[:, i]] * b[i] for i in range(3)))
        wts.append(sum(body.skin_w[F[:, i]] * b[i] for i in range(3)))
        nor.append(n)
    P, W, N = np.concatenate(pts), np.concatenate(wts), np.concatenate(nor)
    c = cells(body, P, W)
    hidden = np.zeros(len(P), bool)
    for i in np.flatnonzero(c >= 0):
        hit = tree.bvh.ray_cast(Vector(P[i] - N[i] * 0.004), Vector(N[i]), reach)
        if hit[0] is None:
            continue
        hidden[i] = ((rim - np.array(hit[0])) ** 2).sum(1).min() > margin ** 2
    total = np.bincount(c[c >= 0], minlength=5 * ROWS * COLS)
    ok = np.bincount(c[(c >= 0) & hidden], minlength=5 * ROWS * COLS)
    full = (total > 0) & (ok == total)
    # 살갗이 없는 칸은 양옆이 덮였으면 덮인 것으로 본다(안에 입은 옷을 가릴 때 쓴다)
    full = full.reshape(5, ROWS, COLS)
    none = total.reshape(5, ROWS, COLS) == 0
    for _ in range(3):
        near = sum((np.roll(full, 1, 2), np.roll(full, -1, 2), np.pad(full, ((0, 0), (1, 1), (0, 0)))[:, 2:], np.pad(full, ((0, 0), (1, 1), (0, 0)))[:, :-2])).astype(int)
        full |= none & (near >= 2)
    # 사방이 덮인 칸 하나만 비면 겨드랑이처럼 광선이 새어 나간 자리다. 남겨 두면 그 틈으로 살이 비어져 나온다
    up, down = np.pad(full, ((0, 0), (1, 1), (0, 0)))[:, :-2], np.pad(full, ((0, 0), (1, 1), (0, 0)))[:, 2:]
    full |= up & down & np.roll(full, 1, 2) & np.roll(full, -1, 2)
    out = {}
    for i, name in enumerate(PARTS):
        if full[i].any():
            out[name] = ''.join(f'{int(sum(1 << k for k in np.flatnonzero(r))):04x}' for r in full[i])
    return out

"""흰 가죽 운동화."""
import numpy as np

from engine import paint
from engine.body import Tree
from engine.foot import Foot, outsole
from engine.garment import Garment, mirror
from engine.paint import smooth
from engine.quads import sheet
from engine.sew import Dress, box
from engine.trims import path_of, unit

ITEM = dict(
    id='court_sneakers', name='가죽 운동화', slot='shoes', layer=1, size=1024, margin=0.012, look=dict(gloss=0.5, lining='#cfcac4'),
    variants={
        'white': dict(name='흰색', swatch='#f4f1ec', tints=['#f6f3ee', '#d9d2c6', '#f8f6f2']),
        'navy': dict(name='남색 포인트', swatch='#33425f', tints=['#f6f3ee', '#33425f', '#f8f6f2']),
        'black': dict(name='검정', swatch='#2c2c31', tints=['#36363c', '#24242a', '#efece6']),
    })
MARKET = dict(
    summary='도톰한 고무 밑창의 흰 가죽 운동화',
    description='앞코와 뒤축을 덧대어 박은 낮은 가죽 운동화다. 끈 네 줄과 도톰한 혀, 앞코의 작은 숨구멍이 있다. 골지 양말과 함께 신는다.',
    tags=['운동화', '신발', '가죽'], collections=['campus'], covers=['shoes'],
    goes=['crew_socks'],
)


CENTER = 0.041                                   # 오른발 가운데의 x(왼발은 좌우를 뒤집는다)
ANKLE = -0.030                                   # 발목 가운데의 y
LACES = [0.0505 - k * 0.0100 for k in range(4)]  # 끈이 지나는 y, 앞코 쪽부터(맨 뒤 끈이 발목 둘레에 걸리지 않게)
EYE = 0.0158                                     # 발 가운데에서 끈 구멍까지
SPRING = 0.005                                   # 앞코가 들린 높이
BALL = 0.040                                     # 여기부터 앞코까지 들린다
SOLE = 0.020                                     # 밑창 벽의 높이


def lift(P, tip):
    """앞코 들림(toe spring). 발볼에서 앞코 끝까지 점점 들린다"""
    return SPRING * np.clip((P[:, 1] - BALL) / (tip - BALL), 0, 1) ** 2


def toe_box(P):
    """앞코를 도톰하게 한다. 발을 그대로 따라가면 앞코가 밑창에서 멀리 뒤로 눕는다.
    앞코 가운데에서 둘레까지의 자리를 바깥으로 밀어, 밑창 바로 위에서 서고 위에서 둥글게 넘어가게 한다"""
    c = np.array([CENTER, 0.040])
    v = P[:, :2] - c
    r = np.hypot(*v.T)
    low = P[:, 2] < 0.030
    th = np.arctan2(v[:, 1], v[:, 0])
    grid = np.linspace(-np.pi, np.pi, 73)
    R = np.array([r[low & (np.abs(np.angle(np.exp(1j * (th - g)))) < 0.16)].max(initial=0.03) for g in grid])
    R = np.interp(th, grid, R)
    k = np.clip(r / R, 0, 1)
    w = smooth(0.044, 0.066, P[:, 1])
    out = 1 - (1 - k) ** 1.45
    P = P.copy()
    P[:, :2] += v * ((out / np.maximum(k, 1e-6) - 1) * w * (k > 0.02))[:, None]
    return P


def collar(P, U, N, top):
    """발목 둘레를 낮은 운동화의 높이로 깎는다. 옆(복사뼈 아래)이 가장 낮고 뒤꿈치와 혀 쪽으로 둥글게 올라간다"""
    dx, dy = P[:, 0] - CENTER, P[:, 1] - ANKLE
    way = dy / np.maximum(np.hypot(dx, dy), 1e-6)
    rim = 0.0645 + 0.004 * way + 0.0150 * way ** 2
    w = np.clip(N + 1 - U[:, 1], 0, 1)  # 발목 칸만 깎고 발등으로 이어지는 한 칸에서 풀어 준다
    z0 = 0.035
    k = np.where(P[:, 2] > z0, (rim - z0) / (top - z0), 1.0)
    P = P.copy()
    P[:, 2] = np.where(P[:, 2] > z0, z0 + (P[:, 2] - z0) * (1 - w + w * k), P[:, 2])
    return P


def facing(q, C, n):
    """길(C, 한 자리에 n점)을 두른 면이 바깥을 보게 한다"""
    if (q.normals() * (q.P - np.repeat(C, n, 0))).sum() < 0:
        q.F = q.F[:, ::-1]
        q._edges = None
    return q


def lace(tree, y):
    """발등을 가로지르는 납작한 끈 하나. 가운데는 혀 위에 판판하게 눌려 붙고, 양 끝은 끈 구멍으로 들어간다"""
    t = np.linspace(-1, 1, 17)
    C = np.array([tree.cast((x, y, 0.3), (0, 0, -1.0)) for x in CENTER + t * EYE])
    # 발등의 가운데 능선을 그대로 따르면 끈이 뾰족하게 꺾인다. 둥근 활 모양으로 맞추고, 발등보다 낮은 곳이 없게 올린다
    ends = C[0] + (C[-1] - C[0]) * ((t + 1) / 2)[:, None]
    arch = ends[:, 2] + (C[8, 2] - ends[8, 2]) * (1 - np.abs(t) ** 2.3)
    arch += np.maximum(C[:, 2] - arch, 0).max() * (1 - np.abs(t) ** 6)
    C[:, 2] = arch
    _, N, _ = tree.near(C)
    N = unit(N)
    C = C + N * (0.0007 * (1 - np.abs(t) ** 6) - 0.0009 * np.abs(t) ** 12)[:, None]
    T = unit(np.gradient(C, axis=0))
    W = unit(np.cross(N, T))
    a = np.linspace(0, 2 * np.pi, 8, endpoint=False)
    flat = np.sign(np.sin(a)) * np.abs(np.sin(a)) ** 0.7
    G = C[:, None] + W[:, None] * (np.cos(a) * 0.0027)[None, :, None] + N[:, None] * (flat * 0.0008)[None, :, None]
    return facing(sheet(G, 0, True), C, len(a)), C[len(C) // 2]


def tongue(skin):
    """발목 둘레 위로 올라온 도톰한 혀. 발목 앞을 따라 서고 끝이 앞으로 조금 젖혀진다. 속이 찬 납작한 관이라 옆에서도 두께가 보인다"""
    a = np.linspace(0, 2 * np.pi, 18, endpoint=False)
    side = np.sign(np.cos(a)) * np.abs(np.cos(a)) ** 0.75
    depth = np.sign(np.sin(a)) * np.abs(np.sin(a)) ** 0.75
    rows, mid = [], []
    for z, wide, off, thick in ((0.064, 0.0130, 0.0045, 0.0036), (0.074, 0.0142, 0.0050, 0.0038), (0.082, 0.0148, 0.0056, 0.0040), (0.0885, 0.0145, 0.0066, 0.0042), (0.0930, 0.0130, 0.0076, 0.0040), (0.0955, 0.0105, 0.0082, 0.0030), (0.0965, 0.0070, 0.0084, 0.0006)):
        hit = np.array([skin.cast((CENTER + k * wide, 0.12, z), (0, -1.0, 0)) for k in side])
        n = skin.near(hit)[1] * (1, 1, 0)
        n = unit(n * 0.6 + np.array([0, 0.4, 0]))
        rows.append(hit + n * (off + depth * thick / 2)[:, None])
        mid.append(rows[-1].mean(0))
    return facing(sheet(rows, 0, True), np.array(mid), len(a))


def fill_out(P, R):
    """밑창 바로 위의 겉감을 밑창 둘레까지 채운다. 발의 허리에서 겉감이 안으로 꺼져 밑창 윗면이 넓게 드러나던 것을 메운다"""
    c, edge = R
    v = P[:, :2] - c
    r = np.hypot(*v.T)
    th = np.linspace(0, 2 * np.pi, len(edge) + 1)
    k = r / np.interp(np.arctan2(v[:, 1], v[:, 0]) % (2 * np.pi), th, np.append(edge, edge[0]))
    w = smooth(0.056, 0.026, P[:, 2]) * smooth(0.55, 0.80, k) * (1 - 0.6 * smooth(0.045, 0.070, P[:, 1]))  # 앞코는 덜 채워 둥글게 둔다
    P = P.copy()
    P[:, :2] += v * (np.maximum(0.985 - k, 0) * w / np.maximum(k, 1e-6))[:, None]
    return P


def around(sole, n):
    """밑창 벽의 둘레: (가운데, 방향마다 거리)"""
    W = sole.P[-3 * n:-2 * n, :2]
    c = (W.min(0) + W.max(0)) / 2
    v = W - c
    a = np.arctan2(v[:, 1], v[:, 0]) % (2 * np.pi)
    o = np.argsort(a)
    return c, np.interp(np.arange(n) * 2 * np.pi / n, a[o], np.hypot(*v.T)[o], period=2 * np.pi)


def build(fr):
    f = Foot(fr, ease=0.0048, shaft=0.0055, top=0.088, shaft_rows=1, toe=0.004, toe_h=0.008, wide=0.0, floor=0.012, crown=0.005)
    A, N, J, K, H = f.dim
    low = f.one.split()
    low.P = f.out(low.P, low.uvw)
    low.P = f.out(collar(low.P, low.uvw, N, 0.088), low.uvw)
    low.P = toe_box(low.P)
    sole = lambda **k: outsole(f, high=SOLE, heel=0.004, out=0.0022, toe_lift=0.0, n=72, P=low.P[low.P[:, 2] < SOLE + 0.012], snug=0.65, **k)
    low.P = fill_out(low.P, around(sole()[0], 72))
    low.P = low.smooth(2, 0.35, low.is_border().astype(float))
    low.P = f.out(low.P, low.uvw)
    tip = low.P[:, 1].max()
    skin = f.tree
    s, b = sole(upper=Tree(low.P, low.tris()))
    for q in (low, s, b):
        q.P[:, 2] += lift(q.P, tip)
    g = Garment('court_sneakers', fr.body)
    names = {0: 'upper', 1: 'shaft', 2: 'under', 3: 'cuff'}
    main = g.add(low, names)
    g.add(mirror(low), names, twin=main)
    for q, n, k in ((s, 'sole', dict(strip=True)), (b, 'bottom', dict(fine=0.4, grain=lambda u: u[:, 1]))):
        i = g.add(q, {0: n}, **k)
        g.add(mirror(q), {0: n}, twin=i)
    r = path_of(low, lambda u: u[:, 2] >= H - 1e-6)[0]
    i = g.fold(main, r, 'inside', thick=0.0045, deep=0.02)
    g.add(mirror(g.parts[i].low), {j: 'inside' for j in range(99)}, twin=i)
    q = tongue(skin)
    i = g.add(q, {0: 'tongue'}, strip=True)
    g.add(mirror(q), {0: 'tongue'}, twin=i)
    # 끈: 그림이 아니라 모양으로 단다. 발등 위에 납작하게 눌려 붙고 끝은 끈 구멍으로 들어간다
    tree = Tree(low.P, low.tris())
    for y in LACES:
        q, at = lace(tree, y)
        i = g.add(q, {0: 'lace'}, strip=True, rigid=at, fine=1.4)
        g.add(mirror(q), {0: 'lace'}, twin=i)
    g.build().weigh(times=2)
    g.dim, g.tip = f.dim, tip
    return g


def dress(g):
    d = Dress(g)
    P = d.P
    y, x, z = P[:, 1], np.abs(P[:, 0]) - CENTER, P[:, 2]
    up = d.zone('upper', 'shaft', 'under')
    # 매끈한 가죽: 알갱이는 작고 옅게(크고 진하면 오돌토돌한 천처럼 보였다)
    d.fill(up | d.zone('tongue'), paint.leather, 0, grain=0.0016, tone=0.02)
    d.height[up | d.zone('tongue')] *= 0.3
    d.fill(d.zone('inside'), paint.jersey, 1)
    d.fill(d.zone('sole', 'bottom'), paint.rubber, 2)
    d.fill(d.zone('lace'), paint.rib, 2, step=0.0013)
    top = up & (z > 0.026)
    # 끈 구멍 자리: 혀를 둘러싼 U자 조각. 앞은 둥글고 뒤는 발목 둘레까지 간다
    front = top & (y > -0.034)  # 그 뒤로는 뒤꿈치 쪽 옆면이라 두지 않는다
    big = np.where(front, d.level(np.where(top, box(x, y, 0, 0.0, 0.0225, 0.0575, 0.014), 9)), 9)
    hole = d.level(np.where(top, box(x, y, 0, -0.004, 0.0098, 0.0590, 0.007), 9))
    ring = np.maximum(big, -hole)
    # 앞코 조각: 끈 구멍 자리 바로 앞을 가로지르며 옆으로 내려온다
    toe = d.level(np.where(up, y - 0.0585 + 14 * x ** 2, 9))
    cap = top & (big > 0) & (y > 0)
    d.line(toe, cap, 0.0005, 0.0008, 0.30)
    d.stitch(toe + 0.0024, cap, step=0.0030, along=x)
    d.patch(np.where(top, ring, 9), 0.0009)
    round_ = np.arctan2(x, np.maximum(0.044 - y, 0) + 0.004) * 0.018 + np.where(y < 0.044, y, 0.044) * np.sign(x)  # 자리의 둘레를 따라간 길이
    d.stitch(np.where(top, big + 0.0019, 9), top, step=0.0030, along=round_)
    under = top & (hole < 0)  # 끈 아래로 보이는 혀
    d.height[under] -= 0.0008
    d.dark[under] *= 0.955
    # 뒤축에 덧댄 조각
    heel = d.level(np.where(up, y + 0.050 - 0.35 * np.maximum(z - 0.045, 0), 9))
    d.dye(d.inside(heel) * up, 1)
    d.line(heel, up, 0.0006, 0.0008, 0.30)
    d.stitch(heel + 0.0024, up, step=0.0030, along=z)
    # 끈 구멍: 끈이 들어가는 자리
    for yk in LACES:
        for side in (-1, 1):
            h = np.hypot(x - side * EYE, y - yk)
            m = top & (h < 0.0026)
            d.dark[m] *= 1 - 0.30 * smooth(0.0025, 0.0016, h[m])
            d.height[m] -= 0.0004 * smooth(0.0026, 0.0016, h[m])
    # 숨구멍: 앞코에 작고 옅게
    for i in range(3):
        for j in range(-2, 3) if i % 2 == 0 else (-1.5, -0.5, 0.5, 1.5):
            h = np.hypot(x - j * 0.0056, y - 0.0690 - i * 0.0046 + abs(j) * 0.0010)
            m = top & (h < 0.0014)
            k = smooth(0.0011, 0.0005, h[m])
            d.dark[m] *= 1 - 0.22 * k
            d.height[m] -= 0.0003 * k
    # 혀의 둘레를 따라 한 줄 박는다
    m = d.zone('tongue')
    a = 2 * np.pi * d.c.uvw[:, 1] / 18
    k = np.sign(np.cos(a)) * np.abs(np.cos(a)) ** 0.75
    q = np.maximum(np.abs(k) * 0.0145 - 0.0113, z - 0.0905)
    d.stitch(np.where(m & (np.sin(a) > 0), q, 9), m, step=0.0030, along=np.where(np.abs(k) * 0.0145 - 0.0113 > z - 0.0905, z, k * 0.0145))
    # 밑창의 홈과 박음질: 들린 앞코를 따라가도록 밑창 높이(zr)로 잰다
    m = d.zone('sole')
    zr = z - lift(P, g.tip)
    wall = m & (d.c.N[:, 2] < 0.5)
    d.line(np.where(m, zr - 0.0055, 9), wall, 0.0005, 0.0007, 0.20)
    d.line(np.where(m, zr - SOLE + 0.0050, 9), wall, 0.0004, 0.0007, 0.20)
    d.stitch(np.where(m, zr - SOLE + 0.0028, 9), wall, step=0.0034)
    # 흰 가죽이라 그늘(ORM의 R)이 너무 짙으면 보랏빛 얼룩이 된다
    d.save(g.folder, fold=0.35, floor=np.where(up | d.zone('sole', 'lace', 'tongue'), 0.82, 0.5))

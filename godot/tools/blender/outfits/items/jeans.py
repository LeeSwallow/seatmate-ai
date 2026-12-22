"""일자 청바지."""
import numpy as np

from engine import paint
from engine.garment import Garment
from engine.lower import Pants
from engine.make import settle
from engine.paint import smooth
from engine.sew import Dress, box
from engine.trims import disc, path_of

ITEM = dict(
    id='straight_jeans', name='일자 청바지', slot='bottom', layer=1, look=dict(sheen=0.05, gloss=0.15, lining='#8c93a3'),
    variants={
        'indigo': dict(name='진청', swatch='#3d5273', tints=['#4a6187', '#c9b08a', '#cfc7ba']),
        'light': dict(name='연청', swatch='#8fa9c4', tints=['#9cb6d0', '#d8c6a4', '#cfc7ba']),
        'black': dict(name='검정', swatch='#3a3a40', tints=['#47474e', '#5a5a60', '#a8a29a']),
        'cream': dict(name='크림', swatch='#e8dfcd', tints=['#efe7d6', '#cbbd9f', '#cfc7ba']),
    })
MARKET = dict(
    summary='허리부터 곧게 떨어지는 진청 일자 바지',
    description='앞의 J자 바느질, 뒷주머니, 허리띠 고리까지 박음질을 살린 청바지다. 줄무늬 티셔츠와 운동화를 함께 입는다.',
    tags=['청바지', '데님', '편한'], collections=['campus'], covers=['bottom'],
    goes=['stripe_tee', 'crew_socks', 'court_sneakers'],
)


def build(fr):
    b = fr.body
    # 허벅지에서 무릎까지 줄고, 무릎 아래는 곧게 떨어진다(밑단에 조금 여유를 더한다).
    # 무릎은 몸에 가장 가깝다. 여유가 많으면 앉았을 때 허벅지부터 발목까지 굵기가 같은 통으로 보였다
    p = Pants(fr, leg=lambda z, t: 0.012 - 0.0045 * np.exp(-((z - 0.47) / 0.09) ** 2) + 0.017 * max(0.0, 0.42 - z), leg_drop=0.085, hem_z=0.062, leg_rows=15)
    low = p.q.split()
    high = low.split()
    a, D, hr, C, H = p.dim
    rest = high.P.copy()
    rest[:, 2] = np.where(rest[:, 2] < 0.79, 0.79 - (0.79 - rest[:, 2]) * 1.045, rest[:, 2])
    hold = np.where(high.uvw[:, 2] >= H - 1, 1.0, 0) + np.where(high.uvw[:, 2] < 0.01, 0.5, 0)
    low, high = settle(low, [(b.closed_v, b.closed_f)], 'denim', rest=rest, high=high, hold=hold, frames=45, gravity=0.35)
    for q in (low, high):  # 두 다리가 서로 파고들지 않게 한다
        m = q.uvw[:, 2] < C
        s = np.sign(q.uvw[:, 0])
        q.P[m, 0] = s[m] * np.maximum(q.P[m, 0] * s[m], 0.002)
    g = Garment('straight_jeans', b)
    main = g.add(low, {0: 'leg', 1: 'band', 2: 'hem'}, high=high)
    g.fold(main, path_of(low, lambda u: u[:, 2] >= H - 1e-6)[0], 'inside', thick=0.003, deep=0.012)
    for s in (1, -1):
        g.fold(main, path_of(low, lambda u: (u[:, 2] <= 1e-6) & (u[:, 0] * s > 0))[0], 'inside', thick=0.003, deep=0.016)
    N = low.normals()
    i = np.argmin(np.linalg.norm(low.P - (0, 0.2, 0.960), axis=1) + 9 * (low.uvw[:, 1] < D))
    g.add(disc(low.P[i] + N[i] * 0.0003, N[i], 0.0085, 0.003), {0: 'button'}, rigid=low.P[i], grain=lambda u: u[:, 1], fine=1.3)
    # 허리띠 고리
    ring = path_of(low, lambda u: u[:, 2] >= H - 1e-6)[0]
    from engine.quads import sheet
    from engine.trims import unit
    for x in (0.062, -0.062):
        k = ring[np.argmin(np.linalg.norm(low.P[ring] - (x, 0.12, 0.975), axis=1))]
        n, at = N[k], low.P[k]
        side = unit(np.cross((0, 0, 1.0), n)) * 0.0045
        rows = [at + (0, 0, z) + n * o for z, o in ((0.001, 0.0006), (0.0, 0.0032), (-0.016, 0.0040), (-0.033, 0.0034), (-0.036, 0.0004))]
        q = sheet([[r - side, r + side] for r in rows], 0)
        if (q.normals() @ n).sum() < 0:
            q.F = q.F[:, ::-1]
            q._edges = None
        g.add(q, {0: 'loop'}, rigid=at, strip=True)
    # 무릎은 무게를 덜 고른다. 다 고르면 앉았을 때 무릎이 둥근 통처럼 크게 휘었다
    knee = b.joint['RightLowerLeg'][2]
    g.build().weigh(times=10, sharp=(3, lambda P: np.exp(-((P[:, 2] - knee) / 0.075) ** 2) * (P[:, 2] < 0.75)))
    g.dim = p.dim
    return g


def creases(d, leg):
    """입던 청바지에 잡힌 접힘. 무릎 뒤와 옆, 골반 앞에 옅게 둔다.
    앉으면 이 자리가 실제로 접히므로, 다리가 매끈한 관처럼 보이지 않는다"""
    for s in (1, -1):
        p = lambda x, y, z: (s * x, y, z)
        for a, b, c, deep, wide in (
            # 무릎 바깥쪽: 오금에서 앞으로 퍼지다가 옆선 언저리에서 사라진다
            (p(0.104, -0.070, 0.496), p(0.134, -0.030, 0.502), p(0.140, 0.006, 0.512), 0.0016, 0.0095),
            (p(0.104, -0.072, 0.462), p(0.136, -0.030, 0.460), p(0.142, 0.008, 0.460), 0.0018, 0.0100),
            (p(0.104, -0.070, 0.428), p(0.132, -0.030, 0.420), p(0.138, 0.006, 0.408), 0.0016, 0.0095),
            # 오금을 가로지르는 주름
            (p(0.036, -0.075, 0.475), p(0.078, -0.105, 0.468), p(0.120, -0.075, 0.478), 0.0024, 0.0080),
            (p(0.036, -0.075, 0.446), p(0.078, -0.105, 0.440), p(0.120, -0.075, 0.444), 0.0022, 0.0080),
            # 골반 앞: 가랑이에서 바깥으로
            (p(0.024, 0.090, 0.822), p(0.075, 0.115, 0.838), p(0.128, 0.070, 0.862), 0.0016, 0.0080),
            (p(0.028, 0.090, 0.796), p(0.078, 0.110, 0.802), p(0.130, 0.065, 0.818), 0.0014, 0.0085),
        ):
            near = [snap(d, x, leg) for x in (a, b, c)]
            d.crease(near, deep, wide, m=leg)


def snap(d, p, m):
    """옷 겉면에서 p와 가장 가까운 자리"""
    k = np.flatnonzero(m)[::7]
    return d.P[k[np.argmin(((d.P[k] - p) ** 2).sum(1))]]


def dress(g):
    d = Dress(g)
    a, D, hr, C, H = g.dim
    U, P = d.U, d.P
    d.fill(d.zone('leg', 'band', 'hem', 'inside', 'loop'), paint.twill, 0)
    # 물 빠짐: 허벅지 앞과 엉덩이, 무릎, 솔기의 도드라진 곳
    leg = d.zone('leg')
    front = np.clip(d.c.N[:, 1], 0, 1)
    # 무릎의 물 빠짐은 옅게 둔다. 진하면 앉았을 때 무릎 위에 동그란 얼룩이 되어 무릎이 더 둥글어 보였다
    fade = 0.16 * front * np.exp(-((P[:, 2] - 0.63) / 0.15) ** 2) + 0.04 * front * np.exp(-((P[:, 2] - 0.45) / 0.07) ** 2) + 0.10 * np.clip(-d.c.N[:, 1], 0, 1) * np.exp(-((P[:, 2] - 0.84) / 0.08) ** 2)
    d.color[leg] = np.clip(d.color[leg] * (0.90 + fade[leg] * 1.6)[:, None], 0, 1.25)
    d.seam(d.zone('leg', 'band'), 0.0007, 0.0009, 0.30)
    puff = np.exp(-((d.e - 0.004) / 0.003) ** 2) * leg * (paint.noise(P, 0.007, 3) - 0.5)
    d.color += (puff * 0.25)[:, None]
    # 밑단: 아래 가장자리에서만 잰 거리로 한 줄을 곧게 박는다. 모든 가장자리에서 재면 옆선을 따라 올라가는 줄이 생겼다
    hem, along = g.rim_distance(lambda U: U[:, 2] < 0.05)
    d.stitch(hem - 0.013, leg, slot=1, along=along, step=0.0046)
    d.line(hem - 0.0165, leg, 0.0003, 0.0012, 0.18)  # 접어 박은 단이 만드는 얕은 턱
    # 옆선의 두 줄은 밑단의 박음질에서 멈춘다
    for k in (0.0035, 0.0095):
        d.hem(k, leg & (hem > 0.0160) & (U[:, 2] > 0.2), slot=1, step=0.0046)
    d.hem(0.0045, d.zone('band'), slot=1)
    # 앞주머니의 휜 입구
    for s in (1, -1):
        u, v, on = g.decal((s * 0.088, 0.2, 0.905), 'leg')
        q = np.where(on, np.hypot(u - s * 0.050 * np.sign(1), v - 0.052) - 0.058, 9)
    # 여밈의 J자 바느질
    x = P[:, 0]
    fly = leg & (P[:, 1] > 0) & (U[:, 2] > C)
    q = np.where(fly, np.abs(x - 0.0) * 0 + (np.where(P[:, 2] > 0.875, x - 0.022, np.hypot(np.maximum(x, 0), (0.875 - P[:, 2])) - 0.022)), 9)
    d.stitch(q, fly & (x > 0) & (P[:, 2] > 0.853), slot=1)
    for s in (1, -1):
        px = s * x
        q = np.hypot(np.maximum(0.128 - px, 0) / 0.062, np.maximum(0.950 - P[:, 2], 0) / 0.062)
        q = (q - 1) * 0.062
        m = fly & (px > 0.03)
        d.line(q, m, 0.0009, 0.0011, 0.42)
        d.stitch(q + 0.0035, m, slot=1)
        d.stitch(q + 0.0090, m, slot=1)
    # 뒷주머니
    for s in (1, -1):
        u, v, on = g.decal((s * 0.060, -0.2, 0.880), 'leg')
        w = 0.040 - 0.10 * np.clip(-v, 0, 0.05)
        q = np.where(on & (P[:, 1] < 0), np.maximum(np.abs(u) - w, np.maximum(v - 0.046, -v - 0.046 + np.abs(u) * 0.35)), 1)
        d.patch(q, 0.0012)
        for k in (0.0028, 0.0078):
            d.stitch(q + k, q < 0, S=np.stack([u, v], 1), slot=1)
    creases(d, leg)
    m = d.zone('button')
    d.color[m], d.rough[m], d.metal[m] = 0.92, 0.4, 1
    d.dye(m, 2)
    r = np.hypot(d.c.uvw[:, 0], d.c.uvw[:, 1])
    d.line(np.where(m, r - 0.7, 9) * 0.0085, m, 0.0005, 0.0008, 0.3)
    m = d.zone('loop')
    d.hem(0.0022, m, slot=1)
    d.save(g.folder, floor=0.14)  # 짙은 데님도 골이 새까맣게 죽지 않게 한다

"""캠퍼스 야구 점퍼: 모직 몸통, 가죽 소매, 줄무늬 고무단, 가슴의 펠트 글자."""
import numpy as np

from engine import paint
from engine.body import inflate
from engine.garment import Garment
from engine.paint import smooth
from engine.sew import Dress, box
from engine.sim import drape
from engine.top import Top
from engine.trims import band, disc, path_of

ITEM = dict(
    id='varsity_jacket', name='야구 점퍼', slot='outer', layer=3, look=dict(sheen=0.25, gloss=0.55, lining='#8f8783'),
    variants={
        'navy': dict(name='남색', swatch='#2b3a5c', tints=['#2b3a5c', '#efe9dc', '#f4f0e4']),
        'green': dict(name='숲색', swatch='#2f4f40', tints=['#2f4f40', '#ece4d2', '#f3ead4']),
        'burgundy': dict(name='포도주색', swatch='#6d2c36', tints=['#6d2c36', '#e9e4dc', '#f2ead9']),
    })
SPEC = dict(
    ease=0.03, sleeve=lambda x: 0.026, hem_rows=2, cuff_rows=2, hem_z=0.845, hem_h=0.045,
    armhole_z=1.15, shoulder_x=0.112, sag=0.008, cuff_x=0.55, cuff_r=0.0065, drop=0.02, rise=0.1, shoulder_ease=0.016,
    front=[(0.8, 0.036), (1.1, 0.036), (1.2, 0.040), (1.28, 0.046)],
    neck=dict(front=30, side=47, back=53, shape='u', top_z=1.252),
)


def build(fr):
    b = fr.body
    top = Top(fr, **SPEC)
    low = top.q.split()
    q = low.split()
    a, D, R, n, h, c, H, L = top.dim
    U = np.abs(q.uvw)
    rest = q.P.copy()
    arm = np.clip(np.abs(rest[:, 0]) - 0.112, 0, None)
    rest[:, 0] += np.sign(rest[:, 0]) * arm * 0.12
    rest[:, 2] = np.where(U[:, 0] <= a, 0.845 + (rest[:, 2] - 0.845) * 1.05, rest[:, 2])
    shrink = np.where(U[:, 2] <= h, 0.12, 0) + np.where(U[:, 0] >= a + L - c, 0.05, 0)
    rim = q.is_border()
    hold = np.where(rim & (U[:, 2] > h) & (U[:, 0] < 1), 0.6, 0.0) + np.where(rim & (U[:, 0] > a + L - 1), 1.0, 0) + np.where(rim & (U[:, 2] == H), 0.8, 0)
    inner = inflate(b.closed_v, b.closed_f, np.where(np.abs(b.closed_v[:, 0]) < 0.5, 0.009, 0))
    q = drape(q, [(inner, b.closed_f)], 'leather', rest=rest, shrink=shrink, hold=np.clip(hold, 0, 1), frames=60)
    low.P = q.P[:len(low.P)]

    g = Garment('varsity_jacket', b)
    grain = lambda u: np.where(np.abs(u[:, 0]) > a, -np.abs(u[:, 0]), u[:, 2])
    main = g.add(low, {0: 'body', 1: 'sleeve', 2: 'hem', 3: 'cuff'}, high=q, grain=grain)
    cuffs = [path_of(low, lambda u, s=s: u[:, 0] * s >= a + L - 1e-6)[0] for s in (1, -1)]
    for p in cuffs:
        g.fold(main, p, 'cuff_in', thick=0.004, deep=0.02)
    neck, _ = path_of(low, lambda u: u[:, 2] >= H - 1e-6)
    front = [path_of(low, lambda u, s=s: (np.abs(u[:, 0]) < 1e-6) & (u[:, 1] == D) & (np.sign(top_side(low, u)) == s))[0] for s in (1, -1)]
    hem, _ = path_of(low, lambda u: u[:, 2] <= 1e-6)
    for p in front:
        g.fold(main, p, 'edge_in', thick=0.004, deep=0.022, close=False)
    g.fold(main, hem, 'hem_in', thick=0.004, deep=0.014, close=False)
    collar = band(low, neck, False, [(0, 0), (0.010, 0.0035), (0.021, 0.0045), (0.029, 0.0035), (0.0315, 0.0), (0.028, -0.0035), (0.014, -0.0035), (-0.004, -0.004)],
                  lean=0.72, taper=lambda t: 0.30 + 0.70 * smooth(0, 0.16, min(t, 1 - t)))
    g.add(collar, {0: 'collar'}, strip=True)
    # 똑딱단추 여섯 쌍
    N = low.normals()
    for p, s in zip(front, (1, -1)):
        P = low.P[p]
        order = np.argsort(P[:, 2])
        z = np.linspace(P[:, 2].min() + 0.02, P[:, 2].max() - 0.012, 7)
        for v in z:
            i = order[np.argmin(np.abs(P[order, 2] - v))]
            at, nn = P[i], N[p[i]]
            side = np.cross(nn, (0, 0, 1))
            side /= np.linalg.norm(side)
            side *= np.sign(side[0]) * np.sign(at[0])
            at = top.tree_of(low).near((at + side * 0.0105)[None])[0][0]
            g.add(disc(at + nn * 0.0003, nn, 0.0052, 0.0026), {0: 'snap'}, rigid=at, fine=1.2, grain=lambda u: u[:, 1])
    g.build().weigh(times=8)
    g.dim, g.top = top.dim, top
    return g


def top_side(q, u):
    return np.sign(q.P[:, 0])


def dress(g):
    d = Dress(g)
    a, D, R, n, h, cu, H, L = g.dim
    S, U = d.S, d.U
    d.fill(d.zone('body', 'edge_in'), paint.wool, 0)
    d.fill(d.zone('sleeve'), paint.leather, 1)
    ribs = d.zone('hem', 'hem_in', 'cuff', 'cuff_in', 'collar')
    d.fill(ribs, paint.rib, 0)
    # 고무단의 두 줄
    k = np.full(len(U), 9.0)
    m = d.zone('hem'); k[m] = U[m, 2] / h
    m = d.zone('cuff'); k[m] = (U[m, 0] - (a + L - cu)) / cu
    m = d.zone('collar'); k[m] = U[m, 0] / 3.2
    d.dye((np.abs(k - 0.33) < 0.095) | (np.abs(k - 0.67) < 0.095), 2)
    # 단추
    m = d.zone('snap')
    d.color[m], d.rough[m] = 0.97, 0.35
    d.dye(m, 2)
    d.line(np.where(m, np.hypot(d.c.uvw[:, 0], d.c.uvw[:, 1]) - 0.62, 9) * 0.0052, m, 0.0005, 0.0007, 0.3)
    # 바느질
    d.seam(d.zone('body', 'sleeve'))
    d.stitch(d.e - 0.0050, d.zone('sleeve'))
    d.stitch(d.e - 0.0165, d.zone('body') & (U[:, 0] < 2.2) & (d.P[:, 1] > 0) & (U[:, 2] > h + 0.2) & (U[:, 2] < H - 1))
    # 사선 주머니
    for s in (1, -1):
        u, v, on = g.decal((s * 0.078, 0.2, 0.957), 'body', 0.42 * s)
        q = np.where(on, box(u, v, 0, 0, 0.0085, 0.047, 0.002), 1)
        d.fill(q < 0, paint.leather, 1, S=np.stack([u, v], 1))
        d.patch(q, 0.0014)
        d.stitch(q + 0.0024, q < 0, S=np.stack([u, v], 1))
    # 가슴의 글자: 펠트 위에 몽글한 실로 짠 H
    u, v, on = g.decal((-0.079, 0.2, 1.108), 'body', -0.05)
    q = np.minimum.reduce([box(u, v, x, y, w, t) for x, y, w, t in (
        (-0.0125, 0, 0.0052, 0.0235), (0.0125, 0, 0.0052, 0.0235), (0, 0, 0.013, 0.0048),
        (-0.0125, 0.0205, 0.0092, 0.0032), (0.0125, 0.0205, 0.0092, 0.0032), (-0.0125, -0.0205, 0.0092, 0.0032), (0.0125, -0.0205, 0.0092, 0.0032))])
    q = np.where(on, q, 1)
    d.fill(q < 0.0036, paint.wool, 1)
    d.patch(q - 0.0036, 0.0010)
    d.fill(q < 0, paint.fleece, 2, S=S * 1.5, lift=0.0014)
    d.line(q, q >= 0, 0.0002, 0.0007, 0.3)
    d.save(g.folder)

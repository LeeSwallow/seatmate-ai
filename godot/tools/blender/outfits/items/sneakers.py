"""흰 가죽 운동화."""
import numpy as np

from engine import paint
from engine.foot import Foot, outsole
from engine.garment import Garment, mirror
from engine.paint import smooth
from engine.quads import sheet
from engine.sew import Dress
from engine.trims import path_of, unit

ITEM = dict(
    id='court_sneakers', name='가죽 운동화', slot='shoes', layer=1, size=1024, margin=0.012, look=dict(gloss=0.5, lining='#cfcac4'),
    variants={
        'white': dict(name='흰색', swatch='#f4f1ec', tints=['#f6f3ee', '#d9d2c6', '#f8f6f2']),
        'navy': dict(name='남색 포인트', swatch='#33425f', tints=['#f6f3ee', '#33425f', '#f8f6f2']),
        'black': dict(name='검정', swatch='#2c2c31', tints=['#36363c', '#24242a', '#efece6']),
    })


def build(fr):
    f = Foot(fr, ease=0.0052, shaft=0.0065, top=0.098, shaft_rows=1, toe=0.007, toe_h=0.012, wide=0.001, floor=0.012)
    low = f.one.split()
    low.P = f.out(low.P, low.uvw)
    g = Garment('court_sneakers', fr.body)
    names = {0: 'upper', 1: 'shaft', 2: 'under', 3: 'cuff'}
    parts = [(low, names, {})]
    H = f.dim[4]
    main = g.add(low, names)
    g.add(mirror(low), names, twin=main)
    s, b = outsole(f, high=0.023, heel=0.004, out=0.0015)
    for q, n, k in ((s, 'sole', dict(strip=True)), (b, 'bottom', dict(fine=0.4, grain=lambda u: u[:, 1]))):
        i = g.add(q, {0: n}, **k)
        g.add(mirror(q), {0: n}, twin=i)
    # 신발끈: 발등을 가로지르는 납작한 끈 다섯 줄
    t = f.tree
    from engine.body import Tree
    surf = Tree(low.P, low.tris())
    for k in range(5):
        y, w = 0.040 - k * 0.0125, 0.0125 + 0.0005 * k
        rows = []
        cx = 0.041 - 0.0005 * k
        for off, up in ((-0.0028, 0.0004), (-0.0022, 0.0020), (0.0022, 0.0020), (0.0028, 0.0004)):
            row = []
            for x in np.linspace(-1, 1, 7):
                p = surf.cast((cx + x * w, y + off, 0.12), (0, 0.25, -1.0))
                if p is None:
                    p = np.array([cx + x * w, y + off, 0.06])
                n = surf.near(p[None])[1][0]
                row.append(p + n * up * (1 if abs(x) < 0.99 else 0.0))
            rows.append(row)
        q = sheet(rows, 0)
        if q.normals()[:, 2].sum() < 0:
            q.F = q.F[:, ::-1]
            q._edges = None
        i = g.add(q, {0: 'lace'}, strip=True)
        g.add(mirror(q), {0: 'lace'}, twin=i)
    r = path_of(low, lambda u: u[:, 2] >= H - 1e-6)[0]
    i = g.fold(main, r, 'inside', thick=0.0045, deep=0.02)
    g.add(mirror(g.parts[i].low), {j: 'inside' for j in range(99)}, twin=i)
    g.build().weigh(times=2)
    g.dim = f.dim
    return g


def dress(g):
    d = Dress(g)
    P = d.P
    y, x, z = P[:, 1], np.abs(P[:, 0]) - 0.041, P[:, 2]
    up = d.zone('upper', 'shaft', 'under')
    d.fill(up, paint.leather, 0)
    d.fill(d.zone('inside'), paint.jersey, 1)
    d.fill(d.zone('sole', 'bottom'), paint.rubber, 2)
    d.fill(d.zone('lace'), paint.jersey, 2)
    # 조각을 이어 붙인 자리: 앞코, 끈 구멍 자리, 뒤축
    toe = np.where(up, y - 0.052 + 0.9 * x ** 2 * 20, 9)
    d.line(toe, up & (z > 0.02), 0.0006, 0.0008, 0.35)
    d.stitch(toe + 0.0025, up, step=0.0028)
    eye = np.where(up, np.maximum(np.abs(np.abs(x) - 0.016) - 0.0065, np.maximum(y - 0.050, -0.030 - y)), 9)
    d.patch(np.where(z > 0.03, eye, 9), 0.0009)
    tongue = up & (np.abs(x) < 0.0095) & (y < 0.048) & (y > -0.05) & (z > 0.035)
    d.height[tongue] -= 0.0012
    d.dark[tongue] *= 0.93
    heel = np.where(up, y + 0.052 - 0.25 * np.maximum(z - 0.05, 0), 9)
    d.dye(up & (heel < 0), 1)
    d.line(heel, up, 0.0006, 0.0008, 0.35)
    d.stitch(heel - 0.0025, up, step=0.0028)
    # 숨구멍
    for i in range(3):
        for j in (-1, 0, 1):
            h = np.hypot(x - j * 0.009, (y - 0.066 - i * 0.007 + abs(j) * 0.002))
            m = up & (h < 0.0012) & (z > 0.02)
            d.dark[m] *= 0.55
            d.height[m] -= 0.0006
    m = d.zone('sole')
    d.line(np.where(m, z - 0.0165, 9), m, 0.0005, 0.0007, 0.28)
    d.stitch(np.where(m, z - 0.0195, 9), m, step=0.0034)
    d.save(g.folder)

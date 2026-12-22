"""골지 양말."""
import numpy as np

from engine import paint
from engine.foot import Foot
from engine.garment import Garment, mirror
from engine.sew import Dress

ITEM = dict(
    id='crew_socks', name='골지 양말', slot='socks', layer=0, size=512, margin=0.012, look=dict(lining='#d8d2ca'), outline=True,
    variants={
        'white': dict(name='흰색', swatch='#f5f2ec', tints=['#f5f2ec', '#f5f2ec']),
        'grey': dict(name='회색 줄', swatch='#b9b8b8', tints=['#efece6', '#7c8596']),
        'navy': dict(name='남색', swatch='#33425f', tints=['#33425f', '#e9e4d8']),
    })


def build(fr):
    f = Foot(fr, top=0.205, shaft_rows=4, cuff_rows=2, cuff_h=0.035, ease=0.0014, shaft=0.0018)
    low = f.one.split()
    low.P = f.out(low.P, low.uvw)
    g = Garment('crew_socks', fr.body)
    names = {0: 'foot', 1: 'shaft', 2: 'under', 3: 'cuff'}
    i = g.add(low, names)
    g.add(mirror(low), names, twin=i)
    g.build().weigh(times=2)
    g.dim = f.dim
    return g


def dress(g):
    d = Dress(g)
    A, N, J, K, H = g.dim
    d.fill(d.zone('foot', 'under'), paint.jersey, 0)
    m = d.zone('shaft', 'cuff')
    # 골은 다리를 따라 선다: 둘레의 각도로 센다
    c = np.array([0.040, -0.034])
    t = np.arctan2(d.P[:, 1] - c[1], np.abs(d.P[:, 0]) - c[0])
    r = np.abs(np.sin(t * 30))
    d.height += m * r * 0.0006
    d.color *= (1 - 0.16 * m * (1 - r))[:, None]
    k = d.P[:, 2]
    d.dye(d.zone('cuff') & (((k > 0.180) & (k < 0.187)) | ((k > 0.192) & (k < 0.199))), 1)
    d.save(g.folder)

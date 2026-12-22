"""줄무늬 티셔츠. 다른 옷 속에 받쳐 입기 좋게 몸에 조금 여유 있게 붙는다."""
import numpy as np

from engine import paint
from engine.garment import Garment
from engine.make import bulk, settle
from engine.sew import Dress
from engine.top import Top
from engine.trims import band, path_of

ITEM = dict(
    id='stripe_tee', name='줄무늬 티셔츠', slot='top', layer=2, size=1024, look=dict(sheen=0.05, lining='#cfc6c0'),
    variants={
        'navy': dict(name='남색 줄무늬', swatch='#33425f', tints=['#f3efe6', '#33425f', '#f3efe6']),
        'red': dict(name='벽돌색 줄무늬', swatch='#a2473f', tints=['#f5efe4', '#a2473f', '#f5efe4']),
        'white': dict(name='민무늬 흰색', swatch='#f4f1ea', tints=['#f4f1ea', '#f4f1ea', '#f4f1ea']),
        'black': dict(name='민무늬 먹색', swatch='#38383d', tints=['#38383d', '#38383d', '#38383d']),
    })


def build(fr):
    b = fr.body
    top = Top(fr, ease=0.013, sleeve=lambda x: 0.012 + 0.006 * (x - .1) / .2, cuff_x=0.235, sleeve_rows=5, hem_z=0.90, rows=8, neck=dict(front=30, side=47, back=54, shape='u'))
    low = top.q.split()
    high = low.split()
    rest = high.P.copy()
    rest[:, 2] = 0.90 + (rest[:, 2] - 0.90) * 1.03
    low, high = settle(low, [bulk(b, (0.5, 0.965, 0.011))], 'tee', rest=rest, high=high, frames=40)
    a, D, R, n, h, c, H, L = top.dim
    g = Garment('stripe_tee', b)
    main = g.add(low, {0: 'body', 1: 'sleeve'}, high=high, grain=lambda u: np.where(np.abs(u[:, 0]) > a, -np.abs(u[:, 0]), u[:, 2]))
    neck, _ = path_of(low, lambda u: u[:, 2] >= H - 1e-6)
    g.add(band(low, neck, True, [(-0.002, 0.0006), (0.004, 0.0014), (0.0105, 0.0012), (0.0125, 0.0), (0.011, -0.0016), (-0.002, -0.002)], lean=0.45), {0: 'collar'}, strip=True)
    for want in (lambda u: u[:, 0] >= a + L - 1e-6, lambda u: u[:, 0] <= -a - L + 1e-6, lambda u: u[:, 2] <= 1e-6):
        g.fold(main, path_of(low, want)[0], 'inside', thick=0.0016, deep=0.012)
    g.build().weigh(times=6)
    g.dim = top.dim
    return g


def dress(g):
    d = Dress(g)
    a, D, R, n, h, c, H, L = g.dim
    U = d.U
    d.fill(d.zone('body', 'sleeve', 'inside'), paint.jersey, 0)
    d.fill(d.zone('collar'), paint.rib, 0, step=0.0026)
    # 줄무늬: 몸통은 높이, 소매는 팔 길이를 따라 고르게 센다
    m = d.zone('body')
    d.dye(m & (((d.P[:, 2] - 0.905) % 0.030) < 0.0098) & (d.P[:, 2] < 1.19), 1)
    m = d.zone('sleeve')
    d.dye(m & (((np.abs(d.P[:, 0]) - 0.098) % 0.030) < 0.0098) & (np.abs(d.P[:, 0]) > 0.125), 1)
    d.dye(d.zone('collar'), 1)
    d.seam(d.zone('body', 'sleeve'), 0.0004, 0.0007, 0.22)
    d.stitch(d.e - 0.0125, d.zone('body') & (U[:, 2] < 1), step=0.003)
    d.stitch(d.e - 0.0125, d.zone('sleeve') & (U[:, 0] > a + L - 1), step=0.003)
    d.save(g.folder)

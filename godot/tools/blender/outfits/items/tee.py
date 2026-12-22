"""줄무늬 티셔츠. 다른 옷 속에 받쳐 입기 좋게 몸에 조금 여유 있게 붙는다."""
import numpy as np

from engine import paint
from engine.garment import Garment
from engine.make import bulk, settle
from engine.sew import Dress
from engine.top import Top
from engine.trims import band, path_of, round_rim

ITEM = dict(
    id='stripe_tee', name='줄무늬 티셔츠', slot='top', layer=2, look=dict(sheen=0.05, gloss=0.1, lining='#cfc6c0'),
    variants={
        'navy': dict(name='남색 줄무늬', swatch='#33425f', tints=['#f3efe6', '#33425f', '#f3efe6']),
        'red': dict(name='벽돌색 줄무늬', swatch='#a2473f', tints=['#f5efe4', '#a2473f', '#f5efe4']),
        'white': dict(name='민무늬 흰색', swatch='#f4f1ea', tints=['#f4f1ea', '#f4f1ea', '#f4f1ea']),
        'black': dict(name='민무늬 먹색', swatch='#38383d', tints=['#38383d', '#38383d', '#38383d']),
    })
MARKET = dict(
    summary='몸에 살짝 여유 있는 가로 줄무늬 반팔',
    description='골지 목둘레와 접어 박은 밑단의 반팔 티셔츠다. 일자 청바지와 흰 운동화를 함께 입는다. 색은 넷 가운데 고른다.',
    tags=['티셔츠', '줄무늬', '편한', '반팔'], collections=['rest'], covers=['top'],
    goes=['straight_jeans', 'crew_socks', 'court_sneakers'],
)


def shape(fr):
    """몸에 얹은 티셔츠의 면. 겉옷(varsity.py)도 이 위에 얹어 짓는다"""
    b = fr.body
    top = Top(fr, ease=0.013, sleeve=lambda x: 0.012 + 0.006 * (x - .1) / .2, cuff_x=0.235, sleeve_rows=5, hem_z=0.90, rows=8, neck=dict(front=30, side=47, back=54, shape='u'))
    low = top.q.split()
    high = low.split()
    rest = high.P.copy()
    rest[:, 2] = 0.90 + (rest[:, 2] - 0.90) * 1.03
    low, high = settle(low, [bulk(b, (0.5, 0.965, 0.011))], 'tee', rest=rest, high=high, frames=40)
    return top, low, high


def build(fr):
    b = fr.body
    top, low, high = shape(fr)
    a, D, R, n, h, c, H, L = top.dim
    # 목둘레는 가까이 볼 때 가장 먼저 눈에 띈다. 천 계산이 남긴 들쭉날쭉함을 다듬고 목 단은 두 배로 잘게 두른다
    collar = lambda u: u[:, 2] >= H - 1e-6
    round_rim(low, path_of(low, collar)[0], 6)
    round_rim(high, path_of(high, collar)[0], 24)
    g = Garment('stripe_tee', b)
    main = g.add(low, {0: 'body', 1: 'sleeve'}, high=high, grain=lambda u: np.where(np.abs(u[:, 0]) > a, -np.abs(u[:, 0]), u[:, 2]))
    neck, _ = path_of(low, collar)
    g.add(band(low, neck, True, [(-0.002, 0.0006), (0.004, 0.0014), (0.0105, 0.0012), (0.0125, 0.0), (0.011, -0.0016), (-0.002, -0.002)], lean=0.45, fine=2), {0: 'collar'}, strip=True)
    for want in (lambda u: u[:, 0] >= a + L - 1e-6, lambda u: u[:, 0] <= -a - L + 1e-6, lambda u: u[:, 2] <= 1e-6):
        g.fold(main, path_of(low, want)[0], 'inside', thick=0.0016, deep=0.012)
    g.build().weigh(times=6)
    g.dim = top.dim
    return g


def dress(g):
    d = Dress(g)
    a, D, R, n, h, c, H, L = g.dim
    U = d.U
    # 밝은 천이라 실의 얼룩은 아주 옅게 둔다(진하면 때처럼 보인다)
    d.fill(d.zone('body', 'sleeve', 'inside'), paint.jersey, 0, mottle=0.008)
    d.fill(d.zone('collar'), paint.rib, 0, step=0.0026)
    # 줄무늬: 몸통은 높이, 소매는 팔 길이를 따라 고르게 센다
    # 줄의 가장자리는 한 점 안에서 걸친 만큼 섞는다. 참거짓으로 칠하면 완만하게 기운 줄에 계단이 보였다
    line = lambda x: np.abs((x % 0.030) - 0.0049) - 0.0049
    d.dye(d.inside(line(d.P[:, 2] - 0.905)) * (d.zone('body') & (d.P[:, 2] < 1.19)), 1)
    x = np.abs(d.P[:, 0])
    d.dye(d.inside(line(x - 0.098)) * (d.zone('sleeve') & (x > 0.125)), 1)
    d.dye(d.zone('collar'), 1)
    d.seam(d.zone('body', 'sleeve'), 0.0004, 0.0007, 0.22)
    d.hem(0.0125, d.zone('body') & (U[:, 2] < 1), step=0.003)
    d.hem(0.0125, d.zone('sleeve') & (U[:, 0] > a + L - 1), step=0.003)
    # 주름 골의 그림자는 옅게 하고 몸판과 소매는 0.86 아래로 어두워지지 않게 한다.
    # 그림자의 색(cloth.gdshader의 shade_hue)이 보랏빛이라 흰 천에서는 얼룩처럼 보였다
    d.save(g.folder, fold=0.3, ridge=0.0, floor=np.where(d.zone('body', 'sleeve'), 0.86, 0.55))

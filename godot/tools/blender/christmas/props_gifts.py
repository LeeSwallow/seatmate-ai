"""선물 상자, 양말, 나무 화분. 그림 한 벌(xmas_gifts)을 함께 쓴다."""
from math import cos, pi, radians, sin


from looks import (BARK, BASKET, FELT_CREAM, FELT_GOLD, KNIT_CREAM, KNIT_GREEN, KNIT_RED, PAPER, RIBBON_CREAM, RIBBON_GOLD, RIBBON_GREEN, RIBBON_RED,
                   SOIL, TWINE, WRAP_KRAFT, WRAP_PLAID, WRAP_STARS, WRAP_STRIPES)
from shapes import Prop, cushion, star, strip


def bow(p, look, at, size, width, turn=0.0, tails=True, dens=1.0):
    """고리 네 개와 꼬리 두 개. at은 매듭의 자리(물건 위), size는 큰 고리의 길이"""
    x, y, z = at
    loop = [(0, 0.02, 0), (0.42, 0.40, 0), (0.86, 0.58, 0), (1.06, 0.40, 0), (0.88, 0.14, 0), (0.45, 0.02, 0), (0.02, 0.0, 0)]
    for scale, spin, up in ((1.0, 0.0, 0.0), (0.78, 0.95, 0.10)):
        path = [(a * size * scale, b * size * scale, 0) for a, b, _ in loop]
        spots = [(x, y + up * size, z, 0, turn + spin + half, 0) for half in (0, pi)]
        p.add(strip(path, width, thick=0.0011, cup=width * 0.07, low=9, narrow=lambda t: 0.55 + 0.45 * min(1.0, sin(t * pi) * 1.6)), look, spots, dens=dens)
    if tails:
        path = [(0, 0.05, 0), (0.5, 0.10, 0.10), (1.0, 0.0, 0.28), (1.45, 0.02, 0.36)]
        p.add(strip([(a * size, b * size, c * size) for a, b, c in path], width * 0.92, thick=0.0010, low=5, axis=(-0.2, 0, 1)), look, [(x, y, z, 0, turn + 0.5, 0), (x, y, z, 0, turn + 0.5 + pi, 0)], dens=dens)
    p.box(width * 0.9, size * 0.26, width * 1.05, look, (x, y + size * 0.12, z, 0, turn, 0), bevel=size * 0.11, seg=6, dens=dens)


def gift(name, w, h, d, wrap, ribbon, band=0.022, knot=0.055, turn=0.3, lid=False, tag=False, twine=False, dens=1.0):
    p = Prop(name, extrude=0.005, ground=True, lod1=0.4)
    p.box(w, h, d, wrap, (0, h / 2, 0), bevel=0.0035, dens=dens, cut='-y')
    if lid:
        p.box(w + 0.006, h * 0.26, d + 0.006, wrap, (0, h * 0.87 + 0.002, 0), bevel=0.003, dens=dens)
    top = h + 0.0025 if lid else h
    grow = 0.0094 if lid else 0.0026
    if twine:
        for shift in (-0.004, 0.004):
            p.box(0.0045, top + 0.0024, d + grow, ribbon, (shift, top / 2, 0), bevel=0.0015, low=False)
            p.box(w + grow, top + 0.0024, 0.0045, ribbon, (0, top / 2, shift), bevel=0.0015, low=False)
    else:
        p.box(band, top + 0.0022, d + grow, ribbon, (0, top / 2, 0), bevel=0.0008, low=False)
        p.box(w + grow, top + 0.0022, band, ribbon, (0, top / 2, 0), bevel=0.0008, low=False)
    if not lid and h > 0.05:
        # 접어 붙인 양 끝의 세모난 종이
        flap = [(-w * 0.49, h * 0.02), (w * 0.49, h * 0.02), (0, h * 0.66)]
        for side, spin in ((1, 0), (-1, pi)):
            p.prism(flap, 0.0012, wrap, (0, 0, side * (d / 2 + 0.0004), 0, spin, 0), bevel=0.0004, low=False)
    bow(p, ribbon, (0, top + 0.002, 0), knot, band * (0.55 if twine else 0.95), turn, dens=dens)
    if tag:
        p.sheet(0.052, 0.030, 0.0012, PAPER, (w * 0.21, top + 0.0028, d * 0.24, -pi / 2, 0, 0.35), corner=0.005, low_grid=(1, 1), dens=dens * 1.4)
        p.add(cushion(star(0.008, 0.0036), 0.0012, sharp=True, ridge=1.0), RIBBON_RED, (w * 0.21, top + 0.0037, d * 0.24, -pi / 2, 0, 0.35), low=False)
    p.collide(w, h, d, (0, h / 2, 0))
    return p


def gift_big():
    return gift('gift_big', 0.250, 0.165, 0.250, WRAP_STARS, RIBBON_CREAM, band=0.027, knot=0.068, turn=0.35, dens=0.85)


def gift_mid():
    return gift('gift_mid', 0.205, 0.095, 0.150, WRAP_KRAFT, RIBBON_RED, band=0.022, knot=0.052, turn=0.15, lid=True, tag=True)


def gift_small():
    return gift('gift_small', 0.115, 0.115, 0.115, WRAP_STRIPES, RIBBON_GREEN, band=0.018, knot=0.046, turn=0.6, dens=1.1)


def gift_tiny():
    """선물 주고받기에서 하린이 건네는 손바닥만 한 상자"""
    return gift('gift_tiny', 0.088, 0.052, 0.088, WRAP_PLAID, RIBBON_GOLD, band=0.013, knot=0.034, turn=0.5, lid=True, dens=1.6)


def gift_book():
    """책을 싼 납작한 선물. 노끈으로 묶었다"""
    return gift('gift_book', 0.150, 0.028, 0.205, WRAP_KRAFT, TWINE, band=0.010, knot=0.034, turn=0.8, twine=True, dens=1.0)


LEG = [(-0.049, 0.0), (0.0, 0.002), (0.049, 0.0), (0.048, -0.07), (0.049, -0.140), (0.060, -0.172), (0.096, -0.186), (0.128, -0.198), (0.142, -0.222),
       (0.132, -0.248), (0.095, -0.259), (0.040, -0.261), (-0.012, -0.258), (-0.044, -0.238), (-0.055, -0.203), (-0.052, -0.13), (-0.049, -0.06)]
TOE = [(0.082, -0.178), (0.108, -0.187), (0.131, -0.196), (0.1455, -0.221), (0.135, -0.250), (0.100, -0.2625), (0.078, -0.264), (0.088, -0.238), (0.091, -0.205)]
HEEL = [(-0.0565, -0.170), (-0.032, -0.182), (-0.010, -0.207), (0.002, -0.2635), (-0.016, -0.2612), (-0.0465, -0.2405), (-0.058, -0.204)]
H = [(-0.017, 0.022), (-0.006, 0.022), (-0.006, 0.006), (0.006, 0.006), (0.006, 0.022), (0.017, 0.022), (0.017, -0.022), (0.006, -0.022), (0.006, -0.005), (-0.006, -0.005), (-0.006, -0.022), (-0.017, -0.022)]


def stocking(name, knit, patch):
    """뜨개 양말. 원점은 거는 고리의 꼭대기이고 앞이 +z다"""
    p = Prop(name, extrude=0.010, lod1=0.5)
    drop = -0.026
    p.add(cushion(LEG, 0.036, round_at=0.020, fine=0.0035, rough=0.017), knit, (0, drop, 0))
    p.add(cushion(TOE, 0.0385, round_at=0.017, fine=0.0035), KNIT_CREAM, (0, drop, 0), low=False)
    p.add(cushion(HEEL, 0.0385, round_at=0.017, fine=0.0035), KNIT_CREAM, (0, drop, 0), low=False)
    if patch == 'H':
        p.prism(H, 0.004, FELT_CREAM, (-0.001, drop - 0.100, 0.0185), bevel=0.0012, low=False)
    else:
        p.add(cushion(star(0.026, 0.0125), 0.006, round_at=0.004, sharp=True), FELT_GOLD, (-0.001, drop - 0.100, 0.0180), low=False)
    cuff = [(-0.058, 0.010), (-0.052, 0.015), (0.0, 0.016), (0.052, 0.015), (0.058, 0.010), (0.060, -0.022), (0.058, -0.048), (0.052, -0.053), (0.0, -0.055), (-0.052, -0.053), (-0.058, -0.048), (-0.060, -0.022)]
    p.add(cushion(cuff, 0.050, round_at=0.013, fine=0.003, rough=0.030), KNIT_CREAM, (0, drop, 0))
    p.add(strip([(-0.046, -0.022, 0), (-0.054, -0.006, 0), (-0.046, 0.0, 0), (-0.038, -0.006, 0), (-0.040, -0.024, 0)], 0.008, low=6), knit, (0.046, 0, 0))
    return p


def stocking_red():
    return stocking('stocking_red', KNIT_RED, 'H')


def stocking_green():
    return stocking('stocking_green', KNIT_GREEN, 'star')


def basket():
    """큰 나무를 담은 바구니. 나무 모형에 합쳐진다"""
    p = Prop('basket', extrude=0.010, ground=True, lod1=0.45)
    p.lathe([(0.118, 0.0), (0.130, 0.004), (0.150, 0.070), (0.161, 0.150), (0.164, 0.188), (0.156, 0.194), (0.150, 0.186), (0.146, 0.150)], BASKET, sides=20, dens=0.8)
    ring = [(cos(a / 24 * 2 * pi) * 0.161, 0.188, sin(a / 24 * 2 * pi) * 0.161) for a in range(24)]
    p.tube(ring, 0.0085, BASKET, sides=6, bend=0, closed=True, dens=0.6)
    p.lathe([(0.0, 0.160), (0.08, 0.158), (0.149, 0.150)], SOIL, sides=14, dens=0.4)
    p.lathe([(0.019, 0.150), (0.017, 0.300), (0.013, 0.62), (0.006, 1.10), (0.0, 1.20)], BARK, sides=7, dens=0.35)
    # 목에 두른 리본
    p.lathe([(0.1545, 0.112), (0.1570, 0.120), (0.1585, 0.134), (0.1572, 0.140)], RIBBON_RED, sides=20, low=False)
    return p


PROPS = [gift_big, gift_mid, gift_small, gift_tiny, gift_book, stocking_red, stocking_green, basket]

"""책상과 의자. 자리와 높이는 웹판의 자세 값(책상 윗면 0.745m, 앉는 면 0.452m)에 맞춘다."""
from math import pi

from kit import Prop

from palette import ASH, BAND, CHROME, PERF, RUBBER, SHELL, SILVER, STEEL_GRAY, TEAL

DESK_TOP = 0.745


def table():
    """두 사람이 나란히 쓰는 세미나 책상. 앞(+z)에 가림판이 있고 상판을 접어 겹쳐 둘 수 있다."""
    p = Prop('table', extrude=0.008, ground=True, lod1=0.5)
    w, d = 1.84, 0.80
    p.box(w, 0.026, d, BAND, (0, DESK_TOP - 0.0135, 0), bevel=0.005, dens=1.0)
    p.box(w - 0.010, 0.002, d - 0.010, ASH, (0, DESK_TOP - 0.001, 0), bevel=0.0006, low=False)
    x = 0.79
    # 다리: 바닥을 짚는 긴 발, 납작한 기둥, 상판을 받치는 팔
    p.box(0.052, 0.030, 0.66, SILVER, [(x, 0.062, 0.0), (-x, 0.062, 0.0)], bevel=0.010, dens=0.6)
    p.box(0.040, 0.600, 0.078, SILVER, [(x, 0.375, 0.02), (-x, 0.375, 0.02)], bevel=0.012, dens=0.6)
    p.box(0.046, 0.034, 0.60, SILVER, [(x, 0.698, 0.0), (-x, 0.698, 0.0)], bevel=0.006, dens=0.4)
    p.box(2 * x - 0.04, 0.050, 0.034, SILVER, (0, 0.660, 0.05), bevel=0.008, dens=0.5)
    # 접는 손잡이
    p.box(0.070, 0.018, 0.026, RUBBER, [(x - 0.10, 0.690, -0.20), (0.10 - x, 0.690, -0.20)], bevel=0.005, dens=0.5, minor=True)
    # 가림판
    p.box(2 * x - 0.08, 0.300, 0.010, PERF, (0, 0.535, 0.345), bevel=0.004, dens=0.75)
    p.box(2 * x - 0.06, 0.022, 0.020, SILVER, [(0, 0.692, 0.345), (0, 0.378, 0.345)], bevel=0.005, dens=0.4)
    p.box(0.022, 0.330, 0.017, SILVER, [(x - 0.035, 0.535, 0.345), (0.035 - x, 0.535, 0.345)], bevel=0.005, dens=0.4)
    p.box(0.03, 0.03, 0.30, SILVER, [(x - 0.02, 0.655, 0.20), (0.02 - x, 0.655, 0.20)], bevel=0.005, dens=0.4, minor=True)
    # 상판 아래 책 놓는 철망


    p.tube([(-0.70, 0.655, 0), (-0.70, 0.610, 0), (0.70, 0.610, 0), (0.70, 0.655, 0)], 0.0035, CHROME, [(0, 0, z) for z in (0.11, 0.16, 0.21, 0.26, 0.31)], sides=5, bend=0.02, steps=2, dens=0.5, minor=True)
    # 바퀴
    p.box(0.030, 0.030, 0.034, STEEL_GRAY, [(s * x, 0.040, z) for s in (1, -1) for z in (0.30, -0.30)], bevel=0.006, dens=0.5, minor=True)
    p.cyl(0.025, 0.020, RUBBER, [(s * x - 0.010, 0.025, z, 0, 0, -pi / 2) for s in (1, -1) for z in (0.30, -0.30)], bevel=0.004, sides=10, dens=0.5, minor=True)
    # 가방 고리
    p.tube([(0, 0.70, 0), (0, 0.655, 0), (0.030, 0.640, 0), (0.030, 0.665, 0)], 0.0045, CHROME, [(w / 2 - 0.05, 0, -0.14), (0.05 - w / 2, 0, -0.14, 0, pi, 0)], sides=5, bend=0.018, dens=0.5, minor=True)
    p.collide(w, 0.03, d, (0, DESK_TOP - 0.015, 0))
    p.collide(w - 0.2, 0.32, 0.03, (0, 0.535, 0.345))
    return p


def chair():
    """겹쳐 쌓는 의자. 앉는 면과 등은 천을 씌웠고, 썰매처럼 바닥을 스치는 다리다."""
    p = Prop('chair', extrude=0.006, ground=True, lod1=0.4)
    seat_bend = lambda x, y: x * x * 0.22 - max(0.0, -y - 0.12) ** 2 * 1.6
    back_bend = lambda x, y: x * x * 0.9
    p.sheet(0.415, 0.405, 0.024, TEAL, (0, 0.434, -0.015, -pi / 2, 0, 0), bend=seat_bend, corner=0.075, low_grid=(6, 6), puff=0.008, dens=1.1)
    p.sheet(0.440, 0.430, 0.012, SHELL, (0, 0.418, -0.015, -pi / 2, 0, 0), bend=seat_bend, corner=0.085, low_grid=(6, 5), dens=0.7)
    p.sheet(0.385, 0.270, 0.022, TEAL, (0, 0.785, -0.246, -0.14, 0, 0), bend=back_bend, corner=0.060, low_grid=(6, 4), puff=0.006, dens=1.1)
    p.sheet(0.415, 0.325, 0.012, SHELL, (0, 0.797, -0.262, -0.14, 0, 0), bend=back_bend, corner=0.070, low_grid=(6, 4), dens=0.9)
    # 등판 뒤쪽 위의 손잡이 홈
    p.sheet(0.130, 0.026, 0.006, RUBBER, (0, 0.918, -0.281, -0.14, 0, 0), bend=back_bend, corner=0.013, low=False)
    # 다리 한 줄기가 등에서 바닥을 지나 앉는 면까지 이어진다
    side = [(0.172, 0.880, -0.262), (0.178, 0.640, -0.240), (0.186, 0.440, -0.212), (0.212, 0.012, -0.262), (0.218, 0.012, 0.205), (0.196, 0.402, 0.150), (0.188, 0.408, -0.185)]
    p.tube(side, 0.0105, CHROME, sides=8, bend=0.050, steps=3, dens=0.8)
    p.tube([(-x, y, z) for x, y, z in side], 0.0105, CHROME, sides=8, bend=0.050, steps=3, dens=0.8)
    p.tube([(-0.19, 0.404, 0), (0.19, 0.404, 0)], 0.008, CHROME, [(0, 0, 0.09), (0, 0, -0.15)], sides=6, dens=0.4)
    # 바닥이 긁히지 않게 끼운 받침
    p.box(0.026, 0.012, 0.050, RUBBER, [(s * 0.213, 0.006, z) for s in (1, -1) for z in (-0.20, 0.15)], bevel=0.004, dens=0.4, minor=True)
    p.collide(0.44, 0.04, 0.43, (0, 0.43, -0.015))
    p.collide(0.42, 0.34, 0.05, (0, 0.79, -0.26))
    return p

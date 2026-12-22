"""방에 붙어 있는 것: 교탁, 칠판 틀, 빔프로젝터, 냉난방기, 창틀, 블라인드, 문, 시계, 쓰레기통."""
import os
from math import pi

from kit import Look, Prop

from palette import ASH, BLACK, CHROME, CORAL, CREAM, INK, MUSTARD, RUBBER, SILVER, STEEL, STEEL_GRAY, TEAL, WHITE

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'art')
ALU = Look('#c4c9d1', rough=0.42, metal=0.35, paint=0.03, grad=0.0, edge=0.14)
SASH = Look('#b9bfc9', rough=0.45, metal=0.3, paint=0.03, grad=0.04, edge=0.16)
SLOT = Look('#555b67', rough=0.7, paint=0.02, grad=0.0, edge=0.0)
STONE = Look('#edebe6', rough=0.45, kind='speck', color2='#d3cfc8', paint=0.03, grad=0.0, edge=0.08)
BLIND = Look('#eeeae1', rough=0.9, kind='fabric', color2='#ddd6c8', scale=0.8, paint=0.03, grad=0.03, edge=0.04, bump=0.4)
DOOR = Look('#a9bfc0', rough=0.5, paint=0.04, grad=0.05, edge=0.10)
GLASS = Look('#cfdde4', rough=0.15, paint=0.05, grad=0.10, edge=0.0)
SCREEN = Look('#2c3a52', rough=0.2, paint=0.03, grad=0.12, edge=0.0)


def row(n, step):
    return [(i - (n - 1) / 2) * step for i in range(n)]


def lectern():
    """화면과 마이크가 달린 교탁. 앞(+z)이 학생 쪽이다."""
    p = Prop('lectern', extrude=0.006, ground=True, lod1=0.5)
    p.box(0.74, 0.80, 0.50, STEEL, (0, 0.48, 0), bevel=0.012, cut='-y')
    for y in (0.72, 0.76, 0.80):
        p.box(0.004, 0.010, 0.24, SLOT, (0.3702, y - 0.02, 0), bevel=0.001, low=False)
    p.box(0.004, 0.44, 0.40, ALU, (0.3695, 0.36, 0), bevel=0.0015, low=False)
    p.box(0.012, 0.09, 0.018, INK, (0.3735, 0.45, -0.15), bevel=0.003, low=False)
    p.box(0.60, 0.62, 0.012, ASH, (0, 0.50, 0.252), bevel=0.005, grain='y')
    p.box(0.60, 0.006, 0.004, SLOT, (0, 0.30, 0.259), bevel=0.001, low=False)
    p.box(0.70, 0.07, 0.46, INK, (0, 0.045, 0), bevel=0.006, dens=0.5, cut='-y +y')
    # 기울어진 윗면과 앞을 가리는 턱
    p.box(0.82, 0.030, 0.58, INK, (0, 0.915, 0.0, 0.10, 0, 0), bevel=0.008)
    p.box(0.80, 0.13, 0.026, STEEL, (0, 0.945, 0.268), bevel=0.008)
    p.box(0.026, 0.10, 0.50, STEEL, [(0.394, 0.945, 0.02), (-0.394, 0.945, 0.02)], bevel=0.008, dens=0.7)
    # 발표자 화면. 학생 쪽에서는 뒷면이 보인다
    p.box(0.075, 0.11, 0.030, ALU, (-0.14, 1.00, 0.10), bevel=0.006, dens=0.6)
    p.box(0.50, 0.305, 0.026, INK, (-0.14, 1.165, 0.105, 0.14, 0, 0), bevel=0.010)
    p.box(0.480, 0.282, 0.003, SCREEN, (-0.14, 1.163, 0.0905, 0.14, 0, 0), bevel=0.001, low=False)
    p.box(0.14, 0.10, 0.006, BLACK, (-0.14, 1.155, 0.1205, 0.14, 0, 0), bevel=0.003, low=False)
    # 목이 휘는 마이크
    p.cyl(0.028, 0.016, BLACK, (0.235, 0.940, 0.06), sides=12, dens=0.6)
    p.tube([(0.235, 0.95, 0.06), (0.235, 1.16, 0.07), (0.215, 1.27, -0.06)], 0.0048, BLACK, bend=0.11, sides=6, steps=5, dens=0.7)
    p.tube([(0.216, 1.264, -0.052), (0.205, 1.295, -0.105)], 0.0125, INK, bend=0, sides=9, dens=0.8)
    # 조작 화면
    p.box(0.19, 0.020, 0.135, BLACK, (0.24, 0.948, -0.12, 0.32, 0, 0), bevel=0.005)
    p.box(0.165, 0.002, 0.108, Look('#7fb3c4', rough=0.2, paint=0.10, grad=0.0, edge=0.0), (0.24, 0.9585, -0.1165, 0.32, 0, 0), bevel=0.0005, low=False)
    p.collide(0.80, 0.96, 0.56, (0, 0.48, 0))
    return p


def board():
    """옆으로 미는 화이트보드의 틀. 필기 면은 따로 붙인다(campus_board). 가운데가 원점, 벽에 등을 댄다."""
    p = Prop('board', extrude=0.005, lod1=0.6)
    w, h = 3.96, 1.36
    part = w / 3
    xs = row(3, part)
    p.box(part, 0.070, 0.075, ALU, [(x, h / 2 + 0.01, 0.038) for x in xs], bevel=0.006, dens=0.55)
    p.box(part, 0.012, 0.010, SLOT, (xs[0], h / 2 - 0.004, 0.072), bevel=0.001, low=False)
    p.box(part, 0.055, 0.085, ALU, [(x, -h / 2, 0.043) for x in xs], bevel=0.006, dens=0.55)
    p.box(part, 0.012, 0.075, ALU, [(x, -h / 2 - 0.028, 0.115) for x in xs], bevel=0.003, dens=0.5)
    p.box(part, 0.026, 0.008, ALU, [(x, -h / 2 - 0.018, 0.150) for x in xs], bevel=0.003, dens=0.5)
    p.box(0.045, h + 0.10, 0.080, ALU, [(w / 2 + 0.012, 0.002, 0.040), (-w / 2 - 0.012, 0.002, 0.040)], bevel=0.006, dens=0.6)
    # 앞줄에서 미끄러지는 판의 틀. 오른쪽 1/3에 서 있다
    x = xs[2]
    p.box(part - 0.02, 0.034, 0.016, ALU, [(x, h / 2 - 0.052, 0.066), (x, -h / 2 + 0.052, 0.066)], bevel=0.004, dens=0.6)
    p.box(0.030, h - 0.10, 0.015, ALU, [(x - part / 2 + 0.022, 0, 0.066), (x + part / 2 - 0.022, 0, 0.066)], bevel=0.004, dens=0.6)
    p.box(0.012, 0.16, 0.014, INK, (x - part / 2 + 0.022, -0.05, 0.078), bevel=0.003, dens=0.6, minor=True)
    # 펜과 지우개
    for i, look in enumerate((Look('#2f5fae', rough=0.4), Look('#cf4b45', rough=0.4), INK, Look('#3b8a5f', rough=0.4))):
        p.tube([(-1.50 + i * 0.15, -h / 2 - 0.013, 0.115), (-1.37 + i * 0.15, -h / 2 - 0.013, 0.118)], 0.009, WHITE if i % 2 else look, bend=0, sides=7, dens=0.8, minor=True)
        p.tube([(-1.40 + i * 0.15, -h / 2 - 0.013, 0.1172), (-1.365 + i * 0.15, -h / 2 - 0.013, 0.1181)], 0.0102, look, bend=0, sides=7, dens=0.8, minor=True)
    p.box(0.14, 0.038, 0.055, Look('#41577f', rough=0.8), (-0.80, -h / 2 - 0.004, 0.115), bevel=0.008, dens=0.8, minor=True)
    p.box(0.14, 0.014, 0.056, Look('#e9e6df', rough=0.95), (-0.80, -h / 2 - 0.015, 0.115), bevel=0.003, low=False)
    for i, (mx, my, c) in enumerate(((-0.30, 0.52, CORAL), (-0.22, 0.53, MUSTARD), (0.46, 0.54, TEAL), (0.54, 0.52, CORAL))):
        p.cyl(0.015, 0.009, c, (mx, my, 0.012, pi / 2, 0, 0), bevel=0.003, sides=10, dens=0.8, minor=True)
    return p


def screen_case():
    """천장에 단 스크린 통. 윗면이 원점이고 천은 따로 내려온다."""
    p = Prop('screen_case', extrude=0.005, lod1=0)
    p.box(2.70, 0.115, 0.115, WHITE, (0, -0.075, 0), bevel=0.030, dens=0.35)
    p.box(2.50, 0.004, 0.018, SLOT, (0, -0.1325, 0.0), bevel=0.001, low=False)
    p.box(0.030, 0.125, 0.125, STEEL_GRAY, [(1.355, -0.075, 0), (-1.355, -0.075, 0)], bevel=0.028, dens=0.5)
    p.box(0.05, 0.03, 0.06, STEEL_GRAY, [(1.05, -0.012, 0), (-1.05, -0.012, 0)], bevel=0.004, dens=0.5)
    return p


def screen_bar():
    """스크린 아래의 추. 스크린과 함께 오르내린다."""
    p = Prop('screen_bar', extrude=0.004, lod1=0)
    p.tube([(-1.24, 0, 0), (1.24, 0, 0)], 0.016, WHITE, bend=0, sides=8, dens=0.35)
    p.tube([(1.24, 0, 0), (1.262, 0, 0)], 0.018, INK, bend=0, sides=8, dens=0.6)
    p.tube([(-1.262, 0, 0), (-1.24, 0, 0)], 0.018, INK, bend=0, sides=8, dens=0.6)
    p.tube([(-0.05, -0.012, 0), (-0.05, -0.05, 0), (0.05, -0.05, 0), (0.05, -0.012, 0)], 0.004, INK, bend=0.02, sides=5, dens=0.6)
    return p


def projector():
    """천장 빔프로젝터. 천장에 닿는 곳이 원점, 앞(+z)으로 비춘다."""
    p = Prop('projector', extrude=0.005, lod1=0.5)
    p.cyl(0.055, 0.020, STEEL, (0, -0.020, 0), sides=14, dens=0.6)
    p.cyl(0.020, 0.300, STEEL, (0, -0.310, 0), sides=10, dens=0.5)
    p.box(0.24, 0.016, 0.20, STEEL_GRAY, (0, -0.318, 0), bevel=0.004, dens=0.6)
    p.box(0.42, 0.125, 0.33, WHITE, (0, -0.395, 0), bevel=0.026)
    p.box(0.405, 0.012, 0.004, STEEL_GRAY, (0, -0.412, 0.1645), bevel=0.001, low=False)
    p.cyl(0.050, 0.030, INK, (-0.105, -0.392, 0.155, pi / 2, 0, 0), r2=0.046, bevel=0.005, sides=16)
    p.cyl(0.036, 0.004, Look('#5c7fa6', rough=0.08, paint=0.12, edge=0.0), (-0.105, -0.392, 0.183, pi / 2, 0, 0), bevel=0.001, low=False)
    for i in range(9):
        p.box(0.010, 0.060, 0.004, SLOT, (0.045 + i * 0.016, -0.385, 0.165), bevel=0.001, low=False)
        p.box(0.004, 0.060, 0.010, SLOT, (0.2095, -0.385, -0.07 + i * 0.016), bevel=0.001, low=False)
    p.tube([(-0.12, -0.36, -0.16), (-0.12, -0.36, -0.22), (-0.03, -0.18, -0.10), (0, 0, -0.06)], 0.005, INK, bend=0.05, sides=5, dens=0.4, minor=True)
    return p


def aircon():
    """천장에 묻은 사방 냉난방기. 천장이 원점, 아래(-y)를 본다."""
    p = Prop('aircon', extrude=0.005, lod1=0.5)
    p.box(0.95, 0.034, 0.95, WHITE, (0, -0.017, 0), bevel=0.012, cut='+y', dens=0.6)
    p.box(0.46, 0.010, 0.46, STEEL, (0, -0.036, 0), bevel=0.004, dens=0.7, cut='+y')
    for z in row(15, 0.028):
        p.box(0.42, 0.006, 0.012, SLOT, (0, -0.0385, z), bevel=0.001, low=False)
    for spec in ((0, 0.345, 0), (0, -0.345, 0), (0.345, 0, 1), (-0.345, 0, 1)):
        w, d = (0.56, 0.085) if not spec[2] else (0.085, 0.56)
        p.box(w, 0.006, d, SLOT, (spec[0], -0.0335, spec[1]), bevel=0.001, low=False)
        if spec[2]:
            p.box(0.050, 0.006, d - 0.02, WHITE, (spec[0], -0.0365, spec[1], 0, 0, 0.25), bevel=0.002, low=False)
        else:
            p.box(w - 0.02, 0.006, 0.050, WHITE, (spec[0], -0.0365, spec[1], 0.25, 0, 0), bevel=0.002, low=False)
    return p


def fan_coil():
    """창 아래 냉난방 함. 라디에이터 대신 요즘 대학 건물에 흔한 납작한 철제 함이다."""
    p = Prop('fan_coil', extrude=0.005, ground=True, lod1=0.6)
    w, h, d = 1.52, 0.60, 0.205
    p.box(w, h, d, STEEL, (0, 0.06 + h / 2, 0), bevel=0.010, dens=0.8, cut='-y -z')
    for x in (-0.255, 0.255):
        p.box(0.006, h - 0.05, 0.004, SLOT, (x, 0.06 + h / 2, d / 2), bevel=0.0006, low=False)
    p.box(w - 0.12, 0.004, 0.115, SLOT, (-0.0, 0.0605 + h, 0.01), bevel=0.001, low=False)
    for x in row(34, 0.041):
        p.box(0.012, 0.008, 0.115, STEEL, (x, 0.062 + h, 0.01), bevel=0.002, low=False)
    for x in (-0.36, 0.36):
        p.box(0.030, 0.008, 0.115, STEEL, (x, 0.063 + h, 0.01), bevel=0.002, low=False)
    for x in row(22, 0.021):
        p.box(0.009, 0.070, 0.004, SLOT, (x, 0.135, d / 2), bevel=0.001, low=False)
    p.box(0.12, 0.075, 0.004, STEEL_GRAY, (0.62, 0.50, d / 2), bevel=0.002, low=False)
    p.cyl(0.013, 0.008, INK, (0.62, 0.50, d / 2, pi / 2, 0, 0), bevel=0.002, low=False)
    p.box(w - 0.06, 0.06, d - 0.05, INK, (0, 0.03, -0.01), bevel=0.003, dens=0.3, cut='-y +y -z')
    p.collide(w, h + 0.06, d, (0, (h + 0.06) / 2, 0))
    return p


def window_frame():
    """창틀 한 벌. 기둥 자리는 웹판과 같다(1m 간격, 왼쪽 -4.2, 오른쪽 3.8). 원점은 방의 원점과 같은 x, 창 아래 y, 창 면 z"""
    p = Prop('window_frame', extrude=0.005, lod1=0)
    h = 2.45 - 0.92
    thick = [-4.2 + 2 * i for i in range(5)]
    thin = [-3.2 + 2 * i for i in range(4)]
    p.box(0.058, h, 0.105, SASH, [(x, h / 2, 0) for x in thick], bevel=0.005, dens=0.55, cut='-y +y')
    p.box(0.010, h, 0.004, SLOT, (thick[0], h / 2, 0.052), bevel=0.001, low=False)
    p.box(0.044, 1.08, 0.030, SASH, [(x - 0.004, 0.56, 0.020) for x in thin], bevel=0.004, dens=0.6, cut='-y +y')
    p.box(0.044, 1.08, 0.030, SASH, [(x + 0.004, 0.56, -0.018) for x in thin], bevel=0.004, dens=0.45, cut='-y +y')
    p.box(0.040, 0.44, 0.060, SASH, [(x, 1.315, 0) for x in thin], bevel=0.004, dens=0.45, cut='-y +y')
    p.box(1.942, 0.045, 0.090, SASH, [(x, 1.098, 0) for x in thin], bevel=0.005, dens=0.4)
    p.box(1.942, 0.052, 0.090, SASH, [(x, 0.026, 0) for x in thin], bevel=0.005, dens=0.4, cut='-y')
    p.box(1.942, 0.030, 0.090, SASH, [(x, h - 0.015, 0) for x in thin], bevel=0.004, dens=0.3, cut='+y')
    # 창을 잠그는 반달 고리와 손잡이
    p.prism([(-0.016, 0), (0.016, 0), (0.024, 0.020), (0.012, 0.050), (-0.012, 0.044), (-0.022, 0.018)], 0.016, CHROME, [(x, 0.50, 0.043) for x in thin], bevel=0.003, dens=1.0)
    p.box(0.016, 0.15, 0.012, INK, [(x + 0.90, 0.46, 0.030) for x in thin], bevel=0.003, dens=0.8)
    return p


def sill():
    """창턱. 2m짜리를 네 개 잇는다"""
    p = Prop('sill', extrude=0.004, lod1=0)
    p.box(2.0, 0.045, 0.27, STONE, (0, 0, 0), bevel=0.007, dens=0.45, cut='-z -x +x')
    return p


def blind_rail():
    p = Prop('blind_rail', extrude=0.004, lod1=0)
    p.box(1.0, 0.040, 0.050, WHITE, (0, 0, 0), bevel=0.005, dens=0.5, cut='-x +x')
    p.box(1.0, 0.004, 0.012, SLOT, (0, -0.0205, 0), bevel=0.0005, low=False)
    return p


def blind_slat():
    """세로 블라인드 한 장. 위쪽 고리가 원점이고 여러 장을 돌려 세워 쓴다."""
    p = Prop('blind_slat', extrude=0.003, lod1=0)
    p.sheet(0.089, 1.50, 0.0012, BLIND, (0, -0.775, 0), bend=lambda x, y: -x * x * 2.4, corner=0.002, low_grid=(3, 1), dens=0.45)
    p.box(0.055, 0.022, 0.006, WHITE, (0, -0.020, -0.001), bevel=0.002, dens=0.5, minor=True)
    return p


def door():
    """미닫이가 아닌 여닫이문. 문틀까지 한 덩어리이고 앞(+z)이 방 안쪽이다. 원점은 문 아래 가운데"""
    p = Prop('door', extrude=0.006, ground=True, lod1=0.5)
    p.box(0.86, 2.04, 0.045, DOOR, (0, 1.025, 0), bevel=0.004, dens=0.7, cut='-y -z')
    p.box(0.17, 0.86, 0.010, STEEL_GRAY, (-0.22, 1.42, 0.022), bevel=0.003, low=False)
    p.box(0.135, 0.825, 0.012, GLASS, (-0.22, 1.42, 0.0225), bevel=0.001, low=False)
    p.box(0.80, 0.20, 0.004, CHROME, (0, 0.13, 0.023), bevel=0.0015, low=False)
    p.box(0.055, 2.10, 0.096, STEEL_GRAY, [(0.4575, 1.05, 0.0), (-0.4575, 1.05, 0.0)], bevel=0.005, dens=0.5, cut='-y')
    p.box(0.97, 0.055, 0.10, STEEL_GRAY, (0, 2.0775, 0.0), bevel=0.005, dens=0.5)
    p.box(0.045, 0.21, 0.010, CHROME, (-0.365, 0.98, 0.026), bevel=0.004, dens=0.9)
    p.tube([(-0.365, 1.01, 0.028), (-0.365, 1.01, 0.075), (-0.235, 1.01, 0.075)], 0.0095, CHROME, bend=0.018, sides=8, dens=1.0)
    p.box(0.24, 0.055, 0.045, STEEL_GRAY, (0.27, 1.985, 0.045), bevel=0.006, dens=0.6)
    p.tube([(0.20, 1.985, 0.06), (0.02, 2.05, 0.115), (-0.02, 2.075, 0.055)], 0.007, STEEL_GRAY, bend=0.03, sides=6, dens=0.5, minor=True)
    p.collide(0.97, 2.1, 0.10, (0, 1.05, 0))
    return p


def clock():
    """벽시계. 바늘은 따로 돌린다. 가운데가 원점"""
    p = Prop('clock', extrude=0.004, lod1=0)
    p.lathe([(0.0, 0.0), (0.150, 0.0), (0.158, 0.012), (0.155, 0.030), (0.146, 0.034), (0.140, 0.024), (0.0, 0.022)], INK, (0, 0, 0, pi / 2, 0, 0), sides=28, dens=0.8)
    p.quad(0.276, 0.276, Look(kind='image', image=f'{ART}/clock.png', rough=0.4, paint=0.0, grad=0.0, edge=0.0), (0, 0, 0.0232), low=False)
    return p


def clock_hour():
    p = Prop('clock_hour', extrude=0.002, lod1=0)
    p.box(0.011, 0.084, 0.0025, INK, (0, 0.030, 0), bevel=0.001, cut='-z', dens=0.7)
    return p


def clock_minute():
    p = Prop('clock_minute', extrude=0.002, lod1=0)
    p.box(0.007, 0.128, 0.0025, INK, (0, 0.048, 0), bevel=0.001, cut='-z', dens=0.7)
    p.cyl(0.0075, 0.004, CORAL, (0, 0, 0, pi / 2, 0, 0), bevel=0.001, sides=10, dens=0.7)
    return p


def wall_panel():
    """전등 스위치와 화면 조작판"""
    p = Prop('wall_panel', extrude=0.004, lod1=0)
    p.box(0.118, 0.122, 0.010, WHITE, (0, -0.10, 0.005), bevel=0.003, cut='-z')
    for x in (-0.026, 0.026):
        p.box(0.044, 0.095, 0.006, CREAM, (x, -0.10, 0.010), bevel=0.003, low=False)
        p.box(0.010, 0.004, 0.003, Look('#63b077', rough=0.3, edge=0), (x, -0.068, 0.0135), bevel=0.001, low=False)
    p.box(0.150, 0.115, 0.016, BLACK, (0, 0.055, 0.008), bevel=0.005, cut='-z')
    p.box(0.128, 0.086, 0.002, Look('#6fa3b8', rough=0.2, paint=0.12, grad=0.0, edge=0.0), (0, 0.058, 0.0163), bevel=0.0005, low=False)
    for i in range(6):
        p.box(0.032, 0.024, 0.002, Look('#d5e6ea', rough=0.2, edge=0), (-0.042 + (i % 3) * 0.042, 0.074 - (i // 3) * 0.034, 0.0172), bevel=0.0006, low=False)
    return p


def speaker():
    p = Prop('speaker', extrude=0.005, lod1=0)
    p.box(0.20, 0.30, 0.15, STEEL, (0, 0, 0.085), bevel=0.016, dens=0.8)
    p.box(0.168, 0.268, 0.006, Look('#d3d5d6', rough=0.7, kind='perf', color2='#7a808a', scale=0.7, edge=0.05, bump=0.6), (0, 0, 0.159), bevel=0.003, low=False)
    p.box(0.10, 0.10, 0.020, STEEL_GRAY, (0, 0, 0.010), bevel=0.003, dens=0.4)
    return p


def sensor():
    """천장 연기 감지기"""
    p = Prop('sensor', extrude=0.004, lod1=0)
    p.lathe([(0.0, -0.040), (0.026, -0.038), (0.034, -0.024), (0.052, -0.018), (0.055, 0.0)], WHITE, sides=14)
    p.box(0.006, 0.004, 0.006, CORAL, (0.030, -0.030, 0), bevel=0.001, low=False)
    return p


def bin():
    """분리수거통"""
    p = Prop('bin', extrude=0.006, ground=True, lod1=0.6)
    p.box(0.30, 0.56, 0.36, STEEL_GRAY, (0, 0.28, 0), bevel=0.018, taper=1.06, dens=0.7, cut='-y')
    p.box(0.16, 0.10, 0.004, CREAM, (0, 0.40, 0.1845), bevel=0.001, low=False)
    p.box(0.33, 0.075, 0.395, TEAL_PLAIN, (0, 0.59, 0), bevel=0.018, dens=0.8, cut='-y')
    p.box(0.17, 0.006, 0.13, BLACK, (0, 0.6275, 0.02), bevel=0.003, low=False)
    return p


TEAL_PLAIN = Look('#5b8c90', rough=0.55, paint=0.05, grad=0.05, edge=0.12)


def hooks():
    """벽의 옷걸이. 가운데가 원점, 앞은 +z"""
    p = Prop('hooks', extrude=0.004, lod1=0.6)
    p.box(1.10, 0.085, 0.020, ASH, (0, 0, 0.010), bevel=0.004, dens=0.6, cut='-z')
    p.tube([(0, 0.020, 0.018), (0, 0.030, 0.060), (0, 0.055, 0.068)], 0.006, CHROME, [(x, 0, 0) for x in row(6, 0.19)], bend=0.015, sides=6, dens=0.6)
    p.tube([(0, -0.015, 0.018), (0, -0.042, 0.032), (0, -0.030, 0.052)], 0.005, CHROME, [(x, 0, 0) for x in row(6, 0.19)], bend=0.015, sides=6, dens=0.6)
    return p


def noticeboard():
    """천을 씌운 게시판. 종이는 따로 붙인다(campus_prints). 가운데가 원점"""
    p = Prop('noticeboard', extrude=0.004, lod1=0)
    felt = Look('#8fa9a8', rough=0.98, kind='fabric', color2='#7b9796', scale=0.4, paint=0.06, grad=0.02, edge=0.0, bump=0.5)
    p.box(2.40, 1.16, 0.014, felt, (0, 0, 0.007), bevel=0.001, dens=0.30, cut='-z -x +x -y +y', low_seg=0)
    p.box(2.44, 0.030, 0.026, ALU, [(0, 0.592, 0.013), (0, -0.592, 0.013)], bevel=0.004, dens=0.35, cut='-z')
    p.box(0.030, 1.154, 0.024, ALU, [(1.205, 0, 0.012), (-1.205, 0, 0.012)], bevel=0.004, dens=0.35, cut='-z')
    return p


ALL = [noticeboard, lectern, board, screen_case, screen_bar, projector, aircon, fan_coil, window_frame, sill, blind_rail, blind_slat, door, clock, clock_hour, clock_minute, wall_panel, speaker, sensor, bin, hooks]

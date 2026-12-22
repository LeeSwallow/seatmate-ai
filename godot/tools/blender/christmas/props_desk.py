"""책상에 두는 작은 물건과 매다는 장식. 그림 한 벌(xmas_desk)을 함께 쓴다.

장식(구슬, 별, 솔방울)은 assemble.py가 나무, 리스, 가랜드에 여러 번 나눠 단다.
"""
from math import cos, pi, sin


from looks import (BASKET, BERRY_FRUIT, BRASS, BRICK, CANDY, CAP_GOLD, CARROT, COAL, COCOA, CONE, CONE_TIP, NEEDLE_DARK, FELT_CREAM, FIR_TOY, FOAM, GINGER, GLASS_BAND, GLASS_CREAM, GLASS_GOLD,
                   GLASS_RED, GLASS_TEAL, GLITTER_GOLD, ICING, ICING_GREEN, ICING_RED, KNIT_CREAM, KNIT_GREEN, KNIT_RED, MARSHMALLOW, MUG_IN, MUG_RED, OAK, PLATE, PLATE_RIM, POT,
                   RIBBON_CREAM, RIBBON_RED, ROOF, SNOWY, SOIL, STAR_GOLD, STONE, WALNUT, WAX, WINDOW_LIT, BARK, Festive, BERRY, CREAM)
from props_gifts import bow
from shapes import Prop, ball, candy_cane, cushion, faceted_star, lathe, scales, star, strip

MUG_BAND = Festive(BERRY, rough=0.26, paint=0.03, grad=0.0, edge=0.0, pattern='stars', ink='#fbeed6', size=0.026075, axes='uv')


def mug():
    """마시멜로를 띄운 코코아"""
    p = Prop('mug', extrude=0.004, ground=True, lod1=0.5)
    p.cyl(0.050, 0.005, OAK, bevel=0.0016, sides=18, cut='-y', dens=0.7)
    y = 0.005
    p.lathe([(0.0, y), (0.029, y), (0.034, y + 0.004), (0.0385, y + 0.018), (0.0402, y + 0.050), (0.0408, y + 0.086), (0.0398, y + 0.0885), (0.0380, y + 0.0865)], MUG_RED, sides=20, dens=1.0)
    p.lathe([(0.0403, y + 0.0315), (0.0411, y + 0.0325), (0.0415, y + 0.0565), (0.0407, y + 0.0575)], MUG_BAND, low=False)
    for at in (0.0285, 0.0575):
        p.lathe([(0.0402, y + at), (0.0417, y + at + 0.0014), (0.0405, y + at + 0.0028)], RIBBON_CREAM, low=False)
    p.lathe([(0.0380, y + 0.0865), (0.0372, y + 0.076), (0.0368, y + 0.066)], MUG_IN, sides=20, dens=0.8)
    p.tube([(0.038, y + 0.072, 0), (0.058, y + 0.073, 0), (0.068, y + 0.052, 0), (0.060, y + 0.030, 0), (0.038, y + 0.024, 0)], 0.0052, MUG_RED, sides=8, bend=0.018, steps=3, dens=0.8)
    p.cyl(0.0372, 0.0012, COCOA, (0, y + 0.0735, 0), bevel=0.0002, sides=20, cut='-y')
    # 저은 자국처럼 도는 거품
    curl = [(cos(a * 0.42) * (0.006 + a * 0.00135), 0.0, sin(a * 0.42) * (0.006 + a * 0.00135)) for a in range(20)]
    p.tube(curl, 0.0016, FOAM, (0, y + 0.0748, 0), low=False, bend=0)
    for x, z, tilt, spin in ((-0.012, 0.010, 0.18, 0.2), (0.011, 0.014, -0.25, 1.4), (0.004, -0.013, 0.3, 2.6), (-0.017, -0.009, -0.12, 0.9), (0.020, -0.004, 0.4, 2.0)):
        p.cyl(0.0088, 0.0120, MARSHMALLOW, (x, y + 0.0700, z, tilt, spin, tilt * 0.6), bevel=0.0028, sides=9, dens=1.2)
    p.collide(0.11, 0.095, 0.085, (0.008, 0.047, 0))
    return p


PERSON = [(0.0, 0.052), (0.012, 0.049), (0.0165, 0.037), (0.011, 0.025), (0.018, 0.020), (0.033, 0.021), (0.038, 0.013), (0.032, 0.005), (0.017, 0.004), (0.015, -0.008), (0.020, -0.022), (0.026, -0.036), (0.020, -0.045), (0.010, -0.042), (0.003, -0.028),
          (0.0, -0.022), (-0.003, -0.028), (-0.010, -0.042), (-0.020, -0.045), (-0.026, -0.036), (-0.020, -0.022), (-0.015, -0.008), (-0.017, 0.004), (-0.032, 0.005), (-0.038, 0.013), (-0.033, 0.021), (-0.018, 0.020), (-0.011, 0.025), (-0.0165, 0.037), (-0.012, 0.049)]
TREE = [(0.0, 0.046), (0.014, 0.022), (0.009, 0.020), (0.022, 0.000), (0.015, -0.002), (0.031, -0.026), (0.008, -0.028), (0.007, -0.042), (-0.007, -0.042), (-0.008, -0.028), (-0.031, -0.026), (-0.015, -0.002), (-0.022, 0.000), (-0.009, 0.020), (-0.014, 0.022)]


def _cookie(p, outline, spot, sharp=False, thick=0.0095, scale=1.0):
    p.add(cushion([(x * scale, y * scale) for x, y in outline], thick, round_at=0.0035, fine=0.0018, rough=0.0095, sharp=sharp), GINGER, spot, dens=1.3)
    return p.part()


def cookies():
    """접시에 담은 생강 쿠키"""
    p = Prop('cookies', extrude=0.004, ground=True, lod1=0.5)
    p.lathe([(0.0, 0.0), (0.044, 0.0), (0.050, 0.003), (0.076, 0.0105), (0.078, 0.0125), (0.0755, 0.0132), (0.050, 0.0068), (0.0, 0.0062)], PLATE, sides=24, dens=0.8)
    p.lathe([(0.0712, 0.0122), (0.0740, 0.0136), (0.0768, 0.0136)], PLATE_RIM, low=False)
    from mathutils import Euler, Matrix

    def spot(x, y, z, tilt, lean, spin):
        """누인 쿠키의 자리. spin은 접시 위에서 돈 각도, tilt와 lean은 기댄 각도"""
        return Matrix.Translation((x, y, z)) @ Euler((tilt, 0, lean)).to_matrix().to_4x4() @ Euler((0, spin, 0)).to_matrix().to_4x4() @ Euler((-pi / 2, 0, 0)).to_matrix().to_4x4()
    man = spot(0.010, 0.0220, 0.004, 0.10, -0.10, 0.35)
    five = spot(-0.036, 0.0125, 0.020, 0.0, 0.05, 0.4)
    fir = spot(0.022, 0.0118, -0.036, 0.04, 0.0, -0.9)
    second = spot(-0.022, 0.0118, -0.034, 0.02, 0.0, 1.5)
    on_man = _cookie(p, PERSON, man)
    on_five = _cookie(p, star(0.033, 0.0165), five)
    on_fir = _cookie(p, TREE, fir)
    on_second = _cookie(p, star(0.026, 0.0130), second)
    face = 0.0048

    def on(base, x, y, z=face):
        return base @ Matrix.Translation((x, y, z))
    # 사람 쿠키: 눈, 볼, 웃는 입, 단추, 소매와 바짓단의 설탕 줄
    p.add(ball(0.0017, 0.6), ICING, [on(man, x, 0.040) for x in (-0.0052, 0.0052)], low=False, on=on_man)
    p.tube([(-0.0060, 0.0340, 0), (-0.003, 0.0312, 0), (0.0, 0.0304, 0), (0.003, 0.0312, 0), (0.0060, 0.0340, 0)], 0.0009, ICING, on(man, 0, 0), bend=0.002, low=False, on=on_man)
    p.add(ball(0.0024, 0.6), ICING_RED, [on(man, 0, 0.014), on(man, 0, 0.004), on(man, 0, -0.006)], low=False, on=on_man)
    wave = lambda x0, y0, x1, y1: [(x0 + (x1 - x0) * t / 6 + (0.0016 if t % 2 else -0.0016) * (y1 - y0) / 0.018, y0 + (y1 - y0) * t / 6 + (0.0016 if t % 2 else -0.0016) * (x1 - x0) / 0.018, 0) for t in range(7)]
    for a in ((-0.030, 0.0050, -0.030, 0.0205), (0.030, 0.0205, 0.030, 0.0050), (-0.0245, -0.0305, -0.0085, -0.0365), (0.0085, -0.0365, 0.0245, -0.0305)):
        p.tube(wave(*a), 0.0010, ICING, on(man, 0, 0), bend=0.0014, low=False, on=on_man)
    p.add(cushion([(x * 0.76, y * 0.76) for x, y in star(0.033, 0.0165)], 0.0032, round_at=0.002, fine=0.0014), ICING, on(five, 0, 0, face - 0.0002), low=False, on=on_five)
    p.add(ball(0.0015, 0.7), ICING_RED, [on(five, cos(a * 1.2566 + 1.57) * 0.014, sin(a * 1.2566 + 1.57) * 0.014, face + 0.0014) for a in range(5)], low=False, on=on_five)
    p.add(cushion([(x * 0.80, y * 0.80 + 0.002) for x, y in TREE[:7] + TREE[10:]], 0.0030, round_at=0.002, fine=0.0014), ICING_GREEN, on(fir, 0, 0, face - 0.0002), low=False, on=on_fir)
    for y, w in ((0.016, 0.006), (-0.004, 0.011), (-0.020, 0.017)):
        p.tube([(-w, y + 0.002, 0), (0, y - 0.0015, 0), (w, y + 0.002, 0)], 0.0009, ICING, on(fir, 0, 0, face + 0.0012), bend=0.004, low=False, on=on_fir)
    loop = [(cos(a / 20 * 2 * pi) * 0.0125, sin(a / 20 * 2 * pi) * 0.0125, 0) for a in range(20)]
    p.tube(loop, 0.0010, ICING, on(second, 0, 0), bend=0, closed=True, low=False, on=on_second)
    p.collide(0.156, 0.03, 0.156, (0, 0.015, 0))
    return p


GLOBE_R, GLOBE_Y = 0.044, 0.0690  # 유리의 반지름과 가운데 높이. 유리와 눈가루는 Godot에서 그린다
GROUND_Y = 0.0445


def snow_globe():
    """캠퍼스의 시계탑이 든 스노우볼"""
    p = Prop('snow_globe', extrude=0.003, ground=True, lod1=0.0)
    p.lathe([(0.0, 0.0), (0.047, 0.0), (0.049, 0.002), (0.049, 0.007), (0.0455, 0.010), (0.0430, 0.022), (0.0445, 0.0265), (0.0440, 0.0300), (0.0385, 0.0320), (0.0, 0.0320)], WALNUT, sides=22, dens=0.8)
    p.lathe([(0.0440, 0.0262), (0.0458, 0.0272), (0.0458, 0.0296), (0.0440, 0.0306)], BRASS, low=False)
    p.sheet(0.030, 0.0095, 0.0012, BRASS, (0, 0.0155, 0.0437, -0.12, 0, 0), corner=0.002, low=False, bend=lambda x, y: -x * x * 11)
    p.add(cushion(star(0.0036, 0.0016), 0.0008, sharp=True, ridge=1.0, fine=0.0012), WALNUT, (0, 0.0155, 0.0445, -0.12, 0, 0), low=False)
    # 눈 덮인 언덕
    p.lathe([(0.0372, 0.0330), (0.0375, 0.0360), (0.0355, 0.0400), (0.0250, 0.0432), (0.0120, 0.0450), (0.0, 0.0455)], SNOWY, sides=16, dens=0.9)
    # 시계탑
    g = GROUND_Y - 0.001
    p.box(0.0150, 0.0340, 0.0150, BRICK, (0.004, g + 0.017, -0.004), bevel=0.0005, dens=2.2, cut='-y')
    tower = p.part()
    p.box(0.0172, 0.0022, 0.0172, STONE, [(0.004, g + 0.0340, -0.004), (0.004, g + 0.0230, -0.004), (0.004, g + 0.0010, -0.004)], bevel=0.0004, dens=1.4)
    p.add(lathe([(0.0122, 0.0), (0.0128, 0.0006), (0.0, 0.0150)], sides=4, high_sides=4), ROOF, (0.004, g + 0.0350, -0.004, 0, pi / 4, 0), dens=1.8)
    p.add(cushion([(-0.0088, -0.0088), (0.0088, -0.0088), (0.0088, 0.0088), (-0.0088, 0.0088)], 0.0018, round_at=0.002, fine=0.001), SNOWY, (0.004, g + 0.0352, -0.004, -pi / 2, 0, 0), low=False)
    p.cyl(0.0050, 0.0008, STONE, (0.004, g + 0.0288, 0.0032, pi / 2, 0, 0), bevel=0.0002, low=False, on=tower)
    p.cyl(0.0042, 0.0010, ICING, (0.004, g + 0.0288, 0.0033, pi / 2, 0, 0), bevel=0.0002, low=False, on=tower)
    p.box(0.0007, 0.0032, 0.0006, COAL, (0.004, g + 0.0301, 0.0045), bevel=0.0001, low=False, on=tower)
    p.box(0.0024, 0.0007, 0.0006, COAL, (0.0051, g + 0.0288, 0.0045), bevel=0.0001, low=False, on=tower)
    for x in (0.0008, 0.0072):
        p.box(0.0024, 0.0060, 0.0008, WINDOW_LIT, [(x, g + 0.0150, 0.0036), (x, g + 0.0060, 0.0036)], bevel=0.0002, low=False, on=tower)
    # 장난감 나무
    for x, z, k in ((-0.0180, 0.0060, 1.0), (-0.0120, -0.0170, 1.25), (0.0220, -0.0060, 0.85), (0.0190, 0.0130, 0.7)):
        base = g - 0.002
        p.lathe([(0.0090 * k, 0.0), (0.0094 * k, 0.0008 * k), (0.0040 * k, 0.0100 * k), (0.0066 * k, 0.0098 * k), (0.0028 * k, 0.0180 * k), (0.0046 * k, 0.0178 * k), (0.0, 0.0280 * k)], FIR_TOY, (x, base + 0.002, z), sides=8, dens=1.3)
        for up, r in ((0.0062, 0.0058), (0.0145, 0.0044), (0.0228, 0.0026)):
            p.lathe([(r * k, up * k - 0.0008), ((r + 0.0006) * k, up * k), (0.0010 * k, (up + 0.0055) * k)], SNOWY, (x, base + 0.002, z), low=False)
    p.collide(0.10, 0.115, 0.10, (0, 0.057, 0))
    return p


def lantern():
    """책상에 켜 두는 작은 등. 불꽃은 Godot에서 켠다"""
    p = Prop('lantern', extrude=0.004, ground=True, lod1=0.45)
    w = 0.062
    p.box(w + 0.012, 0.006, w + 0.012, BRASS, (0, 0.0060, 0), bevel=0.0018, dens=0.8)
    p.box(w + 0.002, 0.004, w + 0.002, BRASS, (0, 0.0105, 0), bevel=0.0012, dens=0.6)
    p.add(ball(0.0042, 0.8, low=(6, 4)), BRASS, [(s * 0.030, 0.0032, q * 0.030) for s in (1, -1) for q in (1, -1)], dens=0.5, minor=True)
    p.box(0.0045, 0.078, 0.0045, BRASS, [(s * w / 2 * 0.92, 0.050, q * w / 2 * 0.92) for s in (1, -1) for q in (1, -1)], bevel=0.0012, dens=0.7)
    p.box(w, 0.0032, 0.0032, BRASS, [(0, 0.030, s * w / 2 * 0.92) for s in (1, -1)] + [(s * w / 2 * 0.92, 0.030, 0, 0, pi / 2, 0) for s in (1, -1)], bevel=0.0008, dens=0.5, minor=True)
    p.box(w + 0.006, 0.005, w + 0.006, BRASS, (0, 0.0905, 0), bevel=0.0014, dens=0.8)
    p.add(lathe([(0.047, 0.0), (0.048, 0.0012), (0.030, 0.014), (0.015, 0.021), (0.014, 0.027), (0.0, 0.0285)], sides=4, high_sides=4), BRASS, (0, 0.0930, 0, 0, pi / 4, 0), dens=0.9)
    ring = [(cos(a / 14 * 2 * pi) * 0.0125, sin(a / 14 * 2 * pi) * 0.0125, 0) for a in range(14)]
    p.tube(ring, 0.0018, BRASS, (0, 0.1330, 0), sides=5, bend=0, closed=True, dens=0.5)
    p.lathe([(0.0, 0.0125), (0.0165, 0.0125), (0.0172, 0.0140), (0.0170, 0.0430), (0.0155, 0.0450), (0.0110, 0.0435), (0.0, 0.0425)], WAX, sides=12, dens=0.9)
    p.cyl(0.0008, 0.006, COAL, (0, 0.0425, 0), bevel=0.0002, sides=4, dens=0.5, minor=True)
    # 손잡이 밑의 작은 솔잎과 열매 자리
    p.add(ball(0.0042, low=(6, 4)), BERRY_FRUIT, [(0.010, 0.1165, 0.012), (0.002, 0.1175, 0.0155), (-0.007, 0.1165, 0.0125)], dens=0.9)
    p.collide(0.076, 0.145, 0.076, (0, 0.072, 0))
    return p


def snowman():
    """목도리를 두른 작은 눈사람"""
    p = Prop('snowman', extrude=0.004, ground=True, lod1=0.45)
    lump = lambda d: 1 + 0.018 * sin(d.x * 5 + d.y * 3) * cos(d.z * 4)
    p.add(ball(0.0300, 0.92, low=(14, 9), bumps=lump), SNOWY, (0, 0.0265, 0), dens=0.9)
    body = p.part()
    p.add(ball(0.0225, 0.95, low=(12, 8), bumps=lump), SNOWY, (0, 0.0660, 0.0010), dens=1.0)
    p.add(ball(0.0021), COAL, [(-0.0078, 0.0712, 0.0208), (0.0078, 0.0712, 0.0208)], low=False)
    p.tube([(-0.0065, 0.0618, 0.0215), (-0.0033, 0.0596, 0.0226), (0, 0.0588, 0.0230), (0.0033, 0.0596, 0.0226), (0.0065, 0.0618, 0.0215)], 0.0007, COAL, bend=0.002, low=False)
    p.lathe([(0.0030, 0.0), (0.0026, 0.004), (0.0004, 0.0150), (0.0, 0.0155)], CARROT, (0, 0.0662, 0.0215, pi / 2 - 0.1, 0, 0), sides=6, dens=1.0)
    p.add(ball(0.0024, 0.7), COAL, [(0, 0.0415, 0.0262), (0, 0.0300, 0.0290)], low=False, on=body)
    # 목도리와 털모자
    neck = [(cos(a / 16 * 2 * pi) * 0.0195, 0.0 + 0.0008 * sin(a * 1.3), sin(a / 16 * 2 * pi) * 0.0195) for a in range(16)]
    p.tube(neck, 0.0052, KNIT_RED, (0, 0.0485, 0.0005), sides=7, bend=0, closed=True, dens=0.9)
    p.add(strip([(0.008, 0.050, 0.0225), (0.0105, 0.041, 0.0285), (0.0110, 0.0270, 0.0310)], 0.0100, axis=(1, 0, 0.1), thick=0.0030, low=4), KNIT_RED, dens=1.0)
    p.lathe([(0.0222, 0.0), (0.0236, 0.0025), (0.0238, 0.0070), (0.0222, 0.0092), (0.0205, 0.0098), (0.0170, 0.0175), (0.0095, 0.0232), (0.0, 0.0250)], KNIT_GREEN, (0, 0.0735, -0.0010, -0.12, 0, 0.05), sides=12, dens=1.0)
    p.lathe([(0.0226, 0.0), (0.0246, 0.0020), (0.0248, 0.0068), (0.0228, 0.0092)], KNIT_CREAM, (0, 0.0735, -0.0010, -0.12, 0, 0.05), low=False)
    p.add(ball(0.0062, bumps=lambda d: 1 + 0.08 * sin(d.x * 21) * sin(d.y * 23) * sin(d.z * 19 + 1), low=(7, 5)), KNIT_CREAM, (-0.0012, 0.1005, -0.0042), dens=1.0)
    for s in (1, -1):
        p.tube([(s * 0.026, 0.036, 0.004), (s * 0.040, 0.046, 0.006), (s * 0.050, 0.056, 0.006)], 0.0013, BARK, sides=4, bend=0.006, dens=0.6, minor=True)
    p.collide(0.066, 0.105, 0.066, (0, 0.052, 0))
    return p


def candy_canes():
    """리본으로 묶은 지팡이 사탕 두 개. 눕혀 둔다"""
    p = Prop('candy_canes', extrude=0.003, ground=True, lod1=0.5)
    from mathutils import Euler, Matrix
    line = candy_cane(0.118, 0.0042, 0.0165)
    turn = lambda *a: Euler(a).to_matrix().to_4x4()
    # 아래 끝을 앞에 두고 뒤로 누인 다음, 서로 엇갈리게 돌린다. 갈고리는 바깥을 본다
    left = Matrix.Translation((0.025, 0.0044, 0.050)) @ turn(0, 0.46, 0) @ turn(-pi / 2, 0, 0) @ turn(0, pi, 0)
    right = Matrix.Translation((-0.025, 0.0050, 0.050)) @ turn(0, -0.46, 0) @ turn(-pi / 2 + 0.085, 0, 0)
    p.tube(line, 0.0042, CANDY, [left, right], sides=8, bend=0.006, steps=1, dens=1.0)
    bow(p, RIBBON_RED, (0.0, 0.0150, 0.000), 0.024, 0.0100, 0.0, dens=1.3)
    p.collide(0.11, 0.025, 0.11, (0, 0.012, 0))
    return p


def mini_pot():
    """책상 나무의 화분. 나무 모형에 합쳐진다"""
    p = Prop('mini_pot', extrude=0.004, ground=True, lod1=0.5)
    p.lathe([(0.0, 0.0), (0.030, 0.0), (0.032, 0.002), (0.0385, 0.044), (0.0405, 0.046), (0.0405, 0.053), (0.0380, 0.054), (0.0360, 0.046)], POT, sides=16, dens=0.8)
    p.lathe([(0.0342, 0.0145), (0.0352, 0.0150), (0.0385, 0.0330), (0.0374, 0.0335)], KNIT_RED, low=False)
    p.lathe([(0.0, 0.0475), (0.020, 0.0470), (0.0368, 0.0455)], SOIL, sides=10, dens=0.6)
    p.lathe([(0.0055, 0.040), (0.0045, 0.12), (0.0025, 0.26), (0.0, 0.29)], BARK, sides=5, dens=0.5)
    return p


# ---------- 매다는 장식. 원점은 고리 꼭대기이고 아래로 드리운다 ----------
def _hook(p, y):
    p.lathe([(0.0046, y - 0.0058), (0.0046, y - 0.0006), (0.0, y)], CAP_GOLD, sides=5, dens=0.8)
    ring = [(cos(a / 10 * 2 * pi) * 0.0030, sin(a / 10 * 2 * pi) * 0.0030, 0) for a in range(10)]
    p.tube(ring, 0.0006, CAP_GOLD, (0, y + 0.0028, 0), low=False, bend=0, closed=True)


def orb(name, look, r=0.0265, low=(9, 6), squash=1.0):
    def make():
        p = Prop(name, extrude=0.004, lod1=0.5)
        p.add(ball(r, squash, low=low), look, (0, -0.0075 - r * squash, 0), dens=0.9)
        _hook(p, -0.0028)
        return p
    return make


def drop():
    p = Prop('orn_drop', extrude=0.004, lod1=0.5)
    p.lathe([(0.0, -0.092), (0.003, -0.084), (0.010, -0.066), (0.0185, -0.046), (0.0205, -0.034), (0.0165, -0.019), (0.006, -0.009), (0.0, -0.0075)], GLASS_TEAL, sides=10, dens=0.9)
    for y, r in ((-0.050, 0.0174), (-0.026, 0.0196)):
        p.lathe([(r - 0.0006, y - 0.0022), (r + 0.0009, y), (r - 0.0002, y + 0.0022)], GLITTER_GOLD, low=False)
    _hook(p, -0.0028)
    return p


def felt_star():
    p = Prop('orn_star', extrude=0.004, lod1=0.5)
    p.add(cushion(star(0.032, 0.0155), 0.0120, round_at=0.008, fine=0.0022, rough=0.014), FELT_CREAM, (0, -0.035, 0), dens=0.9)
    ring = [(x * 0.80, y * 0.80, 0.0052) for x, y in star(0.032, 0.0155)]
    p.tube(ring, 0.0007, RIBBON_RED, (0, -0.035, 0), low=False, bend=0.003, closed=True)
    p.tube([(0, 0.0, 0), (0, -0.006, 0)], 0.0008, RIBBON_RED, sides=4, dens=0.4)
    return p


def topper():
    """나무 꼭대기의 별. 원점은 별의 아래 끝이다"""
    p = Prop('topper', extrude=0.005, lod1=1.0, swing=12)
    p.add(faceted_star(0.066, 0.029, 0.032), STAR_GOLD, (0, 0.062, 0), dens=1.0)
    p.lathe([(0.0085, -0.030), (0.0100, -0.010), (0.0065, 0.016)], CAP_GOLD, sides=7, dens=0.6)
    return p


def pinecone():
    p = Prop('pinecone', extrude=0.002, lod1=0.6, swing=20)
    p.lathe([(0.0, -0.045), (0.0085, -0.040), (0.0115, -0.026), (0.0080, -0.008), (0.0, 0.0)], CONE, sides=6, dens=0.5)
    p.add(scales([(0.0095, -0.0420), (0.0150, -0.0355), (0.0180, -0.0275), (0.0172, -0.0195), (0.0135, -0.0120), (0.0085, -0.0060)], 7), CONE_TIP, dens=1.0)
    return p


def core():
    """나무 속을 채우는 어두운 덩어리. 잎 사이로 뒤가 비치지 않게 한다. 높이와 반지름이 1이라 늘려서 쓴다"""
    p = Prop('core', extrude=0.05, lod1=1.0)
    p.lathe([(0.55, 0.0), (1.0, 0.04), (0.74, 0.26), (0.80, 0.28), (0.52, 0.52), (0.56, 0.54), (0.28, 0.78), (0.0, 1.0)], NEEDLE_DARK, sides=9, dens=0.02)
    return p


def berries():
    p = Prop('berries', extrude=0.003, lod1=0.5)
    p.add(ball(0.0062, low=(7, 5)), BERRY_FRUIT, [(0.0, 0.004, 0.004), (0.0098, 0.0, 0.002), (0.0030, -0.0095, 0.004)], dens=1.2)
    return p


def candy_small():
    p = Prop('orn_candy', extrude=0.003, lod1=0.5)
    line = [(x - 0.0165, y - 0.072, z) for x, y, z in candy_cane(0.072, 0.0036, 0.0125)]
    p.tube(line, 0.0040, CANDY, (0.004, 0, 0), sides=6, bend=0.006, steps=1, dens=0.9)
    return p


def bow_big():
    """리스와 가랜드의 리본. 앞이 +z, 원점은 매듭"""
    p = Prop('bow_big', extrude=0.005, lod1=0.5)
    from mathutils import Euler, Matrix
    front = Euler((pi / 2, 0, 0)).to_matrix().to_4x4()
    loop = [(0, 0.05, 0), (0.42, 0.36, 0), (0.86, 0.44, 0), (1.06, 0.24, 0), (0.92, -0.06, 0), (0.45, -0.10, 0), (0.02, 0.0, 0)]
    size, width = 0.062, 0.030
    path = [(a * size, 0.010 + 0.0, b * size) for a, b, _ in loop]
    # 고리의 폭이 앞뒤로 서고, 고리 안쪽이 위에서 살짝 보인다
    for half in (0, pi):
        p.add(strip([(a * size, b * size, 0) for a, b, _ in loop], width, thick=0.0016, cup=0.002, low=12, narrow=lambda t: 0.5 + 0.5 * min(1.0, sin(t * pi) * 1.6)), RIBBON_RED, Matrix.Translation((0, 0, 0.012)) @ Euler((0.35, half, 0)).to_matrix().to_4x4(), dens=0.9)
    for s in (1, -1):
        p.add(strip([(0, 0, 0.010), (s * 0.014, -0.030, 0.014), (s * 0.026, -0.066, 0.006), (s * 0.042, -0.100, 0.008)], width * 0.9, axis=(1, 0.25 * s, 0.1), thick=0.0014, low=5), RIBBON_RED, dens=0.9)
    p.box(0.022, 0.022, 0.024, RIBBON_RED, (0, 0, 0.012), bevel=0.009, seg=6, dens=0.9)
    return p


ORNAMENTS = [orb('orn_red', GLASS_RED), orb('orn_gold', GLASS_GOLD), orb('orn_cream', GLASS_CREAM), orb('orn_teal', GLASS_TEAL, 0.0235), orb('orn_band', GLASS_BAND, 0.0285), orb('orn_glitter', GLITTER_GOLD, 0.0215), drop, felt_star, topper, pinecone, berries, candy_small, bow_big, core]
PROPS = [mug, cookies, snow_globe, lantern, snowman, candy_canes, mini_pot]

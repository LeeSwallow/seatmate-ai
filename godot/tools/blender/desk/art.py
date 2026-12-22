"""물건에 얹을 그림을 모두 그린다. 글과 그림은 전부 새로 지었고 실제 학교, 책, 회사와 상관없다.

uv run --no-project --python C:/Python314/python.exe --with pillow --with numpy python art.py [이름...]
"""
import math
import sys

import spec
from pen import Paper, darker, fade, mix

RED, BLUE, PENCIL, BLACK, CORAL = '#d6323c', '#3c55a0', '#6b7280', '#2e323c', spec.CORAL
WHITE = '#fdfbf6'
MADE = {}


def art(fn):
    MADE[fn.__name__] = fn
    return fn


def full(c):
    return (*mix(c, c, 0), 255)


# ---------- 되풀이되는 표식 ----------
def leaf(p, x, y, s, color='#ffffff', line=False):
    """은행잎"""
    fan = []
    for i in range(41):
        a = math.radians(-155 + 130 * i / 40)
        r = s * (1 + 0.045 * math.cos(i * 1.55))
        if 17 < i < 23:
            r *= 0.62 + 0.13 * abs(i - 20)
        fan.append((x + math.cos(a) * r, y + math.sin(a) * r))
    shape = [(x, y + s * 0.12), *fan]
    if line:
        h = p.relief()
        h.polygon([(q[0] * p.k, q[1] * p.k) for q in shape], fill=92)
        h.line([(x * p.k, y * p.k), ((x + s * 0.12) * p.k, (y + s * 0.62) * p.k)], fill=92, width=round(s * 0.09 * p.k))
        p.poly(shape, fade(color, 0.28))
        p.line([(x, y), (x + s * 0.12, y + s * 0.62)], fade(color, 0.28), s * 0.09)
    else:
        p.poly(shape, color)
        p.line([(x, y), (x + s * 0.05, y + s * 0.35), (x + s * 0.16, y + s * 0.66)], color, s * 0.08)
        for i in range(7, 34, 4):
            q = fan[i]
            p.line([(x, y - s * 0.1), (x + (q[0] - x) * 0.86, y + (q[1] - y) * 0.86)], darker(color, 0.9), s * 0.022)


def berry(p, x, y, s, body='#e4545f'):
    """딸기"""
    shape = []
    for i in range(48):
        a = i / 48 * 2 * math.pi
        u, v = math.cos(a), math.sin(a)
        shape.append((x + u * (0.86 - 0.3 * max(0, v) ** 1.4) * s, y + (v * 0.86 - 0.02 + 0.08 * max(0, v)) * s))
    p.poly(shape, body)
    for dx, dy in ((-0.4, -0.2), (0.02, -0.28), (0.44, -0.2), (-0.22, 0.12), (0.22, 0.12), (0, 0.46)):
        p.disc(x + dx * s, y + dy * s, s * 0.055, '#fbe7b8', ry=s * 0.085)
    for a in (-150, -120, -90, -60, -30):
        r = math.radians(a)
        p.poly([(x - math.sin(r) * s * 0.13, y - 0.62 * s + math.cos(r) * s * 0.13), (x + math.cos(r) * s * 0.56, y - 0.5 * s + math.sin(r) * s * 0.36), (x + math.sin(r) * s * 0.13, y - 0.62 * s - math.cos(r) * s * 0.13)], '#5f9a62')


# ---------- 태블릿과 덮개 ----------
def folio(name, w, h, r, inset=3.6, mark=None):
    p = Paper(name, w, h, 6)
    p.stitch(inset, max(0.8, r - inset), '#ffffff')
    if mark:
        leaf(p, *mark, line=True)
    p.save()


@art
def folios():
    folio('leg', 286, spec.LEG - 3, 4, mark=(143, 58, 15))
    folio('plate', 286, spec.PLATE_TO - spec.PLATE_FROM, 5)
    folio('bottom', spec.BASE_W, spec.BASE_D, 8)


@art
def deck():
    """받침 윗면. 글쇠의 글자와 홈. 흰색으로 그리고 색은 재질에서 고른다"""
    p = Paper('deck', spec.BASE_W, spec.BASE_D, 9)
    ink = '#ffffff'
    for name, second, x, d, w, h in spec.keys():
        cx, cy = x + spec.BASE_W / 2, d
        if name in ('left', 'right', 'updown'):
            def tri(dx, dy, a):
                p.poly([(cx + dx + math.cos(math.radians(a + t)) * 1.5, cy + dy + math.sin(math.radians(a + t)) * 1.5) for t in (0, 120, 240)], ink)
            if name == 'updown':
                tri(0, -2.6, -90)
                tri(0, 2.6, 90)
                p.line([(cx - w / 2 + 1, cy), (cx + w / 2 - 1, cy)], fade(ink, 0.5), 0.25)
            else:
                tri(0, 0, 180 if name == 'left' else 0)
        elif len(name) > 1:
            left = x < 0
            p.text(cx - w / 2 + 2.2 if left else cx + w / 2 - 2.2, cy + (h / 2 - 2.6), name, 2.3, ink, 'round', 'lm' if left else 'rm')
        elif name:
            hangul = bool(second) and second >= 'ㄱ'
            p.text(cx - w / 2 + 2.4 if hangul else cx, cy - (h * 0.17 if second and h > 11 else 0), name, 3.5 if h > 11 else 3.0, ink, 'round_b' if hangul else 'round', 'lm' if hangul else 'mm')
            if hangul:
                p.text(cx + w / 2 - 2.4, cy + h * 0.2, second, 3.0, ink, 'round', 'rm')
            elif second and h > 11:
                p.text(cx, cy + h * 0.24, second, 2.6, ink, 'round', 'mm')
    # 화면이 꽂히는 홈
    p.relief().rounded_rectangle(p.px(9, spec.GAP_STAND - 1.6, spec.BASE_W - 9, spec.GAP_STAND + 6.6), round(1.5 * p.k), fill=70)
    p.save(soften=0.1)


@art
def sticker():
    """하린의 태블릿 다리에 붙은 스티커"""
    p = Paper('sticker', 46, 30, 12)
    p.disc(14, 15, 12.6, WHITE)
    p.disc(14, 15, 11.4, '#fbe3a6')
    leaf(p, 14, 19.5, 10, '#e9b23c')
    p.rect(27, 6, 18, 18, WHITE, 5)
    berry(p, 36, 15.6, 5.8)
    p.save()


# ---------- 논문 초안과 자료 ----------
def sheet(name, w=210, h=297, tint=WHITE, ppmm=6):
    return Paper(name, w, h, ppmm, fill=full(tint), seed=sum(map(ord, name)))


def thesis_page(name, number):
    p = sheet(name)
    p.text(24, 17, '졸업논문 초안 3', 3.1, '#8a8f99', 'serif')
    p.text(186, 17, '서하린', 3.1, '#8a8f99', 'serif', 'rm')
    p.line([(24, 21), (186, 21)], '#c9ccd2', 0.18)
    p.text(105, 284, number, 3.4, '#8a8f99', 'serif', 'mm')
    return p


@art
def thesis():
    p = thesis_page('thesis_1', '1')
    para = dict(size=4.0, color=BLACK, lead=1.8, indent=4)
    p.text(105, 41, '(제목 미정)', 7.6, BLACK, 'serif_b', 'mm')
    p.text(105, 52, '함께 앉아 공부하는 공간에 대하여', 4.0, '#4a4f5b', 'serif', 'mm')
    p.text(24, 72, '1. 서론', 5.4, BLACK, 'serif_b')
    y = p.block(24, 84, 162, '혼자 있을 때보다 누군가 곁에 있을 때 일이 더 잘된다고 말하는 사람이 많다. 도서관이나 카페에 자리를 잡는 까닭을 물으면, 조용해서라는 대답보다 다들 하고 있어서라는 대답이 먼저 나온다. 말을 걸지 않아도 옆자리가 비어 있지 않다는 사실만으로 책을 덮는 시각이 늦어진다는 것이다.', **para)
    y = p.block(24, y + 1, 162, '이 글은 그 차이가 어디에서 오는지를 묻는다. 같은 공간을 쓰는 사람들은 서로를 지켜보지 않으면서도 서로가 있다는 것을 안다. 이 느슨한 약속이 집중을 돕는다면, 그 힘은 감시가 아니라 안심에 가까울 것이다. 연구는 한 학기 동안 세미나실의 자리를 기록하는 방법으로 진행하였다.', **para)
    p.text(24, y + 8, '1.1 연구의 질문', 4.6, BLACK, 'serif_b')
    y2 = y + 19
    for i, s in enumerate(('옆자리에 사람이 있으면 집중하는 시간이 길어지는가?', '그 사람이 아는 사람일 때와 모르는 사람일 때는 어떻게 다른가?', '말을 거는 것은 방해인가, 쉬는 때를 알려 주는 신호인가?')):
        p.text(31, y2 + i * 7.6, f'{i + 1})  {s}', 4.0, BLACK, 'serif')
    y3 = p.block(24, y2 + 26, 162, '첫째 질문에는 앉아 있던 시간과 실제로 글을 쓴 시간을 나누어 답한다. 둘째와 셋째 질문에는 기록과 짧은 면담을 함께 쓴다. 대답은 숫자보다 이야기에 가까울 수 있다. 그래도 매일 같은 자리에서 모은 기록이라면 다음 연구의 출발점은 될 수 있을 것이다.', **para)
    p.text(24, y3 + 8, '1.2 글의 순서', 4.6, BLACK, 'serif_b')
    p.block(24, y3 + 19, 162, '2장에서는 자리를 기록한 방법을, 3장에서는 한 학기 동안의 변화를 적는다. 4장에서는 옆자리라는 거리가 왜 알맞았는지를 생각해 본다.', **para)
    p.grain()
    # 빨간 펜
    p.ring(105, 41, 27, 7.5, RED, 0.75)
    p.hand(139, 34, '제목부터 정합시다!', 7.4, RED, tilt=-5, bold=0.05)
    p.wave(96, 185, 101.4, RED, 0.55)
    p.hand(187, 97, '출처', 6.6, RED, bold=0.05)
    p.stroke([(24.5, 131.2), (44, 130.8), (70, 131.4)], RED, 0.65)
    p.hand(48, 136.4, '안심? 뜻을 먼저 풀어 쓰기', 6.0, RED, tilt=1, bold=0.04)
    p.stroke([(18, 176), (15.5, 177), (15.5, 201), (18, 202)], RED, 0.6)
    p.hand(5, 190, '좋음', 7.0, RED, tilt=-8, bold=0.06)
    p.arrow([(172, 191), (186, 197), (188, 211)], RED, 0.6)
    p.hand(158, 217, '표본은 몇 명?', 6.4, RED, tilt=-3, bold=0.04)
    p.stroke([(28, 246), (31, 250.5), (40, 238)], RED, 0.85)
    p.save()

    p = thesis_page('thesis_2', '2')
    p.text(24, 38, '2. 방법', 5.4, BLACK, 'serif_b')
    y = p.block(24, 50, 162, '세미나실의 창가 자리에서 열두 주 동안 앉은 시각과 일어난 시각을 적었다. 쉬는 시간은 따로 재고, 말을 나눈 횟수는 공책에 바를 정자로 남겼다. 기록은 매주 금요일에 옮겨 적었다.', **para)
    x0, y0, w, h = 40, y + 10, 130, 74
    p.rect(x0 - 8, y0 - 6, w + 16, h + 14, '#f7f5f0', 2)
    for i in range(5):
        p.line([(x0, y0 + h * i / 4), (x0 + w, y0 + h * i / 4)], '#d5d7db', 0.18)
    for i, (a, b) in enumerate(zip((22, 25, 21, 28, 24, 26), (27, 33, 38, 41, 47, 52))):
        for j, (v, c) in enumerate(((a, '#b9c0cc'), (b, '#e08c7d'))):
            p.rect(x0 + 8 + i * 20.5 + j * 6.6, y0 + h - v / 60 * h, 5.8, v / 60 * h, c)
    p.line([(x0, y0 + h), (x0 + w, y0 + h)], '#5d6470', 0.35)
    p.text(105, y0 + h + 15, '그림 1. 혼자 앉은 날과 함께 앉은 날의 집중 시간', 3.7, BLACK, 'serif', 'mm')
    y = p.block(24, y0 + h + 28, 162, '함께 앉은 날의 막대는 뒤로 갈수록 길어진다. 다만 같은 기간에 과제도 늘었으므로 그 몫을 덜어 내야 한다. 날씨와 요일은 큰 차이를 만들지 않았고, 창가 자리의 햇빛은 오후 세 시를 지나면 졸음을 불렀다.', **para)
    p.text(24, y + 8, '2.1 기록에서 뺀 것', 4.6, BLACK, 'serif_b')
    p.block(24, y + 19, 162, '간식을 나눈 시간은 쉬는 시간으로 보았다. 자판기 앞에서 고른 시간도 마찬가지다. 비 오는 날의 결석은 기록하지 않았다.', **para)
    p.grain()
    p.hand(9, y0 + 34, '축 이름!', 6.6, RED, tilt=-12, bold=0.05)
    p.ring(x0 + 114, y0 + h - 34, 13, 34, RED, 0.7)
    p.arrow([(x0 + 126, y0 + 6), (x0 + 142, y0 - 3)], RED, 0.6)
    p.hand(x0 + 118, y0 - 9, '왜 여기만?', 6.4, RED, bold=0.05)
    p.wave(60, 132, y - 18, RED, 0.5)
    p.save()


@art
def handout():
    """세미나 자료. 형광펜과 연필 메모"""
    p = sheet('handout', tint='#fbfaf5')
    p.rect(0, 0, 210, 25, '#e7ecef')
    p.text(20, 12.5, '세미나 7주차', 5.4, '#33475a', 'round_b')
    p.text(190, 12.5, '자료 읽기', 4.2, '#5a6d7e', 'round', 'rm')
    pages = (
        ('관찰 기록을 쓰는 법', ('본 것과 짐작한 것을 다른 줄에 적는다', '시각을 먼저 쓰고 일을 나중에 쓴다', '같은 자리에서 여러 번 본다', '빠뜨린 것도 기록이다')),
        ('질문을 고치는 법', ('답이 예, 아니오로 끝나면 다시 묻는다', '한 문장에 질문은 하나만', '왜보다 어떻게를 먼저 묻는다', '마지막 질문은 비워 둔다')),
    )
    for k, (title, lines) in enumerate(pages):
        y = 36 + k * 116
        p.rect(20, y, 170, 104, '#ffffff', 3, '#b9c4cd', 0.35)
        p.rect(20, y, 5, 104, '#5b8793' if k == 0 else '#c98a4b', 1.5)
        p.text(34, y + 14, title, 6.6, '#27323f', 'round_b')
        for i, s in enumerate(lines):
            p.disc(37, y + 33 + i * 14, 1.0, '#7d8b99')
            p.text(42, y + 33 + i * 14, s, 5.0, '#333b47', 'round')
        p.text(184, y + 98, f'{13 + k}', 3.2, '#9aa5af', 'round', 'rm')
    p.grain()
    for x, y, c in ((137, 69, '#fff27a'), (111, 97, '#fff27a'), (120, 199, '#ffc6d4'), (124, 185, '#c4f0cf')):
        p.marker(41, x, y, c, 6.0)
    p.hand(140, 82, '시각 먼저!', 7.0, PENCIL, tilt=-6)
    p.arrow([(139, 83), (128, 83.5), (119, 83)], PENCIL, 0.4)
    p.stroke([(42, 217.6), (98, 217)], BLUE, 0.6)
    p.hand(112, 213, '교수님이 두 번 강조', 6.6, BLUE, tilt=-2)
    p.ring(37, 199, 3.2, 3.2, BLUE, 0.5)
    p.hand(28, 268, '발표 순서: 나 다음이 하린', 7.4, PENCIL, tilt=-1)
    p.save()


# ---------- 공책 ----------
def ruled(name, w=182, h=257, tint='#fffdf6'):
    p = sheet(name, w, h, tint)
    y = 27.0
    while y < h - 9:
        p.line([(13, y), (w - 7, y)], '#c8d3dc', 0.16)
        y += 7.5
    p.line([(26, 6), (26, h - 6)], '#eeb4b0', 0.2)
    for i in range(34):  # 스프링이 지나는 구멍
        p.rect(3.0, 8 + i * 7.2, 3.9, 3.9, '#5c5348', 0.7)
    p.text(w - 9, 13, '날짜', 2.8, '#a9b3bc', 'round', 'rm')
    p.grain(2)
    return p


@art
def note_mine():
    """내 공책. 아래쪽은 비어 있다"""
    p = ruled('note_mine')

    def row(i):
        return 27 + 7.5 * i - 2.8

    p.hand(30, 15, '세미나 7주차', 9.6, BLACK, bold=0.05)
    p.stroke([(30, 20.5), (62, 20), (79, 20.6)], '#e0a83c', 0.9)
    for i, (s, done) in enumerate((('자료 13쪽까지 읽기', 1), ('질문 두 개 적어 가기', 1), ('하린 초안 읽고 말해 주기', 0))):
        y = row(2 + i)
        p.stroke([(30, y - 1.6), (33.4, y - 1.7), (33.5, y + 1.7), (30.1, y + 1.7), (30, y - 1.6)], BLACK, 0.35, 0.05)
        if done:
            p.stroke([(30.6, y - 0.2), (31.8, y + 1.3), (35.2, y - 3)], CORAL, 0.7, 0.05)
        p.hand(37, y, s, 7.2, BLUE)
    p.hand(28, row(6), '기록하는 법', 7.8, BLACK, bold=0.03)
    for i, s in enumerate(('본 것 / 짐작한 것을 나누기', '시각 먼저, 일은 나중', '빠뜨린 것도 기록')):
        p.hand(33, row(7 + i), s, 7.2, BLUE)
    p.arrow([(82, row(9)), (100, row(9) - 1), (112, row(8) + 1)], PENCIL, 0.45)
    p.hand(114, row(8), '이거 좋다', 7.0, PENCIL)
    # 자리 그림
    x, y = 120, row(12)
    p.stroke([(x, y), (x + 40, y + 0.6), (x + 40.4, y + 17), (x + 0.4, y + 16.5), (x, y)], PENCIL, 0.4)
    p.ring(x + 12, y + 23, 4.2, 4.2, PENCIL, 0.4)
    p.ring(x + 28, y + 23, 4.2, 4.2, CORAL, 0.5)
    p.hand(x + 0.5, y + 23.5, '나', 5.6, PENCIL)
    p.hand(x + 34, y + 24.5, '하린', 5.6, CORAL)
    p.hand(x + 15, y + 8, '창가', 6.0, PENCIL)
    p.hand(28, row(12), '다음 주: 초안 발표', 7.2, BLUE)
    p.ring(48, row(12), 23, 4.4, CORAL, 0.6)
    p.save()


@art
def note_harin():
    """하린의 공책. 글씨가 가지런하고 귀퉁이에 낙서가 있다"""
    p = ruled('note_harin', tint='#fffcf8')

    def row(i):
        return 27 + 7.5 * i - 2.6

    ink = '#40405c'
    p.marker(29, 87, 16, '#ffd9dd', 6)
    p.hand(30, 15, '7주차: 관찰과 기록', 6.6, ink, 'neat', loose=0.4, bold=0.05)
    lines = [('1. 본 것과 짐작한 것', 0), ('본 것: 창가 사람이 하품을 세 번 했다', 1), ('짐작: 어제 늦게 잤다', 1), ('섞어 쓰면 나중에 못 고친다', 1), ('', 0), ('2. 시각을 먼저 쓴다', 0), ('14:10 비가 그침', 1), ('14:25 옆자리 커피 두 잔째', 1), ('14:40 나도 한 잔', 1), ('', 0),
             ('3. 같은 자리에서 여러 번', 0), ('한 번 본 것은 우연일 수 있다', 1), ('열두 번 보면 버릇이다', 1), ('', 0), ('질문', 0), ('옆에 있으면 왜 덜 졸릴까', 1), ('세어 볼 수 있는 것부터', 1)]
    for i, (s, deep) in enumerate(lines):
        if s:
            p.hand(29 if not deep else 36, row(2 + i), s, 5.3 if deep else 5.7, ink if deep else '#c75f6d', 'neat', loose=0.35, bold=0.0 if deep else 0.05)
        if deep:
            p.disc(32.6, row(2 + i), 0.55, '#c75f6d')
    p.marker(36, 92, row(14), '#fff0a0', 5)
    p.stroke([(36, row(18) + 3), (92, row(18) + 2.8)], '#c75f6d', 0.5)
    # 귀퉁이 낙서: 화분 교수님
    x, y, pc = 142, 196, '#6c6f86'
    p.stroke([(x - 9, y), (x + 9, y), (x + 7, y + 15), (x - 7, y + 15), (x - 9, y)], pc, 0.45)
    for a in (-60, -30, 0, 30, 60):
        r = math.radians(a - 90)
        p.stroke([(x, y), (x + math.cos(r + 0.16) * 9, y + math.sin(r + 0.16) * 9), (x + math.cos(r) * 18, y + math.sin(r) * 17), (x + math.cos(r - 0.2) * 9, y + math.sin(r - 0.2) * 9), (x, y)], '#6f9a78', 0.45)
    for d in (-3, 3):
        p.ring(x + d, y + 6, 2.2, 2.2, pc, 0.35)
        p.disc(x + d, y + 6, 0.5, pc)
    p.stroke([(x - 0.8, y + 6), (x + 0.8, y + 6)], pc, 0.35)
    p.stroke([(x - 2.4, y + 10.6), (x, y + 11.6), (x + 2.4, y + 10.6)], pc, 0.4)
    p.hand(x - 17, y + 22, '물 드렸음', 6.0, pc, tilt=-3)
    berry(p, 163, 226, 5, '#ee9aa2')
    p.save()


@art
def note_folded():
    """접어 둔 쪽지의 바깥 면"""
    p = Paper('note_folded', 90, 104, 8, fill=full('#f8eab2'))
    for i in range(12):
        p.line([(3, 6 + i * 8), (87, 6 + i * 8)], '#e2cf8c', 0.2)
    p.grain(2)
    p.hand(45, 78, '아직 펴지 마!', 11, '#5b5470', tilt=-4, bold=0.06, anchor='m')
    p.stroke([(24, 88), (45, 86.5), (66, 87.4)], CORAL, 0.8)
    p.save()


def memo(name, color, lines, ink, extra=None, size=9.0):
    p = Paper(name, 50, 50, 12, fill=full(color), seed=len(name) * 7)
    p.rect(0, 0, 50, 9, fade('#000000', 0.035))
    p.grain(2)
    for i, s in enumerate(lines):
        p.hand(5, 15 + i * 9.6, s, size, ink, tilt=-2, bold=0.04)
    if extra:
        extra(p)
    p.save()


@art
def memos():
    brown = '#5a3f4a'
    memo('memo_yellow', '#f7dd7c', ('금요일 4시', '세미나 발표!'), '#4a4458', lambda p: p.stroke([(5, 31), (24, 30), (42, 31)], CORAL, 0.8))
    memo('memo_coral', '#f4b8a8', ('교수님', '물 드리기'), brown, lambda p: (p.ring(37, 37, 6, 6, brown, 0.5), p.disc(35, 36, 0.6, brown), p.disc(39, 36, 0.6, brown), p.stroke([(34.6, 39.4), (37, 40.8), (39.6, 39.4)], brown, 0.5)))
    memo('memo_mint', '#aed6bd', ('제목 정하기', '제목 정하기', '제목...'), '#3c5850', size=8.2)


# ---------- 책 ----------
def spine(name, h, t, color, title, ink, band):
    p = Paper(name, h, t, 5, fill=full(color))
    p.rect(8, 0, 3, t, band)
    p.rect(h - 11, 0, 3, t, band)
    p.text(24, t / 2, title, min(t * 0.5, 9), ink, 'round_eb')
    p.text(h - 18, t / 2, '은행숲', 4.4, ink, 'round_b', 'rm')
    p.save()


@art
def books():
    # 1. 창가의 찻잔 두 개
    w, h, t = 182, 252, 24
    p = Paper('book_a', w, h, 5, fill=full('#2f5f63'))
    p.rect(0, 0, 12, h, darker('#2f5f63', 0.86))
    p.rect(30, 84, 134, 112, '#f4e6c8', 3)
    p.rect(35, 89, 124, 102, '#8fc0c4', 1.5)
    p.disc(128, 118, 13, '#f8dca0')
    p.poly([(35, 191), (35, 160), (60, 146), (88, 158), (116, 142), (159, 160), (159, 191)], '#4d8688')
    p.poly([(35, 191), (35, 174), (74, 166), (120, 176), (159, 168), (159, 191)], '#36686c')
    p.rect(95.6, 89, 2.8, 102, '#f4e6c8')
    for x, c in ((66, '#e2836f'), (126, '#f3efe4')):
        p.rect(x - 10, 173, 20, 18, c, 3)
        p.disc(x + 11.5, 181, 4.2, None, c, 1.8)
    p.text(30, 34, '관찰과 기록', 15.5, '#fdf4e0', 'round_eb')
    p.text(30, 53, '한자리에서 오래 보는 연구', 6.4, '#b9d6d3', 'round')
    p.line([(30, 64), (62, 64)], '#e8b75a', 1.2)
    p.text(30, 232, '은행숲 출판', 5.0, '#b9d6d3', 'round_b')
    p.save()
    spine('spine_a', h, t, '#2f5f63', '관찰과 기록', '#fdf4e0', '#e8b75a')

    # 2. 동그라미로 센 하루
    w, h, t = 170, 240, 19
    p = Paper('book_b', w, h, 5, fill=full('#f2ead9'))
    p.rect(0, 0, 11, h, darker('#f2ead9', 0.93))
    for i, (n, m) in enumerate(((3, 5), (5, 6), (4, 4), (7, 7), (6, 8), (8, 9), (9, 10), (7, 11))):
        for j in range(12):
            on = j < m
            p.disc(33 + i * 15.5, 206 - j * 9.6, 3.5 if on else 1.3, ('#e2836f' if j < n else '#e8b75a') if on else '#d8ccb4')
    p.text(27, 30, '숫자로 읽는', 9.4, '#7b6f5d', 'round_b')
    p.text(27, 47, '하루', 19, '#3f4660', 'round_eb')
    p.text(27, 65, '처음 만나는 통계', 6.0, '#7b6f5d', 'round')
    p.text(27, 224, '은행숲 출판', 4.8, '#7b6f5d', 'round_b')
    p.save()
    spine('spine_b', h, t, '#f2ead9', '숫자로 읽는 하루', '#3f4660', '#e2836f')

    # 3. 원고지와 연필
    w, h, t = 152, 218, 16
    p = Paper('book_c', w, h, 5, fill=full('#e0ab45'))
    p.rect(0, 0, 10, h, darker('#e0ab45', 0.9))
    for r in range(9):
        for c in range(9):
            p.rect(24 + c * 12.4, 84 + r * 12.4, 11.4, 11.4, None, 0.8, '#f6dca2', 0.5)
    for c, ch in enumerate('첫문장은나중에'):
        p.text(24 + c * 12.4 + 5.7, 84 + 5.9, ch, 8.2, '#4a3a22', 'serif_b', 'mm')
    a = math.radians(-38)

    def q(u, v):
        return (96 + math.cos(a) * u - math.sin(a) * v, 146 + math.sin(a) * u + math.cos(a) * v)

    p.poly([q(-34, -5), q(46, -5), q(46, 5), q(-34, 5)], '#3f7477')
    p.poly([q(-34, -5), q(46, -5), q(46, -1.8), q(-34, -1.8)], '#55898b')
    p.poly([q(-34, -5), q(-50, 0), q(-34, 5)], '#f3dcb8')
    p.poly([q(-44.5, -1.7), q(-50, 0), q(-44.5, 1.7)], '#33302e')
    p.poly([q(46, -5), q(53, -5), q(53, 5), q(46, 5)], '#e9e4da')
    p.poly([q(53, -5), q(61, -5), q(61, 5), q(53, 5)], '#e2836f')
    p.text(24, 32, '논문의 문장', 14.0, '#3a2f1d', 'round_eb')
    p.text(24, 49, '고칠수록 짧아지는 글쓰기', 5.6, '#6d5529', 'round_b')
    p.text(24, 205, '은행숲 출판', 4.6, '#6d5529', 'round_b')
    p.save()
    spine('spine_c', h, t, '#e0ab45', '논문의 문장', '#3a2f1d', '#3f7477')

    p = Paper('page_edge', 60, 24, 8, fill=full('#f1e7d3'), seed=5)
    r = p.relief()
    for i in range(46):
        y = 0.3 + i * 0.52 + p.rnd.uniform(-0.12, 0.12)
        p.line([(0, y), (60, y)], fade('#8c7a5c', p.rnd.uniform(0.12, 0.45)), p.rnd.uniform(0.06, 0.16))
        r.line(p.px(0, y, 60, y), fill=100, width=2)
    p.save()


@art
def binder():
    w, h = 232, 310
    p = Paper('binder_front', w, h, 4)
    p.rect(58, 60, 116, 62, WHITE, 3)
    p.rect(61, 63, 110, 56, None, 2, '#7fae86', 0.6)
    p.text(116, 81, '세미나 자료', 11, '#39503e', 'round_eb', 'mm')
    p.line([(74, 92), (158, 92)], '#7fae86', 0.5)
    p.hand(116, 105, '2학기   서하린', 10, '#4a4458', tilt=-1, anchor='m')
    p.relief().line(p.px(9, 0, 9, h), fill=90, width=round(1.2 * p.k))
    p.save()
    p = Paper('binder_spine', h, 36, 4)
    p.rect(60, 8, 120, 20, WHITE, 2)
    p.text(120, 18, '세미나 자료', 9, '#39503e', 'round_b', 'mm')
    p.disc(262, 18, 9.2, '#2f3a33')
    p.disc(262, 18, 9.2, None, '#cfd5dc', 1.6)
    p.save()


# ---------- 마실 것 ----------
@art
def cup():
    """골판지 띠와 가게 표시. 가게 이름은 지어낸 것이다"""
    w, h = 252, 52
    p = Paper('cup_sleeve', w, h, 7, fill=full('#c99a68'), seed=9)
    for i in range(w // 2):
        p.line([(i * 2 + 1, 0), (i * 2 + 1, h)], fade('#8a5f38', 0.10), 0.5)
    r = p.relief()
    for i in range(w):
        r.line(p.px(i * 2.6, 0, i * 2.6, h), fill=100, width=round(0.9 * p.k))
    p.grain(5)
    for x in (w * 0.25, w * 0.75):
        p.disc(x, h / 2, 19.5, '#fbf3e4')
        p.disc(x, h / 2, 17.6, None, '#7a4d33', 0.6)
        p.disc(x, h / 2 - 4, 7.2, '#e8b75a')
        p.rect(x - 9.5, h / 2 - 2.5, 19, 9.5, '#7a4d33', 3)
        p.rect(x - 9.5, h / 2 - 2.5, 19, 3, '#7a4d33')
        p.disc(x + 10.6, h / 2 + 1.6, 2.7, None, '#7a4d33', 1.1)
        p.text(x, h / 2 + 11.4, '느린오후', 4.6, '#7a4d33', 'round_eb', 'mm')
    p.save()
    p = Paper('cup_body', 270, 122, 4)
    p.rect(0, 0, 270, 7, '#e2836f')
    p.save()


def can(name, base, fruit):
    w, h = 168, 92
    p = Paper(name, w, h, 8, fill=full(base), seed=3)
    p.rect(0, 5, w, 1.6, WHITE)
    p.rect(0, h - 6.6, w, 1.6, WHITE)
    for x in (w * 0.25, w * 0.75):
        fruit(p, x)
    p.save()


@art
def cans():
    def tangerine(p, x):
        p.disc(x, 38, 21, WHITE)
        p.disc(x, 38, 18.4, '#f3a648')
        for i in range(8):
            a, b = (i + 0.5) / 8 * 2 * math.pi, 0.33
            p.poly([(x + math.cos(t) * r, 38 + math.sin(t) * r) for t, r in ((a, 2.2), (a - b, 15.6), (a, 17), (a + b, 15.6))], '#fbc377')
        for dx, dy, r in ((25, 18, 2.4), (30, 27, 1.5), (-26, 24, 2.0), (-29, 46, 1.3), (27, 50, 1.9)):
            p.disc(x + dx, dy, r, fade(WHITE, 0.95))
        p.text(x, 69, '귤 소다', 9.6, WHITE, 'round_eb', 'mm')
        p.text(x, 78.5, '톡 쏘는 오후', 4.2, '#fde3c8', 'round_b', 'mm')

    def redbean(p, x):
        p.disc(x, 38, 21, '#f6e6cf')
        p.disc(x, 41, 15.5, '#7b3b36')
        p.disc(x, 38.5, 15.5, '#8f4a42', ry=11)
        for i in range(9):
            a, r = i * 2.4, 3.4 + (i % 4) * 2.4
            p.disc(x + math.cos(a) * r, 38.5 + math.sin(a) * r * 0.66, 2.1, '#6b2f2d', ry=1.6)
        for dx in (-5, 4):
            p.disc(x + dx, 36.6, 3.6, '#fdf8ee', ry=2.8)
        p.text(x, 69, '단팥죽', 9.6, '#f9ead3', 'round_eb', 'mm')
        p.text(x, 78.5, '따뜻하게 흔들어서', 4.0, '#e6bfa6', 'round_b', 'mm')

    can('can_tangerine', '#dd6f55', tangerine)
    can('can_redbean', '#5b2a33', redbean)


# ---------- 작은 소지품 ----------
@art
def id_card():
    w, h = 86, 54
    p = Paper('id_card', w, h, 12, fill=full('#fdfdfb'))
    p.rect(0, 0, w, 13, '#2f5f63')
    leaf(p, 8.4, 8.8, 5.0, '#f0c25a')
    p.text(15.5, 6.8, '은행숲대학교', 5.0, '#ffffff', 'round_eb')
    p.text(w - 4, 7.0, '학생증', 3.6, '#cfe2df', 'round_b', 'rm')
    # 사진 자리의 그림: 갈색 단발
    x, y, hair = 5, 17, '#4b2f2b'
    p.rect(x, y, 23, 29, '#dbe9ee', 1.5)
    cx, cy = x + 11.5, y + 13
    p.rect(cx - 8.6, cy - 8.8, 17.2, 17.5, hair, 7.5)
    p.rect(cx - 8, y + 21.6, 16, 7.4, '#2f3f66', 3)
    p.rect(cx - 2.2, cy + 5, 4.4, 6.5, '#f3cfb8', 1.5)
    p.disc(cx, cy + 1.2, 6.1, '#fbdcc8', ry=6.7)
    p.poly([(cx + a, cy + b) for a, b in ((-6.6, -1), (-6, -7), (0, -8.4), (6, -7), (6.6, -1), (3.4, -3.6), (1, -1.6), (-1.6, -3.8), (-4, -1.4))], hair)
    for d in (-2.6, 2.6):
        p.disc(cx + d, cy + 1.7, 0.75, '#5a3a30', ry=1.05)
    p.stroke([(cx - 1.4, cy + 4.7), (cx, cy + 5.2), (cx + 1.4, cy + 4.7)], '#c9705f', 0.35, 0.02)
    p.text(33, 22.5, '서하린', 6.4, '#27323f', 'round_eb')
    p.text(33, 28.6, 'SEO HARIN', 3.0, '#6c7a86', 'round_b')
    p.line([(33, 32.5), (81, 32.5)], '#d3dadd', 0.25)
    p.text(33, 37.4, '학부 4학년', 3.5, '#44515d', 'round')
    p.text(33, 43.0, '학번 0000-1204', 3.5, '#44515d', 'round')
    p.rect(0, 49.6, w, 4.4, '#e8b75a')
    p.save()

    p = Paper('lanyard', 80, 11, 10)
    for i in range(4):
        leaf(p, 10 + i * 20, 7.0, 3.6, '#f0c25a')
    for y in (0.7, 9.8):
        p.rect(0, y, 80, 0.5, fade('#ffffff', 0.45))
    p.save()


@art
def trinkets():
    p = Paper('candy', 40, 40, 12, fill=full('#fbdadd'))
    for i in range(-4, 9):
        p.poly([(i * 10, 0), (i * 10 + 4.6, 0), (i * 10 - 15.4, 40), (i * 10 - 20, 40)], '#f08b98')
    p.disc(20, 20, 10.5, WHITE)
    berry(p, 20, 20.8, 7.6)
    p.save()

    p = Paper('label_leaf', 24, 12, 14)  # 필통 앞면의 천 이름표
    leaf(p, 12, 9.0, 5.6, '#fdf6e2')
    p.save()

    p = Paper('hook', 46, 46, 12, fill=full('#f7f0e2'))
    p.disc(23, 23, 19.5, None, '#d9a441', 1.0)
    leaf(p, 23, 29.5, 14.5, '#eab744')
    p.save()

    p = Paper('earcase', 60, 48, 10)
    berry(p, 42, 31, 6.4)
    p.save()


# ---------- 회사 ----------
@art
def office():
    p = Paper('office_keys', 360, 125, 7)
    for name, x, y, w, h in spec.office_keys():
        p.text(x + 180, 62.5 - y, name, 5.0 if len(name) < 2 else 3.4, '#7d8694', 'round', 'mm')
    p.save()
    p = Paper('mug', 256, 88, 6)
    p.rect(0, 18, 256, 7, '#fbf3e4')
    for i in range(16):
        leaf(p, 8 + i * 16, 60, 6.4, '#fbf3e4')
    p.save()
    p = Paper('mat', 640, 250, 3)
    p.stitch(7, 7, '#d5dbe6', step=11, length=7.4, width=1.0)
    p.save()


# ---------- 켜 둔 화면 ----------
# 멀리서 비칠 때 쓴다. 가까이에서는 실제 화면(SubViewport)이 대신한다
W, H = spec.SCREEN_W, spec.SCREEN_H
TILES = ['#75819c', '#3a80ee', '#ee5f57', '#f5a638', '#3db872', '#ee5f93']


def window(p, x, y, w, h, a=0.86, r=4.0):
    p.rect(x, y, w, h, fade('#ffffff', a), r)


def desktop(name, colors):
    p = Paper(name, W, H, 4)
    p.glow(colors, vertical=False)
    p.rect(0, 0, W, 7.5, fade('#ffffff', 0.7))
    return p


def dock(p):
    window(p, W / 2 - 46, H - 17, 92, 14, a=0.72, r=5)
    for i, c in enumerate(TILES):
        p.rect(W / 2 - 42 + i * 14.4, H - 15, 10, 10, c, 2.8)
    p.save()


@art
def screens():
    dark = '#222b3a'
    p = desktop('screen_mine', ['#f3f8ff', '#d3e4ff', '#e0dafb', '#cdeeee'])
    p.text(5, 3.8, '대시보드', 3.4, dark, 'round_b')
    p.text(W - 5, 3.8, '오후 4:04', 3.4, dark, 'round', 'rm')
    window(p, 4, 11, 54, 44)
    p.text(8, 17, '집중할 일', 3.4, '#5a6474', 'round')
    p.rect(8, 40, 46, 10, '#1d63d8', 3)
    p.text(31, 45, '집중 시작', 4.0, '#ffffff', 'round_b', 'mm')
    for i, s in enumerate(('10분', '25분', '50분')):
        p.rect(8 + i * 15.6, 24, 14.6, 10, '#ffffff' if i == 1 else '#e7ecf4', 3)
        p.text(15.3 + i * 15.6, 29, s, 3.4, dark, 'round_b' if i == 1 else 'round', 'mm')
    window(p, 4, 59, 54, 18)
    p.text(16, 68, '음악 없음', 3.6, dark, 'round_b')
    p.poly([(8.5, 65), (8.5, 71), (13, 68)], dark)
    window(p, 62, 11, 74, 136)
    p.text(67, 18, '할 일', 4.2, dark, 'round_b')
    for i, s in enumerate(('논문 서론 쓰기', '세미나 발표 자료', '자료 13쪽까지 읽기', '하린 초안 읽기')):
        y = 29 + i * 11
        p.rect(67, y - 2.6, 5.2, 5.2, '#1d63d8' if i == 2 else None, 1.5, '#8b96a8', 0.4)
        p.text(76, y, s, 4.0, '#9aa4b4' if i == 2 else dark, 'round')
        p.line([(67, y + 5.5), (131, y + 5.5)], '#dfe5ee', 0.25)
    window(p, 140, 11, 62, 74)
    p.text(145, 18, '2026년 12월', 4.2, dark, 'round_b')
    for d in range(31):
        k = d + 2
        x, y = 148.5 + (k % 7) * 7.7, 30 + (k // 7) * 9.6
        if d == 21:
            p.disc(x, y, 3.8, '#1d63d8')
        p.text(x, y, str(d + 1), 3.2, '#ffffff' if d == 21 else '#3b4556', 'round', 'mm')
    window(p, 206, 11, 62, 74)
    p.text(211, 18, '오늘 집중 시간', 4.2, dark, 'round_b')
    p.text(211, 30, '75분', 8.6, dark, 'round_eb')
    for i, v in enumerate((14, 22, 9, 26, 18, 6, 24)):
        p.rect(212 + i * 7.6, 79 - v, 5, v, '#1d63d8' if i == 6 else '#b7c9e8', 1.4)
    window(p, 140, 89, 62, 58)
    p.text(145, 96, '예정', 4.2, dark, 'round_b')
    p.text(145, 107, '금요일 4시  세미나 발표', 3.6, '#4a5566', 'round')
    window(p, 206, 89, 62, 58)
    p.text(211, 96, '배경', 4.2, dark, 'round_b')
    for i, c in enumerate(('#f0a37c', '#7f8fa8', '#f4c9a0', '#5a5f86')):
        p.rect(211 + (i % 2) * 27, 102 + (i // 2) * 21, 25, 17, c, 2.5)
    dock(p)

    p = desktop('screen_harin', ['#fff3f1', '#fbdcd8', '#ecdcf6', '#dbe9fb'])
    dark = '#2f2a33'
    p.text(W - 5, 3.8, '오후 4:04', 3.4, dark, 'round', 'rm')
    window(p, 12, 12, 248, 136, a=0.97)
    for i, c in enumerate(('#f0655c', '#f0b83f', '#4fbb58')):
        p.disc(19 + i * 6, 18.4, 1.7, c)
    p.text(136, 18.4, '졸업논문_초안3_진짜최종', 3.6, '#5c5560', 'round', 'mm')
    p.rect(12, 25, 50, 123, '#f7eff0')
    for i, s in enumerate(('제목', '1. 서론', '2. 방법', '3. 한 학기', '4. 옆자리')):
        if i == 1:
            p.rect(15, 37, 44, 8, '#f6cfd0', 2)
        p.text(19, 31 + i * 10, s, 3.8, '#5c4a52', 'round_b' if i == 1 else 'round')
    p.text(160, 38, '(제목 미정)', 7.0, dark, 'serif_b', 'mm')
    p.line([(182, 34), (182, 42)], '#e0606a', 0.5)
    p.text(78, 54, '1. 서론', 5.0, dark, 'serif_b')
    para = dict(size=4.4, color='#3d3740', lead=1.8, indent=4)
    y = p.block(78, 64, 166, '혼자 있을 때보다 누군가 곁에 있을 때 일이 더 잘된다고 말하는 사람이 많다. 도서관이나 카페에 자리를 잡는 까닭을 물으면, 조용해서라는 대답보다 다들 하고 있어서라는 대답이 먼저 나온다.', **para)
    p.block(78, y + 2, 166, '이 글은 그 차이가 어디에서 오는지를 묻는다. 같은 공간을 쓰는 사람들은 서로를 지켜보지 않으면서도 서로가 있다는 것을 안다. 이 느슨한 약속이 집중을 돕는다면,', **para)
    dock(p)

    p = desktop('screen_office', ['#eef4fb', '#cfe0f4', '#d9e2f3'])
    window(p, 8, 11, 168, 138, a=0.96)
    p.text(16, 21, '주간 계획', 5.2, dark, 'round_b')
    for r in range(9):
        for c in range(5):
            on = (r * 3 + c * 5) % 7 < 2
            p.rect(16 + c * 31, 30 + r * 12.6, 29, 10.6, ('#cfe0fb', '#fbd9cf', '#d5efdc')[(r + c) % 3] if on else '#f1f4f8', 1.5)
    window(p, 182, 11, 82, 66, a=0.96)
    for i, v in enumerate((18, 26, 22, 35, 31, 42)):
        p.rect(190 + i * 11.4, 70 - v, 8, v, '#1d63d8' if i == 5 else '#a9c2ea', 1.4)
    window(p, 182, 82, 82, 67, a=0.96)
    for i in range(5):
        p.rect(190, 91 + i * 11, 5, 5, '#8fb0e6', 1.4)
        p.rect(199, 92 + i * 11, 34 + (i * 17) % 24, 3, '#aab4c4', 1.5)
    dock(p)

    p = Paper('screen_phone', spec.PHONE_SCREEN[0], spec.PHONE_SCREEN[1], 7)
    p.glow(['#2f3a66', '#6b5f93', '#c98b93', '#f2b59b'])
    p.rect(8.5, 22, 50, 50, '#f7e7cf', 4.5)
    p.rect(12, 25.5, 43, 43, '#3f7477', 2.5)
    p.disc(41, 38, 7, '#f6d68f')
    p.poly([(12, 68), (12, 58), (22, 50), (34, 58), (44, 52), (55, 60), (55, 68)], '#2c5a5f')
    p.text(8.5, 83, '느린 오후', 5.4, '#ffffff', 'round_eb')
    p.text(8.5, 90, '창가 자리 플레이리스트', 3.2, '#f3dfe4', 'round')
    p.rect(8.5, 98, 50, 1.2, fade('#ffffff', 0.4), 0.6)
    p.rect(8.5, 98, 19, 1.2, '#ffffff', 0.6)
    p.disc(27.5, 98.6, 1.7, '#ffffff')
    p.disc(33.5, 115, 6.6, '#ffffff')
    p.poly([(31.6, 111.6), (31.6, 118.4), (37.2, 115)], '#6b5f93')
    for s in (-1, 1):
        x = 33.5 + s * 15
        p.poly([(x - s * 2.6, 112.4), (x - s * 2.6, 117.6), (x + s * 1.6, 115)], '#ffffff')
        p.rect(x + s * 2.2 - 0.5, 112.4, 1.0, 5.2, '#ffffff')
    p.text(33.5, 9, '16:04', 3.6, '#ffffff', 'round_b', 'mm')
    p.rect(22, 137.4, 23, 1.2, fade('#ffffff', 0.85), 0.6)
    p.save()


if __name__ == '__main__':
    for name in sys.argv[1:] or MADE:
        MADE[name]()

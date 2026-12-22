"""책상 물건의 모양. 물건 하나가 함수 하나다. 치수는 밀리미터.

hi가 참이면 노말맵을 구울 정밀한 모델, 거짓이면 게임에 들어가는 가벼운 모델을 만든다.
물건을 더하려면: @prop('이름', '묶음')을 단 함수를 만들고, 새 재질은 looks.py에 적는다.
"""
import math

import spec as S
from shapes import Part, curve, rrect

PROPS = {}


def prop(name, atlas, **info):
    def take(fn):
        PROPS[name] = {'fn': fn, 'atlas': atlas, **info}
        return fn
    return take


class Node:
    """물건 안의 조각. 따로 움직이는 것은 축(pivot)에 단다. 축의 자리와 각도는 spec.py에서 온다"""

    def __init__(self, part, pivot=''):
        self.part, self.pivot = part, pivot


# ==================== 태블릿 ====================
def keyboard_top(part, outline, z, planar, keys, height, taper, key_mat, deck_mat, field):
    """글쇠가 솟은 윗면. 숨은 면이 없도록 판과 글쇠를 한 장으로 잇는다.

    keys: 줄마다 [(x, y, 너비, 깊이)], field: 글쇠가 모인 네모(왼쪽, 오른쪽, 앞, 뒤)
    """
    left, right, front, back = field
    uv = lambda x, y: (x, y)
    # 줄과 줄 사이의 띠를 먼저 정한다
    bands = []
    for row in keys:
        top, low = row[0][1] + row[0][3] / 2, row[0][1] - row[0][3] / 2
        bands.append((top, low, sorted(row)))
    edges = [back]
    for a, b in zip(bands, bands[1:]):
        edges.append((a[1] + b[0]) / 2)
    edges.append(front)
    rim_l, rim_r = [], []
    rows_at = lambda row: [left] + [v for x, y, w, d in row for v in (x - w / 2, x + w / 2)] + [right]
    for i, (top, low, row) in enumerate(bands):
        xs = rows_at(row)
        for hi_y, lo_y in ((edges[i], top), (low, edges[i + 1])):
            # 띠: 글쇠 쪽 변에는 글쇠 모서리가 모두 점으로 들어간다
            key_side = hi_y != edges[i]
            a = [(x, hi_y) for x in (xs if key_side else [left, right])]
            b = [(x, lo_y) for x in (xs if not key_side else [left, right])]
            part.tess([b + a[::-1]], z, deck_mat, uv, planar)
        for x0, x1 in zip(xs[0::2], xs[1::2]):
            part.tess([[(x0, low), (x1, low), (x1, top), (x0, top)]], z, deck_mat, uv, planar)
        for x, y, w, d in row:
            big = [(x - w / 2, y - d / 2), (x + w / 2, y - d / 2), (x + w / 2, y + d / 2), (x - w / 2, y + d / 2)]
            t = taper
            small = [(x - w / 2 + t, y - d / 2 + t), (x + w / 2 - t, y - d / 2 + t), (x + w / 2 - t, y + d / 2 - t), (x - w / 2 + t, y + d / 2 - t)]
            rings = [[(*p, z) for p in big], [(*p, z + height) for p in small]]
            flat = (big, small)
            part.loft(rings, lambda k, j: flat[k][j % 4], lambda k, j: planar(*flat[k][j % 4]), key_mat)
            part.face(part.points(rings[1]), small, [planar(*p) for p in small], key_mat)
    inner = [(left, front), (right, front)]
    for i in range(len(bands) - 1, -1, -1):
        top, low, _ = bands[i]
        inner += [(right, low), (right, top)] + ([(right, edges[i])] if i else [])
    inner += [(right, back), (left, back)]
    for i, (top, low, _) in enumerate(bands):
        inner += [(left, top), (left, low)] + ([(left, edges[i + 1])] if i < len(bands) - 1 else [])
    part.tess([outline, inner], z, deck_mat, uv, planar)


@prop('tablet', 'desk_tablet', slot='tablet_screen')
def tablet(hi):
    """세워서 타자 치고, 눕혀서 글씨 쓰는 태블릿. 원점은 화면 아래 모서리가 닿는 줄의 한가운데"""
    hinge = S.GAP_STAND
    # ---------- 받침 ----------
    base = Part('base', hi)
    base.density = 1.25
    middle = hinge + 0.6 - S.BASE_D / 2
    to_y = lambda d: hinge - d - middle  # 경첩에서 잰 거리를 판 가운데 기준으로
    with base.at(0, middle, 0):
        rows = [[] for _ in S.ROWS]
        for name, _, x, d, w, h in S.keys():
            row = min(range(len(rows)), key=lambda i: abs(d - (S.KEYS_FROM + sum(S.ROW_PITCH[:i]) + S.ROW_PITCH[i] / 2)))
            rows[row].append((x, to_y(d), w, h))
        planar = lambda x, y: (x / S.BASE_W + 0.5, (y - to_y(0)) / S.BASE_D + 1.0)
        field = (-S.UNIT * 7.25 - 0.6, S.UNIT * 7.25 + 0.6, to_y(S.KEYS_TO), to_y(S.KEYS_FROM - 0.6))
        size = dict(segs=base.n((6, 1), (12, 5)), side='folio', under='folio_under', under_density=0.34)
        if hi:
            base.slab(S.BASE_W, S.BASE_D, S.BASE_T, 9, (1.6, 1.0), 'deck', art=planar, **size)
            for row in rows:
                for x, y, w, h in row:
                    with base.at(x, y, S.BASE_T - 0.4):
                        base.slab(w, h, S.KEY_H + 0.4, 1.7, (0.0, 0.55), 'key', segs=(6, 4), bottom=False, art=lambda a, b, x=x, y=y: planar(a + x, b + y))
        else:
            base.slab(S.BASE_W, S.BASE_D, S.BASE_T, 9, (1.6, 1.0), 'deck', art=planar,
                      cap=lambda p, ring, z, pl: keyboard_top(p, ring, z, planar, rows, S.KEY_H, S.KEY_TAPER, 'key', 'deck', field), **size)
        with base.at(0, to_y(S.GAP_WRITE + 4.4), S.BASE_T - 0.2):  # 눕힌 화면이 밀리지 않게 잡는 턱
            base.box(236, 2.4, 1.5, 'folio', bevel=0.5, bottom=False)
        # 펜 고리. 받침 오른쪽 옆에 붙은 고무 띠
        with base.at(S.BASE_W / 2 + 5.0, to_y(112), 5.1), base.dense(0.9):
            n = base.n(12, 48)
            ring = lambda r, y: [(math.cos(2 * math.pi * j / n) * r, y, math.sin(2 * math.pi * j / n) * r) for j in range(n)]
            prof = [(4.75, 9), (5.35, 9), (5.35, -9), (4.75, -9), (4.75, 9)] if not hi else [(4.75, 8.9), (4.8, 9), (5.3, 9), (5.4, 8.8), (5.4, -8.8), (5.3, -9), (4.8, -9), (4.75, -8.9), (4.75, 8.9)]
            run = [0.0]
            for a, b in zip(prof, prof[1:]):
                run.append(run[-1] + math.dist(a, b))
            base.loft([ring(r, y) for r, y in prof], lambda k, j: (j / n * 33.6, run[k]), lambda k, j: (j / n, 0.5), 'elastic')

    # ---------- 다리: 경첩에서 접히는 줄까지 ----------
    leg = Part('leg', hi)
    leg.density = 0.62
    with leg.at(0, -S.SHEET_T / 2, (S.LEG + 1.5) / 2, rx=90, ry=0), leg.at(0, 0, 0, ry=180):
        leg.slab(286, S.LEG - 3.0, S.SHEET_T, 4, 0.8, 'leg_out', segs=leg.n((2, 1), (10, 4)), under='folio_in', side='folio', under_density=0.7)
        if hi:
            with leg.at(-106, -16, S.SHEET_T + 0.03):
                leg.grid(1, 1, lambda u, v: ((u - 0.5) * 46, (v - 0.5) * 30, 0), (46, 30), 'sticker')

    # ---------- 몸통 ----------
    body = Part('body', hi)
    w, h, t = S.BODY_W, S.BODY_H, S.BODY_T
    with body.at(0, 0, h / 2, rx=90):
        if hi:
            edge = [(1.8, 0)] + [(1.8 * (1 - math.sin(a)), 1.8 * (1 - math.cos(a))) for a in (i / 8 * math.pi / 2 for i in range(1, 9))]
            edge += [(0, t - 0.5), (0.15, t - 0.15), (0.5, t), (S.RIM, t), (S.RIM + 0.28, t - 0.07), (S.RIM + 0.56, t)]  # 얕은 골. 깊으면 그림 한 점보다 가늘어 반짝이는 점선이 된다
        else:
            edge = [(1.8, 0), (0.55, 0.55), (0, 1.8), (0, t - 0.5), (0.5, t), (S.RIM + 0.15, t)]
        body.slab(w, h, t, S.BODY_R, 0, 'glass', segs=(body.n(S.CORNER, S.CORNER * 4), 1), side='alloy', under='alloy', profile=edge,
                  hole=(S.SCREEN_W, S.SCREEN_H, S.SCREEN_R), under_density=0.55, top=(0.6, 'glass'))
        if hi:
            body.dot(0, h / 2 - 4.7, t + 0.02, 1.9, 'lens', 24)
            body.dot(0, h / 2 - 4.7, t + 0.03, 0.8, 'lens_in', 16)
            body.dot(-6.5, h / 2 - 4.7, t + 0.02, 0.45, 'lens_in', 12)
            # 옆면: 전원, 소리 크기, 스피커 구멍, 충전 구멍, 펜 붙는 자리
            for x, long in ((-118, 20), (-88, 15), (-70, 15)):
                with body.at(x, h / 2 - 0.3, t / 2, rx=-90):
                    body.slab(long, 2.4, 0.75, 1.2, (0, 0.3), 'alloy_edge', segs=(8, 3), bottom=False)
            for s in (1, -1):
                with body.at(s * (w / 2), 0, t / 2, ry=90 * s):
                    for y in (-58, 58):
                        for i in range(6):
                            body.dot(0, y + (i - 2.5) * 3.2, 0.03, 0.8, 'hole', 14)
                    if s < 0:
                        body.dot(0, 0, 0.03, 1.5, 'hole', 20, ry=4.6)
                    else:
                        with body.at(0, 0, 0):
                            body.slab(2.0, 66, 0.12, 0.9, 0, 'alloy_edge', segs=(6, 1), bottom=False)
        # 카메라가 있는 쪽. 등판이 닿지 않는 위쪽 띠에 있다
        with body.at(116, h / 2 - 12, 0, ry=180), body.dense(1.2):
            body.slab(36, 14.5, 1.5, 7.2, (0, 0.5), 'alloy_edge', segs=body.n((4, 1), (16, 5)), bottom=False)
            if hi:
                for x, r in ((-9.5, 4.7), (3.5, 3.2)):
                    body.dot(x, 0, 1.52, r, 'lens', 40)
                    body.dot(x, 0, 1.54, r * 0.55, 'lens_in', 32)
                body.dot(12, 0, 1.52, 1.7, 'flash', 20)
    # 등판: 몸통에 붙는 덮개의 위쪽 절반과 접히는 줄
    plate = Part('plate', hi)
    plate.density = 0.55
    tall = S.PLATE_TO - S.PLATE_FROM
    with plate.at(0, 0, S.PLATE_FROM + tall / 2, rx=90), plate.at(0, 0, 0, ry=180):
        plate.slab(286, tall, S.SHEET_T, 5, (0, 0.8), 'plate_out', segs=plate.n((2, 1), (10, 4)), side='folio', bottom=False)
    n = plate.n(6, 24)
    plate.tube([(-141.5, S.SHEET_T / 2, S.CREASE), (0, S.SHEET_T / 2, S.CREASE), (141.5, S.SHEET_T / 2, S.CREASE)], S.SHEET_T / 2, n, 'folio', piece=140)

    screen = Part('screen', hi)
    with screen.at(0, -t, h / 2, rx=90):
        ring = rrect(S.SCREEN_W, S.SCREEN_H, S.SCREEN_R, S.CORNER)
        uv = [(x / S.SCREEN_W + 0.5, y / S.SCREEN_H + 0.5) for x, y in ring]
        screen.face(screen.points([(x, y, 0) for x, y in ring]), uv, uv, 'slot_tablet_screen')
    return [
        Node(base), Node(leg, 'leg'), Node(body, 'panel'), Node(plate, 'panel'), Node(screen, 'panel'),
    ]


@prop('stylus', 'desk_tablet')
def stylus(hi):
    """펜. 뾰족한 쪽이 뒤(멀어지는 쪽)를 본다"""
    p = Part('stylus', hi)
    p.density = 1.1
    r, long = 4.35, 164.0
    with p.at(0, long / 2, r, rx=90):
        tip = [(0, 0), (0.45, 0.12), (0.75, 0.6), (3.1, 9.4)] if hi else [(0, 0), (0.7, 0.4), (3.1, 9.4)]
        body = [(3.1, 9.4), (3.7, 12), (r, 17), (r, 118)] if not hi else [(3.1, 9.4), (3.45, 10.6), (3.85, 12.6), (4.2, 15), (r, 18), (r, 118)]
        end = [(r, 118), (r, long - 3), (r - 0.9, long - 0.8), (0, long)] if not hi else [(r, 118), (r - 0.16, 118.2), (r - 0.16, 119.4), (r, 119.6), (r, long - 3.4), (r - 0.3, long - 1.9), (r - 1.1, long - 0.7), (r - 2.4, long - 0.1), (0, long)]
        p.lathe([{'p': tip, 'mat': 'pen_tip', 'density': 1.3}, {'p': body, 'mat': 'pen'}, {'p': end, 'mat': 'pen'}], p.n(10, 40))
        if hi:
            with p.at(0, r - 0.35, 42, rx=-90):
                p.slab(3.0, 17, 0.6, 1.5, (0, 0.25), 'pen_tip', segs=(8, 3), bottom=False)
    return [Node(p)]


# ==================== 종이 ====================
def bent(w, d, z, curl=0.0, wave=0.0, side=1):
    """종이 한 장. curl은 앞쪽 모서리가 말려 오르는 높이, wave는 가운데가 뜬 정도"""
    def at(u, v):
        x, y = (u - 0.5) * w, (v - 0.5) * d
        far = max(0.0, (u if side > 0 else 1 - u) * 0.7 + (1 - v) - 1.05) / 0.65
        return (x, y, z + curl * far ** 2.2 + wave * math.sin(math.pi * u) * math.sin(math.pi * min(1, v * 1.1)))
    return at


def stack(p, w, d, h, side='pages', mat='paper'):
    p.slab(w, d, h, 0.4, 0, mat, segs=(1, 1), side=side, bottom=False)


@prop('thesis_draft', 'desk_paper')
def thesis_draft(hi):
    """빨간 펜이 가득한 논문 초안 묶음"""
    p = Part('thesis_draft', hi)
    with p.dense(0.4):
        stack(p, 209, 296, 2.8)
    p.grid(p.n(6, 24), p.n(8, 32), bent(210, 297, 3.0, curl=9, wave=0.5), (210, 297), 'page_thesis_1')
    # 검은 집게
    with p.at(-68, 143, 0), p.dense(0.9):
        if hi:
            p.slab(26, 15, 6.4, 1.2, (1.2, 2.4), 'clip', segs=(6, 6))
        else:
            p.slab(26, 15, 6.4, 1.2, (1.2, 2.4), 'clip', segs=(1, 1))
        n = p.n(4, 10)
        wire = [(-8, -5, 6.6), (-7.4, -19, 5.2), (-4.4, -24, 4.8), (4.4, -24, 4.8), (7.4, -19, 5.2), (8, -5, 6.6)]
        p.tube(wire if not hi else curve(wire, 40), 0.75, n, 'steel')
    return [Node(p)]


@prop('thesis_page', 'desk_paper')
def thesis_page(hi):
    """따로 빼 둔 논문 둘째 장"""
    p = Part('thesis_page', hi)
    p.density = 0.92
    p.grid(p.n(5, 20), p.n(6, 28), bent(210, 297, 0.35, curl=6, wave=1.4, side=-1), (210, 297), 'page_thesis_2')
    return [Node(p)]


@prop('handout', 'desk_paper')
def handout(hi):
    """형광펜을 그은 세미나 자료 두 장"""
    p = Part('handout', hi)
    p.density = 0.92
    with p.at(2.6, -2.2, 0, rz=1.3), p.dense(0.25):
        p.grid(1, 1, bent(210, 297, 0.25), (210, 297), 'paper')
    p.grid(p.n(5, 20), p.n(7, 28), bent(210, 297, 0.6, curl=8, wave=0.8), (210, 297), 'page_handout')
    with p.at(-93, 136, 0.9, rz=38), p.dense(1.5):
        p.box(10.5, 1.0, 0.7, 'steel', bevel=0.3, bottom=False)
    return [Node(p)]


def spiral(page, cover):
    def make(hi):
        """펼쳐서 뒤로 넘긴 스프링 공책"""
        p = Part('notebook', hi)
        w, d = 182.0, 257.0
        with p.dense(0.45):
            p.slab(w + 3, d + 4, 1.3, 5, 0.4, cover, segs=p.n((2, 1), (8, 3)), bottom=False)
        with p.at(1, 0, 1.3), p.dense(0.3):
            stack(p, w - 1, d - 1, 4.4)

        def sheet(u, v):
            lift = 1.5 * math.exp(-u * 9)  # 스프링 쪽이 살짝 들린다
            far = max(0.0, u * 0.6 + (1 - v) - 1.02) / 0.58
            return ((u - 0.5) * w, (v - 0.5) * d, 5.9 + lift + 7 * far ** 2.4)

        p.grid(p.n(7, 28), p.n(6, 28), sheet, (w, d), page)
        # 스프링. 그림에 그린 구멍마다 고리 하나
        r, n = 6.0, p.n(6, 20)
        with p.dense(0.8):
            for i in range(34):
                y = d / 2 - 9.95 - i * 7.2
                with p.at(-w / 2 + 0.6, y, 6.5):
                    ang = [math.radians(-12 + 262 * k / n) for k in range(n + 1)]
                    if hi:
                        for off in (-0.85, 0.85):
                            p.tube([(math.cos(a) * r * 0.62, off, math.sin(a) * r) for a in ang], 0.5, 8, 'wire', caps=False)
                    else:
                        p.grid(n, 1, lambda u, v: (math.cos(math.radians(-12 + 262 * u)) * (r * 0.62 + 0.4), (v - 0.5) * 2.7, math.sin(math.radians(-12 + 262 * u)) * (r + 0.4)), (36, 2.7), 'wire', flip=True)
        return [Node(p)]
    return make


PROPS['notebook_mine'] = {'fn': spiral('page_note_mine', 'cover_teal'), 'atlas': 'desk_paper'}
PROPS['notebook_harin'] = {'fn': spiral('page_note_harin', 'cover_coral'), 'atlas': 'desk_paper'}


def book(key, w, d, t):
    def make(hi):
        """겉장, 책등, 속장으로 나눈 책. 앞표지가 위를 본다"""
        p = Part('book', hi)
        p.density = 0.68
        board, name = 1.5, f'book_{key}'
        segs = p.n((1, 1), (5, 3))
        front = lambda x, y: (x / w + 0.5, y / d + 0.5)
        with p.at(0, 0, t - board):
            p.slab(w, d, board, 1.8, 0.5, f'{name}_front', segs=segs, side=f'{name}_front', under_density=0.2, bottom=hi)
        with p.dense(0.3):
            p.slab(w, d, board, 1.8, 0.5, f'{name}_plain', segs=segs, under_density=0.5)
        with p.at(2.2, 0, board * 0.5), p.dense(0.7):
            p.slab(w - 6.4, d - 5, t - board, 0.5, 0, 'pages', segs=(1, 1), side='pages', bottom=False, profile=[(0, 0), (0, t - board)], cap=lambda *a: None)
        # 책등: 바깥으로 살짝 둥글다
        n = p.n(4, 16)
        bulge = 1.4

        def spine(u, v):
            a = math.radians(-90 + 180 * v)
            return (-w / 2 + 1.0 - math.cos(a) * (bulge + 0.9), (0.5 - u) * (d - 0.4), t / 2 + math.sin(a) * (t / 2 - 0.05))

        with p.dense(1.25):
            p.grid(1, n, spine, (d, t * 1.05), f'{name}_spine')
            for s in (0, 1):  # 책등의 위아래 끝
                pts = [spine(s, v / n) for v in range(n + 1)]
                ids = p.points(pts)
                flat = [(q[0], q[2]) for q in pts]
                order = 1 if s else -1
                p.face(ids[::order], flat[::order], [(0.98, 0.5)] * (n + 1), f'{name}_spine')
        return [Node(p)]
    return make


PROPS['textbook_observe'] = {'fn': book('a', 182, 252, 24), 'atlas': 'desk_paper'}
PROPS['textbook_numbers'] = {'fn': book('b', 170, 240, 19), 'atlas': 'desk_paper'}
PROPS['textbook_writing'] = {'fn': book('c', 152, 218, 16), 'atlas': 'desk_paper'}


@prop('ring_binder', 'desk_paper')
def ring_binder(hi):
    """고리 두 개짜리 두꺼운 바인더"""
    p = Part('ring_binder', hi)
    p.density = 0.42
    w, d, t, b = 238.0, 314.0, 36.0, 2.4
    segs = p.n((2, 1), (6, 4))
    with p.at(0, 0, t - b):
        p.slab(w, d, b, 5, 0.9, 'binder_front', segs=segs, side='binder', under_density=0.35)
    with p.dense(0.35):
        p.slab(w, d, b, 5, 0.9, 'binder', segs=segs, under_density=0.6)
    n = p.n(4, 18)

    def spine(u, v):
        a = math.radians(-90 + 180 * v)
        return (-w / 2 + 3.2 - math.cos(a) * 3.4, (0.5 - u) * (d - 7), t / 2 + math.sin(a) * (t / 2))

    p.grid(1, n, spine, (d, t * 1.05), 'binder_spine')
    if hi:
        p.grid(1, n, lambda u, v: (spine(u, v)[0] + 2.2, *spine(u, v)[1:]), (d, t), 'binder', flip=True)
    else:
        p.grid(1, 1, lambda u, v: (-w / 2 + 4.2, (0.5 - u) * (d - 7), b + v * (t - 2 * b)), (d, t), 'binder', flip=True)
    with p.at(9, 0, b), p.dense(0.9):
        p.slab(210, 296, 25, 0.5, 0, 'paper', segs=(1, 1), side='pages', bottom=False)
        # 색깔 갈피가 옆으로 나온다
        for i, c in enumerate(('tab_coral', 'tab_mustard', 'tab_teal')):
            with p.at(106, 84 - i * 44, 7 + i * 5.5):
                p.box(12, 26, 0.7, c, bevel=0.15)
    return [Node(p)]


@prop('sticky_pad', 'desk_paper')
def sticky_pad(hi):
    """겹쳐 둔 붙임쪽지 세 묶음"""
    p = Part('sticky_pad', hi)
    for i, (mat, turn) in enumerate((('memo_plain_mint', 7), ('memo_plain_coral', -4), ('memo_plain_yellow', 2))):
        with p.at(i * 1.6, -i * 0.8, i * 5.0, rz=turn), p.dense(0.7):
            p.slab(50, 50, 4.9 if i < 2 else 4.4, 0.4, 0, mat, segs=(1, 1), side=mat + '_side', bottom=False)
            if i == 2:
                with p.dense(1.5):
                    p.grid(p.n(3, 12), p.n(4, 16), bent(50, 50, 4.6, curl=6), (50, 50), 'memo_yellow')
    return [Node(p)]


def memo(color):
    def make(hi):
        """한 장짜리 붙임쪽지. 아래쪽이 말려 오른다. 벽이나 화면에 붙일 때는 세운다"""
        p = Part('memo', hi)
        p.grid(p.n(2, 8), p.n(6, 24), lambda u, v: ((u - 0.5) * 50, (v - 0.5) * 50, 0.3 + 7 * max(0, 0.72 - v) ** 2 / 0.52), (50, 50), f'memo_{color}')
        return [Node(p)]
    return make


for _c in ('yellow', 'coral', 'mint'):
    PROPS[f'sticky_{_c}'] = {'fn': memo(_c), 'atlas': 'desk_paper', 'double': True}


@prop('note_folded', 'desk_paper')
def note_folded(hi):
    """하린이 접어 둔 쪽지. 삼각 지붕처럼 선다"""
    p = Part('note_folded', hi)
    lean, long = 47, 50.0
    for s in (-1, 1):
        run, high = math.cos(math.radians(lean)) * long, math.sin(math.radians(lean)) * long
        flip = s > 0
        fn = lambda u, v, s=s: ((u - 0.5) * 86, s * (1 - v) * run, v * high + 1.2 * math.sin(math.pi * v)) if s < 0 else ((0.5 - u) * 86, (1 - v) * run, v * high + 1.2 * math.sin(math.pi * v))
        art = (lambda u, v: (u, v * 0.5)) if s < 0 else (lambda u, v: (u, 0.5 + v * 0.45))
        p.grid(1, p.n(3, 14), fn, (86, 50), 'memo_folded', art=art)
        with p.dense(0.4):
            p.grid(1, p.n(3, 14), lambda u, v, fn=fn: (lambda q: (q[0], q[1] - (0.5 if s > 0 else -0.5), q[2] - 0.5))(fn(u, v)), (86, 50), 'memo_folded_in', flip=True)
    return [Node(p)]


# ==================== 마실 것과 소지품 ====================
@prop('cup_takeaway', 'desk_props')
def cup_takeaway(hi):
    """학교 앞 가게의 종이컵. 골판지 띠와 뚜껑"""
    p = Part('cup_takeaway', hi)
    n = p.n(22, 72)
    p.density = 0.85
    if hi:
        lid = [(42.8, 112.4), (45.2, 112.4), (46.0, 113.2), (46.2, 115), (45.8, 116.8), (44.4, 117.8), (43.2, 118.4), (41.6, 127), (41.0, 128.4), (39.8, 128.9), (38.6, 128.4), (38.0, 126.8), (37.4, 125.2), (36, 124.8)]
    else:
        lid = [(42.8, 112.4), (46.1, 113), (45.9, 117), (43.2, 118.4), (41.3, 128.4), (38.8, 128.6), (36.6, 124.8)]
    p.lathe([
        {'p': [(0, 1.2), (28.6, 0)], 'mat': 'cup', 'flat': True, 'density': 0.25},
        {'p': [(28.6, 0), (29.4, 1.0), (33.2, 32)], 'mat': 'cup', 'density': 0.8},
        {'p': [(33.2, 32), (34.4, 32.2), (40.2, 84), (39.0, 84.2)], 'mat': 'cup_sleeve', 'art': (0, 1)},
        {'p': [(39.0, 84.2), (42.8, 112.4)], 'mat': 'cup_band', 'density': 0.8, 'art': (0.6, 1.0)},
        {'p': lid, 'mat': 'lid', 'density': 0.8},
        {'p': [lid[-1], (0, 124.8)], 'mat': 'lid', 'flat': True},
    ], n)
    if hi:
        p.dot(0, -30, 124.83, 5.4, 'hole', 28, ry=2.2)
        p.dot(0, 27, 124.83, 0.9, 'hole', 14)
        with p.at(0, 0, 124.2):
            p.tube([(math.cos(a) * 24, math.sin(a) * 24, 0.6) for a in (i / 48 * 2 * math.pi for i in range(48))], 0.7, 8, 'lid', closed=True)
    return [Node(p)]


def can(label):
    def make(hi):
        """자판기 캔"""
        p = Part('can', hi)
        n = p.n(20, 72)
        r = 26.5
        neck = [(r, 95), (r - 0.5, 97), (23.9, 101.6), (24.5, 102.4), (24.5, 103.6), (23.9, 104.2), (23.1, 103.8), (22.6, 101.6)] if hi else [(r, 95), (23.9, 101.6), (24.5, 103.4), (23.2, 104), (22.6, 101.6)]
        low = [(20.5, 2.0), (21.2, 0.4), (22.0, 0), (22.9, 0.5), (r, 6)] if hi else [(20.5, 1.6), (21.8, 0), (r, 6)]
        p.lathe([
            {'p': [(0, 4.5), (12, 4.0), (20.5, low[0][1])], 'mat': 'tin', 'flat': True, 'density': 0.25},
            {'p': low, 'mat': f'{label}_plain', 'density': 0.7},
            {'p': [(r, 6), (r, 95)], 'mat': label},
            {'p': neck, 'mat': 'tin', 'density': 0.8},
            {'p': [(22.6, 101.6), (0, 101.6)], 'mat': 'tin', 'flat': True},
        ], n)
        with p.at(0, 0, 101.7):
            if hi:
                with p.at(0, 0, 0.15):
                    p.tube([(math.cos(a) * 16.5, math.sin(a) * 16.5, 0) for a in (i / 40 * 2 * math.pi for i in range(40))], 0.5, 8, 'tin', closed=True)
                p.dot(0, -9.6, 0.1, 6.2, 'tin_dark', 28, ry=6.8)
                p.dot(0, -9.6, 0.12, 5.5, 'tin', 28, ry=6.1)
            with p.at(0, 4.2, 0.4, rx=2):
                p.slab(11.5, 19, 1.1, 5.4, 0.35 if hi else (0, 0.35), 'tin', segs=p.n((3, 1), (10, 3)), bottom=False)
                if hi:
                    p.dot(0, 5, 1.12, 3.2, 'tin_dark', 24, ry=3.0)
        return [Node(p)]
    return make


PROPS['can_tangerine'] = {'fn': can('can_tangerine'), 'atlas': 'desk_props'}
PROPS['can_redbean'] = {'fn': can('can_redbean'), 'atlas': 'desk_props'}


@prop('pencil_case', 'desk_props')
def pencil_case(hi):
    """지퍼 달린 천 필통"""
    p = Part('pencil_case', hi)
    p.density = 0.8
    w, d, h = 200.0, 56.0, 46.0
    p.warp = lambda x, y, z: (x, y * (1 - 0.10 * (x / 100) ** 2), z * (1 - 0.07 * (x / 100) ** 4) - (0.9 * math.cos(x / 100 * 9) * (z / h) ** 2))
    p.slab(w, d, h, 15, ((7, 7), (17, 20)), 'canvas', segs=p.n((3, 3), (12, 12)), under_density=0.3)
    if hi:
        # 지퍼: 옅은 띠, 이, 박음질
        for x in range(-88, 89, 2):
            with p.at(x, 0, h - 0.5):
                p.box(1.25, 4.6, 1.3, 'brass', bevel=0.3, bottom=False)
        with p.at(0, 0, h - 0.35):
            p.slab(190, 15, 0.6, 3, (0, 0.2), 'tape', segs=(5, 2), bottom=False)
        for s in (-1, 1):
            for x in range(-92, 92, 4):
                with p.at(x, s * 5.8, h + 0.1):
                    p.box(2.7, 0.6, 0.5, 'thread', bevel=0.2, bottom=False)
        with p.at(64, -d / 2 - 0.15, 20, rx=90):
            p.slab(27, 14, 0.8, 1.6, (0, 0.3), 'label_mustard', segs=(5, 3), bottom=False)
            p.grid(1, 1, lambda u, v: ((u - 0.5) * 24, (v - 0.5) * 12, 0.83), (24, 12), 'label_leaf')
    with p.at(80, 0, h - 1.4), p.dense(1.0):  # 손잡이와 방울
        p.box(8, 9, 3.6, 'brass', bevel=1.0, bottom=False)
        with p.at(9, -2, 2.0, rz=-14, ry=9):
            p.slab(17, 5, 1.3, 2.4, (0, 0.4), 'brass', segs=p.n((2, 1), (8, 3)), bottom=False)
        with p.at(23, -6, -1.0):
            m = p.n(5, 20)
            half = [(math.sin(math.pi * i / m) * 7.0, 7 - math.cos(math.pi * i / m) * 7.0) for i in range(m + 1)]
            half[0], half[-1] = (0, 0), (0, 14)
            p.lathe([{'p': half[:2], 'mat': 'pom', 'flat': True}, {'p': half[1:-1], 'mat': 'pom'}, {'p': half[-2:], 'mat': 'pom', 'flat': True}], p.n(8, 32))
    return [Node(p)]


def pen(parts, clip, r, long, info=None):
    def make(hi):
        """가로로 누운 펜. 뾰족한 쪽이 뒤를 본다"""
        p = Part('pen', hi)
        with p.at(0, long / 2, r, rx=90):
            p.lathe([{'p': pts if hi or len(pts) < 4 else pts[::2] + ([pts[-1]] if len(pts) % 2 == 0 else []), 'mat': m} for m, pts in parts], p.n(8, 36))
            if clip:
                mat, z0, z1, w = clip
                with p.at(0, r + 0.3, (z0 + z1) / 2, rx=-90):
                    p.slab(w, z1 - z0, 1.5, w * 0.35, (0, 0.4), mat, segs=p.n((1, 1), (6, 3)), bottom=False)
        return [Node(p)]
    return make


PROPS['pen_red'] = {'atlas': 'desk_props', 'fn': pen([
    ('pen_white', [(0, 0), (1.0, 0.6), (3.6, 8), (4.4, 12), (4.4, 98)]), ('pen_red', [(4.4, 98), (5.0, 98.6), (5.0, 140), (4.3, 142.4), (0, 143)])], ('pen_red', 104, 138, 3.4), 5.0, 143.0)}
PROPS['pen_yellow_clip'] = {'atlas': 'desk_props', 'fn': pen([
    ('pen_metal', [(0, 0), (0.5, 0.3), (1.2, 3.2), (3.2, 11), (4.2, 15)]), ('pen_ink', [(4.2, 15), (4.4, 26), (4.4, 128)]), ('pen_mustard', [(4.4, 128), (3.2, 128.6), (3.2, 137), (2.4, 138.4), (0, 138.6)])], ('pen_mustard', 86, 126, 3.6), 4.4, 138.6)}
PROPS['highlighter'] = {'atlas': 'desk_props', 'fn': pen([
    ('marker_cap', [(0, 0), (4.4, 0.4), (6.6, 4), (7.2, 40)]), ('marker', [(7.2, 40), (6.8, 40.6), (7.0, 112), (6.0, 116), (0, 117)])], ('marker_cap', 6, 36, 4.4), 7.2, 117.0)}


@prop('student_id', 'desk_props')
def student_id(hi):
    """목걸이 줄이 달린 학생증(지어낸 학교)"""
    p = Part('student_id', hi)
    w, d = 95.0, 63.0
    with p.at(0, 0, 0):
        p.slab(w, d, 3.0, 6, (0.8, 0.9), 'silicone', segs=p.n((3, 1), (10, 4)), under_density=0.3)
        if hi:
            with p.at(0, -1.0, 2.6):
                p.slab(86.6, 54.6, 0.9, 3.4, (0, 0.05), 'hole', segs=(8, 1), bottom=False)
            with p.at(0, -1.0, 3.3):
                p.slab(86, 54, 0.35, 3.2, (0, 0.12), 'card', segs=(8, 2), bottom=False)
            p.dot(0, d / 2 - 2.6, 3.03, 7, 'hole', 24, ry=1.2)
    # 고리와 줄
    with p.at(0, d / 2 + 4, 0.8), p.dense(1.1):
        p.slab(9, 17, 3.0, 2.6, (0.4, 0.9), 'steel', segs=p.n((2, 1), (8, 4)), bottom=False)
        if hi:
            p.dot(0, 4, 3.05, 1.5, 'tin_dark', 20)
    pts = curve([(1.5, 44, 1.6), (6, 66, 1.4), (34, 82, 1.0), (72, 74, 0.8), (104, 84, 0.8), (112, 112, 0.8), (84, 134, 0.8), (36, 132, 1.0), (0, 122, 1.6), (-12, 94, 2.0), (-5, 66, 2.2), (-1.5, 44, 2.4)], p.n(34, 160))
    half, thick = 5.4, 0.9
    ids = []
    run = 0.0
    prev = None
    rows = []
    for i, q in enumerate(pts):
        a, b = pts[max(0, i - 1)], pts[min(len(pts) - 1, i + 1)]
        tx, ty = b[0] - a[0], b[1] - a[1]
        k = math.hypot(tx, ty)
        nx, ny = -ty / k, tx / k
        if prev:
            run += math.dist(prev, q)
        prev = q
        rows.append((run, [(q[0] + nx * half * s, q[1] + ny * half * s, q[2] + (thick if up else -0.6)) for s, up in ((1, 0), (1, 1), (-1, 1), (-1, 0))]))
    across = [0, thick, thick + half * 2, 2 * thick + half * 2]
    with p.dense(0.8):
        for i in range(len(rows) - 1):
            piece = int(rows[i][0] // 130)
            (r0, a), (r1, b) = rows[i], rows[i + 1]
            for s in range(3):
                q = [a[s], b[s], b[s + 1], a[s + 1]]
                uv = [(r0, across[s] + piece * 900), (r1, across[s] + piece * 900), (r1, across[s + 1] + piece * 900), (r0, across[s + 1] + piece * 900)]
                art = [(r / 80, (0.5 if s != 1 else v)) for r, v in ((r0, 1), (r1, 1), (r1, 0), (r0, 0))]
                p.face(p.points(q)[::-1], uv[::-1], art[::-1], 'lanyard')
    return [Node(p)]


@prop('phone', 'desk_props', slot='phone_screen')
def phone(hi):
    """음악 화면이 켜진 휴대폰. 화면이 위를 본다"""
    p = Part('phone', hi)
    w, d, t = S.PHONE
    n = p.n(5, 24)
    edge = [(1.6, 0), (0.5, 0.45), (0, 1.6), (0, t - 1.0), (0.3, t - 0.3), (1.0, t)] if not hi else [(1.6 * (1 - math.sin(a)), 1.6 * (1 - math.cos(a))) for a in (i / 8 * math.pi / 2 for i in range(9))] + [(1.0 * (1 - math.cos(a)), t - 1.0 * (1 - math.sin(a))) for a in (i / 8 * math.pi / 2 for i in range(9))]
    p.slab(w, d, t, 12.5, 0, 'glass_black', segs=(n, 1), side='phone_edge', under='phone_edge', profile=edge, hole=(*S.PHONE_SCREEN, 10), top=(0.6, 'glass_black'), under_density=0.4)
    if hi:
        for y, long in ((30, 16), (8, 10), (-6, 10)):
            with p.at(w / 2 - 0.35, y, t / 2, ry=90):
                p.slab(2.6, long, 0.8, 1.2, (0, 0.3), 'phone_edge', segs=(6, 3), bottom=False)
    screen = Part('screen', hi)
    with screen.at(0, 0, t):
        ring = rrect(*S.PHONE_SCREEN, 10, 5)
        uv = [(x / S.PHONE_SCREEN[0] + 0.5, y / S.PHONE_SCREEN[1] + 0.5) for x, y in ring]
        screen.face(screen.points([(x, y, 0) for x, y in ring]), uv, uv, 'slot_phone_screen')
    return [Node(p), Node(screen)]


@prop('earphone_case', 'desk_props')
def earphone_case(hi):
    """조약돌처럼 생긴 이어폰 집"""
    p = Part('earphone_case', hi)
    w, d, h = 60.0, 47.0, 23.0
    m = p.n(4, 12)
    prof = round_ellipse(12, 8.6, m, 0)
    if hi:
        prof += [(0, 13.6), (0.5, 13.8), (0.5, 14.3), (0, 14.5)]
    prof += [(12 * (1 - math.cos(a)), h - 8.5 * (1 - math.sin(a))) for a in (i / m * math.pi / 2 for i in range(m + 1))]
    p.slab(w, d, h, 23, 0, 'pebble', segs=(p.n(7, 21), 1), profile=prof, under_density=0.3)
    if hi:
        p.grid(1, 1, lambda u, v: ((u - 0.5) * 60, (v - 0.5) * 48, h + 0.03), (60, 48), 'ear_sticker')
        with p.at(0, -d / 2 - 0.02, 9.6, rx=90):
            p.dot(0, 0, 0.05, 0.9, 'led', 16)
    return [Node(p)]


def round_ellipse(bx, bz, m, z0):
    return [(bx * (1 - math.sin(a)), z0 + bz * (1 - math.cos(a))) for a in (i / m * math.pi / 2 for i in range(m + 1))]


@prop('candy_strawberry', 'desk_props')
def candy_strawberry(hi):
    """비닐에 싼 딸기맛 사탕"""
    p = Part('candy_strawberry', hi)
    p.density = 1.5
    n, m, r = p.n(10, 40), p.n(6, 24), 10.5
    with p.at(0, 0, r + 1.0, ry=90):
        prof = [(max(1.9, math.sin(math.pi * i / m) * r), -math.cos(math.pi * i / m) * (r + 1.5)) for i in range(m + 1)]
        # 그림이 위에서 비치도록 위아래 방향으로 입힌다
        rings = [[(math.cos(2 * math.pi * j / n) * q, math.sin(2 * math.pi * j / n) * q, z) for j in range(n)] for q, z in prof]
        flat = lambda k, j: (0.5 + prof[k][1] / 26, 0.5 + rings[k][j % n][1] / 26)
        p.loft(rings, lambda k, j: (j / n * 2 * math.pi * r * 0.8, prof[k][1] * 1.3), flat, 'candy')
        for s in (-1, 1):
            count = p.n(12, 96)
            fan = []
            for q, z in ((1.9, r + 1.4), (5.4, r + 7), (9.6, r + 14.5)):
                fan.append([(math.cos(a) * q * (1 + 0.24 * math.cos(6 * a)), math.sin(a) * q * (1 + 0.24 * math.cos(6 * a)) * 0.8, z * s) for a in (2 * math.pi * j / count for j in range(count))])
            art = lambda k, j: (j / count * 3, 0.1 + k * 0.1)
            uv = lambda k, j: (j / count * 42, (0, 7.5, 16)[k])
            p.loft(fan if s > 0 else [f[::-1] for f in fan], uv, art, 'candy_wing')
            p.loft([[(x * 0.96, y * 0.96, z) for x, y, z in f] for f in (fan[::-1] if s > 0 else [f[::-1] for f in fan][::-1])], uv, art, 'candy_wing')
    return [Node(p)]


@prop('bag_hook', 'desk_props')
def bag_hook(hi):
    """책상 가장자리에 거는 가방 고리. 원점은 책상 윗면의 가장자리이고 앞(+Z)이 책상 바깥이다"""
    p = Part('bag_hook', hi)
    with p.at(0, 27, 0):
        p.lathe([{'p': [(0, 0), (20.5, 0)], 'mat': 'rubber', 'flat': True, 'density': 0.3},
                 {'p': [(20.5, 0), (22.6, 0.6), (23, 2.2), (23, 5.6), (22.2, 6.8), (20.6, 7)] if hi else [(20.5, 0), (22.8, 1.2), (23, 5.6), (20.8, 7)], 'mat': 'steel_warm'},
                 {'p': [(20.6 if hi else 20.8, 7), (0, 7)], 'mat': 'hook_art', 'flat': True}], p.n(20, 72))
    path = [(0, 8, 3.4), (0, -5, 3.4), (0, -9, 0.5), (0, -9.5, -8), (0, -9.5, -34), (0, -5, -50), (0, 7, -57), (0, 19, -51), (0, 22.5, -40)]
    p.tube(curve(path, p.n(14, 90)), 2.5, p.n(6, 24), 'steel_warm')
    with p.at(0, 22.5, -41):
        m = p.n(4, 14)
        ball = [(math.sin(math.pi * i / m) * 4.0, 2 - math.cos(math.pi * i / m) * 4.0) for i in range(m + 1)]
        ball[0], ball[-1] = (0, -2), (0, 6)
        p.lathe([{'p': ball[:2], 'mat': 'rubber', 'flat': True}, {'p': ball[1:-1], 'mat': 'rubber'}, {'p': ball[-2:], 'mat': 'rubber', 'flat': True}], p.n(8, 28))
    return [Node(p)]


# ==================== 회사 ====================
@prop('office_monitor', 'desk_office', slot='monitor_screen')
def office_monitor(hi):
    """24인치 모니터. 얇은 테두리와 한 장으로 접은 받침"""
    p = Part('office_monitor', hi)
    p.density = 0.42
    sw, sh = S.MONITOR_SCREEN
    w, h, t, lift = sw + 16, sh + 20, 9.0, 120.0
    n = p.n(3, 12)
    with p.at(0, 0, lift + h / 2, rx=90):
        prof = [(1.6, 0), (0, 1.6), (0, t - 0.8), (0.8, t)] if not hi else [(1.6, 0), (0.6, 0.35), (0.35, 0.6), (0, 1.6), (0, t - 0.8), (0.2, t - 0.2), (0.8, t), (1.1, t), (1.2, t - 0.2), (1.5, t - 0.2), (1.6, t)]
        p.slab(w, h, t, 5, 0, 'glass_black', segs=(n, 1), side='alloy_white', under='alloy_white', profile=prof, hole=(sw, sh, 1.2), top=(0.7, 'glass_black'), under_density=0.45)
        with p.at(0, -20, 0, ry=180), p.dense(0.6):
            p.slab(300, 170, 16, 22, (0, (12, 12)), 'alloy_white', segs=p.n((3, 1), (10, 8)), bottom=False)
            if hi:
                for i in range(15):
                    with p.at((i - 7) * 9, 58, 15.7):
                        p.slab(4, 18, 0.5, 2, 0, 'hole', segs=(4, 1), bottom=False)
        if hi:
            p.dot(w / 2 - 14, -h / 2 + 5.4, t + 0.02, 1.0, 'led', 14)
    with p.at(0, 30, 0), p.dense(0.7):  # 목과 발
        with p.at(0, 0, 4, rx=-6):
            p.slab(88, 9, 205, 4, 0.8, 'alloy_edge_w', segs=p.n((2, 1), (6, 3)), bottom=False)
        with p.at(0, -34, 0):
            p.slab(220, 170, 6, 14, (0.5, 1.4), 'alloy_edge_w', segs=p.n((3, 1), (12, 5)), under_density=0.25)
    screen = Part('screen', hi)
    with screen.at(0, -t, lift + h / 2, rx=90):
        ring = rrect(sw, sh, 1.2, 3)
        uv = [(x / sw + 0.5, y / sh + 0.5) for x, y in ring]
        screen.face(screen.points([(x, y, 0) for x, y in ring]), uv, uv, 'slot_monitor_screen')
    return [Node(p), Node(screen)]


@prop('office_keyboard', 'desk_office')
def office_keyboard(hi):
    p = Part('office_keyboard', hi)
    w, d = S.KEYBOARD
    t = 13.0
    planar = lambda x, y: (x / w + 0.5, y / d + 0.5)
    rows = {}
    for name, x, y, kw, kd in S.office_keys():
        rows.setdefault(round(y, 2), []).append((x, y, kw, kd))
    rows = [rows[k] for k in sorted(rows, reverse=True)]
    size = dict(segs=p.n((3, 1), (12, 5)), side='alloy_edge_w', under_density=0.25)
    field = (-7.5 * 23.4 - 0.4, 7.5 * 23.4 + 0.4, -d / 2 + 5.4, d / 2 - 5.4)
    if hi:
        p.slab(w, d, t, 7, (2.0, 1.4), 'alloy_edge_w', art=planar, **size)
        for row in rows:
            for x, y, kw, kd in row:
                with p.at(x, y, t - 0.6):
                    p.slab(kw, kd, 6.5, 2.6, (0, 1.2), 'key_office', segs=(8, 5), bottom=False, art=lambda a, b, x=x, y=y: planar(a + x, b + y))
    else:
        p.slab(w, d, t, 7, (2.0, 1.4), 'alloy_edge_w', art=planar, cap=lambda q, ring, z, pl: keyboard_top(q, ring, z, planar, rows, 5.9, 1.9, 'key_office', 'alloy_edge_w', field), **size)
    return [Node(p)]


@prop('office_mouse', 'desk_office')
def office_mouse(hi):
    p = Part('office_mouse', hi)
    n, m = p.n(20, 72), p.n(5, 24)
    # 앞이 낮고 뒤가 높은 조약돌
    prof = [(30 * math.cos(math.pi / 2 * i / m) ** 0.8, 2 + 30 * math.sin(math.pi / 2 * i / m)) for i in range(m + 1)]
    prof[-1] = (0, 32)
    p.lathe([{'p': [(0, 0), (28.5, 0)], 'mat': 'rubber', 'flat': True, 'density': 0.3},
             {'p': [(28.5, 0), *prof], 'mat': 'mouse', 'flat': True}], n, squash=(1.0, 52 / 30))
    p.warp = lambda x, y, z: (x * (1 - 0.0012 * abs(y)), y, z * (0.86 + 0.0026 * -y) if z > 2 else z)
    if hi:
        with p.at(0, 27, 27.5, rx=-34):  # 바퀴
            p.slab(5.5, 15, 1.6, 2.7, (0, 0.5), 'rubber', segs=(8, 4), bottom=False)
    return [Node(p)]


@prop('office_mug', 'desk_office')
def office_mug(hi):
    p = Part('office_mug', hi)
    n = p.n(22, 72)
    wall = [(31, 0), (34, 2.2), (38.6, 30), (40.5, 84)] if not hi else [(30, 0), (32.6, 0.6), (34.4, 2.6), (36.6, 13), (38.8, 32), (40, 56), (40.5, 84)]
    lip = [(40.5, 84), (39.6, 87.4), (37.6, 86), (37.2, 73)] if not hi else [(40.5, 84), (40.3, 86.4), (39.5, 87.6), (38.4, 87.5), (37.7, 86), (37.3, 73)]
    p.lathe([
        {'p': [(0, 2), (wall[0][0], 0)], 'mat': 'mug_plain', 'flat': True, 'density': 0.25},
        {'p': wall, 'mat': 'mug'}, {'p': lip, 'mat': 'mug_plain'}, {'p': [(37.2, 73), (0, 73)], 'mat': 'coffee', 'flat': True}], n)
    path = [(38, 0, 72), (54, 0, 73), (65, 0, 62), (66, 0, 44), (57, 0, 29), (37.4, 0, 23)]
    p.tube(curve(path, p.n(9, 60)), 5.2, p.n(7, 28), 'mug_plain', caps=False)
    return [Node(p)]


@prop('office_lamp', 'desk_office')
def office_lamp(hi):
    """관절 두 개짜리 스탠드. 전구는 따로 떼어 켜고 끌 수 있다"""
    p = Part('office_lamp', hi)
    p.density = 0.9
    foot, elbow, head = (0, 0, 20), (85, 0, 250), (-70, 0, 425)
    n = p.n(20, 72)
    p.lathe([{'p': [(0, 0), (68, 0)], 'mat': 'ink_metal', 'flat': True, 'density': 0.15},
             {'p': [(68, 0), (72, 4), (70, 12.5)] if not hi else [(68, 0), (71, 1), (72.4, 4), (72, 9), (70, 12.5)], 'mat': 'ink_metal', 'density': 0.7},
             {'p': [(70, 12.5), (22, 18), (12, 27), (0, 28)], 'mat': 'ink_metal', 'flat': True, 'density': 0.7}], n)
    for a, b, r in ((foot, elbow, 6.2), (elbow, head, 5.5)):
        p.tube([a, tuple((q + s) / 2 for q, s in zip(a, b)), b], r, p.n(8, 32), 'ink_metal', piece=140)
    for x, y, z in (elbow, head):
        with p.at(x, 11, z, rx=90):
            p.lathe([{'p': [(0, 0), (12, 0)], 'mat': 'brass', 'flat': True}, {'p': [(12, 0), (12, 22)], 'mat': 'brass'}, {'p': [(12, 22), (0, 22)], 'mat': 'brass', 'flat': True}], p.n(12, 48))
    shade = [(16, 50), (22, 51.5), (34, 26), (70, -36)]
    inner = [(68.4, -36.4), (32.4, 24.4), (16, 44)]
    with p.at(-95, 0, 405, ry=24):
        p.lathe([{'p': shade[::-1], 'mat': 'shade'}, {'p': [(16, 50), (0, 50)], 'mat': 'shade', 'flat': True, 'density': 0.4},
                 {'p': [(16, 44), (32.4, 24.4), (68.4, -36.4), (70, -36)], 'mat': 'shade_in', 'density': 0.7}], n)
    bulb = Part('bulb', hi)
    with bulb.at(-95, 0, 405, ry=24), bulb.at(0, 0, -36):
        m = p.n(6, 20)
        ball = [(math.sin(math.pi * i / m) * 24, 24 - math.cos(math.pi * i / m) * 24) for i in range(m + 1)]
        ball[0], ball[-1] = (0, 0), (0, 48)
        bulb.lathe([{'p': ball[:2], 'mat': 'slot_lamp_bulb', 'flat': True}, {'p': ball[1:-1], 'mat': 'slot_lamp_bulb'}, {'p': ball[-2:], 'mat': 'slot_lamp_bulb', 'flat': True}], p.n(12, 32))
    return [Node(p), Node(bulb)]


@prop('pen_cup', 'desk_office')
def pen_cup(hi):
    p = Part('pen_cup', hi)
    n = p.n(18, 64)
    p.lathe([{'p': [(0, 1), (33.6, 0)], 'mat': 'cream_glaze', 'flat': True, 'density': 0.2},
             {'p': [(33.6, 0), (36, 2.6), (36, 91)], 'mat': 'cream_glaze'}, {'p': [(36, 91), (35, 93.8), (33, 92), (33, 40)], 'mat': 'cream_glaze', 'density': 0.6},
             {'p': [(33, 40), (0, 40)], 'mat': 'hole', 'flat': True, 'density': 0.2}], n)
    for color, ang, tilt, kind in (('pencil_coral', 25, 9, 0), ('pencil_teal', 145, 11, 0), ('pen_ink', 240, 8, 1), ('ruler', 315, 5, 2)):
        a = math.radians(ang)
        with p.at(math.cos(a) * 17, math.sin(a) * 17, 42), p.at(rx=-math.sin(a) * tilt, ry=math.cos(a) * tilt):
            if kind == 0:
                p.lathe([{'p': [(3.7, 0), (3.7, 106)], 'mat': color}, {'p': [(3.7, 106), (0.9, 119)], 'mat': 'wood_raw'}, {'p': [(0.9, 119), (0, 122.5)], 'mat': 'lead', 'flat': True}], 6)
            elif kind == 1:
                p.lathe([{'p': [(4.3, 0), (4.3, 104)], 'mat': 'pen_ink'}, {'p': [(4.3, 104), (3.1, 105), (3.1, 112), (0, 113)], 'mat': 'brass'}], p.n(8, 32))
                with p.at(0, 4.6, 78, rx=-90):
                    p.slab(3.6, 38, 1.5, 1.2, (0, 0.4), 'brass', segs=p.n((1, 1), (6, 3)), bottom=False)
            else:
                p.box(20, 1.8, 112, 'ruler', bevel=0.4, bottom=False)
    return [Node(p)]


@prop('desk_mat', 'desk_office')
def desk_mat(hi):
    p = Part('desk_mat', hi)
    p.density = 0.35
    p.slab(640, 250, 2.2, 12, (0.2, 0.8), 'mat_art', segs=p.n((3, 1), (12, 4)), side='mat_plain', bottom=False)
    return [Node(p)]

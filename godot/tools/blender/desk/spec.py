"""책상 물건의 치수와 색. 숫자는 모두 여기에 있다. 단위는 밀리미터(따로 적지 않으면).

태블릿이 접히는 모양은 세 변의 길이가 정해진 삼각형 하나로 푼다.
  P 화면 아래 모서리가 닿는 곳, C 덮개가 접히는 줄, H 받침 뒤쪽 경첩
  P-C, C-H의 길이는 그대로이고 P-H(gap)만 바뀐다. 짧으면 서고(타자), 길면 눕는다(필기).
"""
import math

# ---------- 태블릿 ----------
SCREEN_W, SCREEN_H = 272.0, 170.0        # 켜지는 부분. 16:10, 대각선 12.6인치
BEZEL = 8.5                              # 화면 밖 테두리. 네 변이 모두 같다
BODY_W, BODY_H, BODY_T = SCREEN_W + BEZEL * 2, SCREEN_H + BEZEL * 2, 5.9
BODY_R, SCREEN_R, RIM = 14.0, 6.0, 0.9   # 몸통 모서리, 화면 모서리, 유리 둘레의 금속 테
CORNER = 6                               # 모서리 하나를 나누는 수(가벼운 모델)

# ---------- 덮개(받침, 다리, 등판) ----------
BASE_W, BASE_D, BASE_T = 290.0, 190.0, 4.6
CREASE = 96.0                            # P에서 C까지
LEG = 101.0                              # C에서 H까지
SHEET_T = 2.2                            # 다리와 등판의 두께
REST_Y = 4.0                             # P의 높이(책상에서)
HINGE_Y = 2.3
LEAN = 24.0                              # 세웠을 때 수직에서 뒤로 기운 각도
GAP_WRITE = 176.5                        # 눕혔을 때 P에서 H까지

PLATE_FROM, PLATE_TO = 97.5, 164.0       # 등판이 붙는 높이. 그 위는 카메라 자리라 비운다


def crease_at(lean):
    """기운 각도(도)에서 C의 자리. P 기준 (뒤로, 위로)"""
    a = math.radians(lean)
    up, out = CREASE, SHEET_T / 2
    # 몸통의 위쪽 방향은 (sin, cos), 등 쪽은 (cos, -sin)
    return (up * math.sin(a) + out * math.cos(a), up * math.cos(a) - out * math.sin(a))


def gap_for(lean):
    back, high = crease_at(lean)
    drop = high + REST_Y - HINGE_Y
    return back + math.sqrt(max(0.0, LEG ** 2 - drop ** 2))


def lean_for(gap):
    lo, hi = 5.0, 88.0
    for _ in range(60):
        mid = (lo + hi) / 2
        lo, hi = (mid, hi) if gap_for(mid) < gap else (lo, mid)
    return lo


GAP_STAND = gap_for(LEAN)
WRITE = 90.0 - lean_for(GAP_WRITE)       # 눕혔을 때 책상에서 들린 각도
KEYS_FROM = GAP_STAND + 8.6              # 경첩에서 글쇠가 시작하는 곳까지
KEYS_TO = GAP_WRITE - 3.0

# ---------- 글쇠 ----------
UNIT = 19.0                              # 글쇠 한 칸의 너비
KEY_GAP, KEY_H, KEY_TAPER = 2.4, 1.5, 0.9
_first = 11.6
_row = (KEYS_TO - KEYS_FROM - _first) / 4
ROW_PITCH = [_first, _row, _row, _row, _row]
ROWS = [
    [('`', '~', 1)] + [(k, s, 1) for k, s in zip('1234567890-=', '!@#$%^&*()_+')] + [('delete', '', 1.5)],
    [('tab', '', 1.5)] + [(k, h, 1) for k, h in zip('QWERTYUIOP', 'ㅂㅈㄷㄱㅅㅛㅕㅑㅐㅔ')] + [('[', '{', 1), (']', '}', 1), ('\\', '|', 1)],
    [('한/영', '', 1.75)] + [(k, h, 1) for k, h in zip('ASDFGHJKL', 'ㅁㄴㅇㄹㅎㅗㅓㅏㅣ')] + [(';', ':', 1), ("'", '"', 1), ('return', '', 1.75)],
    [('shift', '', 2.25)] + [(k, h, 1) for k, h in zip('ZXCVBNM', 'ㅋㅌㅊㅍㅠㅜㅡ')] + [(',', '<', 1), ('.', '>', 1), ('/', '?', 1), ('shift', '', 2.25)],
    [('fn', '', 1), ('ctrl', '', 1), ('alt', '', 1), ('cmd', '', 1.25), ('', '', 5.0), ('cmd', '', 1.25), ('alt', '', 1), ('left', '', 1), ('updown', '', 1), ('right', '', 1)],
]


def keys():
    """글쇠마다 (이름, 둘째 글자, 가운데 x, 경첩에서 앞으로 나온 거리, 너비, 깊이)"""
    out = []
    depth = KEYS_FROM
    for row, pitch in zip(ROWS, ROW_PITCH):
        x = -sum(w for *_, w in row) * UNIT / 2
        for name, second, units in row:
            out.append((name, second, x + units * UNIT / 2, depth + pitch / 2, units * UNIT - KEY_GAP, pitch - KEY_GAP))
            x += units * UNIT
        depth += pitch
    return out


# ---------- 휴대폰과 회사 물건 ----------
PHONE = (72.0, 148.0, 7.9)
PHONE_SCREEN = (67.0, 143.0)
MONITOR_SCREEN = (520.0, 325.0)          # 16:10, 24인치
KEYBOARD = (360.0, 125.0)
_OFFICE = [
    (list('`1234567890-=') + ['delete'], [1] * 13 + [2]),
    (['tab', *'QWERTYUIOP[]', '\\'], [1.5] + [1] * 12 + [1.5]),
    (['한/영', *"ASDFGHJKL;'", 'return'], [1.75] + [1] * 11 + [2.25]),
    (['shift', *'ZXCVBNM,./', 'shift'], [2.25] + [1] * 10 + [2.75]),
    (['ctrl', 'alt', 'cmd', '', 'cmd', 'alt', 'fn', 'ctrl'], [1.25, 1.25, 1.25, 6.25, 1.25, 1.25, 1.25, 1.25]),
]


def office_keys():
    """회사 키보드의 글쇠마다 (이름, 가운데 x, 가운데 y, 너비, 깊이)"""
    unit, pitch = 23.4, 22.8
    out = []
    for r, (names, widths) in enumerate(_OFFICE):
        x = -7.5 * unit
        for name, w in zip(names, widths):
            out.append((name, x + w * unit / 2, 45.5 - r * pitch, w * unit - 2.8, pitch - 3.0))
            x += w * unit
    return out


# ---------- 색 ----------
# 물건마다 이름을 하나 정하고 여기서 색을 고른다. 태블릿만 주인마다 다르다
INK, TEAL, CORAL, MUSTARD, CREAM, LEAF = '#39405a', '#3f7477', '#e2836f', '#e0b252', '#fbf3e4', '#5f8f62'
TABLET_COLORS = {
    'mine': {
        'alloy': '#c3c9d2', 'folio': '#3b6e73', 'folio_in': '#dfe6e3', 'deck': '#2f595e', 'key': '#f3f1ea', 'accent': '#e8b75a',
        'legend': '#4a5560', 'stitch': '#8fbcb8', 'pen': '#f7f8fa', 'pen_tip': '#c9cfd8', 'mark': '#6b9da0',
    },
    'harin': {
        'alloy': '#efe6e1', 'folio': '#d98f8b', 'folio_in': '#fbeeea', 'deck': '#c97d7b', 'key': '#fffaf6', 'accent': '#f2c1c0',
        'legend': '#8a6468', 'stitch': '#fbd9d4', 'pen': '#fffaf7', 'pen_tip': '#ecc9c4', 'mark': '#f0b9b2',
    },
}

# ---------- 묶음(그림 한 벌을 함께 쓰는 물건들) ----------
ATLASES = {
    'desk_tablet': {'size': 2048, 'variants': ['mine', 'harin']},
    'desk_paper': {'size': 2048},
    'desk_props': {'size': 2048},
    'desk_office': {'size': 2048},
}

if __name__ == '__main__':
    print(f'화면 {math.hypot(SCREEN_W, SCREEN_H) / 25.4:.2f}인치, 몸통 {BODY_W} x {BODY_H} x {BODY_T}')
    print(f'세움: 수직에서 {LEAN}도, 경첩까지 {GAP_STAND:.1f} / 눕힘: 책상에서 {WRITE:.1f}도, 경첩까지 {GAP_WRITE}')
    print(f'글쇠 {KEYS_FROM:.1f} ~ {KEYS_TO:.1f}, 줄 간격 {ROW_PITCH}, 글쇠 {len(keys())}개, 너비 {sum(w for *_, w in ROWS[0]) * UNIT}')

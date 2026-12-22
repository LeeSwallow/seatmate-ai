"""글자와 그림이 들어가는 것을 그린다: 포스터, 표지판, 책등, 화이트보드 필기, 발표 화면.

uv run --with pillow --with numpy python art.py
포스터를 바꾸려면 art/posters에 같은 이름의 그림(세로 724, 가로 512)을 넣고 이 파일을 다시 돌린다. 있는 그림은 덮어쓰지 않는다.
"""
import json
import math
import os
import random

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, '../../../assets/campus/textures'))
ART = os.path.join(HERE, 'art')
SCHOOL, SCHOOL_EN = '汐見坂大学', 'SHIOMIZAKA UNIVERSITY'  # 지어낸 이름이다
FILES = {'jp': 'NotoSansJP.ttf', 'kr': 'NotoSansKR.ttf', 'hand': 'KleeOne-SemiBold.ttf', 'pen': 'Yomogi-Regular.ttf', 'serif': 'ShipporiMincho-Bold.ttf'}
_fonts = {}

INK, PAPER, TEAL, CORAL, MUSTARD, NAVY, LEAF, CREAM = '#39405a', '#fbf8f1', '#3f7477', '#e2836f', '#e0b252', '#2f4470', '#5f8f62', '#fbf3e4'


def font(kind, size, weight=500):
    key = (kind, round(size), weight)
    if key not in _fonts:
        f = ImageFont.truetype(os.path.join(HERE, 'fonts', FILES[kind]), round(size))
        if kind in ('jp', 'kr'):
            f.set_variation_by_axes([weight])
        _fonts[key] = f
    return _fonts[key]


class Sheet:
    """두 배로 그려서 줄이는 종이. 좌표는 줄인 뒤의 크기로 적는다"""

    def __init__(self, w, h, color=PAPER, k=2):
        self.w, self.h, self.k = w, h, k
        self.img = Image.new('RGB', (w * k, h * k), color)
        self.d = ImageDraw.Draw(self.img)

    def _s(self, pts):
        return [tuple(v * self.k for v in p) for p in pts]

    def text(self, x, y, words, kind='jp', size=24, weight=500, fill=INK, anchor='la', gap=1.3):
        for i, line in enumerate(words.split('\n')):
            self.d.text((x * self.k, (y + i * size * gap) * self.k), line, font=font(kind, size * self.k, weight), fill=fill, anchor=anchor)
        return self

    def upright(self, x, y, words, kind='jp', size=24, weight=500, fill=INK, gap=1.08):
        """세로쓰기"""
        for i, c in enumerate(words):
            self.text(x, y + i * size * gap, c, kind, size, weight, fill, 'mt')
        return self

    def rect(self, x, y, w, h, fill=None, line=None, width=2, round=0):
        self.d.rounded_rectangle([v * self.k for v in (x, y, x + w, y + h)], round * self.k, fill, line, int(width * self.k))
        return self

    def disc(self, x, y, r, fill=None, line=None, width=2, ry=None):
        ry = r if ry is None else ry
        self.d.ellipse([v * self.k for v in (x - r, y - ry, x + r, y + ry)], fill, line, int(width * self.k))
        return self

    def poly(self, pts, fill):
        self.d.polygon(self._s(pts), fill)
        return self

    def line(self, pts, fill=INK, width=2):
        self.d.line(self._s(pts), fill, int(width * self.k), 'curve')
        r = width / 2
        for x, y in (pts[0], pts[-1]):
            self.disc(x, y, r, fill)
        return self

    def done(self):
        return self.img.resize((self.w, self.h), Image.LANCZOS)


# ---------- 포스터 ----------
P = (512, 724)


def poster_forum():
    s = Sheet(*P, NAVY)
    for i in range(9):
        s.poly([(0, 420 + i * 36), (512, 250 + i * 46), (512, 268 + i * 46), (0, 430 + i * 36)], ['#3b5488', '#48689c', '#5f86b0', '#86adc4', '#b9d3cf', '#e8d9a8', '#e9b878', '#e2836f', '#c9606a'][i])
    s.text(36, 44, '第12回', size=26, weight=600, fill='#ffd98a')
    s.text(34, 82, '学生研究\nフォーラム', size=70, weight=800, fill='#ffffff', gap=1.15)
    s.text(38, 262, 'STUDENT RESEARCH FORUM', size=20, weight=600, fill='#b9cbe8')
    s.rect(36, 596, 440, 92, '#ffffff', round=6)
    s.text(56, 610, '発表者募集', size=30, weight=800, fill=NAVY)
    s.text(56, 652, '口頭・ポスター　申込は学術支援課まで', size=17, weight=500, fill=INK)
    return s


def poster_photo():
    s = Sheet(*P, '#f2efe8')
    s.rect(34, 34, 444, 420, '#d9e6ec')
    s.poly([(34, 454), (34, 330), (150, 220), (250, 330), (330, 250), (478, 380), (478, 454)], '#7f9fae')
    s.poly([(34, 454), (34, 390), (190, 320), (340, 400), (478, 350), (478, 454)], '#4d7184')
    s.disc(372, 130, 42, '#f7c66f')
    s.rect(150, 300, 210, 130, INK, round=16).rect(210, 278, 80, 30, INK, round=8).disc(255, 366, 48, '#f2efe8').disc(255, 366, 38, '#5a7f92').disc(243, 354, 12, '#cfe2ea')
    s.text(36, 482, '冬の写真展', size=62, weight=800)
    s.text(38, 566, '写真部　学生会館 1F ギャラリー', size=22, weight=500)
    s.text(38, 604, '入場無料・どなたでもどうぞ', size=20, weight=400, fill='#6b7287')
    s.line([(38, 652), (474, 652)], CORAL, 4).text(38, 666, SCHOOL_EN + ' PHOTO CLUB', size=15, weight=600, fill=CORAL)
    return s


def poster_guitar():
    s = Sheet(*P, '#f3c86f')
    s.disc(180, 470, 128, '#c96f4a').disc(180, 330, 92, '#c96f4a').rect(120, 340, 120, 100, '#c96f4a').disc(180, 430, 40, '#5a3527').rect(152, 540, 56, 12, '#5a3527', round=3)
    s.rect(166, 60, 28, 320, '#7c4a34').rect(156, 34, 48, 62, '#5a3527', round=6)
    for i in range(4):
        s.line([(171 + i * 6, 90), (171 + i * 6, 540)], '#fbeed2', 1.2)
    s.upright(420, 48, '弾いてみる？', 'jp', 58, 800, '#5a3527', 1.05)
    s.text(300, 560, 'アコギ同好会', size=30, weight=800, fill='#5a3527')
    s.text(300, 604, '初心者歓迎', size=24, weight=600, fill='#a9502f')
    s.text(300, 642, '水・金 18時\n音楽練習室B', size=19, weight=500, fill='#5a3527')
    return s


def poster_library_job():
    s = Sheet(*P, '#e7f0ea')
    s.rect(0, 0, 512, 196, LEAF)
    s.text(36, 36, 'アルバイト募集', size=26, weight=600, fill='#e7f0ea')
    s.text(34, 76, '図書館で\n働きませんか', size=44, weight=800, fill='#ffffff', gap=1.2)
    x = 60
    for i, (h, c) in enumerate(zip((170, 200, 150, 190, 160, 205, 175, 145), ('#e2836f', '#fbf3e4', '#3f7477', '#e0b252', '#39405a', '#fbf3e4', '#c98268', '#7fa67c'))):
        s.rect(x, 440 - h, 44, h, c, round=3).rect(x + 8, 440 - h + 22, 28, 5, '#ffffff' if i % 2 else '#d9c9a4')
        x += 49
    s.rect(44, 440, 424, 12, '#b98f63')
    s.text(40, 478, '時給 1,150円', size=40, weight=800, fill='#2f5a43')
    s.text(40, 536, '配架・カウンター業務　週2日〜', size=21, weight=500)
    s.text(40, 568, '本学学生に限ります', size=18, weight=400, fill='#6b7287')
    for i in range(8):  # 떼어 가는 쪽지
        gone = i in (2, 5)
        if not gone:
            s.rect(i * 64, 618, 64, 106, '#f7fbf8', '#b9cdbf', 1)
            s.upright(i * 64 + 32, 628, '図書館学生係', 'jp', 13, 500, INK, 1.1)
        else:
            s.rect(i * 64, 618, 64, 106, '#c9b79a')
    return s


def poster_cafe():
    s = Sheet(*P, '#fbf0df')
    s.disc(256, 250, 190, '#f3d9b4')
    s.rect(150, 200, 190, 140, '#ffffff', round=20).poly([(150, 280), (340, 280), (318, 356), (172, 356)], '#ffffff')
    s.disc(352, 262, 40, None, '#ffffff', 14)
    s.disc(245, 204, 95, '#8a5a3c', ry=22).disc(245, 202, 78, '#a87348', ry=15)
    s.rect(110, 366, 280, 12, '#d9a679', round=6)
    for i in range(3):
        s.line([(200 + i * 46 + math.sin(t * 0.5) * 9, 170 - t * 7) for t in range(11)], '#d9b48c', 5)
    s.text(256, 470, 'カフェ ひだまり', size=46, weight=800, fill='#6b4530', anchor='ma')
    s.text(256, 536, '学内カフェ スタッフ募集', size=24, weight=600, fill=CORAL, anchor='ma')
    s.text(256, 584, '中央広場 時計塔となり\n授業の合間の2時間から OK', size=20, weight=500, fill='#6b4530', anchor='ma', gap=1.5)
    return s


def poster_exchange():
    s = Sheet(*P, '#ffffff')
    s.rect(0, 0, 512, 350, '#f6d9d2')
    s.rect(50, 60, 250, 130, '#ffffff', round=30).poly([(100, 180), (150, 180), (92, 226)], '#ffffff').text(175, 96, '안녕!', 'kr', 52, 800, TEAL, 'ma')
    s.rect(212, 206, 250, 110, TEAL, round=30).poly([(370, 306), (420, 306), (432, 346)], TEAL).text(337, 230, 'やあ！', 'jp', 46, 800, '#ffffff', 'ma')
    s.text(36, 382, '韓国語・日本語', size=42, weight=800, fill=TEAL)
    s.text(36, 438, 'おしゃべりテーブル', size=42, weight=800, fill=TEAL)
    s.text(38, 506, '한국어·일본어 언어 교환', 'kr', 24, 600, CORAL)
    s.text(38, 556, '毎週木曜 昼休み', size=24, weight=600)
    s.text(38, 594, '国際交流ラウンジ（図書館 2F）\n申し込み不要・お弁当持ち込み可', size=19, weight=400, fill='#5b627a', gap=1.5)
    s.rect(0, 690, 512, 34, TEAL)
    return s


def poster_writing():
    s = Sheet(*P, '#fdf6d8')
    for i in range(18):
        s.line([(0, 60 + i * 38), (512, 60 + i * 38)], '#e6dcb0', 1.4)
    s.text(36, 60, '卒論、', 'serif', 92, fill=INK).text(36, 168, '一行目から\n困っていませんか。', 'serif', 46, fill=INK, gap=1.5)
    s.poly([(360, 470), (430, 330), (462, 346), (392, 486), (356, 510)], CORAL).poly([(360, 470), (392, 486), (356, 510)], '#fbe3c3')
    s.line([(70, 440), (110, 426), (150, 446), (190, 428), (230, 446), (270, 430), (350, 508)], '#9aa3b8', 4)
    s.rect(36, 548, 440, 130, INK, round=4)
    s.text(58, 566, '論文の書き方 相談室', size=30, weight=700, fill='#ffffff')
    s.text(58, 614, '図書館 1F 学習支援デスク\n平日 13:00 - 18:00', size=19, weight=400, fill='#d5daea', gap=1.45)
    return s


def poster_career():
    s = Sheet(*P, '#3f7477')
    s.poly([(0, 724), (0, 560), (150, 560), (150, 470), (290, 470), (290, 380), (420, 380), (420, 290), (512, 290), (512, 724)], '#5f9a98')
    s.poly([(0, 724), (0, 620), (190, 620), (190, 540), (330, 540), (330, 460), (460, 460), (460, 380), (512, 380), (512, 724)], '#8cc0b4')
    s.disc(376, 326, 17, '#f3c86f').rect(362, 344, 28, 44, '#f3c86f', round=10)
    s.text(36, 48, '4年生のための', size=28, weight=600, fill='#f3e6bf')
    s.text(34, 90, '進路相談\nウィーク', size=66, weight=800, fill='#ffffff', gap=1.15)
    s.text(38, 262, '進学・就職・まだ決めていない人も', size=19, weight=500, fill='#dff0ec')
    s.text(38, 652, 'キャリアセンター　学生会館 2F', size=21, weight=700, fill='#234c4e')
    return s


POSTERS = {f.__name__[7:]: f for f in (poster_forum, poster_photo, poster_guitar, poster_library_job, poster_cafe, poster_exchange, poster_writing, poster_career)}


# ---------- 표지판과 쪽지 ----------
def sign_room():
    s = Sheet(420, 180, '#f7f7f4')
    s.rect(0, 0, 118, 180, TEAL).text(59, 90, '2F', size=44, weight=700, fill='#ffffff', anchor='mm')
    s.text(140, 22, '203', size=72, weight=700, fill=INK).text(278, 60, 'SEMINAR ROOM 3', size=13, weight=600, fill='#7a8196')
    s.text(142, 116, '第3演習室', size=36, weight=700, fill=INK)
    return s


def sign_exit():
    s = Sheet(420, 150, '#3d9a63')
    s.rect(22, 18, 114, 114, '#f4fff6', round=4).rect(92, 30, 34, 90, '#3d9a63')
    s.disc(66, 38, 10, '#3d9a63').line([(66, 52), (60, 80)], '#3d9a63', 14).line([(60, 80), (82, 96), (76, 118)], '#3d9a63', 9).line([(58, 82), (44, 104), (28, 104)], '#3d9a63', 9).line([(64, 56), (86, 68)], '#3d9a63', 7).line([(62, 56), (42, 74)], '#3d9a63', 7)
    s.text(276, 40, '非常口', size=52, weight=700, fill='#f4fff6', anchor='ma').text(276, 108, 'EXIT', size=20, weight=700, fill='#d9f5e2', anchor='ma')
    return s


def timetable():
    s = Sheet(560, 420, '#fffefb')
    s.rect(0, 0, 560, 58, INK).text(20, 13, '203 第3演習室 使用予定表', size=24, weight=700, fill='#ffffff')
    days, x0, y0, w, h = '月火水木金', 60, 96, 98, 62
    for i, d in enumerate(days):
        s.text(x0 + w * (i + 0.5), 66, d, size=20, weight=700, anchor='ma')
    use = {(0, 1): ('近代文学\n演習', '#f6d9d2'), (0, 3): ('卒業研究\nゼミ', '#cfe4df'), (1, 0): ('統計学\n演習', '#fbe7b8'), (1, 2): ('情報社会論\nゼミ', '#dbe3f3'), (2, 3): ('卒業研究\nゼミ', '#cfe4df'), (3, 1): ('英語講読', '#f6d9d2'), (3, 4): ('大学院\n合同ゼミ', '#e6dcef'), (4, 2): ('卒業研究\nゼミ', '#cfe4df'), (4, 0): ('データ分析', '#fbe7b8')}
    for j in range(5):
        s.text(30, y0 + h * (j + 0.5), str(j + 1), size=22, weight=700, anchor='mm')
        for i in range(5):
            words, color = use.get((i, j), ('', '#ffffff'))
            s.rect(x0 + w * i, y0 + h * j, w, h, color, '#c3c8d4', 1.4)
            if words:
                s.text(x0 + w * (i + 0.5), y0 + h * j + (12 if '\n' in words else 21), words, size=15, weight=600, anchor='ma', gap=1.3)
    return s


def notice_print():
    s = Sheet(300, 424, '#ffffff')
    s.text(150, 28, '提出期限のお知らせ', size=24, weight=700, anchor='ma').line([(30, 66), (270, 66)], INK, 1.5)
    s.text(30, 84, '卒業論文（正・副 2部）', size=18, weight=600).rect(30, 118, 240, 74, '#fdeecf').text(150, 128, '1月29日 正午', size=30, weight=800, fill='#c2503d', anchor='ma')
    s.text(150, 168, '学務課 窓口', size=15, weight=500, anchor='ma')
    for i in range(7):
        s.rect(30, 214 + i * 22, [240, 226, 236, 180, 240, 210, 120][i], 7, '#cfd3dd', round=3)
    s.text(270, 384, SCHOOL + ' 学務課', size=14, weight=500, anchor='ra')
    return s


def safety_map():
    s = Sheet(420, 300, '#ffffff')
    s.rect(0, 0, 420, 40, '#c2503d').text(210, 6, '避難経路図　2F', size=21, weight=700, fill='#ffffff', anchor='ma')
    for i in range(4):
        s.rect(24 + i * 94, 62, 90, 80, '#eef0f4' if i != 2 else '#fbe7b8', INK, 2).text(69 + i * 94, 90, str(201 + i), size=20, weight=600, anchor='ma')
    s.rect(24, 142, 372, 46, '#e3f2e8', INK, 2)
    for i in range(3):
        s.rect(24 + i * 94, 188, 90, 74, '#eef0f4', INK, 2)
    s.line([(255, 130), (255, 164), (350, 164)], '#3d9a63', 5).poly([(350, 154), (370, 164), (350, 174)], '#3d9a63').rect(312, 196, 84, 60, '#3d9a63').text(354, 214, '階段', size=20, weight=700, fill='#ffffff', anchor='ma')
    return s


def memo(words, color, kind='pen', size=30):
    s = Sheet(160, 160, color)
    s.text(80, 28, words, kind, size, fill=INK, anchor='ma', gap=1.25)
    return s


def plant_tag():
    s = Sheet(200, 110, '#fffaf0')
    s.rect(5, 5, 190, 100, None, '#c98268', 3, 6).text(100, 26, '교수님', 'kr', 44, 700, INK, 'ma')
    return s


def book_label():
    s = Sheet(120, 90, '#ffffff')
    s.rect(3, 3, 114, 84, None, '#c2503d', 3).text(60, 12, '361.4', size=24, weight=600, anchor='ma').line([(3, 46), (117, 46)], '#c2503d', 2).text(60, 50, 'S 27', size=22, weight=600, anchor='ma')
    return s


SMALL = {'room': sign_room, 'exit': sign_exit, 'timetable': timetable, 'deadline': notice_print, 'map': safety_map, 'plant': plant_tag, 'label': book_label,
         'memo_a': lambda: memo('鍵は\n203へ\n返却', '#f6e7a8'), 'memo_b': lambda: memo('ゼミ後\nカフェ\n行く人!', '#f8c9c0'), 'memo_c': lambda: memo('물 주는\n날: 화,금', '#cfe4df', 'kr', 30)}
WIDTHS = {'room': 0.30, 'exit': 0.34, 'timetable': 0.42, 'deadline': 0.21, 'map': 0.32, 'plant': 0.05, 'label': 0.03, 'memo_a': 0.076, 'memo_b': 0.076, 'memo_c': 0.076}  # 실제 너비(m)


def aged(img, seed):
    """종이가 조금 바래고 붓으로 칠한 듯한 얼룩"""
    r = random.Random(seed)
    small = Image.new('L', (9, 12))
    small.putdata([r.randint(238, 255) for _ in range(108)])
    return ImageChops.multiply(img, Image.merge('RGB', [small.resize(img.size, Image.BICUBIC).point(lambda v, k=k: min(255, int(v * k))) for k in (1.0, 0.995, 0.975)]))


def prints():
    """그림 한 장에 모두 모으고 어디에 있는지 적는다."""
    size = 2048
    sheet = Image.new('RGB', (size, size), '#d8d4cc')
    where = {}

    def put(name, img, x, y, width):
        img = aged(img, name)
        sheet.paste(img.resize((img.width + 8, img.height + 8), Image.BICUBIC), (x - 4, y - 4))  # 멀리서 옆 색이 묻지 않게 가장자리를 늘린다
        sheet.paste(img, (x, y))
        where[name] = dict(uv=[x / size, y / size, (x + img.width) / size, (y + img.height) / size], size=[width, round(width * img.height / img.width, 4)])
    os.makedirs(f'{ART}/posters', exist_ok=True)
    for i, (name, make) in enumerate(POSTERS.items()):
        path = f'{ART}/posters/{name}.png'
        if not os.path.exists(path):
            make().done().save(path)
        img = Image.open(path).convert('RGB').resize((496, 700), Image.LANCZOS)
        put(f'poster_{name}', img, 8 + (i % 4) * 512, 8 + (i // 4) * 716, 0.42 if i % 3 else 0.515)
    x, y, tall = 8, 1444, 0
    small = sorted(((name, make().done()) for name, make in SMALL.items()), key=lambda one: -one[1].height)  # 키 큰 것부터 줄지어 놓는다
    for name, img in small:
        if x + img.width + 8 > size:
            x, y, tall = 8, y + tall + 16, 0
        put(name, img, x, y, WIDTHS[name])
        x, tall = x + img.width + 16, max(tall, img.height)
    assert y + tall <= size, (y, tall)
    sheet.save(f'{OUT}/campus_prints_albedo.png')
    json.dump(where, open(f'{OUT}/campus_prints.json', 'w', encoding='utf-8', newline='\n'), indent=1)


# ---------- 책등 ----------
def spines():
    """한 칸이 책 한 권의 등이다. 줄마다 종류가 다르다: 논문, 학술지, 파일, 단행본"""
    r = random.Random(4)
    s = Sheet(2048, 1024, '#888888', 1)
    names = ['青木 遥', '石田 悠人', '上野 真帆', '江口 蓮', '小川 千尋', '金子 拓海', '木村 紗季', '佐藤 陽菜', '清水 航', '高橋 芽衣', '田中 樹', '中村 栞', '西田 結', '橋本 涼', '藤井 奏', '松本 凛']
    for i in range(16):  # 졸업 논문: 검정, 남색, 짙은 초록 표지에 금박
        x = i * 64
        s.rect(x, 0, 64, 512, ['#23283a', '#23283a', '#2b3c66', '#23283a', '#2d4a45', '#23283a', '#5a2f3a', '#23283a'][i % 8])
        s.rect(x, 0, 6, 512, '#3a4159').rect(x, 40, 64, 3, '#c9a95e').rect(x, 462, 64, 3, '#c9a95e')
        s.upright(x + 32, 62, '卒業論文', 'serif', 30, fill='#dcbf78').text(x + 32, 214, str(2019 + i // 2), 'serif', 22, fill='#dcbf78', anchor='ma').upright(x + 32, 262, names[i].replace(' ', ''), 'serif', 26, fill='#dcbf78').text(x + 32, 474, 'S', 'serif', 24, fill='#dcbf78', anchor='ma')
    tones = [('#e9e4d6', TEAL), ('#dfe7ee', NAVY), ('#f1ddd3', '#a9502f')]
    for i in range(24):  # 학술지: 같은 표지에 번호만 다르다
        x, (base, ink) = 1024 + i * 40, tones[i // 8]
        s.rect(x, 0, 40, 512, base).rect(x, 0, 40, 90, ink).text(x + 20, 30, str(41 + i % 8), size=22, weight=700, fill='#ffffff', anchor='ma')
        s.upright(x + 20, 120, ['社会情報研究', '言語文化論集', '認知科学年報'][i // 8], 'serif', 27, fill=ink).text(x + 20, 456, f"'{16 + i % 8}", size=18, weight=600, fill=ink, anchor='ma')
        s.rect(x + 39, 0, 1, 512, '#c9c4b8')
    for i in range(10):  # 문서 파일
        x, c = i * 102, ['#7fa9ad', '#e8a08f', '#efcf83', '#a9b7d6', '#9fc09a'][i % 5]
        s.rect(x, 512, 102, 512, c).rect(x + 14, 560, 74, 230, '#ffffff', round=4).upright(x + 51, 578, ['ゼミ資料', '調査票', '会計', '議事録', '実験記録', '文献', '発表原稿', '予算', '名簿', '備品'][i], size=34, weight=700).disc(x + 51, 920, 24, '#5b6170').disc(x + 51, 920, 17, '#2d3140')
        s.rect(x + 14, 800, 74, 40, '#ffffff', round=4).text(x + 51, 806, str(2020 + i % 6), size=24, weight=600, anchor='ma')
    titles = ['ことばの余白', '都市と記憶', '数理のかたち', '社会調査入門', '物語の構造', '統計の眼', '光と建築', '対話の作法', '海の経済史', '記号の森', '情報と社会', '庭の思想', '読むという旅', '時間の文化', '図書館の未来', '音の風景', '心を測る', '翻訳の現場']
    x = 1024
    for i, title in enumerate(titles):  # 단행본
        w = 52 if i % 3 else 64
        c, ink = [('#c96f58', '#fff6e8'), ('#f3ead8', INK), ('#3f7477', '#fff6e8'), ('#e0b252', '#4a3a20'), ('#39405a', '#e8ddc2'), ('#8fae8b', '#26382a'), ('#efe6e0', '#a9502f'), ('#6f88ad', '#ffffff')][(i * 5) % 8]
        s.rect(x, 512, w, 512, c).upright(x + w / 2, 556, title, 'serif' if i % 2 else 'jp', min(38, 330 / len(title)), 700, ink).rect(x, 536, w, 4, ink).rect(x, 960, w, 4, ink)
        s.rect(x + w / 2 - 20, 890, 40, 44, '#ffffff').rect(x + w / 2 - 20, 890, 40, 14, '#c2503d')  # 도서관 분류표
        x += w
    s.done().save(f'{ART}/spines.png')


# ---------- 화이트보드와 화면 ----------
def whiteboard():
    """세미나 도중의 필기. 가로 3.9m, 세로 1.24m를 2560×816에 그린다"""
    W, H = 2560, 816
    s = Sheet(W, H, '#fbfbf9', 1)
    r = random.Random(9)
    for _ in range(26):  # 덜 지워진 자국
        x, y = r.randint(-100, W), r.randint(0, H)
        s.line([(x + i * 36, y + math.sin(i + x) * 16) for i in range(r.randint(4, 12))], r.choice(['#eef1f6', '#f2f0ee', '#f3eef0']), r.randint(26, 60))
    s.img = s.img.filter(ImageFilter.GaussianBlur(7))
    s.d = ImageDraw.Draw(s.img)
    blue, black, red, green = '#2f5fae', '#3b4154', '#cf4b45', '#3b8a5f'

    def wobble(pts, color, width=6):
        out = []
        for (ax, ay), (bx, by) in zip(pts, pts[1:]):
            n = max(2, int(math.hypot(bx - ax, by - ay) / 26))
            out += [(ax + (bx - ax) * i / n + r.uniform(-1.6, 1.6), ay + (by - ay) * i / n + r.uniform(-1.6, 1.6)) for i in range(n)]
        s.line(out + [pts[-1]], color, width)

    def card(x, y, w, h, words, color, size=36):
        wobble([(x, y), (x + w, y + 3), (x + w - 3, y + h), (x + 2, y + h - 2), (x, y)], color)
        s.text(x + w / 2, y + h / 2, words, 'hand', size, fill=color, anchor='mm')

    def arrow(a, b, color=black):
        wobble([a, b], color)
        t = math.atan2(b[1] - a[1], b[0] - a[0])
        for q in (2.6, -2.6):
            wobble([b, (b[0] + math.cos(t + q) * 26, b[1] + math.sin(t + q) * 26)], color)
    s.text(60, 40, '卒論 中間発表まで', 'hand', 64, fill=black)
    wobble([(60, 122), (600, 116)], red, 7)
    for i, (who, what, done) in enumerate([('ソ ハリン', '3章 図を直す', False), ('佐藤', 'アンケート集計', True), ('田中', '先行研究を追加', False), ('中村', '参考文献リスト', True)]):
        y = 156 + i * 74
        wobble([(66, y + 10), (106, y + 10), (106, y + 48), (66, y + 48), (66, y + 10)], black, 5)
        if done:
            wobble([(70, y + 26), (86, y + 44), (120, y - 2)], red, 7)
        s.text(130, y, f'{who}　{what}', 'hand', 44, fill=black)
    s.text(66, 474, '発表 15分 + 質疑 10分', 'hand', 44, fill=blue)
    s.text(66, 548, '1/15 (203)', 'hand', 76, fill=red)
    s.disc(230, 596, 206, None, red, 6, ry=66)
    s.text(70, 716, '※ レジュメは前日までに共有', 'hand', 36, fill=black)
    # 연구 모형
    s.text(860, 36, '研究モデル', 'hand', 52, fill=blue)
    card(860, 130, 300, 116, '席の近さ', blue, 48)
    card(860, 330, 300, 116, '話す回数', blue, 48)
    card(1330, 230, 300, 116, '集中時間', green, 48)
    arrow((1172, 190), (1318, 268))
    arrow((1172, 388), (1318, 312))
    s.text(1200, 168, 'H1 +', 'hand', 38, fill=black).text(1200, 372, 'H2 ?', 'hand', 38, fill=red)
    s.text(870, 500, 'H1  隣の席だと長く続く\nH2  話しすぎると短くなる?', 'hand', 42, fill=black, gap=1.5)
    s.text(870, 660, '→ 交互作用も見ること!', 'hand', 44, fill=red)
    # 그래프
    ox, oy = 1800, 420
    arrow((ox, oy), (ox, oy - 330))
    arrow((ox, oy), (ox + 560, oy))
    wobble([(ox + 14 + i * 26, oy - 30 - 250 * math.exp(-((i - 11) / 5.6) ** 2)) for i in range(21)], blue, 7)
    for i in range(12):
        s.disc(ox + 40 + i * 42 + r.uniform(-10, 10), oy - 40 - 240 * math.exp(-(((40 + i * 42) / 26 - 11) / 5.6) ** 2) + r.uniform(-26, 26), 7, red)
    s.text(ox - 10, oy - 384, '集中(分)', 'hand', 36, fill=black).text(ox + 470, oy + 14, '会話量', 'hand', 36, fill=black)
    s.text(1800, 520, 'n = 128', 'hand', 46, fill=black).text(2010, 520, 'r = .41**', 'hand', 46, fill=black)
    s.text(1800, 600, '次回: 考察の書き方', 'hand', 50, fill=green)
    wobble([(1800, 668), (2230, 662)], green, 6)
    s.text(1800, 696, '読む本 → 『対話の作法』2章', 'hand', 38, fill=black)
    s.done().save(f'{OUT}/campus_board_albedo.png')


def clock_face():
    s = Sheet(512, 512, '#fffdf8')
    for i in range(60):
        a = i / 60 * math.tau
        long, wide = (34, 10) if i % 5 == 0 else (14, 4)
        s.line([(256 + math.sin(a) * 238, 256 - math.cos(a) * 238), (256 + math.sin(a) * (238 - long), 256 - math.cos(a) * (238 - long))], '#3a4050', wide)
    for i in range(1, 13):
        a = i / 12 * math.tau
        s.text(256 + math.sin(a) * 172, 256 - math.cos(a) * 172, str(i), size=44, weight=600, fill='#3a4050', anchor='mm')
    s.done().save(f'{ART}/clock.png')


# ---------- 창밖 ----------
def outside_art():
    """창밖 건물에 붙는 글자와 무늬"""
    s = Sheet(1024, 256, '#e9e2d6')
    s.rect(14, 14, 996, 228, None, '#cbbfae', 4)
    s.disc(130, 128, 76, NAVY).text(130, 120, '汐', 'serif', 88, fill='#f3e6c6', anchor='mm')
    s.text(236, 40, SCHOOL, 'serif', 104, fill=NAVY, gap=1).text(240, 180, SCHOOL_EN, size=39, weight=600, fill='#5b6784')
    s.done().save(f'{ART}/out_sign.png')
    s = Sheet(1024, 128, '#4a5262')
    s.text(512, 60, '図 書 館　LIBRARY', size=72, weight=600, fill='#ffffff', anchor='mm')
    s.done().save(f'{ART}/out_library.png')
    for name, base, ink, words in (('out_banner_a', NAVY, '#ffffff', '汐見坂大学'), ('out_banner_b', CORAL, '#ffffff', '学生研究週間')):
        s = Sheet(256, 640, base)
        s.poly([(0, 640), (0, 520), (256, 420), (256, 640)], '#e0b252' if base == NAVY else '#fbf3e4').upright(128, 54, words, 'jp', 76 if len(words) == 5 else 64, 700, ink, 1.06)
        s.done().save(f'{ART}/{name}.png')
    s = Sheet(512, 512, '#fffaf0')
    for i in range(12):
        a = i / 12 * math.tau
        long = 60 if i % 3 == 0 else 38
        s.line([(256 + math.sin(a) * 226, 256 - math.cos(a) * 226), (256 + math.sin(a) * (226 - long), 256 - math.cos(a) * (226 - long))], '#3a4050', 20 if i % 3 == 0 else 12)
    s.done().save(f'{ART}/out_clock.png')


def clouds():
    """뭉게구름. R은 두께, G는 햇빛을 받는 쪽. 좌우가 이어진다"""
    w, h, r = 2048, 512, random.Random(21)
    body, light = Image.new('L', (w, h), 0), Image.new('L', (w, h), 0)
    for _ in range(15):
        cx, base, wide = r.randint(0, w), r.choice([r.randint(150, 260), r.randint(280, 430)]), r.randint(70, 250)
        lump, shine = Image.new('L', (w, h), 0), Image.new('L', (w, h), 0)
        a, b = ImageDraw.Draw(lump), ImageDraw.Draw(shine)
        for _ in range(int(wide / 5)):
            u = r.gauss(0, 0.42)
            if abs(u) > 1:
                continue
            size = wide * (0.13 + 0.20 * (1 - abs(u)) * r.random())
            x, y = cx + u * wide, base - size * 0.55 - (1 - u * u) * wide * 0.30 * r.random()
            for off in (-w, 0, w):
                a.ellipse((x + off - size, y - size * 0.82, x + off + size, y + size * 0.82), fill=255)
                b.ellipse((x + off - size * 0.86 + size * 0.10, y - size * 0.80, x + off + size * 0.90, y + size * 0.42), fill=235)
        a.rectangle((0, base + 5, w, h), fill=0)  # 바닥이 평평한 구름
        lump, shine = lump.filter(ImageFilter.GaussianBlur(3.2)), shine.filter(ImageFilter.GaussianBlur(7))
        light = Image.composite(shine, light, lump)
        body = ImageChops.lighter(body, lump)
    wisp = Image.new('L', (w, h), 0)
    d = ImageDraw.Draw(wisp)
    for _ in range(26):  # 높이 뜬 새털구름
        x, y, n = r.randint(0, w), r.randint(20, 210), r.randint(120, 420)
        for off in (-w, 0, w):
            d.ellipse((x + off, y, x + off + n, y + r.randint(4, 11)), fill=r.randint(50, 110))
    wisp = wisp.filter(ImageFilter.GaussianBlur(9))
    Image.merge('RGB', [ImageChops.lighter(body, wisp), ImageChops.lighter(light, wisp.point(lambda v: min(255, v * 2))), body]).save(f'{OUT}/campus_clouds.png')


def leaves():
    """잎 뭉치 네 가지. R은 밝기, 알파는 모양. 색은 계절에 따라 셰이더가 입힌다"""
    size, r = 512, random.Random(5)
    sheet = Image.new('RGBA', (size * 2, size * 2), (150, 150, 150, 0))
    for q in range(4):
        big = Image.new('RGBA', (size * 2, size * 2), (120, 120, 120, 0))
        d = ImageDraw.Draw(big)
        spots = sorted(((r.gauss(0, 0.27), r.gauss(0, 0.25)) for _ in range(520)), key=lambda p: -p[1] + r.uniform(-0.25, 0.25))
        for u, v in spots:
            if u * u + v * v > 0.20:
                continue
            x, y, a = (0.5 + u) * size * 2, (0.5 + v) * size * 2, r.uniform(0, math.tau)
            long, wide = r.uniform(30, 48), r.uniform(15, 24)
            tone = int(max(40, min(255, 158 - v * 190 + r.uniform(-38, 38))))
            pts = []
            for k in range(14):
                t = k / 14 * math.tau
                px, py = math.cos(t) * long, math.sin(t) * wide * (1 - 0.35 * math.cos(t))
                pts.append((x + px * math.cos(a) - py * math.sin(a), y + px * math.sin(a) + py * math.cos(a)))
            d.polygon(pts, fill=(tone, tone, tone, 255))
        sheet.paste(big.resize((size, size), Image.LANCZOS), ((q % 2) * size, (q // 2) * size))
    # 투명한 곳의 색을 잎 색과 비슷하게 채워 멀리서 테두리가 생기지 않게 한다
    solid = Image.new('RGB', sheet.size, (138, 138, 138))
    solid.paste(sheet.convert('RGB'), mask=sheet.getchannel('A'))
    solid.putalpha(sheet.getchannel('A'))
    solid.save(f'{OUT}/campus_leaves.png')


def slide():
    s = Sheet(1024, 640, '#ffffff', 2)
    s.rect(0, 0, 1024, 92, TEAL).text(40, 22, '3. 結果：隣に人がいると集中は続くか', size=36, weight=700, fill='#ffffff')
    s.line([(90, 520), (90, 150)], INK, 3).line([(90, 520), (590, 520)], INK, 3)
    for i, (a, b) in enumerate([(120, 170), (160, 230), (150, 280), (190, 310)]):
        s.rect(130 + i * 115, 520 - a, 40, a, '#c9ced9', round=3).rect(174 + i * 115, 520 - b, 40, b, CORAL, round=3).text(172 + i * 115, 532, f'第{i + 1}週', size=20, weight=500, anchor='ma')
    s.rect(640, 150, 22, 22, '#c9ced9').text(674, 147, 'ひとり', size=22).rect(640, 188, 22, 22, CORAL).text(674, 185, 'となりに同期', size=22)
    s.text(640, 260, '平均 +21分', size=52, weight=800, fill=CORAL)
    s.text(640, 340, '・会話は休憩中が中心\n・4週目で差が最大\n・同期だから、かもしれない', size=25, weight=500, gap=1.7)
    s.line([(40, 590), (984, 590)], '#d5d9e2', 2).text(40, 600, f'{SCHOOL}　卒業研究ゼミ', size=18, weight=500, fill='#7a8196').text(984, 600, '12 / 18', size=18, weight=500, fill='#7a8196', anchor='ra')
    s.done().save(f'{OUT}/campus_slide_albedo.png')


if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(ART, exist_ok=True)
    prints()
    spines()
    clock_face()
    whiteboard()
    outside_art()
    clouds()
    leaves()
    slide()
    print('그림 저장:', OUT)

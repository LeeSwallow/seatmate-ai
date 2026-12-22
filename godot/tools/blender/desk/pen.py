"""종이와 상표를 그리는 붓. 자리와 크기는 모두 밀리미터로 적는다."""
import math
import random
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter, ImageFont

OUT = Path(__file__).parent / 'build' / 'art'
FONTS = Path('C:/Windows/Fonts')
# 모두 SIL Open Font License 1.1(나눔글꼴). 글꼴 파일은 앱에 넣지 않고 그림으로만 쓴다
FACE = {
    'serif': 'NanumMyeongjo.ttf', 'serif_b': 'NanumMyeongjoBold.ttf', 'sans': 'NanumGothic.ttf', 'sans_b': 'NanumGothicBold.ttf',
    'round': 'NanumSquareRoundR.ttf', 'round_b': 'NanumSquareRoundB.ttf', 'round_eb': 'NanumSquareRoundEB.ttf', 'pen': 'NanumPen.ttf', 'neat': 'NanumBarunpenR.ttf',
}


class Paper:
    def __init__(self, name, w, h, ppmm=8, fill=(0, 0, 0, 0), over=2, seed=1):
        self.name, self.w, self.h = name, w, h
        self.k = ppmm * over
        self.over = over
        self.size = (round(w * self.k), round(h * self.k))
        # 바탕이 꽉 찬 그림은 RGB로 두어야 옅은 색이 겹쳐 칠해진다. 비운 그림은 색과 투명도를 그대로 적는다
        solid = fill[3] == 255
        self.img = Image.new('RGB' if solid else 'RGBA', self.size, fill[:3] if solid else fill)
        self.g = ImageDraw.Draw(self.img, 'RGBA')
        self.height = None
        self.rnd = random.Random(seed)

    # ---------- 도형 ----------
    def px(self, *v):
        return [round(a * self.k) for a in v]

    def rect(self, x, y, w, h, fill, r=0.0, line=None, width=0.3):
        box = self.px(x, y, x + w, y + h)
        self.g.rounded_rectangle(box, round(r * self.k), fill=fill, outline=line, width=max(1, round(width * self.k)) if line else 0)

    def disc(self, x, y, r, fill=None, line=None, width=0.3, ry=None):
        ry = ry or r
        self.g.ellipse(self.px(x - r, y - ry, x + r, y + ry), fill=fill, outline=line, width=max(1, round(width * self.k)) if line else 0)

    def poly(self, points, fill):
        self.g.polygon([(p[0] * self.k, p[1] * self.k) for p in points], fill=fill)

    def line(self, points, color, width=0.3):
        pts = [(x * self.k, y * self.k) for x, y in points]
        w = max(1, round(width * self.k))
        self.g.line(pts, fill=color, width=w, joint='curve')
        r = w / 2
        for x, y in (pts[0], pts[-1]):
            self.g.ellipse((x - r, y - r, x + r, y + r), fill=color)

    def glow(self, colors, vertical=True):
        """위에서 아래로(또는 왼쪽에서 오른쪽으로) 이어지는 색"""
        n = 256
        strip = Image.new('RGB', (1, n) if vertical else (n, 1))
        for i in range(n):
            t = i / (n - 1) * (len(colors) - 1)
            a, b, f = colors[int(t)], colors[min(int(t) + 1, len(colors) - 1)], t - int(t)
            c = tuple(round(p + (q - p) * f) for p, q in zip(rgb(a), rgb(b)))
            strip.putpixel((0, i) if vertical else (i, 0), c)
        self.img = strip.resize(self.size, Image.BICUBIC)
        self.g = ImageDraw.Draw(self.img, 'RGBA')

    # ---------- 활자 ----------
    def font(self, face, size):
        return ImageFont.truetype(str(FONTS / FACE[face]), max(4, round(size * self.k)))

    def text(self, x, y, s, size, color, face='sans', anchor='lm', track=0.0):
        f = self.font(face, size)
        if not track:
            return self.g.text((x * self.k, y * self.k), s, font=f, fill=color, anchor=anchor)
        total = sum(f.getlength(c) for c in s) + track * self.k * (len(s) - 1)
        at = x * self.k - (total / 2 if anchor[0] == 'm' else total if anchor[0] == 'r' else 0)
        for c in s:
            self.g.text((at, y * self.k), c, font=f, fill=color, anchor='l' + anchor[1])
            at += f.getlength(c) + track * self.k

    def block(self, x, y, w, s, size, color, face='serif', lead=1.75, indent=0.0):
        """양쪽을 맞춘 문단. 다음 줄의 y를 돌려준다"""
        f = self.font(face, size)
        lines, now, limit = [], '', (w - indent) * self.k
        for word in s.split(' '):
            trial = f'{now} {word}'.strip()
            if f.getlength(trial) > limit and now:
                lines.append(now)
                now, limit = word, w * self.k
            else:
                now = trial
        lines.append(now)
        for i, one in enumerate(lines):
            left = x + (indent if i == 0 else 0)
            words = one.split(' ')
            slack = (w - (indent if i == 0 else 0)) * self.k - sum(f.getlength(t) for t in words)
            gap = slack / max(1, len(words) - 1) if i < len(lines) - 1 else f.getlength(' ')
            at = left * self.k
            for t in words:
                self.g.text((at, y * self.k), t, font=f, fill=color, anchor='lm')
                at += f.getlength(t) + gap
            y += size * lead
        return y

    # ---------- 손으로 그은 것 ----------
    def stroke(self, points, color, width=0.45, wobble=0.12, layer=None):
        """펜으로 그은 줄. 굵기와 길이 조금씩 흔들린다"""
        pts = smooth(points, 14)
        g = layer or self.g
        phase = self.rnd.random() * 9
        last, gone, prev = None, 0.0, pts[0]
        for i, (x, y) in enumerate(pts):
            t = i / max(1, len(pts) - 1)
            gone += math.dist(prev, (x, y))
            prev = (x, y)
            x += math.sin(gone * 0.42 + phase) * wobble
            y += math.cos(gone * 0.31 + phase * 2) * wobble
            r = width * self.k / 2 * (0.72 + 0.28 * math.sin(min(1, t * 5) * math.pi / 2)) * (1 - 0.35 * max(0, t - 0.8) * 5 * 0.5)
            X, Y = x * self.k, y * self.k
            if last:
                g.line((*last, X, Y), fill=color, width=max(1, round(r * 2)))
            g.ellipse((X - r, Y - r, X + r, Y + r), fill=color)
            last = (X, Y)

    def ring(self, x, y, rx, ry, color, width=0.5, turns=1.12):
        n = 26
        start = -2.2 + self.rnd.random() * 0.5
        self.stroke([(x + math.cos(start + i / n * 2 * math.pi * turns) * rx * (1 + i / n * 0.05), y + math.sin(start + i / n * 2 * math.pi * turns) * ry * (1 + i / n * 0.08)) for i in range(n + 1)], color, width)

    def wave(self, x1, x2, y, color, width=0.45, size=0.55):
        n = max(4, int((x2 - x1) / 1.1))
        self.stroke([(x1 + (x2 - x1) * i / n, y + (size if i % 2 else -size)) for i in range(n + 1)], color, width, 0.05)

    def arrow(self, points, color, width=0.45):
        self.stroke(points, color, width)
        (x1, y1), (x2, y2) = points[-2], points[-1]
        a = math.atan2(y2 - y1, x2 - x1)
        for d in (2.6, -2.6):
            self.stroke([(x2, y2), (x2 + math.cos(a + d) * 2.4, y2 + math.sin(a + d) * 2.4)], color, width, 0.03)

    def hand(self, x, y, s, size, color, face='pen', tilt=0.0, loose=1.0, bold=0.0, anchor='l'):
        """손글씨. 글자마다 높이와 기울기를 조금씩 바꾼다. tilt는 줄 전체의 기울기(도)"""
        f = self.font(face, size)
        if anchor == 'm':
            x -= sum(f.getlength(c) for c in s) / self.k / 2
        at, a = 0.0, math.radians(tilt)
        for c in s:
            wide = f.getlength(c)
            if c != ' ':
                pad = round(size * self.k * 0.6)
                box = Image.new('L', (round(wide) + pad * 2, round(size * self.k) + pad * 2))
                ImageDraw.Draw(box).text((pad, box.height / 2), c, font=f, fill=255, anchor='lm', stroke_width=round(bold * self.k))
                box = box.rotate(-tilt + self.rnd.uniform(-2.2, 2.2) * loose, Image.BICUBIC)
                dy = self.rnd.uniform(-0.035, 0.035) * size * loose
                X = x * self.k + at * math.cos(a) - pad
                Y = (y + dy) * self.k + at * math.sin(a) - box.height / 2
                ink = Image.new('RGBA', box.size, (*rgb(color), 0))
                ink.putalpha(box)
                spot = (max(0, round(X)), max(0, round(Y)))
                if self.img.mode == 'RGBA':
                    self.img.alpha_composite(ink, spot)
                else:
                    self.img.paste(ink, spot, ink)
            at += wide * self.rnd.uniform(0.96, 1.03)
        self.g = ImageDraw.Draw(self.img, 'RGBA')
        return x + at / self.k

    def marker(self, x1, x2, y, color, tall=3.6):
        """형광펜. 글자 위에 곱해서 아래 글자가 비친다"""
        sheet = Image.new('RGB', self.size, (255, 255, 255))
        g = ImageDraw.Draw(sheet)
        lean = 0.5
        jag = [self.rnd.uniform(-0.16, 0.16) for _ in range(4)]
        g.polygon([(p * self.k, q * self.k) for p, q in (
            (x1 + lean, y - tall / 2 + jag[0]), (x2 + lean, y - tall / 2 + jag[1]), (x2 - lean, y + tall / 2 + jag[2]), (x1 - lean, y + tall / 2 + jag[3]))], fill=color)
        for end in (x1, x2):  # 시작과 끝에 잉크가 고인다
            g.polygon([(p * self.k, q * self.k) for p, q in ((end - 0.5 + lean, y - tall / 2), (end + 0.5 + lean, y - tall / 2), (end + 0.5 - lean, y + tall / 2), (end - 0.5 - lean, y + tall / 2))], fill=darker(color, 0.93))
        self.img = ImageChops.multiply(self.img, sheet)
        self.g = ImageDraw.Draw(self.img, 'RGBA')

    # ---------- 요철 ----------
    def relief(self):
        """높낮이 그림. 128이 바닥이고 밝을수록 높다"""
        if self.height is None:
            self.height = Image.new('L', self.size, 128)
        return ImageDraw.Draw(self.height)

    def stitch(self, inset, r, color, step=3.4, length=2.3, width=0.55, sides='tblr'):
        """가장자리를 따라 박음질한다"""
        path = outline(self.w - inset * 2, self.h - inset * 2, r)
        path = [(x + self.w / 2, y + self.h / 2) for x, y in path]
        h = self.relief()
        total, dash = 0.0, []
        for (x1, y1), (x2, y2) in zip(path, path[1:] + path[:1]):
            n = max(1, int(math.dist((x1, y1), (x2, y2)) / 0.25))
            for i in range(n):
                x, y = x1 + (x2 - x1) * i / n, y1 + (y2 - y1) * i / n
                side = 't' if y < inset + 1 else 'b' if y > self.h - inset - 1 else 'l' if x < self.w / 2 else 'r'
                if (total % step) < length and side in sides:
                    dash.append((x, y))
                elif dash:
                    self._dash(dash, color, width, h)
                    dash = []
                total += math.dist((x1, y1), (x2, y2)) / n
        if dash:
            self._dash(dash, color, width, h)

    def _dash(self, pts, color, width, h):
        xy = [(x * self.k, y * self.k) for x, y in pts]
        if len(xy) < 2:
            return
        h.line(xy, fill=96, width=round((width + 0.7) * self.k))
        h.line(xy, fill=190, width=round(width * self.k))
        self.line(pts, color, width)

    # ---------- 끝내기 ----------
    def grain(self, amount=3):
        """종이의 잔 얼룩"""
        small = Image.effect_noise((max(8, self.size[0] // 6), max(8, self.size[1] // 6)), 24).resize(self.size, Image.BICUBIC)
        big = Image.effect_noise((max(4, self.size[0] // 160), max(4, self.size[1] // 160)), 40).resize(self.size, Image.BICUBIC)
        both = ImageChops.add(small, big, scale=2)
        tint = both.point(lambda v: 255 - max(0, min(255, round((128 - v) * amount / 64 + amount))))
        self.img = ImageChops.multiply(self.img, Image.merge('RGB', (tint, tint, tint)))
        self.g = ImageDraw.Draw(self.img, 'RGBA')

    def save(self, soften=0.0):
        OUT.mkdir(parents=True, exist_ok=True)
        size = (self.size[0] // self.over, self.size[1] // self.over)
        img = bleed(self.img) if self.img.mode == 'RGBA' else self.img
        img.resize(size, Image.LANCZOS).save(OUT / f'{self.name}.png')
        if self.height is not None:
            h = self.height.filter(ImageFilter.GaussianBlur((0.12 + soften) * self.k))
            h.resize(size, Image.LANCZOS).save(OUT / f'{self.name}_h.png')
        print(f'  {self.name}: {size[0]}x{size[1]}')


def bleed(img):
    """투명한 곳의 색을 둘레의 색으로 채워 가장자리에 검은 테가 생기지 않게 한다"""
    alpha = img.getchannel('A')
    solid = Image.new('RGBA', img.size)
    solid.paste(img, mask=alpha.point(lambda v: 255 if v > 8 else 0))
    spread = solid.filter(ImageFilter.BoxBlur(6))
    r, g, b, a = spread.split()
    lift = lambda c: ImageChops.divide(c, a) if hasattr(ImageChops, 'divide') else c
    out = Image.merge('RGB', (r, g, b))
    if a.getextrema()[1]:
        import numpy as np
        px = np.asarray(spread).astype('float32')
        px[..., :3] = np.where(px[..., 3:] > 0, px[..., :3] * 255 / np.maximum(px[..., 3:], 1), 0)
        out = Image.fromarray(px[..., :3].clip(0, 255).astype('uint8'))
    out.paste(img.convert('RGB'), mask=alpha.point(lambda v: 255 if v > 8 else 0))
    out = out.convert('RGBA')
    out.putalpha(alpha)
    return out


def rgb(c):
    if isinstance(c, str):
        return tuple(int(c[i:i + 2], 16) for i in (1, 3, 5))
    return tuple(c[:3])


def fade(c, a):
    return (*rgb(c), round(a * 255))


def darker(c, k):
    return tuple(round(v * k) for v in rgb(c))


def mix(a, b, t):
    return tuple(round(p + (q - p) * t) for p, q in zip(rgb(a), rgb(b)))


def outline(w, h, r, n=8):
    out = []
    for cx, cy, a0 in ((w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90), (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            out.append((cx + math.cos(a) * r, cy + math.sin(a) * r))
    return out


def smooth(points, n):
    """점을 부드럽게 잇는다(캣멀롬)"""
    if len(points) < 3:
        (x1, y1), (x2, y2) = points[0], points[-1]
        m = max(2, int(math.dist(points[0], points[-1]) / 0.35))
        return [(x1 + (x2 - x1) * i / m, y1 + (y2 - y1) * i / m) for i in range(m + 1)]
    p = [points[0], *points, points[-1]]
    out = []
    for i in range(1, len(p) - 2):
        for j in range(n):
            t = j / n
            out.append(tuple(0.5 * (2 * p[i][k] + (p[i + 1][k] - p[i - 1][k]) * t + (2 * p[i - 1][k] - 5 * p[i][k] + 4 * p[i + 1][k] - p[i + 2][k]) * t * t + (3 * p[i][k] - p[i - 1][k] - 3 * p[i + 1][k] + p[i + 2][k]) * t ** 3) for k in (0, 1)))
    return [*out, points[-1]]

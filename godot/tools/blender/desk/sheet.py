"""그림 여러 장을 한 장에 모아 본다. python sheet.py 결과.png 너비 그림..."""
import sys
from pathlib import Path

from PIL import Image

out, width, names = sys.argv[1], int(sys.argv[2]), sys.argv[3:]
images = [Image.open(n).convert('RGBA') for n in names]
rows, row, x = [], [], 0
tall = int(width / 2.6)
for i in images:
    s = min(tall / i.height, width / i.width)
    i = i.resize((round(i.width * s), round(i.height * s)), Image.LANCZOS)
    if x + i.width > width and row:
        rows.append(row)
        row, x = [], 0
    row.append(i)
    x += i.width + 8
rows.append(row)
sheet = Image.new('RGBA', (width, sum(max(i.height for i in r) + 8 for r in rows)), (120, 128, 140, 255))
y = 0
for r in rows:
    x = 0
    for i in r:
        sheet.alpha_composite(i, (x, y))
        x += i.width + 8
    y += max(i.height for i in r) + 8
Path(out).parent.mkdir(parents=True, exist_ok=True)
sheet.convert('RGB').save(out)

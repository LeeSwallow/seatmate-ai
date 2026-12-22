"""구운 그림 네 장을 한 장에 모아 본다. python look_atlas.py desk_paper"""
import sys
from pathlib import Path

from PIL import Image

T = Path(__file__).resolve().parents[3] / 'assets' / 'desk' / 'textures'
name, rest = sys.argv[1], sys.argv[2:] or ['albedo', 'normal', 'orm']
sheet = Image.new('RGB', (1000 * len(rest), 1000))
for i, k in enumerate(rest):
    sheet.paste(Image.open(T / f'{name}_{k}.png').convert('RGB').resize((996, 996)), (i * 1000, 0))
sheet.save(Path(__file__).parent / 'build' / 'look' / f'{name}.png')

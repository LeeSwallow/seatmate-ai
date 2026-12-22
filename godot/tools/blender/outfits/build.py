"""옷을 만든다.
    blender --background --python build.py -- <낼 폴더> <옷 이름> [<옷 이름> ...] [--size 2048] [--fast]
옷 하나가 items/<이름>.py 하나다. ITEM(이름, 자리, 색), build(뼈대에 맞춰 짓기), dress(그림 그리기)를 갖는다."""
import importlib
import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np

from engine import cover, export
from engine.body import Body, CHARACTER
from engine.top import Frame


def make(name, out, body, size=2048):
    t = time.time()
    m = importlib.import_module('items.' + name)
    item = dict(m.ITEM)
    print(f"{item['id']}")
    g = m.build(Frame(body))
    print(f'  짓기 {time.time() - t:.0f}초')
    g.folder = f"{out}/{item['id']}"
    g.layout(item.pop('size', size))
    m.dress(g)
    shapes = g.shapes() if hasattr(g, 'shapes') else {}
    item['cover'] = cover.table(body, g, margin=item.pop('margin', 0.022), reach=item.pop('reach', 0.09), skip=item.pop('open', ()))
    item['springs'] = g.springs
    item['size'] = g.size_of()
    export.glb(f"{g.folder}/{g.id}.glb", g, shapes, getattr(g, 'extra', ()))
    json.dump(item, open(f'{g.folder}/wear.json', 'w', encoding='utf-8'), ensure_ascii=False, indent=1, default=float)
    print(f"  끝 {time.time() - t:.0f}초, 삼각형 {item['size']['triangles']}, GLB {os.path.getsize(f'{g.folder}/{g.id}.glb') // 1024}KB")


if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:]
    size = 2048
    if '--size' in args:
        i = args.index('--size')
        size = int(args[i + 1])
        del args[i:i + 2]
    for name in args[1:]:
        make(name, args[0], Body(CHARACTER), size)

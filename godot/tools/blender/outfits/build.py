"""옷을 만든다.
    blender --background --python build.py -- <낼 폴더> <옷 이름> [<옷 이름> ...] [--size 2048]
    blender --background --python build.py -- <낼 폴더> --item <옷 이름> ...   다시 짓지 않고 item.json만 쓴다
옷 하나가 items/<이름>.py 하나다. ITEM(이름, 자리, 색), build(뼈대에 맞춰 짓기), dress(그림 그리기)를 갖고,
마켓에 올릴 것이면 MARKET(한 줄 소개, 꼬리표, goes=함께 입는 옷)도 갖는다.

<낼 폴더>/<id>/ 에 다음이 생긴다. 폴더를 godot/assets/outfits에 두면 옷장과 마켓이 저절로 찾는다.
    <id>.glb             사람 뼈대에 묶인 옷(앞 +Z, 왼쪽 +X)
    <id>_albedo/normal/orm/tint.png (+ .import: 고도가 GPU용으로 눌러 담고 밉맵을 만들게 한다)
    wear.json            자리, 겹, 색, 덮는 칸(modules/wardrobe/core/closet.gd가 읽는다)
    item.json            마켓 항목(modules/market/schema/item.schema.json)
"""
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

# 옷의 끝이 손목과 발목 언저리에 걸리면 손과 발을 따라 꺾인다. 소매와 바짓단은 아래팔과 정강이만 따른다
LET_GO = {
    'top': {'Hand': 'LowerArm'}, 'outer': {'Hand': 'LowerArm'}, 'dress': {'Hand': 'LowerArm'},
    'bottom': {'Foot': 'LowerLeg', 'Toes': 'LowerLeg'},
}
RELEASED = '2026-12-22'
# 고도가 그림을 GPU용으로 눌러 담고 밉맵을 만들게 한다. 그대로 두면 2048 그림 한 장이 22MB를 차지한다
IMPORT = {
    'albedo': {'compress/mode': '2', 'compress/high_quality': 'true', 'compress/normal_map': '2', 'mipmaps/generate': 'true'},
    'normal': {'compress/mode': '2', 'compress/high_quality': 'false', 'compress/normal_map': '1', 'mipmaps/generate': 'true'},
    'orm': {'compress/mode': '2', 'compress/high_quality': 'true', 'compress/normal_map': '2', 'mipmaps/generate': 'true'},
    'tint': {'compress/mode': '2', 'compress/high_quality': 'true', 'compress/normal_map': '2', 'mipmaps/generate': 'true'},
}


def let_go(g, slot):
    """옷이 따르지 않아야 할 뼈의 무게를 윗뼈로 옮긴다"""
    names = list(g.body.bones)
    for side in ('Left', 'Right'):
        for a, b in LET_GO.get(slot, {}).items():
            if side + a in names and side + b in names:
                i, j = names.index(side + a), names.index(side + b)
                g.W[:, j] += g.W[:, i]
                g.W[:, i] = 0


def market(item, m, folder):
    """마켓 항목(item.json). 그림 폴더 안의 파일 이름만 적는다.
    credits와 license의 글은 마켓 화면에 그대로 나온다. 저장소의 경로나 도구 이름은 적지 않는다(그것은 CREDITS.md에 있다)"""
    info = getattr(m, 'MARKET', None)
    if info is None:
        return None
    variants = [{'id': k, 'name': v['name'], 'swatch': v['swatch']} for k, v in item['variants'].items()]
    payload = {
        'scene': f"{item['id']}.glb",
        'manifest': 'wear.json',
        'fits': ['character.harin'],
        'covers': info.get('covers', [item['slot']]),
        'variants': variants[:8],
    }
    if info.get('goes'):
        payload['x-with'] = list(info['goes'])
    out = {
        'schema': 'seatmate.item/1',
        'id': 'outfit.' + item['id'].replace('_', '-'),
        'kind': 'outfit',
        'version': info.get('version', '1.0.0'),
        'name': item['name'],
        'summary': info['summary'],
        'description': info.get('description', ''),
        'price': 0,
        'released': info.get('released', RELEASED),
        'tags': info.get('tags', []),
        'collections': info.get('collections', []),
        'credits': [{'name': 'SeatMate', 'role': '옷본, 모양, 그림'}],
        'license': {'name': '직접 만듦', 'commercial': True, 'modify': True, 'redistribute': True,
                    'note': '처음부터 직접 만든 옷이다. 실제 상표나 남의 의상을 본뜨지 않았다.'},
        'goes_with': ['outfit.' + w.split(':')[0].replace('_', '-') for w in info.get('goes', [])][:8],
        'payload': payload,
    }
    if os.path.exists(f'{folder}/thumb.webp'):
        out['thumbnail'] = 'thumb.webp'
    return out


def import_settings(folder, id):
    """그림마다 .import의 [params]를 정한다. 고도가 이미 만든 파일이면 uid와 경로는 두고 이 값만 바꾼다"""
    for k, want in IMPORT.items():
        path = f'{folder}/{id}_{k}.png.import'
        if not os.path.exists(path):
            with open(path, 'w', encoding='utf-8', newline='\n') as f:
                f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\n')
                f.write(''.join(f'{a}={b}\n' for a, b in want.items()))
            continue
        with open(path, encoding='utf-8') as f:
            lines = f.read().split('\n')
        seen = set()
        for i, line in enumerate(lines):
            key = line.split('=', 1)[0]
            if key in want:
                lines[i] = f'{key}={want[key]}'
                seen.add(key)
        lines += [f'{a}={b}' for a, b in want.items() if a not in seen]
        with open(path, 'w', encoding='utf-8', newline='\n') as f:
            f.write('\n'.join(lines).rstrip('\n') + '\n')


def shelve(m, item, folder):
    """wear.json 곁에 item.json을 쓴다. 대표 그림(thumb.webp)이 있으면 함께 적는다"""
    sale = market(item, m, folder)
    if not sale:
        return
    disk = sum(os.path.getsize(os.path.join(folder, f)) for f in os.listdir(folder) if f.endswith(('.glb', '.png', '.webp')))
    sale['size'] = {'triangles': item['size']['triangles'], 'disk_mb': round(disk / 1048576, 2)}
    with open(f'{folder}/item.json', 'w', encoding='utf-8', newline='\n') as f:
        json.dump(sale, f, ensure_ascii=False, indent=2)
        f.write('\n')


def reshelve(name, out):
    """다시 짓지 않고 item.json만 새로 쓴다(대표 그림을 넣은 뒤 등)"""
    m = importlib.import_module('items.' + name)
    folder = f"{out}/{m.ITEM['id']}"
    with open(f'{folder}/wear.json', encoding='utf-8') as f:
        shelve(m, json.load(f), folder)
    import_settings(folder, m.ITEM['id'])
    print(f"{m.ITEM['id']} item.json")


def make(name, out, body, size=2048):
    t = time.time()
    m = importlib.import_module('items.' + name)
    item = dict(m.ITEM)
    print(f"{item['id']}")
    g = m.build(Frame(body))
    let_go(g, item['slot'])
    print(f'  짓기 {time.time() - t:.0f}초')
    g.folder = f"{out}/{item['id']}"
    g.layout(item.pop('size', size))
    m.dress(g)
    shapes = g.shapes() if hasattr(g, 'shapes') else {}
    reach, skip = item.pop('reach', 0.09), item.pop('open', ())
    item['cover'] = cover.table(body, g, margin=item.pop('margin', 0.022), reach=reach, skip=skip)
    if item['slot'] == 'outer':
        # 앞을 연 겉옷은 비스듬히 보면 앞섶 안쪽이 들여다보인다. 안에 입은 옷은 앞섶에서 더 깊은 곳까지 남긴다
        item['cover_inner'] = cover.table(body, g, margin=item.pop('margin_inner', 0.05), reach=reach, skip=skip)
    item['springs'] = g.springs
    item['size'] = g.size_of()
    export.glb(f"{g.folder}/{g.id}.glb", g, shapes, getattr(g, 'extra', ()))
    with open(f'{g.folder}/wear.json', 'w', encoding='utf-8', newline='\n') as f:
        json.dump(item, f, ensure_ascii=False, indent=1, default=float)
        f.write('\n')
    import_settings(g.folder, g.id)
    shelve(m, item, g.folder)
    print(f"  끝 {time.time() - t:.0f}초, 삼각형 {item['size']['triangles']}, GLB {os.path.getsize(f'{g.folder}/{g.id}.glb') // 1024}KB")


if __name__ == '__main__':
    args = sys.argv[sys.argv.index('--') + 1:]
    size = 2048
    if '--size' in args:
        i = args.index('--size')
        size = int(args[i + 1])
        del args[i:i + 2]
    if '--item' in args:
        args.remove('--item')
        for name in args[1:]:
            reshelve(name, args[0])
        sys.exit(0)
    for name in args[1:]:
        make(name, args[0], Body(CHARACTER), size)

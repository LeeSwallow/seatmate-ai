"""세미나실의 물건을 모두 다시 만든다.

blender.exe --background --factory-startup --python build.py -- [묶음 이름...] [--fast]
묶음 이름을 적지 않으면 전부 만든다. --fast는 그림을 반으로 줄이고 그늘을 거칠게 구워 모양만 빨리 본다.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.dirname(HERE)]
sys.dont_write_bytecode = True

import kit  # noqa: E402
import sets  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, '../../../assets/campus')).replace('\\', '/')


def build(name, fast=False):
    kit.start(threads=4)
    spec = sets.SETS[name]
    props = [make() for make in spec['props']]
    size = spec['size'] // 2 if fast else spec['size']
    kit.pack_uv(props, size, margin_px=6)
    texture = f'campus_{name}'
    kit.bake_set(texture, props, f'{OUT}/textures', size=size, ao_samples=12 if fast else 64, ao_reach=spec.get('reach', 0.45), emission=spec.get('emission', False), dirt=spec.get('dirt', 0.45))
    facts = {}
    for p in props:
        lods = p.spread()
        kit.export_glb(f'{OUT}/models/{p.name}.glb', lods, material=texture, textures=f'../textures/{texture}', emission=spec.get('emission', False))
        facts[p.name] = dict(set=name, triangles=[kit.tri_count(o) for o in lods], collision=p.boxes)
    note(facts)


def note(facts):
    """물건마다 삼각형 수와 부딪힘 상자를 적어 둔다. Godot 쪽 조립기가 읽는다."""
    path = f'{OUT}/models/props.json'
    known = json.load(open(path, encoding='utf-8')) if os.path.exists(path) else {}
    known.update(facts)
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        json.dump(dict(sorted(known.items())), f, ensure_ascii=False, indent=1)


if __name__ == '__main__':
    words = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    fast = '--fast' in words
    names = [w for w in words if not w.startswith('--')] or list(sets.SETS)
    for one in names:
        build(one, fast)
    kit.log('모두 끝')

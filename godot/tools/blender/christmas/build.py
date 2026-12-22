"""크리스마스 묶음을 다시 만든다.

blender.exe --background --factory-startup --python build.py -- [cutout] [frost] [gifts] [desk] [trees] [--fast]
아무것도 적지 않으면 전부 만든다. trees(나무, 리스, 가랜드)는 gifts와 desk를 구운 뒤의 모델을 쓰므로 먼저 두 묶음을 한 번은 만들어야 한다.
--fast는 그림을 절반으로 줄이고 그늘을 거칠게 구워 모양만 빨리 본다.
"""
import json
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.dirname(HERE)]
sys.dont_write_bytecode = True

import bpy  # noqa: E402
import kit  # noqa: E402

import assemble  # noqa: E402
import cutout  # noqa: E402
import props_desk  # noqa: E402
import props_gifts  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, '../../../assets/christmas')).replace('\\', '/')
CACHE = os.path.join(HERE, '.cache').replace('\\', '/')
THREADS = 3
ATLASES = {
    'gifts': dict(size=2048, props=props_gifts.PROPS, inner=('basket',), reach=0.30, dirt=0.45),
    'desk': dict(size=2048, props=props_desk.PROPS + props_desk.ORNAMENTS, inner=('mini_pot', 'orn_', 'topper', 'pinecone', 'berries', 'bow_big', 'core'), reach=0.10, dirt=0.45),
}


def atlas(name, fast):
    spec = ATLASES[name]
    kit.start(threads=THREADS)
    props = [make() for make in spec['props']]
    size = spec['size'] // 2 if fast else spec['size']
    kit.pack_uv(props, size, margin_px=5)
    texture = f'xmas_{name}'
    kit.bake_set(texture, props, f'{OUT}/textures', size=size, ao_samples=10 if fast else 56, ao_reach=spec['reach'], dirt=spec['dirt'], margin=6)
    facts = {}
    for p in props:
        lods = p.spread()
        facts[p.name] = dict(atlas=texture, triangles=[kit.tri_count(o) for o in lods], collision=p.boxes)
        if not p.name.startswith(spec['inner']):
            kit.export_glb(f'{OUT}/models/{p.name}.glb', lods, material=texture, textures=f'../textures/{texture}')
    # 나무와 리스가 가져다 쓸 가벼운 모델만 남겨 둔다
    keep = [o for p in props if p.name.startswith(spec['inner']) for o in p.lods]
    for o in list(bpy.data.objects):
        if o not in keep:
            bpy.data.objects.remove(o)
    os.makedirs(CACHE, exist_ok=True)
    bpy.ops.wm.save_as_mainfile(filepath=f'{CACHE}/{name}.blend', compress=True)
    note(facts)


def note(facts):
    path = f'{OUT}/models/props.json'
    known = json.load(open(path, encoding='utf-8')) if os.path.exists(path) else {}
    known.update(facts)
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        json.dump(dict(sorted(known.items())), f, ensure_ascii=False, indent=1)


if __name__ == '__main__':
    words = sys.argv[sys.argv.index('--') + 1:] if '--' in sys.argv else []
    fast = '--fast' in words
    steps = [w for w in words if not w.startswith('--')] or ['cutout', 'frost', 'gifts', 'desk', 'trees']
    for step in steps:
        if step in ATLASES:
            atlas(step, fast)
        elif step == 'cutout':
            kit.start(threads=THREADS)
            cutout.bake_cutout(f'{OUT}/textures')
        elif step == 'frost':
            kit.start(threads=THREADS)
            cutout.bake_frost(f'{OUT}/textures')
        elif step == 'trees':
            kit.start(threads=THREADS)
            note(assemble.build_all(OUT, CACHE))
        else:
            raise SystemExit(f'모르는 단계: {step}')
    kit.log('모두 끝')

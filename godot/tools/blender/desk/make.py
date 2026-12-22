"""책상 물건을 굽고 내보낸다.

blender --background --factory-startup --python make.py -- <묶음 이름> [--size 1024] [--samples 16] [--view 물건]

1. 물건마다 정밀한 모델과 가벼운 모델을 만든다(props.py)
2. 가벼운 모델을 한 장의 그림에 펼쳐 채운다
3. 정밀한 모델에서 색, 노말, AO, 거칠기와 금속을 굽는다(CPU, 스레드 4개)
4. LOD를 만들고 물건마다 GLB 하나로 내보낸다. 재질에는 이름만 있고 그림은 Godot에서 붙인다
"""
import argparse
import json
import math
import sys
import time
from pathlib import Path

import bpy
import numpy as np
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
sys.path[:0] = [str(HERE)]
import looks  # noqa: E402
import spec as S  # noqa: E402
from props import PROPS  # noqa: E402

OUT = HERE.parents[2] / 'assets' / 'desk'
MM = 0.001
T0 = time.time()
LOD1 = {'default': 0.42, 'notebook_mine': 0.3, 'notebook_harin': 0.3, 'student_id': 0.5, 'thesis_page': 0.5, 'handout': 0.5}


def log(*a):
    print(f'[책상 {time.time() - T0:6.1f}s]', *a, flush=True)


def start(threads=4):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.device = 'CPU'
    s.render.threads_mode, s.render.threads = 'FIXED', threads
    s.cycles.use_denoising = False
    s.world = bpy.data.worlds.new('world')
    s.world.light_settings.distance = 0.03
    return s


def tris(me):
    return sum(len(p.vertices) - 2 for p in me.polygons)


def only(*obs, active=None):
    bpy.ops.object.select_all(action='DESELECT')
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = active or obs[0]


def polish(ob):
    """면의 크기로 무게를 준 노말을 넣는다. 넓은 면은 평평하고 깎인 모서리만 둥글게 보인다"""
    only(ob)
    m = ob.modifiers.new('wn', 'WEIGHTED_NORMAL')
    m.keep_sharp, m.weight, m.mode = True, 100, 'FACE_AREA'
    bpy.ops.object.modifier_apply(modifier=m.name)


def triangulate(ob):
    """굽기와 게임이 같은 세모를 쓰게 한다. 다르면 노말맵에 금이 간다"""
    only(ob)
    m = ob.modifiers.new('t', 'TRIANGULATE')
    m.quad_method, m.ngon_method, m.min_vertices = 'BEAUTY', 'BEAUTY', 4
    bpy.ops.object.modifier_apply(modifier=m.name)


def build(atlas):
    """[(물건 이름, [(조각, 가벼운 것, 정밀한 것)])]"""
    shared = bpy.data.materials.new(atlas)
    shared['atlas'] = True
    out = []
    for name, info in PROPS.items():
        if info['atlas'] != atlas:
            continue
        low, high = info['fn'](False), info['fn'](True)
        row = []
        for a, b in zip(low, high):
            la, hb = a.part.build(), b.part.build(sharp=35)
            la.name = f'{name}.{a.part.name}'
            hb.name = f'{name}.{b.part.name}.high'
            la.data.name, hb.data.name = la.name, hb.name
            triangulate(la)
            slot = a.part.names[0].startswith('slot_')
            if not slot:
                la.data.materials.clear()
                la.data.materials.append(shared)
                la.data.polygons.foreach_set('material_index', [0] * len(la.data.polygons))
                polish(la)
            row.append((a, la, hb, slot))
        out.append((name, row))
        log(name, '가벼운 것', [tris(r[1].data) for r in row], '정밀한 것', [tris(r[2].data) for r in row])
    return shared, out


def pack(rows, size, margin):
    """모든 조각을 한 장에 채운다. 조각마다 정한 해상도의 비율은 지킨다"""
    lows = [r[1] for _, row in rows for r in row if not r[3]]
    copies = []
    for i, ob in enumerate(lows):
        c = ob.copy()
        c.data = ob.data.copy()
        c.data.uv_layers.remove(c.data.uv_layers['art'])
        c.location = ((i % 8) * 0.9, (i // 8) * 0.9, 0)
        bpy.context.scene.collection.objects.link(c)
        copies.append(c)
    only(*copies)
    bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    joined.name = 'joined'
    bpy.ops.object.transform_apply(location=True, rotation=False, scale=False)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.pack_islands(rotate=True, rotate_method='CARDINAL', scale=True, margin_method='FRACTION', margin=margin / size, shape_method='CONCAVE')
    bpy.ops.object.mode_set(mode='OBJECT')
    uv = np.empty(len(joined.data.loops) * 2, 'f4')
    joined.data.uv_layers['UVMap'].data.foreach_get('uv', uv)
    at = 0
    for ob in lows:
        n = len(ob.data.loops) * 2
        ob.data.uv_layers['UVMap'].data.foreach_set('uv', uv[at:at + n])
        at += n
    pts = uv.reshape(-1, 2)
    area = world = 0.0
    for p in joined.data.polygons:
        q = pts[list(p.loop_indices)]
        x, y = q[:, 0], q[:, 1]
        area += abs(np.dot(x, np.roll(y, -1)) - np.dot(y, np.roll(x, -1))) / 2
        world += p.area
    log(f'채운 비율 {area * 100:.0f}%, 평균 {math.sqrt(area * size * size / world) / 1000:.2f} px/mm')
    # 물건마다 실제 해상도
    for name, row in rows:
        den = []
        for a, low, _, slot in row:
            if slot:
                continue
            u = np.empty(len(low.data.loops) * 2, 'f4')
            low.data.uv_layers['UVMap'].data.foreach_get('uv', u)
            u = u.reshape(-1, 2)
            best = 0
            for p in sorted(low.data.polygons, key=lambda p: -p.area)[:6]:
                q = u[list(p.loop_indices)]
                x, y = q[:, 0], q[:, 1]
                best = max(best, math.sqrt(abs(np.dot(x, np.roll(y, -1)) - np.dot(y, np.roll(x, -1))) / 2 * size * size / max(p.area, 1e-12)) / 1000)
            den.append(round(best, 2))
        log('   px/mm', name, den)
    return lows, joined


def bake(shared, rows, lows, joined, size, samples, atlas, variants):
    scene = bpy.context.scene
    shared.use_nodes = True
    nodes = shared.node_tree.nodes
    tex = nodes.new('ShaderNodeTexImage')
    nodes.active = tex
    highs = [r[2] for _, row in rows for r in row if not r[3]]
    for i, ob in enumerate(highs):
        ob.location = ((i % 8) * 0.9, (i // 8) * 0.9, 0)
    for _, row in rows:
        for a, low, high, slot in row:
            low.hide_render = True
            if slot:
                high.hide_render = True
    looks.dress()
    b = scene.render.bake
    b.use_selected_to_active, b.use_cage = True, False
    b.cage_extrusion, b.max_ray_distance = 0.0014, 0.0045
    b.margin, b.margin_type = 10, 'EXTEND'
    b.target = 'IMAGE_TEXTURES'

    def shoot(kind, name, spp, **more):
        img = bpy.data.images.new(name, size, size, alpha=False, float_buffer=True)
        img.colorspace_settings.name = 'Non-Color'
        tex.image = img
        scene.cycles.samples = spp
        only(*highs, joined, active=joined)
        bpy.ops.object.bake(type=kind, use_clear=True, **more)
        px = np.empty(size * size * 4, 'f4')
        img.pixels.foreach_get(px)
        log('구움', name)
        return px.reshape(size, size, 4)[..., :3]

    looks.use_pass('SHAPE')
    normal = shoot('NORMAL', 'normal', max(8, samples // 2), normal_space='TANGENT', normal_r='POS_X', normal_g='POS_Y', normal_b='POS_Z')
    ao = shoot('AO', 'ao', samples * 3)[..., 0]
    looks.use_pass('RM')
    rm = shoot('EMIT', 'rm', max(4, samples // 4))
    looks.use_pass('ALBEDO')
    ao = np.clip((ao - 0.05) / 0.95, 0, 1)
    empty = rm[..., 1] <= 0
    save(f'{atlas}_normal', flood(np.clip(normal, 0, 1), empty))
    save(f'{atlas}_orm', flood(np.dstack([ao, rm[..., 1], rm[..., 2]]), empty))
    for v in variants or ['']:
        if v:
            looks.use_palette(v)
        color = shoot('EMIT', f'albedo_{v}', max(6, samples // 2))
        # 구석의 그늘을 색에도 조금 담는다. 게임의 AO는 간접광에만 걸리기 때문이다
        color = color * (0.72 + 0.28 * ao[..., None]) * (1 - (1 - ao[..., None]) * np.array([0.0, 0.05, 0.08]))
        c = np.clip(color, 0, 1)
        c = np.where(c <= 0.0031308, c * 12.92, 1.055 * np.power(c, 1 / 2.4) - 0.055)
        save(f'{atlas}_{v}_albedo' if v else f'{atlas}_albedo', flood(c, empty))


def flood(px, empty):
    """빈 곳을 둘레의 색으로 채운다. 작게 줄인 그림(밉맵)에서 검은색이 스며들지 않게 한다"""
    levels = [(px * ~empty[..., None], (~empty).astype('f4'))]
    while levels[-1][1].shape[0] > 1:
        c, a = levels[-1]
        c = c[0::2, 0::2] + c[1::2, 0::2] + c[0::2, 1::2] + c[1::2, 1::2]
        a = a[0::2, 0::2] + a[1::2, 0::2] + a[0::2, 1::2] + a[1::2, 1::2]
        k = np.maximum(a, 1)
        levels.append((c / k[..., None], np.minimum(a, 1)))
    fill = levels[-1][0]
    for c, a in levels[-2::-1]:
        fill = fill.repeat(2, 0).repeat(2, 1)
        fill = np.where(a[..., None] > 0, c, fill)
    return fill


def save(name, px):
    h, w, _ = px.shape
    img = bpy.data.images.new('out', w, h, alpha=False)
    img.colorspace_settings.name = 'Non-Color'
    full = np.ones((h, w, 4), 'f4')
    full[..., :3] = px
    img.pixels.foreach_set(full.ravel())
    folder = OUT / 'textures'
    folder.mkdir(parents=True, exist_ok=True)
    img.filepath_raw, img.file_format = str(folder / f'{name}.png'), 'PNG'
    img.save()
    bpy.data.images.remove(img)
    log('저장', name)


def angles(gap, lean):
    back, high = S.crease_at(lean)
    return -math.radians(lean), math.asin((gap - back) / math.hypot(gap - back, high + S.REST_Y - S.HINGE_Y))


def export(name, row, atlas):
    """물건 하나를 GLB로. 축: 태블릿은 leg(다리), panel(화면)"""
    info = PROPS[name]
    ratio = LOD1.get(name, LOD1['default'])
    root = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(root)
    made, pivots = [root], {}

    def empty(label, at, turn=0.0, parent=root):
        e = bpy.data.objects.new(label, None)
        bpy.context.scene.collection.objects.link(e)
        e.parent, e.location, e.rotation_euler = parent, at, (turn, 0, 0)
        made.append(e)
        return e

    if name == 'tablet':
        panel, leg = angles(S.GAP_STAND, S.LEAN)
        pivots['panel'] = empty('panel', (0, 0, S.REST_Y * MM), panel)
        pivots['leg'] = empty('leg', (0, S.GAP_STAND * MM, S.HINGE_Y * MM), leg)
        empty('socket_pen_loop', ((S.BASE_W / 2 + 5.0) * MM, (S.GAP_STAND - 112) * MM, 0.75 * MM))
        empty('socket_view', (0, -(S.BODY_T) * MM, S.BODY_H / 2 * MM), parent=pivots['panel'])
    count = [0, 0]
    slots = []
    for a, low, _, slot in row:
        parent = pivots.get(a.pivot, root)
        base = name if len([r for r in row if not r[3]]) == 1 else a.part.name
        if slot:
            ob = low.copy()
            ob.data = low.data.copy()
            ob.name = a.part.name
            label = a.part.names[0][5:]
            mat = bpy.data.materials.get(label) or bpy.data.materials.new(label)
            ob.data.materials.clear()
            ob.data.materials.append(mat)
            slots.append(label)
            obs = [ob]
        else:
            obs = []
            for lod in (0, 1):
                ob = low.copy()
                ob.data = low.data.copy()
                ob.name = f'{base}_LOD{lod}'
                obs.append(ob)
        for i, ob in enumerate(obs):
            ob.location, ob.hide_render = (0, 0, 0), False
            bpy.context.scene.collection.objects.link(ob)
            ob.data.name = ob.name
            if i == 1:
                only(ob)
                d = ob.modifiers.new('d', 'DECIMATE')
                d.ratio, d.delimit = ratio, {'UV'}
                bpy.ops.object.modifier_apply(modifier=d.name)
                ob.data.set_sharp_from_angle(angle=math.radians(60))
                polish(ob)
            if 'art' in ob.data.uv_layers:
                ob.data.uv_layers.remove(ob.data.uv_layers['art'])
            ob.parent = parent
            made.append(ob)
            count[i] += tris(ob.data)
            if slot:
                count[1] += tris(ob.data)
    bpy.context.view_layer.update()
    lo, hi = Vector((9, 9, 9)), Vector((-9, -9, -9))
    for ob in made:
        if ob.type == 'MESH' and not ob.name.split('.')[0].endswith('LOD1'):
            for v in ob.data.vertices:
                q = ob.matrix_world @ v.co
                lo, hi = Vector(map(min, lo, q)), Vector(map(max, hi, q))
    only(*made)
    (OUT / 'models').mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(OUT / 'models' / f'{name}.glb'), export_format='GLB', use_selection=True, export_image_format='NONE', export_tangents=True,
                              export_yup=True, export_animations=False, export_cameras=False, export_lights=False, export_apply=False)
    for ob in made:
        bpy.data.objects.remove(ob)
    # Godot 축으로 적는다: x 그대로, 위가 y, 앞이 +z
    size = [round((hi.x - lo.x) * 1000, 1), round((hi.z - lo.z) * 1000, 1), round((hi.y - lo.y) * 1000, 1)]
    foot = [round((lo.x + hi.x) / 2, 4), round(-(lo.y + hi.y) / 2, 4)]
    return {'file': f'models/{name}.glb', 'atlas': atlas, 'size_mm': size, 'foot_center': foot, 'tris': count, 'slots': slots, **({'double_sided': True} if info.get('double') else {})}


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('atlas')
    ap.add_argument('--size', type=int, default=0)
    ap.add_argument('--samples', type=int, default=24)
    ap.add_argument('--no-bake', action='store_true', help='모양만 다시 내보낸다(그림의 자리가 바뀌지 않았을 때)')
    args = ap.parse_args(sys.argv[sys.argv.index('--') + 1:])
    plan = S.ATLASES[args.atlas]
    size = args.size or plan['size']
    start()
    shared, rows = build(args.atlas)
    lows, joined = pack(rows, size, 5)
    if not args.no_bake:
        bake(shared, rows, lows, joined, size, args.samples, args.atlas, plan.get('variants'))
    bpy.data.objects.remove(joined)
    listing = {name: export(name, row, args.atlas) for name, row in rows}
    folder = HERE / 'build'
    (folder / f'{args.atlas}.json').write_text(json.dumps(listing, ensure_ascii=False, indent=1), encoding='utf8')
    log('끝', args.atlas, sum(v['tris'][0] for v in listing.values()), '->', sum(v['tris'][1] for v in listing.values()))


main()

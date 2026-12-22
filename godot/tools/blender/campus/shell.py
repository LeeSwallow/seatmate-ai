"""방의 껍데기: 바닥, 벽, 천장, 걸레받이. 물건을 놓아 본 채로 그늘(AO)을 구워 UV2 그림 한 장에 담는다.

blender.exe --background --factory-startup --python shell.py -- [--fast]
물건을 옮겼으면 다시 돌려야 바닥의 그늘이 맞는다.
"""
import json
import os
import sys
from math import radians

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path[:0] = [HERE, os.path.dirname(HERE)]
sys.dont_write_bytecode = True

import bmesh  # noqa: E402
import bpy  # noqa: E402
import numpy as np  # noqa: E402
from mathutils import Euler, Matrix, Vector  # noqa: E402

import kit  # noqa: E402
from kit.bake import pixels, save_png  # noqa: E402
from kit.shapes import UP  # noqa: E402

OUT = os.path.normpath(os.path.join(HERE, '../../../assets/campus')).replace('\\', '/')
FAST = '--fast' in sys.argv
LAYOUT = json.load(open(f'{OUT}/layout.json', encoding='utf-8'))
(X0, _, Z0), (X1, H, Z1) = LAYOUT['room']['min'], LAYOUT['room']['max']
WIN = LAYOUT['room']['window']
MATERIALS = ['campus_floor', 'campus_wall', 'campus_ceiling', 'campus_trim']


def build():
    bm = bmesh.new()
    uv, uv2 = bm.loops.layers.uv.new('uv'), bm.loops.layers.uv.new('uv2')

    def quad(corner, u, v, kind, tile, cells=1):
        """corner에서 u, v 방향으로 펼친 면. 앞은 u×v. tile은 그림 한 장의 실제 크기(m)"""
        corner, u, v = Vector(corner), Vector(u), Vector(v)
        n = max(1, round(u.length / 1.4)) if cells else 1
        for i in range(n):
            pts = [corner + u * (i / n), corner + u * ((i + 1) / n), corner + u * ((i + 1) / n) + v, corner + u * (i / n) + v]
            f = bm.faces.new([bm.verts.new(p) for p in pts])
            f.material_index = kind
            for loop, p in zip(f.loops, pts):
                a, b = (p - corner).dot(u.normalized()), (p - corner).dot(v.normalized())
                # 그림의 시작을 방의 좌표에 맞춰 벽이 바뀌어도 무늬가 이어지게 한다
                loop[uv].uv = ((a + corner.dot(u.normalized())) / tile, (b + corner.dot(v.normalized())) / tile)
                loop[uv2].uv = (a, b)
    w, d = X1 - X0, Z1 - Z0
    quad((X0, 0, Z1), (w, 0, 0), (0, 0, -d), 0, 2.0)
    quad((X0, H, Z0), (w, 0, 0), (0, 0, d), 2, 2.4)
    # 창 쪽 벽: 창 아래, 창 위, 창 오른쪽의 좁은 기둥, 창 윗면과 옆면
    quad((X0, 0, Z0), (w, 0, 0), (0, WIN['bottom'], 0), 1, 3.0)
    quad((X0, WIN['top'], Z0), (w, 0, 0), (0, H - WIN['top'], 0), 1, 3.0)
    quad((WIN['right'], WIN['bottom'], Z0), (X1 - WIN['right'], 0, 0), (0, WIN['top'] - WIN['bottom'], 0), 1, 3.0, 0)
    quad((X0, WIN['bottom'], Z0), (WIN['left'] - X0, 0, 0), (0, WIN['top'] - WIN['bottom'], 0), 1, 3.0, 0)
    quad((WIN['left'], WIN['top'], WIN['z'] - 0.06), (WIN['right'] - WIN['left'], 0, 0), (0, 0, Z0 - WIN['z'] + 0.06), 1, 3.0)
    for x, s in ((WIN['left'], 1), (WIN['right'], -1)):
        a, b = (WIN['z'] - 0.06, Z0) if s < 0 else (Z0, WIN['z'] - 0.06)
        quad((x, WIN['bottom'], a), (0, 0, b - a), (0, WIN['top'] - WIN['bottom'], 0), 1, 3.0, 0)
    quad((X0, 0, Z1), (0, 0, -d), (0, H, 0), 1, 3.0)
    quad((X1, 0, Z0), (0, 0, d), (0, H, 0), 1, 3.0)
    quad((X1, 0, Z1), (-w, 0, 0), (0, H, 0), 1, 3.0)
    # 걸레받이. 앞면과 윗면만 있으면 된다
    t, h = 0.012, 0.075
    for corner, u, out in (((X0, 0, Z0), (w, 0, 0), (0, 0, 1)), ((X0, 0, Z1), (0, 0, -d), (1, 0, 0)), ((X1, 0, Z0), (0, 0, 3.12 - Z0), (-1, 0, 0)), ((X1, 0, Z1), (-w, 0, 0), (0, 0, -1))):
        corner, out = Vector(corner), Vector(out) * t
        quad(corner + out, u, (0, h, 0), 3, 1.0)
        quad(corner + out + Vector((0, h, 0)), u, -out, 3, 1.0)
    bm.transform(UP)
    me = bpy.data.meshes.new('room_shell_LOD0')
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new('room_shell_LOD0', me)
    bpy.context.scene.collection.objects.link(o)
    for name in MATERIALS:
        me.materials.append(bpy.data.materials.new(name))
    return o


def blocker():
    """해가 창으로만 들어오게 막는 바깥 상자. 그림자만 드리우고 보이지 않는다"""
    bm = bmesh.new()

    def box(a, b):
        out = bmesh.ops.create_cube(bm, size=1)
        for v in out['verts']:
            v.co = Vector([a[i] if v.co[i] < 0 else b[i] for i in range(3)])
    t, front, back = 0.12, WIN['z'] - 0.06, Z1 + 0.12
    box((X0 - t, H, front - 0.10), (X1 + t, H + t, back))
    box((X0 - t, 0, front), (X0, H, back))
    box((X1, 0, front), (X1 + t, H, back))
    box((X0, 0, Z1), (X1, H, back))
    box((X0, -t, front), (X1, WIN['bottom'], Z0 - 0.005))
    box((X0, WIN['top'], front), (X1, H, Z0 - 0.005))
    bm.transform(UP)
    me = bpy.data.meshes.new('room_blocker_LOD0')
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new('room_blocker_LOD0', me)
    bpy.context.scene.collection.objects.link(o)
    return o


def furnish():
    """배치표대로 물건을 놓는다. 그늘을 구울 때만 쓴다. 자주 움직이는 의자 둘은 뺀다"""
    known, count = {}, 0
    for one in LAYOUT['props']:
        name = one['prop']
        path = f'{OUT}/models/{name}.glb'
        if one.get('node') in ('HarinChair', 'MyChair') or not os.path.exists(path):
            continue
        if name not in known:
            before = set(bpy.data.objects)
            bpy.ops.import_scene.gltf(filepath=path)
            new = [o for o in bpy.data.objects if o not in before]
            known[name] = next(o.data for o in new if o.type == 'MESH' and '_LOD0' in o.name)
            for o in new:
                bpy.data.objects.remove(o)
        o = bpy.data.objects.new(f'at_{name}', known[name])
        spot = Matrix.Translation(one['at']) @ Euler((0, radians(one.get('turn', 0)), 0)).to_matrix().to_4x4()
        o.matrix_world = UP @ spot @ UP.inverted()  # 불러온 모델은 이미 z가 위로 서 있다
        bpy.context.scene.collection.objects.link(o)
        count += 1
    kit.log(f'물건 {count}개를 놓고 그늘을 굽는다')


def bake(shell, size):
    scene = bpy.context.scene
    bpy.ops.object.select_all(action='DESELECT')
    shell.select_set(True)
    bpy.context.view_layer.objects.active = shell
    shell.data.uv_layers.active = shell.data.uv_layers['uv2']
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.pack_islands(rotate=True, rotate_method='CARDINAL', scale=True, margin_method='FRACTION', margin=5 / size, shape_method='AABB')
    bpy.ops.object.mode_set(mode='OBJECT')
    img = bpy.data.images.new('ao', size, size, float_buffer=True)
    img.colorspace_settings.name = 'Non-Color'
    for m in shell.data.materials:
        m.use_nodes = True
        node = m.node_tree.nodes.new('ShaderNodeTexImage')
        node.image = img
        m.node_tree.nodes.active = node
    scene.world.light_settings.distance = 0.9
    scene.cycles.samples = 24 if FAST else 160
    b = scene.render.bake
    b.use_selected_to_active, b.margin, b.margin_type = False, 6, 'EXTEND'
    bpy.ops.object.bake(type='AO', uv_layer='uv2')
    ao = pixels(img)[..., 0].copy()
    # 잡티를 지우는 가벼운 번짐
    for _ in range(2):
        ao = (ao * 4 + np.roll(ao, 1, 0) + np.roll(ao, -1, 0) + np.roll(ao, 1, 1) + np.roll(ao, -1, 1)) / 8
    save_png(f'{OUT}/textures/campus_shell_ao.png', np.repeat(ao[..., None], 3, axis=2))
    kit.log('campus_shell_ao 저장')


if __name__ == '__main__':
    kit.start(threads=4)
    shell = build()
    furnish()
    bake(shell, 1024 if FAST else 2048)
    shell.data.uv_layers.active = shell.data.uv_layers['uv']
    for o in [o for o in bpy.data.objects if o.name.startswith('at_')]:
        bpy.data.objects.remove(o)
    kit.export_glb(f'{OUT}/models/room_shell.glb', [shell])
    kit.export_glb(f'{OUT}/models/room_blocker.glb', [blocker()])

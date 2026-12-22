"""GLB로 내보내기. 앞이 +z, 왼쪽이 +x(본 앱과 같은 자세)로 돌려서 낸다."""
import os

import bpy
import numpy as np

from .body import mesh_object


def glb(path, g, shapes=None, extra=()):
    """g: Garment. shapes: {이름: 점마다의 움직임}. extra: 함께 넣을 (이름, V, F, UV, 색, W) 묶음(털 등)"""
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o)
    turn = np.array([-1.0, -1.0, 1.0])
    names = list(g.body.bones)
    data = bpy.data.armatures.new('Rig')
    rig = bpy.data.objects.new('Rig', data)
    bpy.context.scene.collection.objects.link(rig)
    bpy.context.view_layer.objects.active = rig
    bpy.ops.object.mode_set(mode='EDIT')
    used = set()
    for W in [g.W] + [x['W'] for x in extra]:
        used |= {names[i] for i in np.flatnonzero(W[:, :len(names)].max(0) > 0)}
    todo = list(used) + [s['parent'] for s in g.springs if s['parent'] in names]
    used = set()
    for b in todo:
        while b:
            used.add(b)
            b = g.body.parent[b]
    for b in names:
        if b not in used:
            continue
        e = data.edit_bones.new(b)
        e.head = g.body.joint[b] * turn
        e.tail = e.head + type(e.head)((0, 0, 0.05))
        if g.body.parent[b]:
            e.parent = data.edit_bones[g.body.parent[b]]
    for s in g.springs:
        e = data.edit_bones.new(s['name'])
        e.head = np.asarray(s['at']) * turn
        e.tail = e.head + type(e.head)((0, 0, 0.03))
        e.parent = data.edit_bones[s['parent']]
    bpy.ops.object.mode_set(mode='OBJECT')
    all_names = names + [s['name'] for s in g.springs]

    def bind(o, W):
        for i in range(W.shape[1]):
            v = np.flatnonzero(W[:, i] > 0)
            if not len(v):
                continue
            k = o.vertex_groups.new(name=all_names[i])
            for a in v:
                k.add([int(a)], float(W[a, i]), 'REPLACE')
        o.parent = rig
        o.modifiers.new('rig', 'ARMATURE').object = rig

    o = g.object(g.id + '_LOD0')
    co = g.low.P * turn
    o.data.vertices.foreach_set('co', co.ravel())
    o.data.normals_split_custom_set_from_vertices([tuple(n) for n in g.normal * turn])
    mat = bpy.data.materials.new(g.id)
    o.data.materials.append(mat)
    if shapes:
        o.shape_key_add(name='Basis')
        for n, d in shapes.items():
            k = o.shape_key_add(name=n, from_mix=False)
            k.data.foreach_set('co', (co + d * turn).ravel())
            k.value = 0
    bind(o, g.W)
    for x in extra:
        e = mesh_object(x['name'], x['V'] * turn, x['F'])
        me = e.data
        me.polygons.foreach_set('use_smooth', [True] * len(me.polygons))
        uv = me.uv_layers.new(name='uv')
        uv.data.foreach_set('uv', np.asarray(x['UV'], float).reshape(-1))
        if 'C' in x:
            ca = me.color_attributes.new('Color', 'FLOAT_COLOR', 'POINT')
            ca.data.foreach_set('color', np.asarray(x['C'], float).reshape(-1))
        if 'N' in x:
            me.normals_split_custom_set_from_vertices([tuple(n) for n in x['N'] * turn])
        me.materials.append(bpy.data.materials.new(x['mat']))
        bind(e, x['W'])
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=path, export_format='GLB', export_animations=False, export_skins=True, export_morph=True, export_morph_normal=True,
        export_tangents=False, export_materials='PLACEHOLDER', export_yup=True, export_apply=False, export_all_influences=False,
        export_vertex_color='ACTIVE' if any('C' in x for x in extra) else 'NONE')

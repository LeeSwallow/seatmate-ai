"""작업 중에 모양을 빨리 확인하는 그림"""
import math
import os

import bpy
from mathutils import Vector

from .body import mesh_object


def shoot(path, objects, views=(('f', 0, 0), ('q', 40, 10), ('s', 90, 0), ('b', 180, 0)), at=(0, 0, 1.05), size=0.75, res=(700, 700), colors=None, wire=False, texture=False):
    sc = bpy.context.scene
    for o in sc.objects:
        o.hide_render = o not in objects
    sc.render.engine = 'BLENDER_WORKBENCH'
    sh = sc.display.shading
    sh.light, sh.color_type = 'STUDIO', 'TEXTURE' if texture else 'OBJECT'
    sh.show_cavity, sh.cavity_type = True, 'BOTH'
    sh.show_object_outline = True
    sh.show_shadows = False
    sc.view_settings.view_transform = 'Standard'
    sc.render.resolution_x, sc.render.resolution_y = res
    if not sc.world:
        sc.world = bpy.data.worlds.new('w')
    sc.world.color = (0.35, 0.35, 0.37)
    cam = sc.camera
    if not cam:
        cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam'))
        sc.collection.objects.link(cam)
        sc.camera = cam
    cam.data.type, cam.data.ortho_scale = 'ORTHO', size
    made = []
    if wire:
        for o in objects:
            if not o.get('wire', True):
                continue
            w = o.copy()
            w.data = o.data
            sc.collection.objects.link(w)
            m = w.modifiers.new('w', 'WIREFRAME')
            m.thickness = 0.0008
            w.color = (0.05, 0.05, 0.1, 1)
            w.hide_render = False
            made.append(w)
    out = []
    for name, az, el in views:
        a, e = math.radians(az), math.radians(el)
        d = Vector((-math.sin(a) * math.cos(e), math.cos(a) * math.cos(e), math.sin(e)))
        cam.location = Vector(at) + d * 3
        cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
        sc.render.filepath = f'{path}_{name}.png'
        bpy.ops.render.render(write_still=True)
        out.append(sc.render.filepath)
    for w in made:
        bpy.data.objects.remove(w)
    return out


def show(q, name='o', color=(0.8, 0.8, 0.82, 1), smooth=True, wire=True):
    o = mesh_object(name, q.P, q.F)
    o.color = color
    o['wire'] = wire
    if smooth:
        o.data.polygons.foreach_set('use_smooth', [True] * len(o.data.polygons))
    return o

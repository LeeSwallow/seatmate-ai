"""만든 GLB를 늘어놓고 한 장 찍어 본다. 게임 화면이 아니라 모양과 그림을 빨리 확인하는 용도다.

blender.exe --background --factory-startup --python preview.py -- 나올그림.png 모델1.glb 모델2.glb ... [--back] [--lod1] [--gap 0.3] [--pitch 18]
"""
import math
import os
import sys

import bpy
from mathutils import Vector

words = sys.argv[sys.argv.index('--') + 1:]


def option(name, fallback):
    if name not in words:
        return fallback
    i = words.index(name)
    value = words[i + 1]
    del words[i:i + 2]
    return type(fallback)(value)


gap, pitch, turn = option('--gap', 0.3), option('--pitch', 18.0), option('--turn', 28.0)
back, lod1 = '--back' in words, '--lod1' in words
files = [w for w in words if not w.startswith('--')]
out, files = files[0], files[1:]

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 40
scene.cycles.use_denoising = True
scene.render.threads_mode, scene.render.threads = 'FIXED', 4
scene.view_settings.view_transform = 'Standard'
scene.render.resolution_x, scene.render.resolution_y = 1600, 900
world = scene.world = bpy.data.worlds.new('w')
world.use_nodes = True
world.node_tree.nodes['Background'].inputs[0].default_value = (0.86, 0.90, 1.0, 1)
world.node_tree.nodes['Background'].inputs[1].default_value = 0.65

x = 0.0
low, high = Vector((9e9,) * 3), Vector((-9e9,) * 3)
for path in files:
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.abspath(path))
    new = [o for o in bpy.data.objects if o not in before and o.type == 'MESH']
    keep = [o for o in new if o.name.split('.')[0].endswith('_LOD1' if lod1 else '_LOD0')] or new
    for o in new:
        if o not in keep:
            bpy.data.objects.remove(o)
    corners = [o.matrix_world @ Vector(c) for o in keep for c in o.bound_box]
    lo = Vector([min(c[i] for c in corners) for i in range(3)])
    hi = Vector([max(c[i] for c in corners) for i in range(3)])
    if back:
        lo.x, hi.x = -hi.x, -lo.x
    for o in keep:
        if back:
            o.rotation_mode = 'XYZ'
            o.rotation_euler.z += math.pi
        o.location.x += x - lo.x
    low = Vector((min(low.x, x), min(low.y, lo.y), min(low.z, lo.z)))
    high = Vector((x + hi.x - lo.x, max(high.y, hi.y), max(high.z, hi.z)))
    x += hi.x - lo.x + gap

bpy.ops.mesh.primitive_plane_add(size=60, location=(0, 0, low.z))
floor = bpy.data.materials.new('floor')
floor.use_nodes = True
floor.node_tree.nodes['Principled BSDF'].inputs['Base Color'].default_value = (0.42, 0.44, 0.47, 1)
bpy.context.object.data.materials.append(floor)
sun = bpy.data.objects.new('sun', bpy.data.lights.new('sun', 'SUN'))
sun.data.energy, sun.data.angle, sun.data.color = 3.2, 0.03, (1.0, 0.93, 0.82)
sun.rotation_euler = (math.radians(48), math.radians(12), math.radians(-38))
scene.collection.objects.link(sun)
middle = (low + high) / 2
cam = bpy.data.objects.new('cam', bpy.data.cameras.new('cam'))
cam.data.angle = math.radians(32)
scene.collection.objects.link(cam)
scene.camera = cam
a, b = math.radians(turn), math.radians(pitch)
way = Vector((math.sin(a) * math.cos(b), -math.cos(a) * math.cos(b), math.sin(b)))
span = high - low
far = max(span.x * 0.95, span.z * 1.7, span.y * 1.2) / math.tan(math.radians(16)) / 1.55
cam.location = middle + way * max(far, 0.4)
cam.rotation_euler = (-way).to_track_quat('-Z', 'Y').to_euler()
cam.data.clip_start = 0.01
scene.render.filepath = os.path.abspath(out)
bpy.ops.render.render(write_still=True)

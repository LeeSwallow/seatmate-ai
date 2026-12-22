"""눈으로 확인할 때 쓰는 만화풍 렌더. CPU(Cycles)만 쓴다."""
import math
import bpy
from mathutils import Vector

LIGHT = Vector((-0.35, -0.75, 0.55)).normalized()


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = 'CYCLES'
    s.cycles.device = 'CPU'
    s.cycles.samples = 12
    s.cycles.use_denoising = False
    s.cycles.max_bounces = 2
    s.cycles.transparent_max_bounces = 16
    s.render.threads_mode = 'FIXED'
    s.render.threads = 3
    s.view_settings.view_transform = 'Standard'
    w = bpy.data.worlds.new('w')
    s.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes['Background']
    bg.inputs[0].default_value = (0.62, 0.66, 0.70, 1)
    return s


def toon(mat, shade=(0.86, 0.72, 0.76), image=None, shift=0.0, color=None):
    """빛은 하나로 고정하고 두 단계로 나눈다. Godot의 MToon과 비슷하게 보인다."""
    img = image
    if img is None and mat.use_nodes:
        for n in mat.node_tree.nodes:
            if n.type == 'TEX_IMAGE' and n.image and not any(x in n.image.name.lower() for x in ('nml', 'normal', '_orm')):
                img = n.image
                break
        for n in mat.node_tree.nodes:
            if n.type == 'BSDF_PRINCIPLED' and color is None:
                color = tuple(n.inputs['Base Color'].default_value)[:3]
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new('ShaderNodeOutputMaterial')
    em = nt.nodes.new('ShaderNodeEmission')
    geo = nt.nodes.new('ShaderNodeNewGeometry')
    dot = nt.nodes.new('ShaderNodeVectorMath'); dot.operation = 'DOT_PRODUCT'
    dot.inputs[1].default_value = LIGHT
    ramp = nt.nodes.new('ShaderNodeMapRange')
    ramp.inputs[1].default_value = -0.06 + shift
    ramp.inputs[2].default_value = 0.06 + shift
    mix = nt.nodes.new('ShaderNodeMix'); mix.data_type = 'RGBA'; mix.blend_type = 'MULTIPLY'
    mix.inputs[0].default_value = 1.0
    sm = nt.nodes.new('ShaderNodeMix'); sm.data_type = 'RGBA'
    sm.inputs[6].default_value = (*shade, 1)
    sm.inputs[7].default_value = (1, 1, 1, 1)
    nt.links.new(geo.outputs['Normal'], dot.inputs[0])
    nt.links.new(dot.outputs['Value'], ramp.inputs[0])
    nt.links.new(ramp.outputs[0], sm.inputs[0])
    if img:
        tex = nt.nodes.new('ShaderNodeTexImage'); tex.image = img
        nt.links.new(tex.outputs[0], mix.inputs[6])
    else:
        mix.inputs[6].default_value = (*(color or (0.7, 0.7, 0.7)), 1)
    nt.links.new(sm.outputs[2], mix.inputs[7])
    nt.links.new(mix.outputs[2], em.inputs[0])
    nt.links.new(em.outputs[0], out.inputs[0])


def outline(ob, width=0.0010):
    """뒤집은 껍데기로 외곽선을 흉내 낸다."""
    m = bpy.data.materials.get('_line')
    if not m:
        m = bpy.data.materials.new('_line')
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        o = nt.nodes.new('ShaderNodeOutputMaterial')
        e = nt.nodes.new('ShaderNodeEmission'); e.inputs[0].default_value = (0.10, 0.05, 0.06, 1)
        t = nt.nodes.new('ShaderNodeBsdfTransparent')
        g = nt.nodes.new('ShaderNodeNewGeometry')
        x = nt.nodes.new('ShaderNodeMixShader')
        nt.links.new(g.outputs['Backfacing'], x.inputs[0])
        nt.links.new(e.outputs[0], x.inputs[2] if False else x.inputs[1])
        nt.links.new(t.outputs[0], x.inputs[2])
        nt.links.new(x.outputs[0], o.inputs[0])
    if '_line' not in ob.data.materials:
        ob.data.materials.append(m)
    mod = ob.modifiers.new('line', 'SOLIDIFY')
    mod.thickness = width
    mod.offset = 1.0
    mod.use_flip_normals = True
    mod.use_rim = False
    mod.material_offset = len(ob.data.materials)


def shoot(path, target, direction, scale, size=(900, 1200), ortho=True, lens=70, distance=4.0):
    s = bpy.context.scene
    cam = bpy.data.objects.get('_cam')
    if not cam:
        cam = bpy.data.objects.new('_cam', bpy.data.cameras.new('_cam'))
        s.collection.objects.link(cam)
    s.camera = cam
    d = Vector(direction).normalized()
    cam.location = Vector(target) + d * distance
    cam.rotation_euler = (-d).to_track_quat('-Z', 'Y').to_euler()
    cam.data.type = 'ORTHO' if ortho else 'PERSP'
    cam.data.ortho_scale = scale
    cam.data.lens = lens
    s.render.resolution_x, s.render.resolution_y = size
    s.render.filepath = path
    bpy.ops.render.render(write_still=True)


def grab(ob_names=None):
    return [o for o in bpy.context.scene.objects if o.type == 'MESH' and (ob_names is None or o.name in ob_names)]

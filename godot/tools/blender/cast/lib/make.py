"""만드는 순서: 얼굴, 머리카락, 옷, 비율, 내보내기."""
import os
import bpy
from . import paint, view
from .figure import Figure


def material(name, image=None, color=(1, 1, 1), normal=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = m.node_tree.nodes['Principled BSDF']
    if image:
        t = m.node_tree.nodes.new('ShaderNodeTexImage')
        t.image = image
        m.node_tree.links.new(t.outputs[0], b.inputs['Base Color'])
    else:
        b.inputs['Base Color'].default_value = (*color, 1)
    if normal:
        t = m.node_tree.nodes.new('ShaderNodeTexImage')
        t.image = normal
        n = m.node_tree.nodes.new('ShaderNodeNormalMap')
        m.node_tree.links.new(t.outputs[0], n.inputs['Color'])
        m.node_tree.links.new(n.outputs[0], b.inputs['Normal'])
    return m


def relief(name, height, strength=1.0):
    """높이 그림에서 노말맵(OpenGL, +Y)을 만든다."""
    np = paint.np
    gy, gx = np.gradient(height)
    n = np.stack([-gx * strength, gy * strength, np.ones_like(height) * 2.0], -1)
    n /= np.linalg.norm(n, axis=-1)[..., None]
    return paint.to_image(name, n * 0.5 + 0.5, data=True)


def swap_image(mat, image):
    for n in mat.node_tree.nodes:
        if n.type == 'TEX_IMAGE' and 'nml' not in n.image.name:
            n.image = image


KINDS = {'Body': 'skin', 'Face_00': 'skin', 'FaceMouth': 'face', 'EyeIris': 'eye', 'EyeWhite': 'eye', 'EyeHighlight': 'eye',
         'FaceEyeline': 'eye', 'FaceBrow': 'eye', 'HairBack': 'hair', 'Hair': 'hair', 'Slacks': 'dark', 'Shoes': 'dark', 'GlassesFrame': 'metal'}
OUT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', '..', 'assets', 'cast'))


def clean(fig, swaps):
    """바탕의 재질을 짧은 이름과 필요한 그림만 남겨 새로 만든다. 쓰이지 않는 재질은 버린다."""
    for ob in (fig.body, fig.face):
        me = ob.data
        used = sorted({p.material_index for p in me.polygons})
        keep = []
        for i in used:
            old = me.materials[i]
            name = old.name.split('.')[0].rsplit('_', 1)[0]
            img, nml = None, None
            for n in old.node_tree.nodes:
                if n.type == 'TEX_IMAGE' and n.image:
                    if 'nml' in n.image.name.lower():
                        nml = n.image
                    elif img is None:
                        img = n.image
            for k, v in swaps.items():
                if name.startswith(k):
                    img = v
            if name.startswith('HairBack'):
                nml = None
            keep.append(material(name, img, normal=nml))
        idx = [used.index(p.material_index) for p in me.polygons]
        me.materials.clear()
        for m in keep:
            me.materials.append(m)
        me.polygons.foreach_set('material_index', idx)


def shrink(limit):
    """그림이 정한 크기보다 크면 줄인다."""
    for im in bpy.data.images:
        big = next((v for k, v in limit.items() if im.name.startswith(k)), None)
        if big and max(im.size) > big:
            k = big / max(im.size)
            im.scale(int(im.size[0] * k), int(im.size[1] * k))
            im.pack()


def run(who, look, stage):
    fig = Figure()
    paint.make_up(fig.face, **getattr(who, 'MAKEUP', {}))
    fig.shape_face(**who.FACE)
    hair_img = paint.to_image('hair_albedo', paint.hair(**who.HAIR, seed=getattr(who, 'SEED', 1)))
    cap_img = paint.to_image('scalp_albedo', paint.mix(paint.hair(**{**who.HAIR, 'shine_amount': 0.0}, w=256, h=256), who.HAIR['line'], 0.25 * paint.np.ones((256, 256))))
    iris = paint.to_image('iris_albedo', paint.iris(**who.EYES))
    out, tie = who.hair(fig)
    hair_nml = next((i for i in bpy.data.images if i.name.startswith('Hair_00_nml')), None)
    fig.drop(fig.hair)
    fig.hair = out.to_object('Hair', fig.arm, [material('Hair', hair_img, normal=hair_nml)])
    if tie:
        fig.extra.append(tie.to_object('HairTie', fig.arm, [material('HairTie', color=getattr(who, 'TIE_COLOR', (0.30, 0.05, 0.05)))]))
    if hasattr(who, 'glasses'):
        fig.extra.append(who.glasses(fig).to_object('Glasses', fig.arm, [material('GlassesFrame', color=who.FRAME)]))
    print('hair tris', sum(len(p.vertices) - 2 for p in fig.hair.data.polygons))
    if hasattr(who, 'wear') and stage != 'hair':
        who.wear(fig)
    clean(fig, {'EyeIris': iris, 'HairBack': cap_img, 'FaceBrow': cap_img})
    if hasattr(who, 'BODY'):
        fig.shape_body([fig.body, fig.face, fig.hair] + fig.extra, **who.BODY)
    if hasattr(who, 'springs') and stage == 'all':
        export(who, fig)
    if look:
        shots(look, who.ID)


def export(who, fig):
    from . import base, vrm
    shrink({'Body_00': 1024, 'face_albedo': 1024, 'EyeWhite': 512, 'EyeHighlight': 256, 'FaceMouth': 256, 'FaceEyeline': 512, 'Hair_00_nml': 512, 'slacks_normal': 512})
    folder = os.path.join(OUT, who.ID)
    tex = os.path.join(folder, 'textures')
    os.makedirs(tex, exist_ok=True)
    # 흔들리는 뼈. 비율을 바꾼 뒤의 자리에 맞춘다
    from . import warp
    add, springs = {}, []
    for name, chain, par in who.springs(fig):
        pts = warp.body(paint.np.array([p for _, p in chain]), **getattr(who, 'BODY', {}))
        joints = []
        for i, (b, _) in enumerate(chain):
            n = b if b != 'end' else name + '_end'
            tail = pts[i + 1] if i + 1 < len(pts) else pts[i] + (pts[i] - pts[i - 1]) * 0.4
            add[n] = ('J_Bip_C_Head' if i == 0 else joints[-1][0], tuple(pts[i]), tuple(tail))
            joints.append((n, par(i, len(chain)) if callable(par) else par))
        springs.append({'name': name, 'joints': joints, 'groups': ('trunk',)})
    old = lambda n: n.startswith(('J_Sec', 'J_Aim', 'J_Roll')) and n not in add or n.endswith('_end') and n not in add
    fig.bones(add, old)
    objs = [fig.arm, fig.body, fig.face, fig.hair] + fig.extra
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs:
        o.select_set(True)
    raw = os.path.join(bpy.app.tempdir, who.ID + '.glb')
    bpy.ops.export_scene.gltf(filepath=raw, export_format='GLB', use_selection=True, export_animations=False, export_skins=True,
                              export_morph=True, export_morph_normal=True, export_yup=True, export_apply=False, export_rest_position_armature=True,
                              export_influence_nb=4, export_def_bones=False, export_image_format='AUTO')
    info = vrm.finish(raw, base.BASE, os.path.join(folder, who.ID + '.vrm'), who.PERSON, springs, KINDS)
    for im in bpy.data.images:
        if im.name.endswith(('_albedo', '_normal')) and im.users:
            im.filepath_raw = os.path.join(tex, im.name + '.png')
            im.file_format = 'PNG'
            im.save()
    print('VRM', info)


def shots(folder, tag):
    os.makedirs(folder, exist_ok=True)
    for m in list(bpy.data.materials):
        view.toon(m)
    for o in view.grab():
        view.outline(o)
    f = lambda n: os.path.join(folder, f'{tag}_{n}.png')
    view.shoot(f('face'), (0, 0, 1.42), (0, -1, 0), 0.42, (800, 800))
    view.shoot(f('left34'), (0, 0, 1.40), (0.75, -1, 0), 0.46, (800, 800))
    view.shoot(f('right34'), (0, 0, 1.40), (-0.75, -1, 0), 0.46, (800, 800))
    view.shoot(f('back'), (0, 0, 1.40), (0.4, 1, 0.1), 0.46, (800, 800))
    view.shoot(f('chest'), (0, 0, 1.18), (0.25, -1, 0.15), 0.50, (800, 800))
    view.shoot(f('chest2'), (0, 0, 1.18), (-0.6, -1, 0.35), 0.50, (800, 800))
    view.shoot(f('fback'), (0, 0, 0.82), (-0.5, 1, 0), 1.75, (700, 900))
    view.shoot(f('full'), (0, 0, 0.82), (0, -1, 0), 1.75, (700, 900))

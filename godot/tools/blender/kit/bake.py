"""UV 배치와 굽기. 결과는 <이름>_albedo, <이름>_normal, <이름>_orm(R=그늘, G=거칠기, B=금속), 필요하면 <이름>_emission이다."""
import os

import bpy
import numpy as np

from .core import log, use_pass


def pack_uv(props, size=2048, margin_px=6):
    """여러 물건의 UV를 그림 한 장에 겹치지 않게 놓는다. 미터당 픽셀 수를 돌려준다."""
    for p in props:
        if p.low is None:
            p.build()
    bpy.ops.object.select_all(action='DESELECT')
    for p in props:
        p.low.select_set(True)
        p.low.data.uv_layers.active = p.low.data.uv_layers['uv']
    bpy.context.view_layer.objects.active = props[0].low
    before = _uv_span(props[0].low)
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.pack_islands(rotate=True, rotate_method='CARDINAL', scale=True, margin_method='FRACTION', margin=margin_px / size, shape_method='CONCAVE')
    bpy.ops.object.mode_set(mode='OBJECT')
    density = _uv_span(props[0].low) / before * size
    log(f'UV {len(props)}개 배치, 미터당 {density:.0f}픽셀')
    return density


def _uv_span(o):
    """UV가 차지하는 넓이의 제곱근. 배치 앞뒤를 견주면 배율이 나온다"""
    layer = o.data.uv_layers['uv'].data
    total = 0.0
    for poly in o.data.polygons:
        pts = [layer[i].uv for i in poly.loop_indices]
        total += abs(sum(a.x * b.y - b.x * a.y for a, b in zip(pts, pts[1:] + pts[:1]))) / 2
    return total ** 0.5


def _target(name, size):
    w, h = size if isinstance(size, tuple) else (size, size)
    img = bpy.data.images.new(name, w, h, alpha=True, float_buffer=True)
    img.colorspace_settings.name = 'Non-Color'
    img.pixels.foreach_set(np.zeros(w * h * 4, dtype=np.float32))
    return img


def _aim(objects, img):
    """구울 물체의 재질을 이 그림을 가리키는 것으로 바꾼다."""
    m = bpy.data.materials.get('bake_target') or bpy.data.materials.new('bake_target')
    m.use_nodes = True
    t = m.node_tree
    node = t.nodes.get('aim') or t.nodes.new('ShaderNodeTexImage')
    node.name = 'aim'
    node.image = img
    t.nodes.active = node
    for o in objects:
        o.data.materials.clear()
        o.data.materials.append(m)


def pixels(img):
    a = np.empty(img.size[0] * img.size[1] * 4, dtype=np.float32)
    img.pixels.foreach_get(a)
    return a.reshape(img.size[1], img.size[0], 4)


def to_srgb(a):
    a = np.clip(a, 0, 1)
    return np.where(a <= 0.0031308, a * 12.92, 1.055 * np.power(a, 1 / 2.4) - 0.055)


def save_png(path, rgb, alpha=None):
    """0~1 값의 배열(아래에서 위로)을 8비트 PNG로 쓴다. 띠가 보이지 않게 아주 옅은 잡음을 섞는다."""
    h, w = rgb.shape[:2]
    out = np.ones((h, w, 4), dtype=np.float32)
    out[..., :3] = rgb
    if alpha is not None:
        out[..., 3] = alpha
    noise = np.random.default_rng(1).random((h, w, 1), dtype=np.float32) - 0.5
    out[..., :3] = np.clip(out[..., :3] + noise * 0.8 / 255, 0, 1)
    img = bpy.data.images.new('out', w, h, alpha=alpha is not None)
    img.colorspace_settings.name = 'Non-Color'
    img.pixels.foreach_set(out.ravel())
    img.filepath_raw = path
    img.file_format = 'PNG'
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img.save()
    bpy.data.images.remove(img)


def read_png(path):
    img = bpy.data.images.load(path)
    img.colorspace_settings.name = 'Non-Color'
    out = pixels(img).copy()
    bpy.data.images.remove(img)
    return out


def bake_set(name, props, folder, size=2048, ao_samples=48, ao_reach=0.5, emission=False, dirt=0.4, tint=(0.62, 0.55, 0.60), margin=8, extra=()):
    """촘촘한 모델을 가벼운 모델의 그림으로 옮긴다. extra는 그늘에만 참여하는 물체다."""
    scene = bpy.context.scene
    bake = scene.render.bake
    bake.use_selected_to_active = True
    bake.use_cage = False
    bake.margin = margin
    bake.margin_type = 'EXTEND'
    bake.use_clear = False
    scene.world.light_settings.distance = ao_reach
    ground = _ground()
    passes = [('ALBEDO', 'EMIT', 4), ('ROUGH', 'EMIT', 2), ('METAL', 'EMIT', 1), ('SHAPE', 'NORMAL', 8), ('SHAPE', 'AO', ao_samples)]
    if emission:
        passes.insert(3, ('EMIT', 'EMIT', 2))
    everything = [o for o in scene.objects if o.type == 'MESH']
    for o in everything:
        o.hide_render = True
    got = {}
    for look, kind, samples in passes:
        label = look if kind == 'EMIT' else kind
        img = _target(f'{name}_{label}', size)
        _aim([p.low for p in props], img)
        use_pass(look)
        scene.cycles.samples = samples
        for p in props:
            p.explode(kind != 'AO')
            bake.cage_extrusion = p.extrude
            bake.max_ray_distance = p.extrude * 3
            bpy.ops.object.select_all(action='DESELECT')
            shown = [p.high, p.low] + (list(extra) + ([ground] if p.ground else []) if kind == 'AO' else [])
            for o in shown:
                o.hide_render = False
            p.high.select_set(True)
            p.low.select_set(True)
            bpy.context.view_layer.objects.active = p.low
            bpy.ops.object.bake(type=kind)
            for o in shown:
                o.hide_render = True
        got[label] = pixels(img).copy()
        bpy.data.images.remove(img)
        log(f'{name} {label} 굽기 끝')
    for o in everything:
        o.hide_render = False
    for p in props:
        p.explode(False)

    ao = np.clip(got['AO'][..., 0], 0, 1)
    empty = got['ALBEDO'][..., 3] < 0.5
    ao[empty] = 1.0
    # 그늘을 색에도 조금 섞는다. 검게 누르지 않고 따뜻한 보랏빛으로 물들여 그림처럼 보이게 한다
    shade = (1 - ao)[..., None] * dirt
    albedo = got['ALBEDO'][..., :3] * (1 - shade + shade * np.array(tint, dtype=np.float32))
    albedo[empty] = albedo[~empty].mean(axis=0) if (~empty).any() else 1
    normal = got['NORMAL'][..., :3]
    normal[got['NORMAL'][..., 3] < 0.5] = (0.5, 0.5, 1.0)
    orm = np.stack([ao, np.clip(got['ROUGH'][..., 0], 0.04, 1), got['METAL'][..., 0]], axis=-1)
    orm[empty] = (1.0, 0.7, 0.0)
    save_png(f'{folder}/{name}_albedo.png', to_srgb(albedo))
    save_png(f'{folder}/{name}_normal.png', normal)
    save_png(f'{folder}/{name}_orm.png', orm)
    if emission:
        save_png(f'{folder}/{name}_emission.png', to_srgb(got['EMIT'][..., :3]))
    log(f'{name} 그림 저장: {folder} (쓰인 자리 {100 * (1 - empty.mean()):.0f}%)')


def _ground():
    o = bpy.data.objects.get('bake_ground')
    if o is None:
        me = bpy.data.meshes.new('bake_ground')
        me.from_pydata([(-20, -20, 0), (20, -20, 0), (20, 20, 0), (-20, 20, 0)], [], [(0, 1, 2, 3)])
        o = bpy.data.objects.new('bake_ground', me)
        bpy.context.scene.collection.objects.link(o)
    return o

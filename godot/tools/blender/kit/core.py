"""장면 준비와 재질. 재질 하나가 색, 거칠기, 금속, 발광, 요철을 모두 갖고 있고, 굽는 순간에 하나씩 꺼낸다."""
import time
from dataclasses import dataclass, field

import bpy

_T0 = time.time()


def log(*words):
    print(f'[kit {time.time() - _T0:7.1f}s]', *words, flush=True)


def start(threads=4):
    """빈 장면으로 시작한다. GPU는 다른 작업이 쓰므로 CPU로만, 스레드도 정해 둔 만큼만 쓴다."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.device = 'CPU'
    scene.render.threads_mode = 'FIXED'
    scene.render.threads = threads
    scene.cycles.use_denoising = False
    scene.view_settings.view_transform = 'Standard'
    world = bpy.data.worlds.new('world')
    scene.world = world
    Look.made.clear()
    return scene


def linear(color):
    """'#rrggbb'를 선형 색으로 바꾼다."""
    if not isinstance(color, str):
        return tuple(color[:3])
    out = []
    for i in (1, 3, 5):
        v = int(color[i:i + 2], 16) / 255
        out.append(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4)
    return tuple(out)


@dataclass
class Look:
    """칠하는 방법.

    kind: plain(매끈한 칠), wood(결), fabric(천), perf(타공), speck(잔 점), brick(벽돌), image(그림 파일)
    paint: 붓 자국처럼 옅은 얼룩의 세기, grad: 아래로 갈수록 어두워지는 정도, edge: 모서리에 얹는 밝은 선
    """
    color: str = '#ffffff'
    rough: float = 0.6
    metal: float = 0.0
    kind: str = 'plain'
    color2: str = ''
    scale: float = 1.0
    paint: float = 0.05
    grad: float = 0.05
    edge: float = 0.10
    bump: float = 0.0
    emit: float = 0.0
    image: str = ''
    name: str = field(default='')
    made = {}

    def material(self):
        key = tuple(getattr(self, k) for k in ('color', 'rough', 'metal', 'kind', 'color2', 'scale', 'paint', 'grad', 'edge', 'bump', 'emit', 'image'))
        if key not in Look.made:
            Look.made[key] = _nodes(self)
        return Look.made[key]


def _nodes(look):
    m = bpy.data.materials.new('look')
    m.use_nodes = True
    t = m.node_tree
    t.nodes.clear()

    def add(kind, **values):
        n = t.nodes.new(kind)
        for k, v in values.items():
            setattr(n, k, v)
        return n

    def link(a, b):
        t.links.new(a, b)

    def math(op, a, b=None, clamp=False):
        n = add('ShaderNodeMath', operation=op, use_clamp=clamp)
        for i, v in enumerate((a, b)):
            if v is None:
                continue
            if isinstance(v, (int, float)):
                n.inputs[i].default_value = v
            else:
                link(v, n.inputs[i])
        return n.outputs[0]

    def mix(fac, a, b, blend='MIX'):
        n = add('ShaderNodeMix', data_type='RGBA', blend_type=blend)
        for sock, v in ((n.inputs[0], fac), (n.inputs[6], a), (n.inputs[7], b)):
            if isinstance(v, (int, float)):
                sock.default_value = v
            elif isinstance(v, tuple):
                sock.default_value = (*v[:3], 1)
            else:
                link(v, sock)
        return n.outputs[2]

    def attr(name):
        return add('ShaderNodeAttribute', attribute_name=name)

    def noise(vec, scale, detail=2.0, rough=0.5, distort=0.0):
        n = add('ShaderNodeTexNoise')
        link(vec, n.inputs['Vector'])
        n.inputs['Scale'].default_value = scale
        n.inputs['Detail'].default_value = detail
        n.inputs['Roughness'].default_value = rough
        n.inputs['Distortion'].default_value = distort
        return n.outputs[0]

    def scaled(vec, s):
        n = add('ShaderNodeVectorMath', operation='MULTIPLY')
        link(vec, n.inputs[0])
        n.inputs[1].default_value = s
        return n.outputs[0]

    # 조각마다 무늬가 겹치지 않게 자리를 밀어 준다
    shift = add('ShaderNodeVectorMath', operation='ADD')
    link(attr('lp').outputs['Vector'], shift.inputs[0])
    link(attr('seed').outputs['Vector'], shift.inputs[1])
    at = shift.outputs[0]
    base = linear(look.color)
    second = linear(look.color2) if look.color2 else tuple(c * 0.72 for c in base)
    color = base
    height = None
    rough = look.rough

    if look.kind == 'wood':
        # 결을 따라 길게 늘인 얼룩을 몇 단계로 뭉쳐서 붓으로 그은 결처럼 만든다
        warp = noise(scaled(at, (1.1 * look.scale, 5 * look.scale, 5 * look.scale)), 1.0, 1.0)
        bands = add('ShaderNodeTexNoise')
        link(scaled(at, (0.9 * look.scale, 34 * look.scale, 34 * look.scale)), bands.inputs['Vector'])
        bands.inputs['Scale'].default_value = 1.0
        bands.inputs['Detail'].default_value = 2.5
        bands.inputs['Distortion'].default_value = 0.6
        ramp = add('ShaderNodeValToRGB')
        link(math('ADD', math('MULTIPLY', bands.outputs[0], 0.7), math('MULTIPLY', warp, 0.3)), ramp.inputs[0])
        ramp.color_ramp.interpolation = 'EASE'
        e = ramp.color_ramp.elements
        e[0].position, e[1].position = 0.40, 0.62
        e[0].color, e[1].color = (1, 1, 1, 1), (0, 0, 0, 1)
        color = mix(math('MULTIPLY', ramp.outputs[0], 0.62), base, second)
        height = math('MULTIPLY', bands.outputs[0], 0.25)
    elif look.kind == 'fabric':
        a = noise(scaled(at, (420 * look.scale, 90 * look.scale, 420 * look.scale)), 1.0, 0.0)
        b = noise(scaled(at, (90 * look.scale, 420 * look.scale, 90 * look.scale)), 1.0, 0.0)
        weave = math('ADD', math('MULTIPLY', a, 0.5), math('MULTIPLY', b, 0.5))
        color = mix(math('MULTIPLY', math('SUBTRACT', weave, 0.42), 1.6, True), base, second)
        height = weave
    elif look.kind == 'perf':
        n = add('ShaderNodeSeparateXYZ')
        link(scaled(at, (1 / (0.012 * look.scale),) * 3), n.inputs[0])
        wave = lambda s: math('SINE', math('MULTIPLY', s, 6.28318))
        dots = math('MULTIPLY', wave(n.outputs[0]), wave(n.outputs[1]))
        hole = math('MULTIPLY', math('SUBTRACT', math('ABSOLUTE', dots), 0.45), 4.0, True)
        color = mix(hole, base, second)
        height = math('SUBTRACT', 1.0, hole)
    elif look.kind == 'speck':
        dots = math('MULTIPLY', math('SUBTRACT', noise(at, 160 * look.scale, 1.0), 0.6), 9.0, True)
        color = mix(math('MULTIPLY', dots, 0.6), base, second)
    elif look.kind == 'brick':
        # 벽돌은 조각의 자리를 그대로 써서 옆 칸과 이어지게 한다. scale은 벽돌 한 장의 너비(m)
        n = add('ShaderNodeTexBrick')
        link(attr('lp').outputs['Vector'], n.inputs['Vector'])
        dark = tuple(c * 0.80 for c in base)
        for sock, v in (('Color1', base), ('Color2', dark), ('Mortar', second)):
            n.inputs[sock].default_value = (*v, 1)
        n.inputs['Scale'].default_value = 1.0
        n.inputs['Brick Width'].default_value = look.scale
        n.inputs['Row Height'].default_value = look.scale / 3
        n.inputs['Mortar Size'].default_value = look.scale * 0.035
        n.inputs['Mortar Smooth'].default_value = 0.2
        color = n.outputs[0]
        height = math('SUBTRACT', 1.0, n.outputs[1])
    elif look.kind == 'image':
        tex = add('ShaderNodeTexImage', interpolation='Cubic')
        tex.image = bpy.data.images.load(look.image, check_existing=True)
        uv = add('ShaderNodeUVMap', uv_map='art')
        link(uv.outputs[0], tex.inputs[0])
        color = tex.outputs[0]

    def shade(value, strength):
        """0.5를 가운데로 밝고 어둡게"""
        n = add('ShaderNodeMix', data_type='RGBA', blend_type='MULTIPLY')
        n.inputs[0].default_value = 1.0
        if isinstance(color, tuple):
            n.inputs[6].default_value = (*color, 1)
        else:
            link(color, n.inputs[6])
        k = math('ADD', 1.0, math('MULTIPLY', math('SUBTRACT', value, 0.5), strength * 2))
        c = add('ShaderNodeCombineColor')
        for i in range(3):
            link(k, c.inputs[i])
        link(c.outputs[0], n.inputs[7])
        return n.outputs[2]

    if look.paint:
        # 넓은 붓으로 두 번 칠한 듯한 얼룩
        wash = noise(scaled(at, (3.2, 5.6, 4.1)), 1.0, 1.0, 0.4, 1.4)
        color = shade(wash, look.paint * 1.5)
        dry = noise(scaled(at, (9, 21, 14)), 1.0, 2.0, 0.6, 0.8)
        color = shade(dry, look.paint * 0.7)
        rough = math('ADD', look.rough, math('MULTIPLY', math('SUBTRACT', wash, 0.5), 0.22), True)
    if look.grad:
        color = shade(attr('gz').outputs['Fac'], look.grad)
    if look.edge:
        white = tuple(min(1.0, c * 1.35 + 0.10) for c in (base if isinstance(base, tuple) else (1, 1, 1)))
        color = mix(math('MULTIPLY', attr('edge').outputs['Fac'], min(1.0, look.edge * 3)), color, white)

    def emission(value, label):
        n = add('ShaderNodeEmission', label=label, name=label)
        if isinstance(value, tuple):
            n.inputs[0].default_value = (*value, 1)
        elif isinstance(value, (int, float)):
            n.inputs[0].default_value = (value, value, value, 1)
        else:
            link(value, n.inputs[0])
        return n

    emission(color, 'ALBEDO')
    emission(rough, 'ROUGH')
    emission(look.metal, 'METAL')
    if look.kind == 'image' and look.emit:
        emission(color, 'EMIT')
    else:
        emission(look.emit, 'EMIT')
    bsdf = add('ShaderNodeBsdfDiffuse', name='SHAPE')
    if height is not None and look.bump:
        b = add('ShaderNodeBump')
        b.inputs['Strength'].default_value = min(1.0, look.bump)
        b.inputs['Distance'].default_value = 0.0012
        link(height, b.inputs['Height'])
        link(b.outputs[0], bsdf.inputs['Normal'])
    out = add('ShaderNodeOutputMaterial', name='OUT')
    link(bsdf.outputs[0], out.inputs[0])
    return m


def use_pass(name):
    """모든 재질이 지금 구울 값만 내보내게 한다. SHAPE는 모양(노말, 그늘)용이다."""
    for m in Look.made.values():
        t = m.node_tree
        t.links.new(t.nodes[name].outputs[0], t.nodes['OUT'].inputs[0])

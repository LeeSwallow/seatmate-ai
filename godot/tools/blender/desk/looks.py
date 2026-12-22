"""정밀한 모델의 재질. 이름은 props.py에서 쓴 것과 같다.

색이 '@이름'이면 spec.TABLET_COLORS에서 주인마다 다른 색을 가져온다.
art: build/art의 그림, tint: 그림을 색으로 쓰지 않고 이 색을 찍는 도장으로 쓴다, relief: 같은 이름의 요철(_h) 깊이(mm)
grain: (잔무늬 크기 mm, 깊이 mm), edge: 모서리에 얹는 밝은 선, wash: 넓은 얼룩, only: 이 주인의 색으로 구울 때만 그림을 얹는다
"""
from pathlib import Path

import bpy

import spec as S

ART = Path(__file__).parent / 'build' / 'art'


def L(color, rough=0.6, metal=0.0, art='', tint='', relief=0.0, grain=None, edge=0.10, wash=0.035, only='', repeat=False):
    return dict(color=color, rough=rough, metal=metal, art=art, tint=tint, relief=relief, grain=grain, edge=edge, wash=wash, only=only, repeat=repeat)


PU = dict(rough=0.62, grain=(1.5, 0.05), edge=0.16)
ALLOY = dict(rough=0.38, metal=0.35, edge=0.22, wash=0.015)
PAPER = dict(rough=0.86, edge=0.0, wash=0.012)
PLASTIC = dict(rough=0.42, edge=0.14, wash=0.02)
METAL = dict(rough=0.32, metal=0.75, edge=0.25, wash=0.02)

LOOKS = {
    # 태블릿
    'folio': L('@folio', **PU), 'folio_in': L('@folio_in', 0.8, grain=(1.1, 0.04)),
    'folio_under': L('@folio', art='bottom', tint='@stitch', relief=0.5, **PU),
    'leg_out': L('@folio', art='leg', tint='@stitch', relief=0.5, **PU), 'plate_out': L('@folio', art='plate', tint='@stitch', relief=0.5, **PU),
    'deck': L('@deck', 0.66, grain=(1.3, 0.035), art='', relief=0.0, edge=0.14), 'key': L('@key', 0.5, art='deck', tint='@legend', edge=0.12, wash=0.01),
    'elastic': L('@accent', 0.8, grain=(1.0, 0.08)), 'sticker': L('@folio', 0.62, art='sticker', only='harin', edge=0.0, wash=0.0),
    'glass': L('#101218', 0.12, edge=0.0, wash=0.0), 'alloy': L('@alloy', **ALLOY), 'alloy_edge': L('@alloy', 0.28, 0.45, edge=0.3),
    'lens': L('#1b2030', 0.08, edge=0.0, wash=0.0), 'lens_in': L('#05060a', 0.05, edge=0.0, wash=0.0), 'flash': L('#f6ecd2', 0.3), 'hole': L('#16181d', 0.9, edge=0.0, wash=0.0),
    'pen': L('@pen', 0.34, edge=0.1, wash=0.01), 'pen_tip': L('@pen_tip', 0.5),
    # 종이
    'paper': L('#fbf8f0', **PAPER), 'pages': L('#f1e7d3', art='page_edge', relief=0.25, **PAPER),
    'clip': L('#2b2f38', 0.35, 0.2, edge=0.3), 'steel': L('#c5cad3', **METAL), 'wire': L('#dfe3ea', 0.35, 0.5, edge=0.2),
    'cover_teal': L(S.TEAL, 0.6, grain=(1.2, 0.04)), 'cover_coral': L('#e59a8c', 0.6, grain=(1.2, 0.04)),
    'binder': L('#5f9068', 0.55, grain=(1.6, 0.05), edge=0.16), 'binder_front': L('#5f9068', 0.55, art='binder_front', relief=0.6, grain=(1.6, 0.05), edge=0.16),
    'binder_spine': L('#5f9068', 0.55, art='binder_spine', grain=(1.6, 0.05), edge=0.16),
    'tab_coral': L(S.CORAL, **PLASTIC), 'tab_mustard': L(S.MUSTARD, **PLASTIC), 'tab_teal': L('#5c9a9c', **PLASTIC),
    'memo_folded': L('#f8eab2', art='note_folded', **PAPER), 'memo_folded_in': L('#efe0a4', **PAPER),
    # 마실 것과 소지품
    'cup': L('#fbf6ec', 0.62, edge=0.06), 'cup_sleeve': L('#c99a68', 0.85, art='cup_sleeve', relief=0.5, edge=0.05), 'cup_band': L('#fbf6ec', 0.62, art='cup_body', edge=0.06),
    'lid': L('#f7f5f1', 0.4, edge=0.16, wash=0.01), 'tin': L('#cdd3dc', **METAL), 'tin_dark': L('#8a919d', 0.4, 0.7),
    'canvas': L('#4a5c8e', 0.88, grain=(1.4, 0.16), edge=0.14, wash=0.05), 'tape': L('#efe6d4', 0.85, grain=(1.0, 0.1)), 'thread': L('#c9d3ea', 0.8), 'brass': L('#d9b25f', **METAL),
    'label_mustard': L(S.MUSTARD, 0.7, grain=(1.2, 0.05)), 'label_leaf': L(S.MUSTARD, 0.7, art='label_leaf', edge=0.0), 'pom': L(S.CORAL, 0.95, grain=(1.6, 0.7), edge=0.05),
    'pen_white': L('#f4f4f2', **PLASTIC), 'pen_red': L('#d6323c', 0.3, edge=0.16), 'pen_ink': L('#39405a', 0.35, edge=0.2), 'pen_metal': L('#c9ced6', **METAL), 'pen_mustard': L('#e8b646', 0.32, edge=0.2),
    'marker': L('#fbe45c', 0.35, edge=0.1), 'marker_cap': L('#e5c52f', 0.4, edge=0.16),
    'silicone': L('#6aa3a2', 0.6, edge=0.14), 'card': L('#fdfdfb', 0.35, art='id_card', edge=0.0, wash=0.0), 'lanyard': L('#2f6a6e', 0.8, art='lanyard', grain=(0.9, 0.08), edge=0.1, repeat=True),
    'glass_black': L('#0f1116', 0.12, edge=0.0, wash=0.0), 'phone_edge': L('#e3dfe8', **ALLOY), 'pebble': L('#f7f1ea', 0.3, edge=0.08, wash=0.01), 'ear_sticker': L('#f7f1ea', 0.35, art='earcase', edge=0.0, wash=0.0), 'led': L('#9be8b0', 0.3, edge=0.0),
    'candy': L('#fbdadd', 0.22, art='candy', edge=0.08), 'candy_wing': L('#f9cdd2', 0.25, art='candy', edge=0.12, repeat=True),
    'rubber': L('#3a3f4a', 0.85, edge=0.08), 'steel_warm': L('#e4d3b4', 0.3, 0.55, edge=0.25), 'hook_art': L('#f7f0e2', 0.3, art='hook', edge=0.05),
    # 회사
    'alloy_white': L('#eceff3', 0.42, 0.1, edge=0.14, wash=0.015), 'alloy_edge_w': L('#d9dee6', 0.38, 0.2, edge=0.2, wash=0.015), 'key_office': L('#fbfcfd', 0.5, art='office_keys', edge=0.1, wash=0.008),
    'mouse': L('#f8f9fb', 0.26, edge=0.08, wash=0.01), 'mug': L(S.CORAL, 0.3, art='mug', edge=0.12), 'mug_plain': L(S.CORAL, 0.3, edge=0.14), 'coffee': L('#4a2a1e', 0.12, edge=0.0),
    'ink_metal': L('#434b66', 0.4, 0.3, edge=0.22), 'shade': L(S.CORAL, 0.42, edge=0.14), 'shade_in': L('#fff1dc', 0.6, edge=0.05), 'cream_glaze': L('#f7eedd', 0.42, edge=0.12),
    'pencil_coral': L(S.CORAL, 0.4), 'pencil_teal': L(S.TEAL, 0.4), 'wood_raw': L('#ecc99a', 0.8), 'lead': L('#3a3030', 0.4), 'ruler': L('#cfe2dc', 0.25, edge=0.2),
    'mat_art': L('#8b95ab', 0.85, art='mat', relief=0.6, grain=(1.8, 0.1), edge=0.1), 'mat_plain': L('#8b95ab', 0.85),
}
for _n in ('thesis_1', 'thesis_2', 'handout', 'note_mine', 'note_harin'):
    LOOKS[f'page_{_n}'] = L('#fdfbf6', art=_n, **PAPER)
for _n, _c in (('yellow', '#f7dd7c'), ('coral', '#f4b8a8'), ('mint', '#aed6bd')):
    LOOKS[f'memo_{_n}'] = L(_c, art=f'memo_{_n}', **PAPER)
    LOOKS[f'memo_plain_{_n}'] = L(_c, **PAPER)
    LOOKS[f'memo_plain_{_n}_side'] = L(_c, art='page_edge', relief=0.2, tint=_c, **PAPER)
for _n, _c in (('a', '#2f5f63'), ('b', '#f2ead9'), ('c', '#e0ab45')):
    LOOKS[f'book_{_n}_front'] = L(_c, 0.5, art=f'book_{_n}', edge=0.14)
    LOOKS[f'book_{_n}_plain'] = L(_c, 0.5, edge=0.14)
    LOOKS[f'book_{_n}_spine'] = L(_c, 0.5, art=f'spine_{_n}', edge=0.1)
for _n, _c in (('can_tangerine', '#dd6f55'), ('can_redbean', '#5b2a33')):
    LOOKS[_n] = L(_c, 0.3, 0.25, art=_n, edge=0.0, wash=0.01)
    LOOKS[f'{_n}_plain'] = L(_c, 0.3, 0.25, edge=0.2)
# 홈은 글쇠와 같은 그림에서 온다
LOOKS['deck'].update(art='deck', tint='@deck', relief=1.6)

_palette_nodes, _owner_nodes = [], []


def linear(c):
    out = []
    for i in (1, 3, 5):
        v = int(c[i:i + 2], 16) / 255
        out.append(v / 12.92 if v <= 0.04045 else ((v + 0.055) / 1.055) ** 2.4)
    return (*out, 1.0)


def use_palette(name):
    """태블릿의 색을 주인에 맞게 바꾼다"""
    for socket, key in _palette_nodes:
        socket.default_value = linear(S.TABLET_COLORS[name][key])
    for socket, owner in _owner_nodes:
        socket.default_value = 1.0 if owner == name else 0.0


def dress():
    """장면에 있는 재질마다 칠을 넣는다"""
    made = []
    for m in bpy.data.materials:
        if m.name in LOOKS and not m.get('dressed'):
            _nodes(m, LOOKS[m.name])
            m['dressed'] = True
            made.append(m.name)
        elif m.name not in LOOKS and not m.name.startswith('slot_') and not m.get('atlas'):
            raise SystemExit(f'looks.py에 없는 재질: {m.name}')
    return made


def use_pass(name):
    for m in bpy.data.materials:
        if m.get('dressed'):
            t = m.node_tree
            t.links.new(t.nodes[name].outputs[0], t.nodes['OUT'].inputs[0])


def _nodes(m, look):
    m.use_nodes = True
    t = m.node_tree
    t.nodes.clear()

    def add(kind, **values):
        n = t.nodes.new(kind)
        for k, v in values.items():
            setattr(n, k, v)
        return n

    link = t.links.new

    def paint(socket, color):
        if color.startswith('@'):
            _palette_nodes.append((socket, color[1:]))
            color = S.TABLET_COLORS['mine'][color[1:]]
        socket.default_value = linear(color)

    def math(op, a, b=None, clamp=False):
        n = add('ShaderNodeMath', operation=op, use_clamp=clamp)
        for i, v in enumerate((a, b)):
            if isinstance(v, (int, float)):
                n.inputs[i].default_value = v
            elif v is not None:
                link(v, n.inputs[i])
        return n.outputs[0]

    def mix(fac, a, b, blend='MIX'):
        n = add('ShaderNodeMix', data_type='RGBA', blend_type=blend)
        for sock, v in ((n.inputs[0], fac), (n.inputs[6], a), (n.inputs[7], b)):
            if isinstance(v, (int, float)):
                sock.default_value = v
            elif isinstance(v, str):
                paint(sock, v)
            else:
                link(v, sock)
        return n.outputs[2]

    where = add('ShaderNodeTexCoord').outputs['Object']

    def noise(scale_mm, detail=2.0):
        n = add('ShaderNodeTexNoise')
        link(where, n.inputs['Vector'])
        n.inputs['Scale'].default_value = 1000.0 / scale_mm
        n.inputs['Detail'].default_value = detail
        return n.outputs[0]

    def picture(name, data):
        tex = add('ShaderNodeTexImage', interpolation='Cubic', extension='REPEAT' if look['repeat'] else 'EXTEND')
        tex.image = bpy.data.images.load(str(ART / f'{name}.png'), check_existing=True)
        if data:
            tex.image.colorspace_settings.name = 'Non-Color'
        tex.image.alpha_mode = 'CHANNEL_PACKED'
        link(add('ShaderNodeUVMap', uv_map='art').outputs[0], tex.inputs[0])
        return tex

    # 색
    base = add('ShaderNodeRGB').outputs[0]
    paint(base, look['color'])
    color = base
    if look['art']:
        tex = picture(look['art'], False)
        stamp = tex.outputs[1]
        if look['only']:  # 한 사람의 물건에만 붙은 것
            stamp = math('MULTIPLY', stamp, 1.0)
            _owner_nodes.append((stamp.node.inputs[1], look['only']))
        color = mix(stamp, base, look['tint'] or tex.outputs[0])
    if look['wash']:
        k = math('ADD', 1.0, math('MULTIPLY', math('SUBTRACT', noise(48, 2.0), 0.5), look['wash'] * 4))
        c = add('ShaderNodeCombineColor')
        for i in range(3):
            link(k, c.inputs[i])
        color = mix(1.0, color, c.outputs[0], 'MULTIPLY')
    round_ = add('ShaderNodeBevel', samples=6)
    round_.inputs['Radius'].default_value = 0.00035
    if look['edge']:
        # 둥글린 노말과 원래 노말이 벌어진 만큼이 모서리다
        wide = add('ShaderNodeBevel', samples=6)
        wide.inputs['Radius'].default_value = 0.0008
        dot = add('ShaderNodeVectorMath', operation='DOT_PRODUCT')
        link(wide.outputs[0], dot.inputs[0])
        link(add('ShaderNodeNewGeometry').outputs['Normal'], dot.inputs[1])
        rim = math('MULTIPLY', math('SUBTRACT', 1.0, dot.outputs['Value']), 6.0, True)
        lit = add('ShaderNodeMix', data_type='RGBA', blend_type='MIX')
        link(math('MULTIPLY', rim, look['edge'] * 1.6), lit.inputs[0])
        link(color, lit.inputs[6])
        lit.inputs[7].default_value = (1, 0.97, 0.92, 1)
        color = lit.outputs[2]
    glow = add('ShaderNodeEmission', name='ALBEDO')
    link(color, glow.inputs[0])

    # 거칠기와 금속
    rm = add('ShaderNodeCombineColor')
    rough = look['rough']
    link(math('ADD', rough, math('MULTIPLY', math('SUBTRACT', noise(30, 3.0), 0.5), 0.12 if rough > 0.2 else 0.02), True), rm.inputs[1])
    rm.inputs[2].default_value = look['metal']
    glow = add('ShaderNodeEmission', name='RM')
    link(rm.outputs[0], glow.inputs[0])

    # 모양
    bsdf = add('ShaderNodeBsdfDiffuse', name='SHAPE')
    normal = round_.outputs[0]
    for depth, height in ((look['relief'], None), (look['grain'][1] if look['grain'] else 0, 'noise')):
        if not depth:
            continue
        h = noise(look['grain'][0], 1.0) if height else picture(f"{look['art']}_h", True).outputs[0]
        b = add('ShaderNodeBump')
        b.inputs['Strength'].default_value = 1.0
        b.inputs['Distance'].default_value = depth * 0.001
        link(h, b.inputs['Height'])
        link(normal, b.inputs['Normal'])
        normal = b.outputs[0]
    link(normal, bsdf.inputs['Normal'])
    out = add('ShaderNodeOutputMaterial', name='OUT')
    link(bsdf.outputs[0], out.inputs[0])

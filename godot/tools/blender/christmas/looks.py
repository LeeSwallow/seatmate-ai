"""크리스마스 묶음의 칠. 색은 세미나실의 색상표(살구, 청록, 겨자, 크림)에 맞춰 조금씩 눌러 두었다.

공용 도구(kit)의 Look은 그대로 쓰고, 거기에 무늬를 하나 얹을 수 있게 넓혔다.
무늬는 조각 자기 좌표(미터)로 그리므로 물건이 커져도 크기가 그대로다.
"""
from dataclasses import dataclass

from kit.core import Look, linear, _nodes


@dataclass
class Festive(Look):
    """pattern: knit(뜨개), stripes(빗금), dots(점), stars(별), plaid(체크), swirl(사탕 줄), glitter(반짝이), snow(눈)
    ink: 무늬 색, size: 무늬 한 칸의 크기(미터), axes: 무늬를 그리는 두 축, press: 무늬가 튀어나온 정도, ink_rough: 무늬의 거칠기
    """
    pattern: str = ''
    ink: str = '#ffffff'
    size: float = 0.02
    axes: str = 'xy'  # 두 축, 'box'(면마다 알맞은 두 축), 'uv'(관이나 물레 모양의 둘레와 길이)
    radius: float = 0.0  # axes가 'uv'인 관의 반지름. 둘레를 한 바퀴로 센다
    press: float = 0.0
    ink_rough: float = -1.0
    ink_metal: float = -1.0

    def material(self):
        key = ('festive', *[getattr(self, k) for k in ('color', 'rough', 'metal', 'kind', 'color2', 'scale', 'paint', 'grad', 'edge', 'bump', 'emit', 'pattern', 'ink', 'size', 'axes', 'radius', 'press', 'ink_rough', 'ink_metal')])
        if key not in Look.made:
            Look.made[key] = _pattern(_nodes(self), self) if self.pattern else _nodes(self)
        return Look.made[key]


def _pattern(m, look):
    t = m.node_tree

    def add(kind, **values):
        n = t.nodes.new(kind)
        for k, v in values.items():
            setattr(n, k, v)
        return n

    def math(op, a, b=None, c=None, clamp=False):
        n = add('ShaderNodeMath', operation=op, use_clamp=clamp)
        for i, v in enumerate((a, b, c)):
            if v is None:
                continue
            if isinstance(v, (int, float)):
                n.inputs[i].default_value = v
            else:
                t.links.new(v, n.inputs[i])
        return n.outputs[0]

    def step(value, edge, soft=0.08):
        """edge를 넘으면 1. 경계를 조금 부드럽게 해서 계단이 보이지 않게 한다"""
        return math('ADD', math('DIVIDE', math('SUBTRACT', value, edge), soft), 0.5, clamp=True)

    lp = add('ShaderNodeAttribute', attribute_name='lp')
    split = add('ShaderNodeSeparateXYZ')
    t.links.new(lp.outputs['Vector'], split.inputs[0])
    axis = {'x': split.outputs[0], 'y': split.outputs[1], 'z': split.outputs[2]}
    if look.axes == 'uv':
        flat = add('ShaderNodeSeparateXYZ')
        t.links.new(add('ShaderNodeUVMap', uv_map='uv').outputs[0], flat.inputs[0])
        first, second = flat.outputs[0], flat.outputs[1]
    elif look.axes == 'box':
        # 윗면은 xz, 옆면은 zy, 앞면은 xy. Blender 좌표의 법선은 (x, -z, y)다
        face = add('ShaderNodeSeparateXYZ')
        t.links.new(add('ShaderNodeNewGeometry').outputs['True Normal'], face.inputs[0])
        side = math('GREATER_THAN', math('ABSOLUTE', face.outputs[0]), 0.7)
        top = math('GREATER_THAN', math('ABSOLUTE', face.outputs[2]), 0.7)

        def pick(where, yes, no):
            return math('ADD', math('MULTIPLY', yes, where), math('MULTIPLY', no, math('SUBTRACT', 1.0, where)))
        first, second = pick(side, axis['z'], axis['x']), pick(top, axis['z'], axis['y'])
    else:
        first, second = axis[look.axes[0]], axis[look.axes[1]]
    u, v = math('DIVIDE', first, look.size), math('DIVIDE', second, look.size)
    height = None
    if look.pattern == 'stripes':
        mask = step(math('PINGPONG', math('ADD', u, v), 0.5), 0.27, 0.05)
    elif look.pattern == 'bands':
        mask = step(math('PINGPONG', v, 0.5), 0.3, 0.05)
    elif look.pattern in ('dots', 'stars'):
        row = math('FLOOR', v)
        cu = math('SUBTRACT', math('FRACT', math('ADD', u, math('MULTIPLY', row, 0.5))), 0.5)
        cv = math('SUBTRACT', math('FRACT', v), 0.5)
        far = math('SQRT', math('ADD', math('MULTIPLY', cu, cu), math('MULTIPLY', cv, cv)))
        if look.pattern == 'dots':
            mask = math('SUBTRACT', 1.0, step(far, 0.17, 0.05))
        else:
            # 다섯 갈래 별. 각도에 따라 반지름을 줄인다
            turn = math('ARCTAN2', cu, cv)
            lobe = math('PINGPONG', math('ADD', turn, 6.283185), 6.283185 / 10)
            edge = math('SUBTRACT', 0.31, math('MULTIPLY', lobe, 0.27))
            mask = math('SUBTRACT', 1.0, step(math('SUBTRACT', far, edge), 0.0, 0.05))
    elif look.pattern == 'plaid':
        a = step(math('PINGPONG', u, 0.5), 0.34, 0.03)
        b = step(math('PINGPONG', v, 0.5), 0.34, 0.03)
        thin = math('MAXIMUM', math('SUBTRACT', 1.0, step(math('PINGPONG', u, 0.5), 0.025, 0.02)), math('SUBTRACT', 1.0, step(math('PINGPONG', v, 0.5), 0.025, 0.02)))
        mask = math('MAXIMUM', math('MULTIPLY', math('ADD', a, b), 0.38), math('MULTIPLY', thin, 0.9), clamp=True)
    elif look.pattern == 'swirl':
        # 길이 방향(v)으로 감기는 줄
        turn = math('DIVIDE', first, 6.283185 * look.radius)
        mask = step(math('PINGPONG', math('ADD', turn, v), 0.5), 0.25, 0.06)
    elif look.pattern == 'weave':
        # 가로 줄과 세로 줄이 번갈아 위로 올라오는 바구니
        odd = math('MODULO', math('ADD', math('FLOOR', u), math('FLOOR', v)), 2.0)
        lie = math('SINE', math('MULTIPLY', math('FRACT', v), 3.14159))
        stand = math('SINE', math('MULTIPLY', math('FRACT', u), 3.14159))
        height = math('ADD', math('MULTIPLY', lie, odd), math('MULTIPLY', math('MULTIPLY', stand, 0.85), math('SUBTRACT', 1.0, odd)))
        mask = math('SUBTRACT', 0.75, height, clamp=True)
    elif look.pattern == 'knit':
        # 브이 자 코가 세로로 이어지는 메리야스뜨기
        col = math('SUBTRACT', math('PINGPONG', u, 0.5), 0.25)
        slant = math('MULTIPLY', math('ABSOLUTE', math('SUBTRACT', math('FRACT', u), 0.5)), 1.1)
        cell = math('FRACT', math('SUBTRACT', math('MULTIPLY', v, 1.25), slant))
        puff = math('SQRT', math('MAXIMUM', math('SUBTRACT', 1.0, math('POWER', math('MULTIPLY', math('SUBTRACT', cell, 0.5), 2.0), 2.0)), 0.0))
        side = math('SQRT', math('MAXIMUM', math('SUBTRACT', 1.0, math('POWER', math('MULTIPLY', col, 3.9), 2.0)), 0.0))
        height = math('MULTIPLY', puff, side)
        mask = math('MULTIPLY', math('SUBTRACT', 0.62, height, clamp=True), 0.9)  # 골이 어둡다
    elif look.pattern == 'glitter':
        cells = add('ShaderNodeTexVoronoi', feature='F1')
        t.links.new(lp.outputs['Vector'], cells.inputs['Vector'])
        cells.inputs['Scale'].default_value = 1 / look.size
        grey = add('ShaderNodeSeparateColor')
        t.links.new(cells.outputs['Color'], grey.inputs[0])
        mask = step(grey.outputs[0], 0.55, 0.2)
        height = grey.outputs[1]
    else:
        raise ValueError(look.pattern)

    # 바탕의 얼룩과 그늘을 무늬에도 그대로 남긴다
    albedo = t.nodes['ALBEDO'].inputs[0]
    base = albedo.links[0].from_socket if albedo.links else None
    ground = linear(look.color)
    bright = 0.2126 * ground[0] + 0.7152 * ground[1] + 0.0722 * ground[2]
    ink = add('ShaderNodeMix', data_type='RGBA', blend_type='MULTIPLY')
    ink.inputs[0].default_value = 1.0
    ink.inputs[6].default_value = (*linear(look.ink), 1)
    if base is not None:
        grey = add('ShaderNodeRGBToBW')
        t.links.new(base, grey.inputs[0])
        ratio = math('MINIMUM', math('DIVIDE', grey.outputs[0], bright), 1.35)
        same = add('ShaderNodeCombineColor')
        for i in range(3):
            t.links.new(ratio, same.inputs[i])
        t.links.new(same.outputs[0], ink.inputs[7])
    else:
        ink.inputs[7].default_value = (1, 1, 1, 1)
    out = add('ShaderNodeMix', data_type='RGBA')
    t.links.new(mask, out.inputs[0])
    if base is not None:
        t.links.new(base, out.inputs[6])
    else:
        out.inputs[6].default_value = (*ground, 1)
    t.links.new(ink.outputs[2], out.inputs[7])
    t.links.new(out.outputs[2], albedo)

    for label, value, flat in (('ROUGH', look.ink_rough, look.rough), ('METAL', look.ink_metal, look.metal)):
        if value < 0:
            continue
        socket = t.nodes[label].inputs[0]
        blend = add('ShaderNodeMix', data_type='FLOAT')
        t.links.new(mask, blend.inputs[0])
        if socket.links:
            t.links.new(socket.links[0].from_socket, blend.inputs[2])
        else:
            blend.inputs[2].default_value = flat
        blend.inputs[3].default_value = value
        t.links.new(blend.outputs[0], socket)

    if look.press:
        shape = t.nodes['SHAPE'].inputs['Normal']
        bump = add('ShaderNodeBump')
        bump.inputs['Strength'].default_value = 1.0
        bump.inputs['Distance'].default_value = look.press
        t.links.new(height if height is not None else mask, bump.inputs['Height'])
        if shape.links:
            t.links.new(shape.links[0].from_socket, bump.inputs['Normal'])
        t.links.new(bump.outputs[0], shape)
    return m


# ---------- 색 ----------
BERRY, BERRY_DEEP = '#b5483f', '#8f3636'   # 산딸기 빨강. 새빨간 색은 화면에서 혼자 튀어서 눌렀다
PINE, PINE_DEEP = '#4c7a5c', '#2f5444'     # 전나무
CREAM, SNOW = '#fbf3e4', '#f6f8fb'
GOLD, GOLD_DEEP = '#dcae57', '#b98a3b'
KRAFT, KRAFT_DEEP = '#cfa574', '#b4895a'
TEAL, INK = '#3f7477', '#39405a'
COOKIE, COOKIE_DEEP = '#b87a45', '#8f5a30'

# ---------- 칠 ----------
RED = Look(BERRY, rough=0.42, paint=0.05, grad=0.06, edge=0.12)
RED_CLOTH = Look(BERRY, rough=0.9, kind='fabric', color2=BERRY_DEEP, scale=0.8, paint=0.06, grad=0.05, edge=0.10, bump=0.4)
RIBBON_RED = Look(BERRY, rough=0.46, paint=0.05, grad=0.0, edge=0.18)
RIBBON_CREAM = Look('#f3e6cc', rough=0.46, paint=0.04, grad=0.0, edge=0.10)
RIBBON_GOLD = Look(GOLD, rough=0.36, metal=0.35, paint=0.04, grad=0.0, edge=0.18)
RIBBON_GREEN = Look(PINE, rough=0.46, paint=0.05, grad=0.0, edge=0.18)
CREAM_PLAIN = Look(CREAM, rough=0.55, paint=0.04, grad=0.05, edge=0.06)
WRAP_STARS = Festive(PINE, rough=0.5, paint=0.05, grad=0.05, edge=0.14, pattern='stars', axes='box', ink='#f2d9a0', size=0.036, ink_rough=0.35)
WRAP_STRIPES = Festive(CREAM, rough=0.5, paint=0.04, grad=0.05, edge=0.10, pattern='stripes', axes='box', ink=BERRY, size=0.036)
WRAP_KRAFT = Look(KRAFT, rough=0.8, kind='speck', color2=KRAFT_DEEP, scale=1.3, paint=0.08, grad=0.05, edge=0.14)
WRAP_PLAID = Festive(BERRY, rough=0.52, paint=0.05, grad=0.05, edge=0.12, pattern='plaid', axes='box', ink='#f0dcc0', size=0.042)
TWINE = Festive('#e7d3ad', rough=0.9, paint=0.05, grad=0.0, edge=0.12, pattern='bands', ink=BERRY, size=0.012, axes='xy')

KNIT_RED = Festive(BERRY, rough=0.95, paint=0.06, grad=0.08, edge=0.06, pattern='knit', ink='#7d2e2f', size=0.0085, press=0.0013)
KNIT_CREAM = Festive('#f4e9d6', rough=0.95, paint=0.05, grad=0.06, edge=0.04, pattern='knit', ink='#cdb898', size=0.0085, press=0.0013)
KNIT_GREEN = Festive(PINE, rough=0.95, paint=0.06, grad=0.08, edge=0.06, pattern='knit', ink='#2b4c3c', size=0.0085, press=0.0013)
FELT_CREAM = Look('#f7ecd8', rough=0.98, kind='fabric', color2='#e6d5b8', scale=0.5, paint=0.05, grad=0.0, edge=0.05, bump=0.35)
FELT_GOLD = Look(GOLD, rough=0.95, kind='fabric', color2=GOLD_DEEP, scale=0.5, paint=0.05, grad=0.0, edge=0.06, bump=0.35)

GLASS_RED = Look(BERRY, rough=0.16, metal=0.25, paint=0.03, grad=0.16, edge=0.0)
GLASS_GOLD = Look(GOLD, rough=0.22, metal=0.55, paint=0.03, grad=0.14, edge=0.0)
GLASS_CREAM = Look('#f4e7cf', rough=0.24, metal=0.10, paint=0.03, grad=0.12, edge=0.0)
GLASS_TEAL = Look('#4b8386', rough=0.18, metal=0.25, paint=0.03, grad=0.16, edge=0.0)
GLASS_BAND = Festive(BERRY, rough=0.2, metal=0.2, paint=0.03, grad=0.14, edge=0.0, pattern='bands', ink='#f3dfb6', size=0.03, ink_rough=0.45, ink_metal=0.2)
GLITTER_GOLD = Festive(GOLD, rough=0.38, metal=0.6, paint=0.03, grad=0.08, edge=0.0, pattern='glitter', ink='#ffe9b4', size=0.0022, press=0.0004, ink_rough=0.2)
CAP_GOLD = Look('#cfa24c', rough=0.3, metal=0.8, paint=0.02, grad=0.05, edge=0.2)
STAR_GOLD = Look('#e9bd62', rough=0.3, metal=0.45, paint=0.03, grad=0.08, edge=0.35)
CANDY = Festive('#fbf5ea', rough=0.22, paint=0.02, grad=0.05, edge=0.0, pattern='swirl', ink=BERRY, size=0.022, axes='uv', radius=0.0042)

MUG_RED = Look('#bd4f45', rough=0.24, paint=0.04, grad=0.06, edge=0.10)
MUG_IN = Look('#fbf4e8', rough=0.24, paint=0.02, grad=0.0, edge=0.05)
COCOA = Look('#6b3f2b', rough=0.22, paint=0.06, grad=0.0, edge=0.0, color2='#8c5a3e')
FOAM = Look('#b98a68', rough=0.45, paint=0.08, grad=0.0, edge=0.0)
MARSHMALLOW = Look('#fff7ee', rough=0.7, paint=0.03, grad=0.06, edge=0.03)
GINGER = Look(COOKIE, rough=0.78, kind='speck', color2=COOKIE_DEEP, scale=1.2, paint=0.10, grad=0.0, edge=0.16)
ICING = Look('#fffaf2', rough=0.42, paint=0.02, grad=0.0, edge=0.0)
ICING_RED = Look('#c9584d', rough=0.4, paint=0.02, grad=0.0, edge=0.08)
ICING_GREEN = Look('#5f8f62', rough=0.4, paint=0.02, grad=0.0, edge=0.08)
PLATE = Look('#eef0ee', rough=0.25, paint=0.02, grad=0.04, edge=0.06)
PLATE_RIM = Look(TEAL, rough=0.25, paint=0.03, grad=0.0, edge=0.1)

WALNUT = Look('#8d6144', rough=0.42, kind='wood', color2='#6b4530', scale=2.2, paint=0.06, grad=0.08, edge=0.16)
OAK = Look('#cda376', rough=0.5, kind='wood', color2='#aa7f55', scale=1.8, paint=0.06, grad=0.06, edge=0.12)
BARK = Look('#7a5c48', rough=0.85, kind='wood', color2='#5a4132', scale=2.0, paint=0.10, grad=0.05, edge=0.10, bump=0.8)
POT = Look('#d9dcd9', rough=0.7, paint=0.05, grad=0.08, edge=0.10)
BASKET = Festive('#c79d6b', rough=0.88, paint=0.09, grad=0.10, edge=0.1, pattern='weave', ink='#8a6440', size=0.017, axes='uv', press=0.004)
SOIL = Look('#6a5143', rough=0.95, kind='speck', color2='#4c392f', paint=0.12, grad=0.0, edge=0.0)
SNOWY = Look(SNOW, rough=0.85, paint=0.03, grad=0.05, edge=0.0)
SNOW_CARD = Look('#f7f8fa', rough=0.8, paint=0.02, grad=0.0, edge=0.04)
BRICK = Look('#c07f66', rough=0.75, kind='speck', color2='#a4654e', scale=1.5, paint=0.10, grad=0.08, edge=0.18)
STONE = Look('#efe3d3', rough=0.7, paint=0.04, grad=0.04, edge=0.12)
ROOF = Look('#5f7f7c', rough=0.6, paint=0.06, grad=0.06, edge=0.15)
FIR_TOY = Look('#4c7a5c', rough=0.8, paint=0.08, grad=0.22, edge=0.10)
CARROT = Look('#dd8a55', rough=0.6, paint=0.04, grad=0.0, edge=0.1)
COAL = Look('#3b3f4d', rough=0.5, paint=0.02, grad=0.0, edge=0.2)
WINDOW_LIT = Look('#ffd591', rough=0.6, paint=0.0, grad=0.0, edge=0.0)
PAPER = Look('#fdf8ee', rough=0.85, paint=0.03, grad=0.0, edge=0.05)
BRASS = Look('#c4a062', rough=0.3, metal=0.75, paint=0.03, grad=0.06, edge=0.2)
FROSTED = Look('#ffe6bb', rough=0.5, paint=0.02, grad=0.0, edge=0.0)
WAX = Look('#fbf0da', rough=0.5, paint=0.03, grad=0.10, edge=0.05)
BERRY_FRUIT = Look('#c04c42', rough=0.3, paint=0.03, grad=0.2, edge=0.0)
CONE = Look('#6b4c38', rough=0.9, paint=0.10, grad=0.0, edge=0.0)
CONE_TIP = Look('#94704f', rough=0.85, paint=0.10, grad=0.35, edge=0.0)
NEEDLE_DARK = Look('#22392f', rough=1.0, paint=0.10, grad=0.0, edge=0.0)
WIRE = Look('#47604f', rough=0.7, paint=0.02, grad=0.0, edge=0.05)

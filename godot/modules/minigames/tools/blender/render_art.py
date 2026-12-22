# 미니게임에 쓰는 그림을 Blender로 만든다. 모양은 모두 이 파일에서 직접 짠 것이다.
#
#   blender --background --factory-startup --python render_art.py -- [이름 ...] [--samples 96]
#
# 이름을 적으면 그것만 다시 만든다. Cycles를 CPU 스레드 4개로만 돌린다(그래픽카드는 쓰지 않는다).
# 물건 그림은 1단위 = 게임 화면 100px = 그림 200px, 바닥은 그림 아래에서 32px 위다.
import math
import random
import sys
from pathlib import Path

import bpy
import bmesh
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
MODULE = HERE.parent.parent
GAMES = MODULE / "games"
FONT = HERE / "fonts" / "Gaegu-Bold.ttf"
PPU = 200  # 그림에서 1단위의 픽셀 수
BASE = 32  # 바닥선 아래 여백
ELEV = math.radians(9)

argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SAMPLES = int(argv[argv.index("--samples") + 1]) if "--samples" in argv else 96
WANTED = [a for i, a in enumerate(argv) if not a.startswith("--") and (i == 0 or argv[i - 1] != "--samples")]


# ---------- 바탕 ----------
def srgb(hex_color):
    h = hex_color.lstrip("#")
    out = []
    for i in (0, 2, 4):
        c = int(h[i:i + 2], 16) / 255
        out.append(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4)
    return (*out, 1.0)


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.device = "CPU"
    s.cycles.samples = SAMPLES
    s.cycles.use_adaptive_sampling = True
    s.cycles.adaptive_threshold = 0.012
    s.cycles.use_denoising = False
    s.cycles.max_bounces = 6
    s.cycles.sample_clamp_indirect = 3
    s.render.threads_mode = "FIXED"
    s.render.threads = 4
    s.view_settings.view_transform = "Standard"
    s.view_settings.look = "None"
    s.render.film_transparent = True
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "RGBA"
    s.render.image_settings.compression = 90
    w = bpy.data.worlds.new("w")
    s.world = w
    w.use_nodes = True
    bg = w.node_tree.nodes.get("Background") or w.node_tree.nodes.new("ShaderNodeBackground")
    bg.inputs[0].default_value = srgb("#cfdcf2")
    bg.inputs[1].default_value = 0.55
    return s


MATS = {}


def mat(name, color, rough=0.55, metal=0.0, trans=0.0, emit=0.0, coat=0.0, alpha=1.0):
    key = (name, color, rough, metal, trans, emit)
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    p = m.node_tree.nodes.get("Principled BSDF")
    p.inputs["Base Color"].default_value = srgb(color)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    p.inputs["Transmission Weight"].default_value = trans
    p.inputs["Coat Weight"].default_value = coat
    p.inputs["Alpha"].default_value = alpha
    if emit:
        p.inputs["Emission Color"].default_value = srgb(color)
        p.inputs["Emission Strength"].default_value = emit
    MATS[key] = m
    return m


def wood(name, a="#c98f55", b="#a86f3c", scale=1.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    p = nt.nodes.get("Principled BSDF")
    p.inputs["Roughness"].default_value = 0.42
    p.inputs["Coat Weight"].default_value = 0.12
    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (0.35 * scale, 5.0 * scale, 1.0 * scale)
    ns = nt.nodes.new("ShaderNodeTexNoise")
    ns.inputs["Scale"].default_value = 2.2
    ns.inputs["Detail"].default_value = 6
    ns.inputs["Distortion"].default_value = 0.6
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = 0.32
    ramp.color_ramp.elements[1].position = 0.68
    ramp.color_ramp.elements[0].color = srgb(b)
    ramp.color_ramp.elements[1].color = srgb(a)
    nt.links.new(tc.outputs["Object"], mp.inputs[0])
    nt.links.new(mp.outputs[0], ns.inputs["Vector"])
    nt.links.new(ns.outputs[0], ramp.inputs[0])
    nt.links.new(ramp.outputs[0], p.inputs["Base Color"])
    return m


def obj(name, mesh, material):
    o = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(o)
    if material:
        mesh.materials.append(material)
    return o


def smooth(o, angle=35):
    for poly in o.data.polygons:
        poly.use_smooth = True
    bpy.context.view_layer.objects.active = o
    o.select_set(True)
    try:
        bpy.ops.object.shade_smooth_by_angle(angle=math.radians(angle))
    except Exception:
        pass
    o.select_set(False)
    return o


def lathe(name, profile, material, steps=72, at=(0, 0, 0)):
    """(반지름, 높이) 점들을 세로축으로 돌린다."""
    bm = bmesh.new()
    rings = []
    for r, z in profile:
        if r < 1e-5:
            rings.append([bm.verts.new((0, 0, z))])
        else:
            rings.append([bm.verts.new((r * math.cos(a), r * math.sin(a), z)) for a in (2 * math.pi * i / steps for i in range(steps))])
    for lo, hi in zip(rings, rings[1:]):
        for i in range(steps):
            j = (i + 1) % steps
            a, b = lo[i % len(lo)], lo[j % len(lo)]
            c, d = hi[j % len(hi)], hi[i % len(hi)]
            vs = []
            for v in (a, b, c, d):
                if v not in vs:
                    vs.append(v)
            if len(vs) > 2:
                bm.faces.new(vs)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = obj(name, me, material)
    o.location = at
    return smooth(o)


def box(name, size, at, material, bevel=0.02, rot=(0, 0, 0), segments=3):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=min(bevel, min(size) * 0.49), segments=segments, affect="EDGES", profile=0.5)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = obj(name, me, material)
    o.location = at
    o.rotation_euler = rot
    return smooth(o)


def ball(name, r, at, material, scale=(1, 1, 1)):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=48, v_segments=24, radius=r)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    o = obj(name, me, material)
    o.location = at
    o.scale = scale
    for p in me.polygons:
        p.use_smooth = True
    return o


def tube(name, points, r, material, cyclic=False, taper=None):
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"
    cu.bevel_depth = r
    cu.bevel_resolution = 6
    cu.use_fill_caps = True
    sp = cu.splines.new("POLY")
    sp.points.add(len(points) - 1)
    for i, p in enumerate(points):
        sp.points[i].co = (*p, 1)
        sp.points[i].radius = taper(i / (len(points) - 1)) if taper else 1
    sp.use_cyclic_u = cyclic
    sp.use_smooth = True
    o = bpy.data.objects.new(name, cu)
    bpy.context.scene.collection.objects.link(o)
    cu.materials.append(material)
    return o


def ring(name, r, thick, at, material, rot=(math.pi / 2, 0, 0), arc=(0, 2 * math.pi)):
    full = abs(arc[1] - arc[0] - 2 * math.pi) < 1e-6
    n = 48
    pts = [(r * math.cos(arc[0] + (arc[1] - arc[0]) * i / n), r * math.sin(arc[0] + (arc[1] - arc[0]) * i / n), 0) for i in range(n if full else n + 1)]
    o = tube(name, pts, thick, material, cyclic=full)
    o.location = at
    o.rotation_euler = rot
    return o


def flat_shape(points, z=0.0):
    """평면 도형(x, y) → 메시. 글자처럼 둥근 면에 붙일 때 쓴다."""
    bm = bmesh.new()
    bm.faces.new([bm.verts.new((x, y, z)) for x, y in points])
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bmesh.ops.subdivide_edges(bm, edges=bm.edges, cuts=3, use_grid_fill=True)
    me = bpy.data.meshes.new("shape")
    bm.to_mesh(me)
    bm.free()
    return me


def text_mesh(body, size):
    cu = bpy.data.curves.new("t", "FONT")
    cu.body = body
    cu.size = size
    cu.align_x = "CENTER"
    cu.align_y = "CENTER"
    if FONT.exists():
        cu.font = bpy.data.fonts.load(str(FONT), check_existing=True)
    cu.resolution_u = 6
    o = bpy.data.objects.new("t", cu)
    bpy.context.scene.collection.objects.link(o)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(o.evaluated_get(dg))
    bpy.data.objects.remove(o)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.subdivide_edges(bm, edges=[e for e in bm.edges if e.calc_length() > size * 0.12], cuts=2)
    bm.to_mesh(me)
    bm.free()
    return me


def wrap(name, mesh, material, radius, z, turn=0.0, lift=0.004):
    """평면 메시를 반지름 radius인 원기둥 앞면(-Y)에 감는다."""
    for v in mesh.vertices:
        a = v.co.x / radius + turn
        r = radius + lift + v.co.z
        v.co = Vector((r * math.sin(a), -r * math.cos(a), z + v.co.y))
    mesh.materials.clear()
    return obj(name, mesh, material)


def circle(r, n=40, cx=0.0, cy=0.0, sx=1.0, sy=1.0):
    return [(cx + sx * r * math.cos(2 * math.pi * i / n), cy + sy * r * math.sin(2 * math.pi * i / n)) for i in range(n)]


# ---------- 빛과 카메라 ----------
def area(at, size, power, color="#ffffff", to=(0, 0, 0.6)):
    l = bpy.data.lights.new("a", "AREA")
    l.size = size
    l.energy = power
    l.color = srgb(color)[:3]
    o = bpy.data.objects.new("a", l)
    bpy.context.scene.collection.objects.link(o)
    o.location = at
    o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    return o


def studio():
    area((-2.6, -3.0, 4.2), 2.2, 150, "#fff1da")
    area((3.4, -2.2, 2.4), 2.6, 62, "#dfe9ff")
    area((0.4, 3.0, 3.2), 1.6, 70, "#ffffff")


def shoot(path, w, h, elev=ELEV):
    s = bpy.context.scene
    cam = bpy.data.cameras.new("c")
    cam.type = "ORTHO"
    cam.ortho_scale = max(w, h) / PPU
    o = bpy.data.objects.new("c", cam)
    s.collection.objects.link(o)
    s.camera = o
    # 바닥의 원점이 그림 아래에서 BASE 픽셀 위에 오도록 맞춘다
    up = (h / 2 - BASE) / PPU
    d = Vector((0, -math.cos(elev), math.sin(elev)))
    u = Vector((0, math.sin(elev), math.cos(elev)))
    target = u * up
    o.location = target + d * 12
    o.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    s.render.resolution_x = w
    s.render.resolution_y = h
    s.render.resolution_percentage = 100
    save(path)


def save(path):
    path.parent.mkdir(parents=True, exist_ok=True)
    bpy.context.scene.render.filepath = str(path)
    bpy.ops.render.render(write_still=True)
    print("saved", path)


# ---------- 물건 ----------
def can(r, h, body, band, name, ink, at=(0, 0, 0), emblem=None, turn=0.0):
    paint = mat("paint", body, 0.32, 0.25, coat=0.4)
    metal = mat("metal", "#c9ced6", 0.28, 1.0)
    ax, ay, az = at
    lathe("body", [(r * 0.80, 0.0), (r * 0.86, 0.02), (r * 0.985, 0.09), (r, 0.12), (r, h - 0.15), (r * 0.97, h - 0.11), (r * 0.87, h - 0.035)], paint, at=at)
    lathe("rim", [(r * 0.87, h - 0.037), (r * 0.885, h - 0.022), (r * 0.885, h - 0.004), (r * 0.865, h), (r * 0.845, h - 0.004), (r * 0.83, h - 0.03), (r * 0.80, h - 0.035), (0, h - 0.035)], metal, at=at)
    lathe("foot", [(r * 0.62, 0.012), (r * 0.70, 0.0), (r * 0.80, 0.0), (r * 0.82, 0.006)], metal, at=at)
    tab = box("tab", (r * 0.36, r * 0.6, 0.012), (ax, ay - r * 0.05, az + h - 0.022), metal, 0.03)
    tab.scale = (1, 1, 1)
    bh = min(0.52, h * 0.42)
    zc = h * 0.5 - 0.01
    lathe("band", [(r + 0.0025, zc - bh / 2), (r + 0.0035, zc - bh / 2 + 0.004), (r + 0.0035, zc + bh / 2 - 0.004), (r + 0.0025, zc + bh / 2)], mat("band", band, 0.4, 0.05, coat=0.3), at=at)
    inkm = mat("ink", ink, 0.5)
    size = min(0.34, (r * 2.0) / max(2, len(name)) * 0.92)
    t = wrap("name", text_mesh(name, size), inkm, r, zc + (0.0 if emblem is None else -bh * 0.2), turn)
    t.location = at
    if emblem:
        for pts, color, dz in emblem:
            e = wrap("em", flat_shape(pts), mat("em", color, 0.5), r, zc + bh * 0.2 + dz, turn, lift=0.005)
            e.location = at
    for z in (0.17, h - 0.2):
        lathe("line", [(r + 0.001, z), (r + 0.002, z + 0.002), (r + 0.002, z + 0.018), (r + 0.001, z + 0.02)], mat("line", band, 0.4), at=at)


def leaf_shape(w, h, cx=0.0, cy=0.0, lean=0.0):
    pts = []
    for i in range(24):
        a = 2 * math.pi * i / 24
        y = math.sin(a) * h / 2
        x = math.cos(a) * w / 2 * (1 - (y / (h / 2)) ** 2 * 0.35)
        pts.append((cx + x * math.cos(lean) - y * math.sin(lean), cy + x * math.sin(lean) + y * math.cos(lean)))
    return pts


CANS = {
    "can_redbean": dict(r=0.43, h=1.14, body="#a8323a", band="#fbf1df", name="단팥죽", ink="#6d1c22", emblem=[(circle(0.05, sx=1.3, cx=-0.10), "#7a2229", 0), (circle(0.05, sx=1.3, cx=0.02), "#8f2a31", 0.03), (circle(0.05, sx=1.3, cx=0.13), "#7a2229", 0)]),
    "can_greentea": dict(r=0.36, h=1.46, body="#4f8f5b", band="#f3f6e6", name="녹차", ink="#2d5a38", emblem=[(leaf_shape(0.09, 0.2, -0.05, 0.0, 0.6), "#5da368", 0), (leaf_shape(0.09, 0.2, 0.06, 0.02, -0.5), "#3f7d4a", 0)]),
    "can_coffee": dict(r=0.35, h=0.88, body="#7a5238", band="#f6e7cf", name="커피", ink="#553521", emblem=None),
    "can_peach": dict(r=0.43, h=1.14, body="#f0a6a0", band="#fff6ef", name="복숭아", ink="#c25b5b", emblem=[(circle(0.085, cx=0.0), "#f3a08f", 0), (leaf_shape(0.05, 0.13, 0.06, 0.09, -1.0), "#7fb06a", 0)]),
    "can_lemon": dict(r=0.36, h=1.30, body="#f1c844", band="#fffbe8", name="레몬", ink="#a47a10", emblem=[(circle(0.09), "#f3d04e", 0), (circle(0.065), "#fff3b8", 0.0005), (circle(0.015), "#f3d04e", 0.001)]),
    "can_corn": dict(r=0.43, h=0.98, body="#e58c3a", band="#fff4d9", name="옥수수", ink="#a35a14", emblem=None),
}


def plant_professor(at=(0, 0, 0), glasses=True):
    ax, ay, az = at
    clay = mat("clay", "#c9714b", 0.7)
    lathe("pot", [(0.0, 0.0), (0.25, 0.0), (0.28, 0.02), (0.36, 0.44), (0.40, 0.45), (0.41, 0.58), (0.38, 0.59), (0.35, 0.55), (0, 0.53)], clay, at=at)
    lathe("soil", [(0, 0.545), (0.36, 0.545)], mat("soil", "#4d3527", 0.9), at=at)
    rnd = random.Random(7)
    for i in range(11):
        a = 2 * math.pi * i / 11 + rnd.uniform(-0.15, 0.15)
        far = ((i * 5) % 11) / 10
        out = 0.10 + 0.52 * far
        high = 1.12 - out * 0.75 + rnd.uniform(-0.05, 0.06)
        green = mat("leaf%d" % i, ["#5f9d57", "#74b066", "#4e8a4b"][i % 3], 0.45, coat=0.2)
        n = 10
        bm = bmesh.new()
        rows = []
        for k in range(n + 1):
            t = k / n
            x = out * (t ** 1.6)
            z = 0.54 + high * (1 - (1 - t) ** 1.7) - (0.05 + 0.30 * far) * t ** 3
            w = 0.085 * math.sin(math.pi * min(1, 0.18 + t * 0.82)) + 0.004
            c, s = math.cos(a), math.sin(a)
            rows.append([bm.verts.new((x * c - q * w * s, x * s + q * w * c, z + (0.035 * abs(q)))) for q in (-1, -0.5, 0, 0.5, 1)])
        for p, q in zip(rows, rows[1:]):
            for j in range(4):
                bm.faces.new((p[j], p[j + 1], q[j + 1], q[j]))
        me = bpy.data.meshes.new("leaf")
        bm.to_mesh(me)
        bm.free()
        o = obj("leaf", me, green)
        o.location = at
        sol = o.modifiers.new("s", "SOLIDIFY")
        sol.thickness = 0.012
        for p in me.polygons:
            p.use_smooth = True
    if glasses:
        rim = mat("rim", "#2b2f3a", 0.35, 0.3)
        for sx in (-1, 1):
            ring("g", 0.098, 0.013, (ax + sx * 0.122, ay - 0.375, az + 0.33), rim, rot=(math.radians(96), 0, sx * 0.24))
        tube("br", [(ax - 0.03, ay - 0.392, az + 0.345), (ax, ay - 0.402, az + 0.358), (ax + 0.03, ay - 0.392, az + 0.345)], 0.011, rim)
        # 넥타이
        tie = mat("tie", "#2f5fa8", 0.5)
        for sx in (-1, 1):
            b = box("bow", (0.13, 0.045, 0.09), (ax + sx * 0.068, ay - 0.325, az + 0.135), tie, 0.02, rot=(0.1, sx * 0.25, sx * 0.2))
            b.scale = (1, 1, 1)
        ball("knot", 0.035, (ax, ay - 0.335, az + 0.135), mat("knot", "#254b86", 0.5))


def mug(color, inner="#f7f4ee", stripe=None, at=(0, 0, 0)):
    m = mat("mug", color, 0.3, coat=0.5)
    lathe("mug", [(0, 0), (0.26, 0), (0.30, 0.03), (0.315, 0.1), (0.315, 0.62), (0.305, 0.635), (0.285, 0.625), (0.28, 0.12), (0.2, 0.07), (0, 0.07)], m, at=at)
    ring("h", 0.17, 0.042, (at[0] + 0.33, at[1], at[2] + 0.34), m, rot=(math.pi / 2, 0, 0))
    lathe("tea", [(0, 0.54), (0.283, 0.54)], mat("tea", "#8a5a34", 0.2), at=at)
    if stripe:
        lathe("st", [(0.3165, 0.20), (0.3175, 0.21), (0.3175, 0.27), (0.3165, 0.28)], mat("st", stripe, 0.4), at=at)


def books(colors, at=(0, 0, 0)):
    z = at[2]
    page = mat("page", "#f4ecd8", 0.8)
    for i, (c, w, d, h, rz) in enumerate(colors):
        cover = mat("c%d" % i, c, 0.5, coat=0.1)
        rot = (0, 0, rz)
        box("bk", (w, d, 0.02), (at[0], at[1], z + 0.01), cover, 0.006, rot)
        box("bk", (w, d, 0.02), (at[0], at[1], z + h - 0.01), cover, 0.006, rot)
        back = Matrix.Rotation(rz, 4, "Z") @ Vector((0, -d / 2 + 0.012, 0))
        box("sp", (w, 0.026, h), (at[0] + back.x, at[1] + back.y, z + h / 2), cover, 0.01, rot)
        box("pg", (w - 0.05, d - 0.06, h - 0.04), (at[0], at[1] + 0.01, z + h / 2), page, 0.004, rot)
        for k in (-0.32, 0.32):
            p = Matrix.Rotation(rz, 4, "Z") @ Vector((k * w, -d / 2 - 0.002, 0))
            box("ln", (0.03, 0.004, h * 0.8), (at[0] + p.x, at[1] + p.y, z + h / 2), mat("ln", "#f2d58b", 0.4, 0.4), 0, rot)
        z += h


def pencil_cup(at=(0, 0, 0)):
    lathe("cup", [(0, 0), (0.24, 0), (0.25, 0.02), (0.25, 0.6), (0.225, 0.6), (0.225, 0.05), (0, 0.05)], mat("cup", "#e9edf4", 0.4, coat=0.3), at=at)
    lathe("cl", [(0.251, 0.12), (0.2525, 0.13), (0.2525, 0.21), (0.251, 0.22)], mat("cl", "#1667d9", 0.4), at=at)
    for i, (dx, dy, lean, c, L) in enumerate([(-0.12, 0.05, -0.22, "#f0b93b", 1.02), (0.02, 0.08, 0.04, "#4c86d8", 1.12), (0.12, 0.0, 0.2, "#df6b5b", 0.98), (-0.02, -0.06, -0.06, "#6fae74", 0.9)]):
        p0 = Vector((at[0] + dx, at[1] + dy, at[2] + 0.08))
        d = Vector((math.sin(lean), 0.05, math.cos(lean))).normalized()
        tube("pn", [p0, p0 + d * (L - 0.13)], 0.036, mat("pn%d" % i, c, 0.4, coat=0.3))
        tube("pw", [p0 + d * (L - 0.13), p0 + d * (L - 0.05), p0 + d * (L - 0.02)], 0.036, mat("pw", "#ecd3a4", 0.7), taper=lambda t: 1 - t * 0.7)
        tube("pt", [p0 + d * (L - 0.025), p0 + d * L], 0.012, mat("pt", "#3b3b45", 0.5), taper=lambda t: 1 - t * 0.8)


def clock(at=(0, 0, 0)):
    ax, ay, az = at
    shell = mat("sh", "#6fb3b8", 0.35, coat=0.4)
    c = (ax, ay, az + 0.52)
    o = lathe("cb", [(0, -0.12), (0.40, -0.12), (0.43, -0.08), (0.43, 0.1), (0.40, 0.13), (0.365, 0.13), (0.36, 0.1), (0, 0.1)], shell)
    o.location = c
    o.rotation_euler = (math.pi / 2, 0, 0)
    f = lathe("face", [(0, 0.105), (0.36, 0.105)], mat("fc", "#fdfbf4", 0.5))
    f.location = c
    f.rotation_euler = (math.pi / 2, 0, 0)
    dark = mat("dk", "#2b3242", 0.4)
    for i in range(12):
        a = i * math.pi / 6
        L = 0.055 if i % 3 == 0 else 0.03
        box("tk", (0.018, 0.006, L), (c[0] + 0.30 * math.sin(a), c[1] - 0.109, c[2] + 0.30 * math.cos(a)), dark, 0, (0, a, 0))
    for a, L, w in ((math.radians(305), 0.17, 0.03), (math.radians(60), 0.25, 0.022)):
        box("hd", (w, 0.008, L), (c[0] + L / 2 * math.sin(a), c[1] - 0.115, c[2] + L / 2 * math.cos(a)), dark, 0.004, (0, a, 0))
    ball("pin", 0.024, (c[0], c[1] - 0.118, c[2]), mat("pin", "#e0526b", 0.4))
    for sx in (-1, 1):
        tube("leg", [(ax + sx * 0.23, ay, az + 0.2), (ax + sx * 0.31, ay, az + 0.03)], 0.04, dark)
        ball("bell", 0.13, (ax + sx * 0.23, ay, az + 0.93), mat("bell", "#d8c37a", 0.25, 0.9), (1, 1, 0.75))
    tube("bh", [(ax - 0.1, ay, az + 1.03), (ax, ay, az + 1.1), (ax + 0.1, ay, az + 1.03)], 0.018, dark)


def candy_jar(at=(0, 0, 0)):
    ax, ay, az = at
    rnd = random.Random(3)
    for i in range(26):
        a, r = rnd.uniform(0, 6.28), 0.22 * math.sqrt(rnd.random())
        z = az + 0.09 + (i // 6) * 0.105 + rnd.uniform(0, 0.02)
        c = ["#e8485f", "#f2718a", "#fbd3da"][i % 3]
        ball("cd", 0.068, (ax + r * math.cos(a), ay + r * math.sin(a), z), mat("cd", c, 0.25, coat=0.6), (1.15, 1, 0.9))
    glass = mat("gl", "#f4fbff", 0.03, trans=1.0)
    glass.node_tree.nodes["Principled BSDF"].inputs["IOR"].default_value = 1.12
    lathe("jar", [(0, 0), (0.30, 0), (0.33, 0.04), (0.33, 0.6), (0.28, 0.7), (0.28, 0.76), (0.265, 0.76), (0.265, 0.7), (0.315, 0.59), (0.315, 0.05), (0, 0.03)], glass, at=at)
    lathe("lid", [(0, 0.86), (0.27, 0.86), (0.30, 0.84), (0.30, 0.75), (0.28, 0.74), (0, 0.74)], mat("lid", "#e9b9a0", 0.6), at=at)
    ball("kn", 0.06, (ax, ay, az + 0.9), mat("kn", "#d99c7f", 0.5))


def folded_note(at=(0, 0, 0), clip="#f2c230"):
    paper = mat("pp", "#fff7dd", 0.75)
    ax, ay, az = at
    for sy, tilt in ((-1, 0.42), (1, -0.42)):
        box("fold", (0.62, 0.012, 0.52), (ax, ay + sy * 0.105, az + 0.24), paper, 0.004, (tilt * -sy * sy if sy < 0 else -tilt * -1, 0, 0))
    ink = mat("ln", "#7d8aa5", 0.7)
    for k in range(3):
        z = 0.34 - k * 0.09
        y = -0.105 - math.tan(0.42) * (0.24 - z) - 0.012
        box("w", (0.36 - k * 0.07, 0.004, 0.018), (ax - 0.05 - k * 0.03, ay + y, az + z), ink, 0, (-0.42, 0, 0))
    box("clip", (0.13, 0.09, 0.11), (ax + 0.2, ay - 0.0, az + 0.46), mat("clip", clip, 0.35, coat=0.4), 0.02)


def headphones(at=(0, 0, 0)):
    ax, ay, az = at
    c = mat("hp", "#e7e2f1", 0.4, coat=0.3)
    ring("hb", 0.40, 0.05, (ax, ay, az + 0.52), c, arc=(0.0, math.pi))
    for sx in (-1, 1):
        for w, r, m in ((0.10, 0.20, c), (0.09, 0.215, mat("pad", "#5a5470", 0.8))):
            off = 0.02 if m is c else -0.07
            o = lathe("ear", [(0, -w / 2), (r * 0.92, -w / 2), (r, -w / 4), (r, w / 4), (r * 0.92, w / 2), (0, w / 2)], m)
            o.location = (ax + sx * (0.40 + off), ay, az + 0.36)
            o.rotation_euler = (0, math.pi / 2, 0)
            o.scale = (1.25, 1, 1)
        box("st", (0.05, 0.06, 0.2), (ax + sx * 0.40, ay, az + 0.52), mat("mt", "#aab0bd", 0.3, 0.9), 0.02)


def calculator(at=(0, 0, 0)):
    lean = math.radians(-22)
    ax, ay, az = at
    rot = Matrix.Rotation(lean, 4, "X")
    def put(x, z, y=-0.04):
        v = rot @ Vector((x, y, z))
        return (ax + v.x, ay + v.y + 0.12, az + v.z + 0.015)
    box("cb", (0.62, 0.075, 0.86), put(0, 0.43, 0), mat("cb", "#f3f1ec", 0.45, coat=0.2), 0.035, (lean, 0, 0))
    box("sc", (0.50, 0.01, 0.17), put(0, 0.71), mat("sc", "#a9c2a4", 0.3), 0.01, (lean, 0, 0))
    for r in range(4):
        for c in range(4):
            col = "#e58c3a" if c == 3 else ("#8d95a6" if r == 0 else "#ffffff")
            box("k", (0.095, 0.03, 0.082), put(-0.185 + c * 0.123, 0.535 - r * 0.125), mat("k", col, 0.5), 0.015, (lean, 0, 0))


def snow_globe(at=(0, 0, 0)):
    ax, ay, az = at
    lathe("ba", [(0, 0), (0.34, 0), (0.36, 0.03), (0.31, 0.2), (0.27, 0.22), (0, 0.22)], mat("ba", "#a8574b", 0.4, coat=0.3), at=at)
    ball("snow", 0.25, (ax, ay, az + 0.33), mat("sn", "#ffffff", 0.8), (1, 1, 0.42))
    for k, (r, z) in enumerate(((0.16, 0.42), (0.125, 0.54), (0.085, 0.65))):
        lathe("tr", [(0, z + 0.17), (r, z), (0, z)], mat("tr", "#3f7f5a", 0.6), at=at)
    rnd = random.Random(5)
    for i in range(22):
        v = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-0.4, 1))).normalized() * rnd.uniform(0.18, 0.31)
        ball("fl", 0.012, (ax + v.x, ay + v.y, az + 0.52 + v.z), mat("fl", "#ffffff", 0.7, emit=0.3))
    g = mat("gl", "#f6fbff", 0.02, trans=1.0)
    g.node_tree.nodes["Principled BSDF"].inputs["IOR"].default_value = 1.08
    ball("dome", 0.37, (ax, ay, az + 0.54), g)


def camera(at=(0, 0, 0)):
    ax, ay, az = at
    box("bd", (0.86, 0.30, 0.52), (ax, ay, az + 0.27), mat("bd", "#3a3f4c", 0.55), 0.05)
    box("tp", (0.86, 0.29, 0.13), (ax, ay, az + 0.47), mat("tp", "#cfd4dc", 0.3, 0.7), 0.04)
    box("vf", (0.24, 0.24, 0.12), (ax, ay, az + 0.56), mat("vf", "#cfd4dc", 0.3, 0.7), 0.03)
    for r, y, m in ((0.23, -0.20, mat("l1", "#22252e", 0.4)), (0.19, -0.27, mat("l2", "#cfd4dc", 0.3, 0.8)), (0.155, -0.285, mat("l3", "#1b2440", 0.08, 0.2, coat=1.0))):
        o = lathe("ln", [(0, 0), (r, 0), (r, 0.1), (r * 0.94, 0.11), (0, 0.11)], m)
        o.location = (ax, ay + y + 0.1, az + 0.27)
        o.rotation_euler = (math.pi / 2, 0, 0)
    ball("gli", 0.03, (ax - 0.06, ay - 0.30, az + 0.33), mat("gli", "#ffffff", 0.3, emit=0.8))
    lathe("bt", [(0, 0.05), (0.055, 0.05), (0.06, 0.04), (0.06, 0)], mat("bt", "#e0526b", 0.4), at=(ax + 0.29, ay, az + 0.535))


def cat(color, ear, at=(0, 0, 0)):
    ax, ay, az = at
    m = mat("cat", color, 0.45, coat=0.4)
    lathe("cb", [(0, 0), (0.30, 0), (0.345, 0.05), (0.35, 0.2), (0.30, 0.42), (0.2, 0.55), (0, 0.6)], m, at=at)
    ball("hd", 0.27, (ax, ay - 0.05, az + 0.66), m, (1.12, 0.95, 0.88))
    for sx in (-1, 1):
        o = lathe("er", [(0, 0.22), (0.025, 0.2), (0.075, 0.1), (0.115, 0)], m, steps=40)
        o.location = (ax + sx * 0.17, ay - 0.04, az + 0.81)
        o.rotation_euler = (0, sx * 0.28, 0)
        o.scale = (1, 0.6, 1)
        o2 = lathe("ei", [(0, 0.15), (0.045, 0.07), (0.07, 0)], mat("ei", ear, 0.6), steps=40)
        o2.location = (ax + sx * 0.17, ay - 0.095, az + 0.835)
        o2.rotation_euler = (0.1, sx * 0.28, 0)
        o2.scale = (1, 0.35, 1)
        tube("ey", [(ax + sx * 0.12 - 0.04, ay - 0.285, az + 0.675), (ax + sx * 0.12, ay - 0.292, az + 0.652), (ax + sx * 0.12 + 0.04, ay - 0.285, az + 0.675)], 0.011, mat("ey", "#2b2f3a" if color != "#3b3f4d" else "#f4e6b0", 0.4))
        ball("pw", 0.09, (ax + sx * 0.12, ay - 0.27, az + 0.07), m, (1, 1, 0.75))
    ball("no", 0.022, (ax, ay - 0.31, az + 0.615), mat("no", "#e88d95", 0.4), (1.3, 1, 0.8))
    ball("cl", 0.045, (ax, ay - 0.26, az + 0.47), mat("bell", "#e8bf4a", 0.25, 0.8))
    ring("co", 0.215, 0.022, (ax, ay - 0.03, az + 0.49), mat("co", "#cf4a55", 0.5), rot=(0.25, 0, 0))


def cactus(at=(0, 0, 0), flower=True):
    ax, ay, az = at
    lathe("pot", [(0, 0), (0.2, 0), (0.22, 0.02), (0.27, 0.32), (0.29, 0.33), (0.29, 0.4), (0.26, 0.4), (0.24, 0.37), (0, 0.36)], mat("wp", "#eef1f5", 0.45, coat=0.3), at=at)
    g = mat("cg", "#5e9c68", 0.55)
    ball("c1", 0.2, (ax, ay, az + 0.58), g, (0.95, 0.95, 1.35))
    ball("c2", 0.1, (ax + 0.2, ay, az + 0.6), g, (1, 1, 1.3))
    white = mat("sp", "#f3f6dd", 0.6)
    for i in range(7):
        for k in range(5):
            a = -math.pi / 2 + (i - 3) * 0.42
            z = -0.7 + k * 0.35
            rr = math.sqrt(max(0, 1 - z * z))
            ball("s", 0.011, (ax + 0.193 * rr * math.cos(a), ay + 0.193 * rr * math.sin(a), az + 0.58 + z * 0.268), white)
    if flower:
        for i in range(6):
            a = i * math.pi / 3
            ball("pt", 0.055, (ax + 0.055 * math.cos(a), ay + 0.055 * math.sin(a), az + 0.865), mat("pt", "#f08ba0", 0.5), (1, 1, 0.6))
        ball("ct", 0.035, (ax, ay, az + 0.885), mat("ct", "#f6d257", 0.5))


def tumbler(color, at=(0, 0, 0)):
    lathe("tb", [(0, 0), (0.21, 0), (0.225, 0.02), (0.27, 0.86), (0.27, 0.88), (0, 0.88)], mat("tb", color, 0.35, 0.3, coat=0.3), at=at)
    lathe("tl", [(0.28, 0.87), (0.285, 0.89), (0.27, 0.98), (0.2, 1.0), (0, 1.0)], mat("tl", "#2c3342", 0.4), at=at)
    lathe("tm", [(0.226, 0.03), (0.232, 0.03), (0.236, 0.1), (0.2305, 0.1)], mat("tm", "#c9ced6", 0.3, 1.0), at=at)


SILL = {
    "professor": lambda: plant_professor(),
    "mug_blue": lambda: mug("#4f82c4", stripe="#f3f6fb"),
    "mug_coral": lambda: mug("#e27f6b", stripe="#fdf1e4"),
    "books_a": lambda: books([("#2f5f58", 0.98, 0.62, 0.17, 0.05), ("#d9a441", 0.86, 0.58, 0.13, -0.09), ("#b9505a", 0.78, 0.54, 0.15, 0.12)]),
    "books_b": lambda: books([("#3b5b94", 0.98, 0.62, 0.17, 0.05), ("#e6dcc6", 0.86, 0.58, 0.13, -0.09), ("#6f9f6b", 0.78, 0.54, 0.15, 0.12)]),
    "pencils": lambda: pencil_cup(),
    "clock": lambda: clock(),
    "candy": lambda: candy_jar(),
    "can_red": lambda: can(**{**CANS["can_redbean"], "r": 0.33, "h": 0.92}),
    "can_green": lambda: can(**{**CANS["can_greentea"], "r": 0.33, "h": 0.92}),
    "note": lambda: folded_note(),
    "headphones": lambda: headphones(),
    "calculator": lambda: calculator(),
    "globe": lambda: snow_globe(),
    "camera": lambda: camera(),
    "cat_white": lambda: cat("#f7f2ea", "#f0b7b2"),
    "cat_black": lambda: cat("#3b3f4d", "#8c6f7b"),
    "cactus_flower": lambda: cactus(flower=True),
    "cactus_plain": lambda: cactus(flower=False),
    "tumbler_mint": lambda: tumbler("#8fcdbb"),
    "tumbler_navy": lambda: tumbler("#38507e"),
}


# ---------- 배경 ----------
def persp(at, to, lens, w, h, dof=None):
    s = bpy.context.scene
    cam = bpy.data.cameras.new("c")
    cam.lens = lens
    o = bpy.data.objects.new("c", cam)
    s.collection.objects.link(o)
    o.location = at
    o.rotation_euler = (Vector(to) - Vector(at)).to_track_quat("-Z", "Y").to_euler()
    if dof:
        cam.dof.use_dof = True
        cam.dof.focus_distance = dof[0]
        cam.dof.aperture_fstop = dof[1]
    s.camera = o
    s.render.resolution_x = w
    s.render.resolution_y = h


def sun(power, rot, color="#fff0d2", angle=2.0):
    l = bpy.data.lights.new("s", "SUN")
    l.energy = power
    l.angle = math.radians(angle)
    l.color = srgb(color)[:3]
    o = bpy.data.objects.new("s", l)
    bpy.context.scene.collection.objects.link(o)
    o.rotation_euler = rot
    return o


def bg_sill():
    """창가. 유리 자리는 비워 두고(알파) 하늘은 게임이 그린다. 게임 화면 1200x720이 정면으로 들어온다."""
    s = bpy.context.scene
    ppu = 100
    wall = mat("wall", "#efe6d8", 0.85)
    frame = mat("frame", "#fbf8f1", 0.5, coat=0.15)
    # 창: x -4.9..4.9, z 2.05..6.4 (바닥 z=0이 화면 아래)
    box("wl", (1.6, 0.3, 9), (-5.7, 0.25, 3.6), wall, 0)
    box("wr", (1.6, 0.3, 9), (5.7, 0.25, 3.6), wall, 0)
    box("wt", (9.8, 0.3, 1.8), (0, 0.25, 7.35), wall, 0)
    box("wb", (9.8, 0.3, 2.4), (0, 0.25, 0.35), wall, 0)
    for x in (-4.85, 0, 4.85):
        box("fv", (0.2 if x else 0.16, 0.26, 4.72), (x, 0.11, 4.08), frame, 0.03)
    for z in (1.75, 6.4):
        box("fh", (9.9, 0.24, 0.2), (0, 0.12, z), frame, 0.03)
    box("fm", (9.7, 0.18, 0.1), (0, 0.13, 4.75), frame, 0.02)
    sill = wood("sill", "#dcb07b", "#c08d55", 0.7)
    box("sill", (13.2, 1.9, 0.22), (0, -0.8, 1.5), sill, 0.05)
    box("lip", (13.2, 0.12, 0.34), (0, -1.74, 1.42), sill, 0.05)
    # 벽 아래 판자
    for i in range(11):
        box("pn", (1.24, 0.06, 2.4), (-6.25 + i * 1.25, 0.05, 0.1), mat("pn", "#e4d8c5", 0.7), 0.03)
    # 커튼 봉
    tube("rod", [(-6, -0.35, 6.95), (6, -0.35, 6.95)], 0.06, mat("rod", "#a77b4f", 0.4))
    sun(2.6, (math.radians(-52), math.radians(8), math.radians(18)))
    area((-3, -7, 6), 6, 620, "#ffeeda", (0, 0, 2.5))
    area((5, -6, 3), 5, 130, "#dde8ff", (0, 0, 2.5))
    cam = bpy.data.cameras.new("c")
    cam.type = "ORTHO"
    cam.ortho_scale = 12.0
    o = bpy.data.objects.new("c", cam)
    s.collection.objects.link(o)
    s.camera = o
    e = ELEV
    d = Vector((0, -math.cos(e), math.sin(e)))
    o.location = Vector((0, 0, 3.6)) + d * 14
    o.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
    s.render.resolution_x, s.render.resolution_y = 1600, 960
    save(GAMES / "sill" / "art" / "bg_sill.png")


def curtain():
    s = bpy.context.scene
    bm = bmesh.new()
    nx, nz = 160, 40
    grid = []
    for i in range(nx + 1):
        col = []
        for k in range(nz + 1):
            x = -1.6 + 3.2 * i / nx
            z = 6.2 * k / nz
            sway = 0.16 + 0.05 * (1 - k / nz)
            y = sway * math.sin(i / nx * math.pi * 2 * 7 + 0.5 * math.sin(k / nz * 2.2))
            col.append(bm.verts.new((x + 0.03 * math.sin(k / nz * 5 + i * 0.05), y, z)))
        grid.append(col)
    for i in range(nx):
        for k in range(nz):
            bm.faces.new((grid[i][k], grid[i + 1][k], grid[i + 1][k + 1], grid[i][k + 1]))
    me = bpy.data.meshes.new("cur")
    bm.to_mesh(me)
    bm.free()
    m = mat("cloth", "#7fa6cf", 0.85)
    o = obj("cur", me, m)
    for p in me.polygons:
        p.use_smooth = True
    area((-4, -5, 6), 3, 420, "#fff1da", (0, 0, 3))
    area((5, -4, 3), 4, 120, "#dfe9ff", (0, 0, 3))
    cam = bpy.data.cameras.new("c")
    cam.type = "ORTHO"
    cam.ortho_scale = 6.2
    c = bpy.data.objects.new("c", cam)
    s.collection.objects.link(c)
    s.camera = c
    c.location = (0, -10, 3.1)
    c.rotation_euler = (math.pi / 2, 0, 0)
    s.render.resolution_x, s.render.resolution_y = 512, 992
    save(GAMES / "sill" / "art" / "curtain.png")


def vending(at, w=2.7, h=5.6):
    ax, ay, az = at
    body = mat("vb", "#d8574f", 0.35, 0.1, coat=0.4)
    white = mat("vw", "#f4f3ef", 0.4)
    box("v", (w, 1.6, h), (ax, ay, az + h / 2), body, 0.08)
    fy = ay - 0.8
    box("gl", (w * 0.86, 0.06, h * 0.52), (ax, fy - 0.01, az + h * 0.69), mat("glow", "#fff6df", 0.5, emit=1.15), 0.04)
    keys = list(CANS)
    for r in range(3):
        zz = az + h * 0.485 + r * h * 0.155
        box("sh", (w * 0.84, 0.12, 0.05), (ax, fy - 0.08, zz - 0.02), white, 0.01)
        for c in range(6):
            k = CANS[keys[(r * 2 + c) % 6]]
            f = 0.44
            can(k["r"] * f, k["h"] * f, k["body"], k["band"], k["name"], k["ink"], (ax - w * 0.36 + c * w * 0.144, fy - 0.10, zz + 0.01))
            box("bt", (0.16, 0.03, 0.06), (ax - w * 0.36 + c * w * 0.144, fy - 0.15, zz - 0.06), mat("bt", "#5fb0ff", 0.4, emit=0.9), 0.01)
    box("pan", (w * 0.86, 0.05, h * 0.16), (ax, fy - 0.01, az + h * 0.32), white, 0.03)
    box("coin", (0.05, 0.05, 0.2), (ax + w * 0.3, fy - 0.05, az + h * 0.33), mat("cn", "#3b3f4d", 0.4), 0.01)
    box("lcd", (0.42, 0.04, 0.16), (ax + w * 0.08, fy - 0.045, az + h * 0.345), mat("lcd", "#20344a", 0.3), 0.02)
    box("out", (w * 0.72, 0.08, h * 0.13), (ax, fy - 0.01, az + h * 0.125), mat("ou", "#30343f", 0.5), 0.04)
    box("flap", (w * 0.68, 0.04, h * 0.09), (ax, fy - 0.06, az + h * 0.135), mat("fl", "#5b6272", 0.3), 0.03)


def bg_hall():
    """복도의 자판기. 캔은 앞쪽 긴 탁자 위에 쌓는다."""
    s = bpy.context.scene
    s.render.film_transparent = False
    floor = mat("fl", "#cdbda6", 0.35, coat=0.2)
    box("floor", (30, 16, 0.2), (0, 3, -0.1), floor, 0)
    box("wall", (30, 0.3, 14), (0, 3.4, 6), mat("wa", "#ece3d4", 0.9), 0)
    box("wains", (30, 0.12, 2.2), (0, 3.2, 1.1), mat("ws", "#c7d4d1", 0.7), 0)
    box("rail", (30, 0.16, 0.12), (0, 3.16, 2.25), mat("rl", "#a98256", 0.5), 0.02)
    vending((-4.3, 2.2, 0))
    # 게시판
    box("bd", (4.0, 0.12, 2.5), (3.9, 3.18, 4.6), mat("bf", "#a98256", 0.5), 0.03)
    box("bk", (3.76, 0.06, 2.26), (3.9, 3.11, 4.6), mat("ck", "#c99f6b", 0.9), 0)
    rnd = random.Random(11)
    for i in range(7):
        x, z = 2.45 + (i % 4) * 0.95 + rnd.uniform(-0.08, 0.08), 5.15 - (i // 4) * 1.05 + rnd.uniform(-0.1, 0.1)
        c = ["#fffdf4", "#ffe9a8", "#d5e6fb", "#f9d5d2"][rnd.randrange(4)]
        box("pp", (0.7, 0.01, 0.85), (x, 3.07, z), mat("pp", c, 0.8), 0, (0, rnd.uniform(-0.07, 0.07), 0))
        ball("tk", 0.04, (x, 3.05, z + 0.36), mat("tk", ["#e0526b", "#1667d9", "#f2c230"][i % 3], 0.4))
        for k in range(3):
            box("ln", (0.46 - k * 0.07, 0.005, 0.03), (x - 0.03, 3.06, z + 0.14 - k * 0.15), mat("lk", "#8c94a6", 0.8), 0)
    # 창에서 드는 빛
    sun(2.2, (math.radians(48), math.radians(-14), math.radians(-34)), "#ffe4b8", 3)
    area((0, -8, 8), 8, 900, "#fff6ea", (0, 2, 3))
    # 앞 탁자
    top = wood("top", "#d9a86f", "#bb8350", 0.5)
    box("table", (16, 2.2, 0.26), (0, -3.6, 1.55), top, 0.06)
    persp((0, -15.5, 4.0), (0, 0, 3.05), 46, 1600, 960, (12.0, 0.55))
    save(GAMES / "cans" / "art" / "bg_hall.png")


def bg_desk(kind):
    """위에서 내려다본 책상. 가운데에 공책(낙서) 또는 빈자리(참고문헌)."""
    s = bpy.context.scene
    s.render.film_transparent = False
    box("desk", (14, 9, 0.2), (0, 0, -0.1), wood("dw", "#d6a266", "#b67f49", 0.45), 0)
    if kind == "notebook":
        cover = mat("cv", "#2f6f7d", 0.5)
        box("cv", (8.3, 5.7, 0.1), (0.0, -0.1, 0.05), cover, 0.08)
        for i, sx in enumerate((-1, 1)):
            box("pg", (4.0, 5.4, 0.10), (sx * 2.03, -0.1, 0.12), mat("pg", "#fffaf0", 0.85), 0.03)
        for i in range(15):
            y = -2.5 + i * 0.345
            ring("rg", 0.13, 0.02, (0, y, 0.17), mat("rg", "#aab2c0", 0.3, 0.9), rot=(math.pi / 2, 0, 0))
    else:
        for i, (c, rz, dx) in enumerate((("#f4ecd8", 0.05, 0.1), ("#ffffff", -0.03, -0.05))):
            box("sh", (6.7, 6.9, 0.03), (dx, 0, 0.02 + i * 0.03), mat("sh", c, 0.85), 0, (0, 0, rz))
    # 귀퉁이 물건: 연필, 사탕, 컵, 포스트잇
    def pencil(p, rz, c):
        d = Vector((math.cos(rz), math.sin(rz), 0))
        p = Vector(p)
        tube("pc", [p, p + d * 1.9], 0.085, mat("pc", c, 0.4, coat=0.3))
        tube("pw", [p + d * 1.9, p + d * 2.15], 0.085, mat("pw", "#ecd3a4", 0.7), taper=lambda t: 1 - t * 0.8)
        tube("pt", [p + d * 2.1, p + d * 2.17], 0.025, mat("pt", "#3b3b45", 0.5), taper=lambda t: 1 - t)
        tube("er", [p - d * 0.22, p], 0.088, mat("er", "#f08b98", 0.6))
        tube("fe", [p - d * 0.06, p + d * 0.06], 0.091, mat("fe", "#cfd4dc", 0.3, 0.9))
    x = 5.0
    pencil((-5.35, -2.7, 0.1), 1.45, "#f0b93b")
    for i, (cx, cy) in enumerate(((5.15, -2.5), (5.5, -1.95), (4.95, -1.85))):
        ball("cd", 0.2, (cx, cy, 0.18), mat("cd", ["#e8485f", "#f2718a", "#e8485f"][i], 0.25, coat=0.7), (1.1, 1, 0.8))
        for sx in (-1, 1):
            o = lathe("wr", [(0.03, 0), (0.15, 0.16)], mat("wr", "#fbd3da", 0.4), steps=10)
            o.location = (cx + sx * 0.18, cy, 0.18)
            o.rotation_euler = (0, sx * math.pi / 2, 0)
    mug("#4f82c4", stripe="#f3f6fb", at=(0, 0, 0))
    for o in list(bpy.context.scene.collection.objects):
        if o.name.split(".")[0] in ("mug", "h", "tea", "st"):
            o.scale = (2.1, 2.1, 1.2)
            o.location = (5.35 + (0.33 * 2.1 if o.name.startswith("h") else 0), 2.35, 0.34 * 1.2 if o.name.startswith("h") else 0)
    for i in range(3):
        box("ps", (0.95, 0.95, 0.02), (-5.3 + i * 0.05, 2.35 - i * 0.04, 0.02 + i * 0.02), mat("ps", ["#ffe07a", "#ffe9a0", "#ffeeb5"][i], 0.8), 0, (0, 0, 0.12 - i * 0.05))
    sun(1.5, (math.radians(28), math.radians(-36), 0), "#fff0d6", 3)
    area((3, 5, 8), 6, 260, "#eaf1ff", (0, 0, 0))
    cam = bpy.data.cameras.new("c")
    cam.type = "ORTHO"
    cam.ortho_scale = 12.0
    c = bpy.data.objects.new("c", cam)
    s.collection.objects.link(c)
    s.camera = c
    c.location = (0, 0, 14)
    s.render.resolution_x, s.render.resolution_y = 1600, 960
    save(GAMES / ("doodle" if kind == "notebook" else "refs") / "art" / ("bg_%s.png" % kind))


# ---------- 표지 그림 ----------
def icon(game, build, elev=math.radians(16)):
    build()
    studio()
    global PPU, BASE
    old = PPU, BASE
    PPU, BASE = 150, 44
    shoot(GAMES / game / "icon.png", 256, 256, elev)
    PPU, BASE = old


def icon_doodle():
    box("nb", (1.15, 0.9, 0.06), (0, 0, 0.45), mat("cv", "#2f6f7d", 0.5), 0.03, (math.radians(52), 0, 0))
    box("pg", (1.05, 0.82, 0.05), (0, -0.05, 0.49), mat("pg", "#fffaf0", 0.85), 0.02, (math.radians(52), 0, 0))
    pink = mat("hrt", "#e0526b", 0.5)
    pts = []
    for i in range(40):
        t = 2 * math.pi * i / 40
        pts.append((0.018 * 16 * math.sin(t) ** 3, 0.018 * (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)), 0))
    o = tube("hr", pts, 0.022, pink, cyclic=True)
    o.location = (-0.05, -0.09, 0.53)
    o.rotation_euler = (math.radians(52), 0, 0)
    tube("pc", [(0.28, -0.38, 0.5), (0.62, -0.42, 1.18)], 0.05, mat("pc", "#f0b93b", 0.4, coat=0.3))
    tube("pt", [(0.28, -0.38, 0.5), (0.21, -0.373, 0.36)], 0.05, mat("pw", "#ecd3a4", 0.7), taper=lambda t: 1 - 0.9 * t)


JOBS = {}
for _name, _spec in CANS.items():
    JOBS[_name] = (lambda n=_name, k=_spec: (can(**k), studio(), shoot(GAMES / "cans" / "art" / f"{n}.png", 256, 384)))
for _name, _build in SILL.items():
    JOBS["sill_" + _name] = (lambda n=_name, b=_build: (b(), studio(), shoot(GAMES / "sill" / "art" / f"{n}.png", 320, 416)))
JOBS["bg_sill"] = bg_sill
JOBS["curtain"] = curtain
JOBS["bg_hall"] = bg_hall
JOBS["bg_notebook"] = lambda: bg_desk("notebook")
JOBS["bg_papers"] = lambda: bg_desk("papers")
JOBS["icon_sill"] = lambda: icon("sill", lambda: plant_professor())
JOBS["icon_cans"] = lambda: icon("cans", lambda: (can(**{**CANS["can_redbean"], "r": 0.31, "h": 0.66, "at": (-0.22, 0.1, 0)}), can(**{**CANS["can_lemon"], "r": 0.28, "h": 0.6, "at": (0.34, -0.12, 0)}), can(**{**CANS["can_peach"], "r": 0.27, "h": 0.54, "at": (0.0, 0.0, 0.665)})))
JOBS["icon_refs"] = lambda: icon("refs", lambda: (books([("#2f5f58", 1.3, 0.8, 0.24, 0.05), ("#d9a441", 1.16, 0.76, 0.2, -0.12), ("#b9505a", 1.06, 0.7, 0.22, 0.1)]), folded_note((0.05, 0, 0.66))))
JOBS["icon_doodle"] = lambda: icon("doodle", icon_doodle)

for name, job in JOBS.items():
    if WANTED and not any(name == w or name.startswith(w + "*") or (w.endswith("*") and name.startswith(w[:-1])) for w in WANTED):
        continue
    reset()
    job()

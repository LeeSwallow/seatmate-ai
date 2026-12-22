"""스파이크용 소품. 비스듬히 세운 태블릿과 강의 책상을 만들고 노멀맵을 입혀 GLB로 낸다.
blender -b --factory-startup -P spike_props.py -- <출력 폴더>
좌표는 웹과 같다: 앞은 +z(블렌더에서는 -y), 단위는 미터.
"""
import bpy, bmesh, sys, math, os
import numpy as np
from mathutils import Matrix, Vector

OUT = sys.argv[sys.argv.index("--") + 1]
os.makedirs(OUT, exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
rng = np.random.default_rng(7)
N = 1024


# ---------- 그림: 주기적인 잡음이라 이어 붙여도 틈이 없다 ----------
def noise(sx, sy, power=1.0):
    fx = np.fft.fftfreq(N) * N
    fy = np.fft.fftfreq(N) * N
    gx, gy = np.meshgrid(fx, fy)
    f = np.exp(-((gx / sx) ** 2 + (gy / sy) ** 2)) * (1 + np.hypot(gx, gy)) ** (-power)
    f[0, 0] = 0
    v = np.real(np.fft.ifft2(np.fft.fft2(rng.standard_normal((N, N))) * f))
    return v / v.std()


def normal_from(height, strength):
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * strength
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * strength
    n = np.dstack([-dx, -dy, np.ones_like(height)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    return n * 0.5 + 0.5


def image(name, rgb, data):
    im = bpy.data.images.new(name, N, N, alpha=False)
    im.colorspace_settings.name = "Non-Color" if data else "sRGB"
    px = np.ones((N, N, 4), np.float32)
    px[..., :3] = np.clip(rgb, 0, 1)
    im.pixels.foreach_set(px.ravel())
    im.file_format = "PNG"
    im.pack()
    return im


def srgb(hexed):
    return np.array([int(hexed[i:i + 2], 16) / 255 for i in (1, 3, 5)])


def lin(hexed):
    c = srgb(hexed)
    return tuple(np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)) + (1.0,)


def orm(rough):
    return np.dstack([np.ones_like(rough), rough, np.zeros_like(rough)])


def material(name, color="#ffffff", rough=0.5, metal=0.0, base=None, normal=None, rough_map=None, strength=1.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    t = m.node_tree
    b = next(n for n in t.nodes if n.type == "BSDF_PRINCIPLED")
    b.inputs["Base Color"].default_value = lin(color)
    b.inputs["Roughness"].default_value = rough
    b.inputs["Metallic"].default_value = metal
    def tex(im):
        n = t.nodes.new("ShaderNodeTexImage")
        n.image = im
        return n
    if base:
        t.links.new(tex(base).outputs[0], b.inputs["Base Color"])
    if rough_map:
        s = t.nodes.new("ShaderNodeSeparateColor")
        t.links.new(tex(rough_map).outputs[0], s.inputs[0])
        t.links.new(s.outputs["Green"], b.inputs["Roughness"])
        t.links.new(s.outputs["Blue"], b.inputs["Metallic"])
    if normal:
        nm = t.nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = strength
        t.links.new(tex(normal).outputs[0], nm.inputs["Color"])
        t.links.new(nm.outputs[0], b.inputs["Normal"])
    return m


# 나뭇결은 x로 길게 늘인다. 결을 따라 색, 높이, 거칠기가 함께 바뀐다
grain = noise(5, 190, 0.35)
ring = np.sin(noise(3, 26, 0.6) * 5.0)
pore = np.clip(noise(14, 420, 0.0) - 1.1, 0, None)
tone = np.clip(0.5 + ring * 0.11 + grain * 0.07, 0, 1)[..., None]
wood_rgb = srgb("#c49c6c") * (1 - tone) + srgb("#dcc199") * tone
wood_rgb = wood_rgb * (1 - np.clip(pore, 0, 1)[..., None] * 0.10)
height = grain * 0.35 + ring * 0.3 - pore * 1.1
wood = material("desk_wood", base=image("desk_wood_color", wood_rgb, False), normal=image("desk_wood_normal", normal_from(height, 0.16), True),
                rough_map=image("desk_wood_orm", orm(np.clip(0.50 - ring * 0.05 + pore * 0.18, 0.2, 0.9)), True))

# 짠 천
u, v = np.meshgrid(np.arange(N) / N, np.arange(N) / N)
k = 64
warp = np.abs(np.sin(u * math.pi * k)) ** 0.6
weft = np.abs(np.sin(v * math.pi * k)) ** 0.6
over = (np.floor(u * k) + np.floor(v * k)) % 2
weave = np.where(over > 0.5, warp * 0.75 + weft * 0.25, weft * 0.75 + warp * 0.25) + noise(200, 200, 0) * 0.05
cloth_rgb = srgb("#2f5f63") * (0.78 + 0.26 * np.clip(weave, 0, 1.1))[..., None]
cloth = material("folio_cloth", base=image("folio_color", cloth_rgb, False), normal=image("folio_normal", normal_from(weave, 1.6), True), rough=0.88)

alloy = material("tablet_alloy", "#d9dce2", 0.34, 0.85)
glass = material("tablet_glass", "#0b0c10", 0.07)
screen = material("tablet_screen", "#ffffff", 0.12)
steel = material("steel", "#aeb5c0", 0.36, 0.7)
panel = material("desk_panel", "#d5d9df", 0.55)
white = material("pen_white", "#f7f8fb", 0.32)


# ---------- 모양 ----------
def mesh_object(name, bm, mats, smooth=True):
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    o = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(o)
    for m in mats:
        me.materials.append(m)
    if smooth:
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    return o


def rounded(w, h, r, seg=10):
    pts = []
    for cx, cy, a in ((w / 2 - r, h / 2 - r, 0), (-w / 2 + r, h / 2 - r, 90), (-w / 2 + r, -h / 2 + r, 180), (w / 2 - r, -h / 2 + r, 270)):
        for i in range(seg + 1):
            t = math.radians(a + 90 * i / seg)
            pts.append((cx + r * math.cos(t), cy + r * math.sin(t)))
    return pts


def slab(name, w, h, thick, r, bevel, mats, seg=10, rings=3, uv_scale=None):
    """모서리가 둥근 판. 옆면은 안으로 살짝 말린다. 앞면은 -y(고도의 +z)를 본다."""
    bm = bmesh.new()
    loops = []
    prof = []
    for i in range(rings + 1):
        t = math.radians(90 * i / rings)
        prof.append((bevel * (1 - math.sin(t)), -thick / 2 + bevel * (1 - math.cos(t))))
    prof += [(a, -b) for a, b in reversed(prof)]
    for inset, y in prof:
        loops.append([bm.verts.new((x, y, z)) for x, z in rounded(w - inset * 2, h - inset * 2, max(r - inset, 0.0005), seg)])
    n = len(loops[0])
    for a, b in zip(loops, loops[1:]):
        for i in range(n):
            bm.faces.new((a[i], b[i], b[(i + 1) % n], a[(i + 1) % n]))
    bm.faces.new(loops[0])
    bm.faces.new(list(reversed(loops[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    uv = bm.loops.layers.uv.new()
    s = uv_scale or (1 / w, 1 / h)
    for f in bm.faces:
        for l in f.loops:
            c = l.vert.co
            l[uv].uv = ((c.x + w / 2) * s[0], (c.z + h / 2) * s[1])
    return mesh_object(name, bm, mats)


def sheet(name, w, h, r, y, mat, seg=12):
    """둥근 모서리의 얇은 면. 화면이므로 UV가 정확히 0~1이다."""
    bm = bmesh.new()
    vs = [bm.verts.new((x, y, z)) for x, z in rounded(w, h, r, seg)]
    c = bm.verts.new((0, y, 0))
    for i in range(len(vs)):
        bm.faces.new((c, vs[i], vs[(i + 1) % len(vs)]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bm.faces[:][0].normal.y > 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    uv = bm.loops.layers.uv.new()
    for f in bm.faces:
        for l in f.loops:
            l[uv].uv = (l.vert.co.x / w + 0.5, l.vert.co.z / h + 0.5)
    return mesh_object(name, bm, [mat])


def box(name, w, d, h, bevel, mat, uv=2.0, seg=2):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    bmesh.ops.scale(bm, verts=bm.verts, vec=(w, d, h))
    if bevel:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=seg, profile=0.5, affect="EDGES")
    layer = bm.loops.layers.uv.new()
    bm.normal_update()
    for f in bm.faces:
        n = f.normal
        for l in f.loops:
            c = l.vert.co
            l[layer].uv = ((c.x * uv, c.y * uv) if abs(n.z) > 0.6 else (c.x * uv, c.z * uv) if abs(n.y) > 0.6 else (c.y * uv, c.z * uv))
    o = mesh_object(name, bm, [mat])
    return o


def tube(name, r, length, mat, axis="Z", seg=14):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=seg, radius1=r, radius2=r, depth=length)
    bmesh.ops.bevel(bm, geom=[e for e in bm.edges if e.calc_face_angle(0) > 1], offset=r * 0.3, segments=2, affect="EDGES")
    o = mesh_object(name, bm, [mat])
    if axis == "X":
        o.data.transform(Matrix.Rotation(math.pi / 2, 4, "Y"))
    return o


def join(name, objects):
    for o in objects:
        o.data.transform(o.matrix_world)
        o.matrix_world = Matrix()
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    if len(objects) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = o.data.name = name
    # 각진 곳은 각지게, 둥근 곳은 둥글게. 넓은 면이 베벨 때문에 물들지 않는다
    m = o.modifiers.new("wn", "WEIGHTED_NORMAL")
    m.keep_sharp = True
    m.weight = 80
    bpy.ops.object.modifier_apply(modifier=m.name)
    return triangulate(o)


def triangulate(o):
    """접선은 삼각형이어야 계산된다. 다듬어 둔 법선은 그대로 둔다"""
    bpy.context.view_layer.objects.active = o
    m = o.modifiers.new("tri", "TRIANGULATE")
    m.keep_custom_normals = True
    bpy.ops.object.modifier_apply(modifier=m.name)
    return o


def export(path, objects):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True, export_tangents=True, export_yup=True, export_apply=True)
    tris = sum(len(p.vertices) - 2 for o in objects for p in o.data.polygons)
    print("GLB", os.path.basename(path), "tris", tris, os.path.getsize(path))


# 태블릿: 11인치쯤. 원점은 받침 앞쪽 바닥, 화면은 뒤로 28도 눕는다
W, H, T, R = 0.262, 0.184, 0.0062, 0.0125
LEAN = math.radians(28)
body = slab("body", W, H, T, R, 0.0022, [alloy])
front = sheet("front", W - 0.0036, H - 0.0036, R - 0.0018, -T / 2 - 0.0001, glass)
face = sheet("tablet_screen", W - 0.018, H - 0.018, R - 0.0065, -T / 2 - 0.0003, screen)
cover = slab("cover", W + 0.004, H + 0.004, 0.0024, R + 0.002, 0.0009, [cloth], uv_scale=(9, 9))
cover.matrix_world = Matrix.Translation((0, T / 2 + 0.0013, 0))
pen = tube("pen", 0.0042, 0.15, white, "X")
pen.matrix_world = Matrix.Translation((0.03, 0, H / 2 + 0.0043))
lean = Matrix.Translation((0, 0, 0.0052)) @ Matrix.Rotation(-LEAN, 4, "X") @ Matrix.Translation((0, 0, H / 2))
for o in (body, front, face, cover, pen):
    o.matrix_world = lean @ o.matrix_world
bpy.context.view_layer.update()
# 덮개를 접어 만든 받침: 바닥 판과 뒤를 받치는 판
floor = box("floor", W + 0.004, 0.125, 0.0024, 0.0009, cloth, 9)
floor.matrix_world = Matrix.Translation((0, 0.046, 0.0012))
top = lean @ Vector((0, T / 2 + 0.0026, 0.02))
foot = Vector((0, 0.106, 0.0024))
run = top - foot
prop = box("prop", W * 0.92, 0.0024, run.length, 0.0009, cloth, 9)
prop.matrix_world = Matrix.Translation((top + foot) / 2) @ Matrix.Rotation(math.atan2(-run.y, run.z), 4, "X")
lip = box("lip", W * 0.92, 0.006, 0.0062, 0.0018, cloth, 9)
lip.matrix_world = Matrix.Translation((0, -0.0085, 0.0052))
bpy.context.view_layer.update()
shell = join("tablet_body", [body, front, cover, pen, floor, prop, lip])
face.data.transform(face.matrix_world)
face.matrix_world = Matrix()
export(os.path.join(OUT, "tablet.glb"), [shell, face])

# 강의 책상. 원점은 바닥 가운데
def desk(name, width):
    DW, DD, DH = width, 0.8, 0.745
    boards = [box("top", DW, DD, 0.032, 0.006, wood, 1.7, 3)]
    boards[0].matrix_world = Matrix.Translation((0, 0, DH - 0.016))
    front = box("modesty", DW - 0.16, 0.014, 0.3, 0.003, panel)
    front.matrix_world = Matrix.Translation((0, -DD / 2 + 0.05, DH - 0.2))
    parts = boards + [front]
    for s in (-1, 1):
        x = s * (DW / 2 - 0.07)
        for y in (-DD / 2 + 0.08, DD / 2 - 0.08):
            leg = box("leg", 0.034, 0.034, DH - 0.05, 0.005, steel)
            leg.matrix_world = Matrix.Translation((x, y, (DH - 0.05) / 2 + 0.012))
            foot = tube("foot", 0.02, 0.014, panel)
            foot.matrix_world = Matrix.Translation((x, y, 0.007))
            parts += [leg, foot]
        rail = box("rail", 0.026, DD - 0.2, 0.026, 0.004, steel)
        rail.matrix_world = Matrix.Translation((x, 0, DH - 0.055))
        low = box("low", 0.026, DD - 0.2, 0.026, 0.004, steel)
        low.matrix_world = Matrix.Translation((x, 0, 0.12))
        parts += [rail, low]
    bpy.context.view_layer.update()
    return join(name, parts)

export(os.path.join(OUT, "lecture_desk.glb"), [desk("lecture_desk", 1.9)])

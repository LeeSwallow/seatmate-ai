"""numpy로 다루는 간단한 메시 묶음. 좌표는 블렌더 기준(앞이 -Y, 위가 +Z, 캐릭터의 왼쪽이 +X)."""
import numpy as np
import bpy


def smooth(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def comps(me):
    n = len(me.vertices)
    p = np.arange(n)

    def f(a):
        while p[a] != a:
            p[a] = p[p[a]]
            a = p[a]
        return a
    for e in me.edges:
        a, b = f(e.vertices[0]), f(e.vertices[1])
        if a != b:
            p[a] = b
    return np.array([f(i) for i in range(n)])


def coords(me):
    out = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get('co', out)
    return out.reshape(-1, 3)


class Patch:
    """점, 면, UV(점마다 하나), 뼈 무게. add로 이어 붙이고 to_object로 블렌더 물체를 만든다."""

    def __init__(self):
        self.v, self.f, self.uv, self.w, self.m = [], [], [], [], []
        self.n = 0

    def add(self, verts, faces, uvs, weights, mat=0):
        verts = np.asarray(verts, float)
        self.v.append(verts)
        self.f += [tuple(int(i) + self.n for i in f) for f in faces]
        self.uv.append(np.asarray(uvs, float))
        if isinstance(weights, dict):
            weights = [weights] * len(verts)
        self.w += weights
        self.m += [mat] * len(faces)
        self.n += len(verts)

    def add_loops(self, verts, faces, loop_uvs, weights, mat=0):
        """면의 모서리마다 uv가 다른 메시. 같은 점이라도 uv가 다르면 나눈다."""
        key, v, uv, w, f = {}, [], [], [], []
        for q, us in zip(faces, loop_uvs):
            g = []
            for i, t in zip(q, us):
                k = (i, round(t[0], 5), round(t[1], 5))
                if k not in key:
                    key[k] = len(v)
                    v.append(verts[i])
                    uv.append(t)
                    w.append(weights[i])
                g.append(key[k])
            f.append(g)
        self.add(v, f, uv, w, mat)

    def to_object(self, name, armature, mats):
        me = bpy.data.meshes.new(name)
        v = np.vstack(self.v)
        me.from_pydata(v.tolist(), [], self.f)
        for m in mats:
            me.materials.append(m)
        me.polygons.foreach_set('material_index', self.m)
        me.polygons.foreach_set('use_smooth', [True] * len(self.f))
        uv = np.vstack(self.uv)
        layer = me.uv_layers.new(name='UVMap')
        idx = np.empty(len(me.loops), int)
        me.loops.foreach_get('vertex_index', idx)
        layer.data.foreach_set('uv', uv[idx].ravel())
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        bind(ob, armature, self.w)
        me.update()
        weld_normals(me)
        return ob


def weld_normals(me):
    """uv 이음매에서 점이 나뉘어도 음영과 외곽선이 끊기지 않게 법선을 맞춘다."""
    P = coords(me)
    n = len(me.vertices)
    N = np.zeros((n, 3))
    for p in me.polygons:
        q = [P[i] for i in p.vertices]
        c = np.cross(q[2] - q[0], q[-1] - q[1]) if len(q) == 4 else np.cross(q[1] - q[0], q[2] - q[0])
        for i in p.vertices:
            N[i] += c
    key = {}
    for i, k in enumerate(map(tuple, np.round(P, 5))):
        key.setdefault(k, []).append(i)
    for g in key.values():
        if len(g) > 1:
            U = N[g] / (np.linalg.norm(N[g], axis=1)[:, None] + 1e-12)
            # 앞뒤로 접힌 면끼리는 섞지 않는다
            if (U @ U[0]).min() > -0.2:
                N[g] = N[g].sum(0)
    N /= np.linalg.norm(N, axis=1)[:, None] + 1e-12
    me.normals_split_custom_set_from_vertices(N.tolist())


def bind(ob, armature, weights):
    groups = {}
    for i, w in enumerate(weights):
        t = sum(w.values()) or 1
        for bone, x in w.items():
            if x / t < 0.004:
                continue
            if bone not in groups:
                groups[bone] = ob.vertex_groups.get(bone) or ob.vertex_groups.new(name=bone)
            groups[bone].add([i], x / t, 'REPLACE')
    ob.parent = armature
    if not any(m.type == 'ARMATURE' for m in ob.modifiers):
        ob.modifiers.new('Armature', 'ARMATURE').object = armature


def weights_of(ob):
    names = [g.name for g in ob.vertex_groups]
    return [{names[g.group]: g.weight for g in v.groups if g.weight > 0} for v in ob.data.vertices]

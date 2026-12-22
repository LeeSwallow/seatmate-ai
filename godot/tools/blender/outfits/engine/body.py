"""몸을 읽고, 옷이 놓일 겉면을 만든다. 좌표는 Blender 기준: 앞이 +y, 위가 +z, 하린의 왼쪽이 -x."""
import json
import os
import struct

import bpy
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree

# VRM 뼈 이름 → 사람 뼈 이름. 본 앱(godot-vrm)이 쓰는 이름과 같다
# 캐릭터 파일. 읽기만 한다
CHARACTER = os.environ.get('SEATMATE_VRM', 'D:/Workspace/Projects/Study-Companion/public/character.vrm')
SIDES = {'L': 'Left', 'R': 'Right'}
CENTER = {'Hips': 'Hips', 'Spine': 'Spine', 'Chest': 'Chest', 'UpperChest': 'UpperChest', 'Neck': 'Neck', 'Head': 'Head'}
LIMB = {'Shoulder': 'Shoulder', 'UpperArm': 'UpperArm', 'LowerArm': 'LowerArm', 'Hand': 'Hand', 'UpperLeg': 'UpperLeg', 'LowerLeg': 'LowerLeg', 'Foot': 'Foot', 'ToeBase': 'Toes'}


def human(name):
    p = name.split('_')
    if name.endswith('_end'):
        return None
    if name.startswith('J_Bip_C_'):
        return CENTER.get(p[3])
    if name.startswith('J_Bip_') and p[2] in SIDES and p[3] in LIMB:
        return SIDES[p[2]] + LIMB[p[3]]
    return None


class Body:
    def __init__(self, path):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        glb = os.path.join(bpy.app.tempdir, 'body.glb')
        with open(path, 'rb') as f, open(glb, 'wb') as g:
            g.write(f.read())
        bpy.ops.import_scene.gltf(filepath=glb)
        arm = next(o for o in bpy.data.objects if o.type == 'ARMATURE')
        body = bpy.data.objects['Body']
        self.parent, self.joint, self.fold = {}, {}, {}
        for b in arm.data.bones:
            h, up = human(b.name), b
            while h is None and up.parent:  # 가슴, 머리카락, 손가락의 무게는 가까운 위쪽 뼈에 더한다
                up = up.parent
                h = human(up.name)
            self.fold[b.name] = h or 'Hips'
            if human(b.name):
                self.joint[h] = np.array(b.head_local)
                p = b.parent
                while p and not human(p.name):
                    p = p.parent
                self.parent[h] = human(p.name) if p else None
        self.finger = {'Left': np.array(arm.data.bones['J_Bip_L_Middle3'].head_local), 'Right': np.array(arm.data.bones['J_Bip_R_Middle3'].head_local)}
        depth = lambda b: 0 if self.parent[b] is None else 1 + depth(self.parent[b])
        self.bones = sorted(self.joint, key=lambda b: (depth(b), b))  # 부모가 늘 먼저 오게 한다
        me = body.data
        names = [g.name for g in body.vertex_groups]
        V = np.empty(len(me.vertices) * 3)
        me.vertices.foreach_get('co', V)
        V = V.reshape(-1, 3)
        W = np.zeros((len(V), len(self.bones)))
        at = {b: i for i, b in enumerate(self.bones)}
        for v in me.vertices:
            for g in v.groups:
                W[v.index, at[self.fold[names[g.group]]]] += g.weight
        mats = [m.name for m in me.materials]
        part = {}
        for p in me.polygons:
            n = mats[p.material_index]
            k = next((k for k in ('SKIN', 'Tops', 'Bottoms', 'Shoes') if k in n), 'SKIN')
            part.setdefault(k, []).append(tuple(p.vertices))
        self.V, self.W, self.part = V, W / W.sum(1, keepdims=True), {k: np.array(f) for k, f in part.items()}
        self.objects = [o for o in bpy.data.objects if o.type == 'MESH' and o.name != 'Icosphere']
        self.arm = arm
        for o in list(bpy.data.objects):
            if o.name == 'Icosphere':
                bpy.data.objects.remove(o)
        # 같은 자리에 겹친 점(그림의 이음매)을 합친다. 천 계산과 겉면 만들기에는 이어진 몸이 필요하다
        used = np.unique(self.part['SKIN'])
        key = np.round(V[used] * 20000).astype(np.int64)
        _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
        remap = np.full(len(V), -1)
        remap[used] = inv.ravel()
        self.skin_v = V[used][first]
        self.skin_w = self.W[used][first]
        f = remap[self.part['SKIN']]
        self.skin_f = f[(f[:, 0] != f[:, 1]) & (f[:, 1] != f[:, 2]) & (f[:, 0] != f[:, 2])]
        self.tree = Tree(self.skin_v, self.skin_f)
        self._close()
        hair = bpy.data.objects.get('Hair001')
        hv = np.empty(len(hair.data.vertices) * 3)
        hair.data.vertices.foreach_get('co', hv)
        self.hair_v = hv.reshape(-1, 3)
        self.hair_f = np.array([tuple(p.vertices) for p in hair.data.polygons])

    def _close(self):
        """얼굴 자리처럼 뚫린 곳을 막아 속이 찬 몸을 만든다"""
        count = {}
        for a, b, c in self.skin_f:
            for e in ((a, b), (b, c), (c, a)):
                count[e] = 1
        nxt = {b: a for a, b in count if (b, a) not in count}
        V, F, seen = list(self.skin_v), [tuple(f) for f in self.skin_f], set()
        for s in list(nxt):
            loop, v = [], s
            while v not in seen and v in nxt:
                seen.add(v)
                loop.append(v)
                v = nxt[v]
            if len(loop) > 2:
                V.append(np.mean([self.skin_v[i] for i in loop], 0))
                F += [(loop[i], loop[(i + 1) % len(loop)], len(V) - 1) for i in range(len(loop))]
        self.closed_v, self.closed_f = np.array(V), np.array(F)

    def weights(self, P, tree=None):
        """옷의 점마다 가장 가까운 살갗의 뼈 무게를 읽는다"""
        tree = tree or self.tree
        out = np.zeros((len(P), len(self.bones)))
        for i, p in enumerate(P):
            loc, _, f, _ = tree.bvh.find_nearest(Vector(p))
            tri = tree.F[f]
            a, b, c = tree.V[tri]
            out[i] = np.array(bary(np.array(loc), a, b, c)) @ self.skin_w[tree.ids[tri]]
        return out


def bary(p, a, b, c):
    u, v, w = b - a, c - a, p - a
    d00, d01, d11, d20, d21 = u @ u, u @ v, v @ v, w @ u, w @ v
    den = d00 * d11 - d01 * d01
    if abs(den) < 1e-18:
        return 1.0, 0.0, 0.0
    y = np.clip((d11 * d20 - d01 * d21) / den, 0, 1)
    z = np.clip((d00 * d21 - d01 * d20) / den, 0, 1)
    return max(0.0, 1 - y - z), y, z


class Tree:
    """겉면 하나. 가장 가까운 점과 광선이 닿는 점을 찾는다"""

    def __init__(self, V, F, keep=None):
        F = np.asarray(F)
        self.V, self.F = np.asarray(V, float), F if keep is None else F[keep[F].all(1)]
        self.ids = np.arange(len(self.V))
        self.bvh = BVHTree.FromPolygons([Vector(v) for v in self.V], [tuple(int(i) for i in f) for f in self.F])

    def near(self, P):
        L, N, D = np.empty_like(P), np.empty_like(P), np.empty(len(P))
        for i, p in enumerate(P):
            loc, n, _, _ = self.bvh.find_nearest(Vector(p))
            L[i], N[i] = loc, n
            D[i] = (Vector(p) - loc).dot(n)
        return L, N, D

    def cast(self, origin, way, far=2.0):
        h = self.bvh.ray_cast(Vector(origin), Vector(way).normalized(), far)
        return None if h[0] is None else np.array(h[0])

    def outer(self, center, way, far=0.6):
        """center에서 way 쪽으로 볼 때 가장 바깥의 겉면"""
        w = np.asarray(way, float)
        w = w / np.linalg.norm(w)
        hit = self.cast(np.asarray(center) + w * far, -w, far)
        return hit


def mesh_object(name, V, F, link=True):
    me = bpy.data.meshes.new(name)
    me.from_pydata([tuple(v) for v in np.asarray(V, float)], [], [tuple(int(i) for i in f) for f in F])
    me.validate()
    o = bpy.data.objects.new(name, me)
    if link:
        bpy.context.scene.collection.objects.link(o)
    return o


def read_object(o):
    dg = bpy.context.evaluated_depsgraph_get()
    e = o.evaluated_get(dg)
    me = e.to_mesh()
    V = np.empty(len(me.vertices) * 3)
    me.vertices.foreach_get('co', V)
    F = [tuple(p.vertices) for p in me.polygons]
    e.to_mesh_clear()
    return V.reshape(-1, 3), F


def shell(parts, voxel=0.005, smooth=8, grow=0.0):
    """여러 덩어리를 하나의 매끈한 겉면으로 합친다"""
    V, F, at = [], [], 0
    for v, f in parts:
        V.append(np.asarray(v, float))
        F += [tuple(int(i) + at for i in face) for face in f]
        at += len(v)
    o = mesh_object('shell', np.concatenate(V), F)
    m = o.modifiers.new('r', 'REMESH')
    m.mode, m.voxel_size = 'VOXEL', voxel
    if smooth:
        s = o.modifiers.new('s', 'SMOOTH')
        s.factor, s.iterations = 0.5, smooth
    v, f = read_object(o)
    bpy.data.objects.remove(o)
    tri = np.array([t for q in f for t in ((q[0], q[1], q[2]), (q[0], q[2], q[3]))] if len(f[0]) == 4 else f)
    t = Tree(v, tri)
    if grow:
        n = vertex_normals(v, tri)
        t = Tree(v + n * grow, tri)
    return t


def vertex_normals(V, F):
    n = np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]])
    out = np.zeros_like(V)
    for i in range(3):
        np.add.at(out, F[:, i], n)
    return out / np.maximum(np.linalg.norm(out, axis=1, keepdims=True), 1e-12)


def inflate(V, F, amount, smooth=0):
    """살갗을 바깥으로 부풀린다. amount는 점마다 다를 수 있다"""
    n = vertex_normals(V, F)
    return V + n * np.asarray(amount).reshape(-1, 1)

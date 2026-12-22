"""바탕 모델 하나를 새 인물로 바꾸는 작업대."""
import numpy as np
import bpy
from . import base, warp
from .mesh import Patch, comps, coords, bind, weights_of


class Figure:
    def __init__(self):
        objs = base.load()
        self.arm = next(o for o in objs if o.type == 'ARMATURE')
        self.body = bpy.data.objects['Body']
        self.face = bpy.data.objects['Face']
        self.hair = bpy.data.objects['Hair']
        for o in objs:
            if o.type == 'EMPTY':
                bpy.data.objects.remove(o)
        self.extra = []
        self._fold_helpers()

    # 비틀림을 나눠 맡는 보조 뼈(J_Aim, J_Roll)는 합친다. 하린에게는 없는 뼈라서
    # 남겨 두면 같은 동작에서 팔이 다르게 움직이고, 앱이 매번 제약을 계산해야 한다
    FOLD = {'J_Aim_%s_Shoulder': 'J_Bip_%s_UpperArm', 'J_Roll_%s_UpperArm': 'J_Bip_%s_UpperArm', 'J_Roll_%s_Elbow': 'J_Bip_%s_LowerArm',
            'J_Roll_%s_LowerArm': 'J_Bip_%s_LowerArm', 'J_Roll_%s_Hand': 'J_Bip_%s_Hand',
            'J_Aim_%s_UpperLeg': 'J_Bip_%s_UpperLeg', 'J_Roll_%s_UpperLeg': 'J_Bip_%s_UpperLeg'}

    def _fold_helpers(self):
        for ob in (self.body, self.face, self.hair):
            for a, b in self.FOLD.items():
                for s in 'LR':
                    src = ob.vertex_groups.get(a % s)
                    if not src:
                        continue
                    dst = ob.vertex_groups.get(b % s) or ob.vertex_groups.new(name=b % s)
                    for v in ob.data.vertices:
                        for g in v.groups:
                            if g.group == src.index and g.weight > 0:
                                dst.add([v.index], g.weight, 'ADD')
                                break
                    ob.vertex_groups.remove(src)

    # ---- 얼굴 -------------------------------------------------------------
    def shape_face(self, **k):
        """기본 모양과 표정을 같은 함수로 휘게 한다."""
        me = self.face.data
        for kb in me.shape_keys.key_blocks:
            p = np.empty(len(me.vertices) * 3)
            kb.data.foreach_get('co', p)
            q = warp.face(p.reshape(-1, 3), **k)
            kb.data.foreach_set('co', q.ravel())
        p = np.empty(len(me.vertices) * 3)
        me.shape_keys.key_blocks[0].data.foreach_get('co', p)
        me.vertices.foreach_set('co', p)
        me.update()

    # ---- 몸 비율 -----------------------------------------------------------
    def shape_body(self, objects, **k):
        for ob in objects:
            me = ob.data
            if me.shape_keys:
                for kb in me.shape_keys.key_blocks:
                    p = np.empty(len(me.vertices) * 3)
                    kb.data.foreach_get('co', p)
                    kb.data.foreach_set('co', warp.body(p.reshape(-1, 3), **k).ravel())
            me.vertices.foreach_set('co', warp.body(coords(me), **k).ravel())
            me.update()
        bpy.context.view_layer.objects.active = self.arm
        bpy.ops.object.mode_set(mode='EDIT')
        for b in self.arm.data.edit_bones:
            b.use_connect = False
        pts = {b.name: (b.head.copy(), b.tail.copy(), b.roll) for b in self.arm.data.edit_bones}
        for b in self.arm.data.edit_bones:
            h, t, r = pts[b.name]
            q = warp.body(np.array([h[:], t[:]]), **k)
            d = t - h
            b.head = q[0]
            b.tail = q[0] + np.array(d[:])  # 방향은 그대로 두어야 동작이 틀어지지 않는다
            b.roll = r
        bpy.ops.object.mode_set(mode='OBJECT')

    # ---- 머리카락 -----------------------------------------------------------
    def keep_hair(self, pick, fn=None):
        """바탕 머리카락에서 쓸 가닥만 골라 Patch로 옮긴다. pick(순번)이 참인 것만 남긴다.
        fn(점들) -> 점들 로 자르거나 옮길 수 있다. 자른 가닥은 뼈 무게를 머리로 모은다."""
        me = self.hair.data
        P, c = coords(me), comps(me)
        W = weights_of(self.hair)
        big = [i for i in np.unique(c) if (c == i).sum() >= 10]
        # 끝을 막는 작은 면은 가까운 큰 가닥에 붙인다
        cent = {i: P[c == i] for i in big}
        owner = {i: k for k, i in enumerate(big)}
        for i in np.unique(c):
            if i in owner:
                continue
            q = P[c == i].mean(0)
            owner[i] = owner[min(big, key=lambda b: np.min(np.linalg.norm(cent[b] - q, axis=1)))]
        uv = np.zeros((len(P), 2))
        layer = me.uv_layers[0].data
        for poly in me.polygons:
            for l, v in zip(poly.loop_indices, poly.vertices):
                uv[v] = layer[l].uv
        keep = np.array([bool(pick(owner[i])) for i in c])
        idx = np.where(keep)[0]
        remap = -np.ones(len(P), int)
        remap[idx] = np.arange(len(idx))
        faces = [tuple(remap[v] for v in p.vertices) for p in me.polygons if keep[p.vertices[0]]]
        q = P[idx].copy()
        flip = False
        w = [W[i] for i in idx]
        if fn:
            q, w, flip = fn(q, w)
        if flip:
            faces = [f[::-1] for f in faces]
        return q, faces, uv[idx], w

    def drop(self, ob):
        bpy.data.objects.remove(ob, do_unlink=True)

    # ---- 가린 몸 지우기 ------------------------------------------------------
    def trim(self, keep, drop_materials):
        """옷이 덮는 살갗과 바탕의 옷을 지운다. 옷을 못 불러와도 맨몸이 드러날 일이 없다."""
        import bmesh
        me = self.body.data
        gone = [i for i, m in enumerate(me.materials) if m and m.name.startswith(tuple(drop_materials))]
        skin = [i for i, m in enumerate(me.materials) if m and 'SKIN' in m.name]
        b = bmesh.new()
        b.from_mesh(me)
        bad = [f for f in b.faces if f.material_index in gone or (f.material_index in skin and not any(keep(v.co) for v in f.verts))]
        bmesh.ops.delete(b, geom=bad, context='FACES')
        b.to_mesh(me)
        b.free()
        me.update()

    # ---- 뼈 ---------------------------------------------------------------
    def bones(self, add, remove=()):
        """add: {이름: (부모, 머리, 꼬리)}. remove(이름)이 참이면 지운다."""
        bpy.context.view_layer.objects.active = self.arm
        bpy.ops.object.mode_set(mode='EDIT')
        eb = self.arm.data.edit_bones
        for b in list(eb):
            if callable(remove) and remove(b.name):
                eb.remove(b)
        import mathutils
        for n, (parent, head, tail) in add.items():
            b = eb.new(n)
            b.head, b.tail = head, tail
            b.parent = eb[parent]
            b.use_deform = True
        bpy.ops.object.mode_set(mode='OBJECT')
        have = set(self.arm.data.bones.keys())
        for ob in (self.body, self.face):
            for g in list(ob.vertex_groups):
                if g.name not in have:
                    ob.vertex_groups.remove(g)

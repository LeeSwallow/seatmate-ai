"""천 계산(CPU). 옷본을 몸 위에 올려 주름이 저절로 잡히게 한다."""
import hashlib
import os
import tempfile
import time

import bpy
import numpy as np

from .body import Tree, mesh_object, read_object

# 옷감의 성질: 무게, 늘어남, 접힘(클수록 주름이 크고 부드럽다)
FABRIC = {
    'tee': dict(mass=0.15, tension=12, bending=0.4, damp=8),
    'blouse': dict(mass=0.12, tension=15, bending=0.12, damp=6),
    'knit': dict(mass=0.3, tension=10, bending=1.5, damp=10),
    'wool': dict(mass=0.4, tension=25, bending=6.0, damp=15),
    'denim': dict(mass=0.4, tension=40, bending=8.0, damp=15),
    'leather': dict(mass=0.4, tension=30, bending=4.0, damp=15),
    'velvet': dict(mass=0.3, tension=20, bending=2.0, damp=12),
}
CACHE = os.path.join(tempfile.gettempdir(), 'seatmate_outfits')


def drape(q, colliders, fabric='tee', rest=None, shrink=None, frames=50, gravity=0.25, gap=0.003, air=2.0, hold=None, after=1, self_gap=0.0, stiff=1.0, quality=8, pressure=0.0):
    """q를 떨어뜨린 결과의 점 자리를 돌려준다.

    colliders: (점, 면) 또는 (점, 면, 'open'). open은 티셔츠처럼 뚫린 천이다. 가장자리 너머의 점은 파묻힌 것으로 보지 않는다
    rest: 재단한 크기(점 자리). 몸보다 길게 재단하면 남는 천이 주름이 된다
    shrink: 점마다 줄어드는 비율(고무단). hold: 점마다 붙잡는 정도(0~1)
    """
    sc = bpy.context.scene
    t0 = time.time()
    # 같은 계산은 다시 하지 않는다. 그림만 고칠 때 빠르다
    key = hashlib.sha1()
    for a in [q.P, q.F, rest, shrink, hold] + [x for c in colliders for x in c]:
        key.update(np.ascontiguousarray(a if a is not None else 0).tobytes())
    key.update(repr((FABRIC[fabric], frames, gravity, gap, air, after, self_gap, stiff, quality, pressure)).encode())
    kept = os.path.join(CACHE, key.hexdigest() + '.npy')
    if os.path.exists(kept):
        r = q.copy()
        r.P = np.load(kept)
        return r
    q = q.copy()
    for V, F, *kind in colliders:  # 처음부터 몸에 파묻힌 점은 밖으로 꺼낸다
        t = Tree(V, F)
        for _ in range(3):
            near, n, d = t.near(q.P)
            low = (d < gap) & (np.linalg.norm(q.P - near, axis=1) < 0.03)
            if kind:
                low &= np.linalg.norm(q.P - near - d[:, None] * n, axis=1) < 0.004
            q.P[low] = near[low] + n[low] * gap * 1.1
    made = []
    for V, F, *_ in colliders:
        c = mesh_object('collider', V, F)
        c.modifiers.new('c', 'COLLISION')
        c.collision.thickness_outer = gap
        c.collision.thickness_inner = 0.02
        c.collision.cloth_friction = 8
        made.append(c)
    o = mesh_object('cloth', q.P, q.F)
    made.append(o)
    m = o.modifiers.new('cloth', 'CLOTH')
    s, k = m.settings, m.collision_settings
    f = FABRIC[fabric]
    s.quality = quality
    s.mass = f['mass'] * 0.1
    s.tension_stiffness = s.compression_stiffness = f['tension']
    s.shear_stiffness = f['tension'] * 0.5
    s.bending_stiffness = f['bending']
    s.tension_damping = s.compression_damping = s.shear_damping = f['damp']
    s.bending_damping = 1.0
    s.air_damping = air
    s.effector_weights.gravity = gravity
    if pressure:
        s.use_pressure = True
        s.uniform_pressure_force = pressure
    k.use_collision, k.distance_min, k.collision_quality = True, gap, 4
    k.use_self_collision = self_gap > 0
    if self_gap:
        k.self_distance_min = self_gap
    if rest is not None:
        o.shape_key_add(name='Basis')
        key = o.shape_key_add(name='rest')
        key.data.foreach_set('co', np.asarray(rest, float).ravel())
        key.value = 0
        s.rest_shape_key = key
    if shrink is not None and np.any(np.abs(shrink) > 1e-6):
        g = o.vertex_groups.new(name='shrink')
        lo, hi = float(min(0, np.min(shrink))), float(np.max(shrink))
        span = max(hi - lo, 1e-6)
        for i, v in enumerate(shrink):
            g.add([i], float((v - lo) / span), 'REPLACE')
        s.vertex_group_shrink = 'shrink'
        s.shrink_min, s.shrink_max = lo, hi
    if hold is not None and np.any(hold > 0):
        g = o.vertex_groups.new(name='pin')
        for i in np.flatnonzero(hold > 0):
            g.add([int(i)], float(hold[i]), 'REPLACE')
        s.vertex_group_mass = 'pin'
        s.pin_stiffness = stiff
    m.point_cache.frame_start, m.point_cache.frame_end = 1, frames
    sc.frame_start, sc.frame_end = 1, frames
    for i in range(1, frames + 1):
        sc.frame_set(i)
    P, _ = read_object(o)
    for x in made:
        bpy.data.objects.remove(x)
    sc.frame_set(1)
    r = q.copy()
    r.P = P
    if after:
        r.P = r.smooth(after, 0.5)
    os.makedirs(CACHE, exist_ok=True)
    np.save(kept, r.P)
    moved = np.linalg.norm(P - q.P, axis=1)
    print(f'  천 {fabric}: 점 {len(P)}, {time.time() - t0:.1f}초, 움직임 평균 {moved.mean() * 1000:.1f}mm 최대 {moved.max() * 1000:.1f}mm')
    return r

import sys, os, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from engine.body import Body, mesh_object
from engine.top import Top, Frame
from engine import look
S = sys.argv[sys.argv.index('--') + 1]
t = time.time()
b = Body('D:/Workspace/Projects/Study-Companion/public/character.vrm')
print('body', time.time() - t); t = time.time()
fr = Frame(b)
skin = mesh_object('skin', b.skin_v, b.skin_f); skin.color = (0.95, 0.75, 0.65, 1); skin['wire'] = False
skin.data.polygons.foreach_set('use_smooth', [True] * len(skin.data.polygons))
for name, spec in {
    'tee': dict(ease=0.012, sleeve=lambda x: 0.012 + 0.006 * (x - .1) / .2, cuff_x=0.235, sleeve_rows=5, hem_z=0.86),
    'jacket': dict(ease=0.03, sleeve=lambda x: 0.026, hem_rows=2, cuff_rows=2, hem_z=0.845, hem_h=0.045, armhole_z=1.15, shoulder_x=0.112, sag=0.008, cuff_x=0.55, cuff_r=0.006, drop=0.02, rise=0.1, shoulder_ease=0.014,
        front=[(0.8, 0.035), (1.1, 0.035), (1.2, 0.04), (1.28, 0.045)], neck=dict(front=30, side=46, back=54, shape='u', top_z=1.25)),
}.items():
    top = Top(fr, **spec)
    print(name, time.time() - t); t = time.time()
    q = top.q
    env = mesh_object('env', top.env.V, top.env.F); env.color = (0.5, 0.7, 0.9, 1); env['wire'] = False
    o = look.show(q, name)
    look.shoot(f'{S}/{name}_env', [env, skin], views=(('f', 0, 0), ('b', 180, 0)), size=1.3)
    look.shoot(f'{S}/{name}_cage', [o, skin], size=1.3, wire=True)
    q2 = q.split(); q2 = q2.split()
    o2 = look.show(q2, name + '2')
    look.shoot(f'{S}/{name}_smooth', [o2, skin], size=1.0)
    env.hide_render = True

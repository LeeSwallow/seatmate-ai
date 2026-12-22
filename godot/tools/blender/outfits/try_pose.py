import sys, os, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from engine.body import Body, mesh_object
from engine import look, pose
S = sys.argv[sys.argv.index('--') + 1]
b = Body('D:/Workspace/Projects/Study-Companion/public/character.vrm')
rig = pose.Rig(b)
P = pose.to_app(b.V)
F = np.concatenate([b.part['SKIN'], b.part['Tops']])
for n in ('stand', 'typing', 'desk', 'raised', 'stretch', 'asleep'):
    m = pose.set_pose(rig, n)
    V, _ = pose.skin(P, b.W, b.bones, m)
    o = mesh_object(n, pose.to_blender(V), F); o.data.polygons.foreach_set('use_smooth', [True]*len(o.data.polygons))
    o.color = (.9,.75,.7,1)
    look.shoot(f'{S}/pose_{n}', [o], views=(('q', 40, 8), ('s', 90, 0)), at=(0, 0.1, 1.0), size=1.4)

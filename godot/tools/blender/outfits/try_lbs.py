import sys, os, time, pickle
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from engine.body import Body, mesh_object
from engine import look, pose, skin
from engine.quads import Quads
S = sys.argv[sys.argv.index('--') + 1]
b = Body('D:/Workspace/Projects/Study-Companion/public/character.vrm')
rig = pose.Rig(b)
G = []
for n in ('tee', 'jacket'):
    F, uvw, hi = pickle.load(open(f'{S}/{n}.pkl', 'rb'))
    q = Quads(hi.P[:len(uvw)], F, uvw, np.zeros(len(F)))
    G.append((n, q, skin.transfer(b, q)))
for n in ('stand', 'typing', 'raised', 'asleep'):
    m = pose.set_pose(rig, n)
    obs = []
    V, _ = pose.skin(pose.to_app(b.V), b.W, b.bones, m)
    o = mesh_object(n, pose.to_blender(V), b.part['SKIN']); o.color = (.95,.75,.65,1); obs.append(o)
    for g, q, W in G:
        V, _ = pose.skin(pose.to_app(q.P), W, b.bones, m)
        o = mesh_object(n, pose.to_blender(V), q.F); o.color = (.85,.85,.9,1) if g == 'tee' else (.35,.45,.65,1); obs.append(o)
    for o in obs: o.data.polygons.foreach_set('use_smooth', [True]*len(o.data.polygons))
    look.shoot(f'{S}/lbs_{n}', obs, views=(('q', 40, 8), ('s', 90, 0), ('b', 200, 10)), at=(0, 0.05, 1.12), size=0.95)

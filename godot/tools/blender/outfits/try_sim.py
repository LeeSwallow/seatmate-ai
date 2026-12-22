import sys, os, time
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from engine.body import Body, mesh_object, inflate
from engine.top import Top, Frame
from engine import look
from engine.sim import drape
S = sys.argv[sys.argv.index('--') + 1]
b = Body('D:/Workspace/Projects/Study-Companion/public/character.vrm')
fr = Frame(b)
skin = mesh_object('skin', b.skin_v, b.skin_f); skin.color = (0.95, 0.75, 0.65, 1); skin['wire'] = False
skin.data.polygons.foreach_set('use_smooth', [True] * len(skin.data.polygons))
top = Top(fr, ease=0.012, sleeve=lambda x: 0.012 + 0.006 * (x - .1) / .2, cuff_x=0.235, sleeve_rows=5, hem_z=0.86)
q = top.q.split().split()
rest = q.P.copy(); rest[:, 2] = 0.86 + (rest[:, 2] - .86) * 1.03
r = drape(q, [(b.closed_v, b.closed_f)], 'tee', rest=rest, frames=40)
import pickle; pickle.dump((top.q.split().F, top.q.split().uvw, r), open(S+'/tee.pkl','wb'))
look.shoot(f'{S}/sim_tee', [look.show(r, 't'), skin], size=0.8)
top = Top(fr, ease=0.03, sleeve=lambda x: 0.026, hem_rows=2, cuff_rows=2, hem_z=0.845, hem_h=0.045, armhole_z=1.15, shoulder_x=0.112, sag=0.008, cuff_x=0.55, cuff_r=0.006, drop=0.02, rise=0.1, shoulder_ease=0.014,
        front=[(0.8, 0.035), (1.1, 0.035), (1.2, 0.04), (1.28, 0.045)], neck=dict(front=30, side=46, back=54, shape='u', top_z=1.25))
q = top.q.split().split()
a, D, R, n, h, c, H, L = top.dim
U = np.abs(q.uvw)
rest = q.P.copy()
arm = np.clip(np.abs(rest[:, 0]) - 0.112, 0, None)
rest[:, 0] += np.sign(rest[:, 0]) * arm * 0.12
rest[:, 2] = np.where(U[:, 0] <= a, 0.845 + (rest[:, 2] - .845) * 1.05, rest[:, 2])
shrink = np.where(U[:, 2] <= h, 0.12, 0) + np.where(U[:, 0] >= a + L - c, 0.05, 0)
rim = q.is_border()
hold = np.where(rim & (U[:, 2] > h) & (U[:, 0] < 1), 0.6, 0.0) + np.where(rim & (U[:, 0] > a + L - 1), 1.0, 0) + np.where(rim & (U[:, 2] == H), 0.8, 0)
inner = inflate(b.closed_v, b.closed_f, np.where(np.abs(b.closed_v[:, 0]) < .5, 0.004, 0))
r = drape(q, [(inner, b.closed_f)], 'leather', rest=rest, shrink=shrink, hold=np.clip(hold, 0, 1), frames=60)
pickle.dump((top.q.split().F, top.q.split().uvw, r), open(S+'/jacket.pkl','wb'))
look.shoot(f'{S}/sim_jacket', [look.show(r, 'j'), skin], size=1.0)

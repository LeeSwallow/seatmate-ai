import sys, os, time, pickle, importlib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np
from engine.body import Body
from engine.top import Frame
S, name = sys.argv[sys.argv.index('--') + 1:][:2]
t = time.time()
b = Body('D:/Workspace/Projects/Study-Companion/public/character.vrm')
m = importlib.import_module('items.' + name)
g = m.build(Frame(b)); print('build', round(time.time() - t, 1)); t = time.time()
g.folder = S + '/out/' + g.id
g.layout(2048); print('layout', round(time.time() - t, 1)); t = time.time()
m.dress(g); print('dress', round(time.time() - t, 1)); print(g.size_of())
from engine import export
export.glb(g.folder + '/' + g.id + '.glb', g)
print('glb', os.path.getsize(g.folder + '/' + g.id + '.glb'))

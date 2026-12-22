"""시험 자세를 JSON으로 낸다: blender --background --python poses.py -- <낼 파일>"""
import json
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from engine.body import Body, CHARACTER
from engine.pose import Rig, set_pose

b = Body(CHARACTER)
rig = Rig(b)
out = {}
for name in ('stand', 'hips', 'typing', 'desk', 'raised', 'stretch', 'asleep'):
    set_pose(rig, name)
    out[name] = rig.dump()
json.dump(out, open(sys.argv[sys.argv.index('--') + 1], 'w', encoding='utf-8'), indent=1)
print('자세', len(out))

"""바탕 모델을 불러온다. 원본은 고치지 않고 복사본만 읽는다."""
import hashlib
import os
import shutil
import tempfile
import bpy

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
BASE = os.path.join(HERE, 'sources', 'VRM1_Constraint_Twist_Sample.vrm')
SHA = '12c2b97e95e700783a6a550dc0eee2d7880aeedccef9ae67bc4c5a2f0f2631a2'


def load(path=BASE, check=True):
    data = open(path, 'rb').read()
    if check and hashlib.sha256(data).hexdigest() != SHA:
        raise SystemExit('바탕 모델이 저작권을 확인한 파일과 다르다: ' + path)
    tmp = os.path.join(tempfile.mkdtemp(prefix='cast_'), 'base.glb')
    shutil.copyfile(path, tmp)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=tmp, bone_heuristic='TEMPERANCE', disable_bone_shape=True)
    new = [o for o in bpy.data.objects if o not in before]
    return new

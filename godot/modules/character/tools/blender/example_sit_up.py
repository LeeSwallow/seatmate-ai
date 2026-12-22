"""Blender에서 스크립트로 동작을 만드는 본보기: 자세 고쳐 앉기(sit_up).

blender --background --factory-startup --threads 4 --python example_sit_up.py -- <harin_rig.blend> <sit_up.glb>
"""
import math
import os
import sys

import bpy
from mathutils import Quaternion, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_rig  # noqa: E402

FPS = 24
# 초: {뼈: (숙이기, 왼쪽으로 돌기, 오른쪽으로 기울기)} 단위는 도. 어깨는 (으쓱, 뒤로, 0)
KEYS = {
    0.0: {},
    0.45: {"Spine": (5, 0, 2), "Chest": (4, 0, 0), "Neck": (5, 0, -1), "Head": (5, 0, -1), "ShoulderL": (3, 0, 0), "ShoulderR": (3, 0, 0)},
    1.05: {"Spine": (-5, 0, -1), "Chest": (-5, 0, 0), "UpperChest": (-3, 0, 0), "Neck": (3, 0, 0), "Head": (-1, 0, 0), "ShoulderL": (9, 7, 0), "ShoulderR": (9, 7, 0)},
    1.6: {"Spine": (-3, 0, 0), "Chest": (-4, 0, 0), "UpperChest": (-2, 0, 0), "Neck": (2, 0, 0), "Head": (1, 0, 0), "ShoulderL": (-4, 6, 0), "ShoulderR": (-4, 6, 0)},
    2.3: {"Spine": (-2, 0, 0), "Chest": (-2, 0, 0), "Head": (0, 0, 0), "ShoulderL": (0, 2, 0), "ShoulderR": (0, 2, 0)},
    3.0: {},
}
BONES = {"Spine": "J_Bip_C_Spine", "Chest": "J_Bip_C_Chest", "UpperChest": "J_Bip_C_UpperChest", "Neck": "J_Bip_C_Neck", "Head": "J_Bip_C_Head", "ShoulderL": "J_Bip_L_Shoulder", "ShoulderR": "J_Bip_R_Shoulder"}


def main(blend, out):
    bpy.ops.wm.open_mainfile(filepath=os.path.abspath(blend))
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    bones = arm.pose.bones
    # 캐릭터가 보는 방향을 어깨에서 구한다. 가져온 파일마다 앞이 다를 수 있다
    left = (bones[BONES["ShoulderL"]].bone.matrix_local.translation - bones[BONES["ShoulderR"]].bone.matrix_local.translation).normalized()
    up = (bones[BONES["Head"]].bone.matrix_local.translation - bones[BONES["Spine"]].bone.matrix_local.translation).normalized()
    front = left.cross(up).normalized()
    arm.animation_data_create()
    action = bpy.data.actions.new("sit_up")
    arm.animation_data.action = action
    for t, pose in KEYS.items():
        for name, bone in BONES.items():
            a, b, c = (math.radians(v) for v in pose.get(name, (0, 0, 0)))
            if name == "ShoulderL":
                q = Quaternion(front, -a) @ Quaternion(up, b)
            elif name == "ShoulderR":
                q = Quaternion(front, a) @ Quaternion(up, -b)
            else:
                q = Quaternion(left, a) @ Quaternion(up, b) @ Quaternion(front, c)
            pb = bones[bone]
            rest = pb.bone.matrix_local.to_quaternion()
            pb.rotation_mode = "QUATERNION"
            pb.rotation_quaternion = rest.inverted() @ q @ rest  # 뼈대 기준 회전을 뼈 기준으로 바꾼다
            pb.keyframe_insert("rotation_quaternion", frame=t * FPS)
    make_rig.write(arm, action, out)


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:]
    main(args[0], args[1])

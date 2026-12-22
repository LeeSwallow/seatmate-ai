"""Blender에서 동작을 만들 때 쓰는 파일을 준비하고, 만든 동작을 GLB로 내보낸다.

준비:   blender --background --factory-startup --threads 4 --python make_rig.py -- rig <character.vrm> <harin_rig.blend>
내보내기: blender --background --factory-startup --threads 4 --python make_rig.py -- export <harin_rig.blend> <내보낼폴더> [액션 이름 ...]

준비한 .blend를 열어 Pose Mode에서 열쇠를 찍고 저장한 뒤 내보내면, 액션마다 GLB가 하나씩 생긴다.
그 GLB를 modules/character/inbox에 넣고 tools/import_clip.gd를 돌리면 목록에 들어간다.
캐릭터 모델이 든 .blend는 남에게 나눠 주지 않는다(모델의 이용 조건).
"""
import os
import shutil
import sys
import tempfile

import bpy


def rig(vrm, out):
    """VRM은 속이 GLB라서 확장자만 바꾸면 Blender의 기본 가져오기로 열린다."""
    bpy.ops.wm.read_factory_settings(use_empty=True)
    with tempfile.TemporaryDirectory() as tmp:
        glb = os.path.join(tmp, "character.glb")
        shutil.copyfile(vrm, glb)
        bpy.ops.import_scene.gltf(filepath=glb, bone_heuristic="TEMPERANCE")
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    arm.name = "Harin"
    for action in list(bpy.data.actions):
        bpy.data.actions.remove(action)
    for bone in arm.pose.bones:
        bone.rotation_mode = "QUATERNION"
    bpy.context.scene.render.fps = 24
    bpy.ops.wm.save_as_mainfile(filepath=os.path.abspath(out), compress=True)
    print("준비했다:", out, "뼈", len(arm.data.bones), "개")


def export(blend, folder, names):
    bpy.ops.wm.open_mainfile(filepath=os.path.abspath(blend))
    os.makedirs(folder, exist_ok=True)
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    for action in list(bpy.data.actions):
        if names and action.name not in names:
            continue
        write(arm, action, os.path.join(folder, action.name + ".glb"))


def write(arm, action, path):
    """뼈대와 액션 하나만 내보낸다. 모델과 그림은 넣지 않는다."""
    data = arm.animation_data or arm.animation_data_create()
    data.action = action
    if hasattr(data, "action_slot") and data.action_slot is None and len(action.slots):
        data.action_slot = action.slots[0]
    start, end = action.frame_range
    bpy.context.scene.frame_start = int(start)
    bpy.context.scene.frame_end = max(int(round(end)), int(start) + 1)
    for o in bpy.context.view_layer.objects:
        o.select_set(o == arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.export_scene.gltf(
        filepath=os.path.abspath(path), export_format="GLB", use_selection=True,
        export_animations=True, export_animation_mode="ACTIVE_ACTIONS", export_force_sampling=True,
        export_skins=True, export_materials="NONE", export_morph=False, export_yup=True,
    )
    print("내보냈다:", path, os.path.getsize(path), "바이트")


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    if len(args) >= 3 and args[0] == "rig":
        rig(args[1], args[2])
    elif len(args) >= 3 and args[0] == "export":
        export(args[1], args[2], args[3:])
    else:
        print(__doc__)
        sys.exit(1)

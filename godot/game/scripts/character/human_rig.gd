class_name HumanRig
## T자로 섰을 때 모든 뼈의 회전이 0인 가상의 뼈대. three-vrm의 normalized bone과 같다.
## 웹의 자세 표와 사람 모션(motions.json)이 이 기준이라 숫자를 그대로 쓴다. 계산이 끝나면 apply가 실제 뼈대로 옮긴다.
## 위치와 방향은 모두 자리(seat) 좌표다. 앞이 +z, 하린의 왼쪽이 +x.

const BONES: Array[String] = [
	"Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "LeftEye", "RightEye",
	"LeftShoulder", "LeftUpperArm", "LeftLowerArm", "LeftHand",
	"LeftThumbMetacarpal", "LeftThumbProximal", "LeftThumbDistal",
	"LeftIndexProximal", "LeftIndexIntermediate", "LeftIndexDistal",
	"LeftMiddleProximal", "LeftMiddleIntermediate", "LeftMiddleDistal",
	"LeftRingProximal", "LeftRingIntermediate", "LeftRingDistal",
	"LeftLittleProximal", "LeftLittleIntermediate", "LeftLittleDistal",
	"RightShoulder", "RightUpperArm", "RightLowerArm", "RightHand",
	"RightThumbMetacarpal", "RightThumbProximal", "RightThumbDistal",
	"RightIndexProximal", "RightIndexIntermediate", "RightIndexDistal",
	"RightMiddleProximal", "RightMiddleIntermediate", "RightMiddleDistal",
	"RightRingProximal", "RightRingIntermediate", "RightRingDistal",
	"RightLittleProximal", "RightLittleIntermediate", "RightLittleDistal",
	"LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "RightUpperLeg", "RightLowerLeg", "RightFoot",
]

var root := Transform3D.IDENTITY # 자리에서 본 캐릭터의 위치와 방향
var local: Array[Quaternion] = [] # 부모에 대한 회전
var turn: Array[Quaternion] = [] # 자리 좌표의 회전
var spot := PackedVector3Array() # 자리 좌표의 위치
var parent := PackedInt32Array()
var _index := {}
var _offset := PackedVector3Array()
var _below: Array[PackedInt32Array] = [] # 자신과 그 아래의 뼈. 부모가 늘 먼저다
var _skeleton: Skeleton3D
var _bone := PackedInt32Array()
var _before: Array[Quaternion] = []
var _after: Array[Quaternion] = []

func _init(skeleton: Skeleton3D) -> void:
	_skeleton = skeleton
	var rest := PackedVector3Array()
	for name in BONES:
		var bone := skeleton.find_bone(name)
		if bone < 0:
			push_error("뼈가 없습니다: %s" % name)
			continue
		var i := local.size()
		_index[name] = i
		_bone.append(bone)
		# 이 목록에 있는 가장 가까운 윗뼈를 찾는다
		var up := skeleton.get_bone_parent(bone)
		while up >= 0 and not _index.has(skeleton.get_bone_name(up)):
			up = skeleton.get_bone_parent(up)
		var p: int = _index[skeleton.get_bone_name(up)] if up >= 0 else -1
		parent.append(p)
		var here := skeleton.get_bone_global_rest(bone)
		rest.append(here.origin)
		_offset.append(here.origin - (rest[p] if p >= 0 else Vector3.ZERO))
		local.append(Quaternion.IDENTITY)
		turn.append(Quaternion.IDENTITY)
		spot.append(here.origin)
		var above := Quaternion.IDENTITY
		if skeleton.get_bone_parent(bone) >= 0:
			above = skeleton.get_bone_global_rest(skeleton.get_bone_parent(bone)).basis.get_rotation_quaternion()
		_before.append(above.inverse())
		_after.append(above * skeleton.get_bone_rest(bone).basis.get_rotation_quaternion())
	for i in local.size():
		var below := PackedInt32Array([i])
		for k in range(i + 1, local.size()):
			if parent[k] in below:
				below.append(k)
		_below.append(below)

func id(name: String) -> int:
	return _index.get(name, -1)

func refresh(from := 0) -> void:
	for i in _below[from]:
		var p := parent[i]
		if p < 0:
			turn[i] = root.basis.get_rotation_quaternion() * local[i]
			spot[i] = root * _offset[i]
		else:
			turn[i] = turn[p] * local[i]
			spot[i] = spot[p] + turn[p] * _offset[i]

func turn_above(i: int) -> Quaternion:
	return turn[parent[i]]

func apply() -> void:
	for i in local.size():
		_skeleton.set_bone_pose_rotation(_bone[i], (_before[i] * local[i] * _after[i]).normalized())

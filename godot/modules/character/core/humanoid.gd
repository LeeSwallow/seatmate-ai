extends RefCounted
## 사람 뼈대의 이름표. Godot의 SkeletonProfileHumanoid 이름을 쓴다.
## 회전은 두 가지로 다룬다.
##   pose: Skeleton3D가 갖는 값
##   turn: T자로 선 자세가 0이고, 앞이 +Z, 왼쪽이 +X인 회전. VRM의 정규화된 뼈와 같아 사람이 숫자를 읽고 고치기 쉽다

const ARMS: Array[StringName] = [&"right", &"left"]
const FINGERS: Array[StringName] = [&"Index", &"Middle", &"Ring", &"Little"]
const JOINTS: Array[StringName] = [&"Proximal", &"Intermediate", &"Distal"]
const THUMB: Array[StringName] = [&"ThumbMetacarpal", &"ThumbProximal", &"ThumbDistal"]
const CORE: Array[StringName] = [&"Spine", &"Chest", &"UpperChest", &"Neck", &"Head"]

var skeleton: Skeleton3D
var index: Dictionary[StringName, int] = {}
var rest: Dictionary[int, Quaternion] = {} # T자에서 뼈가 보는 방향
var rest_inv: Dictionary[int, Quaternion] = {}
var up: Dictionary[int, Quaternion] = {} # 부모 뼈의 T자 방향
var up_inv: Dictionary[int, Quaternion] = {}


func _init(sk: Skeleton3D) -> void:
	skeleton = sk
	for name: StringName in all():
		var i := sk.find_bone(name)
		if i < 0:
			continue
		index[name] = i
		var q := sk.get_bone_global_rest(i).basis.get_rotation_quaternion()
		var parent := sk.get_bone_parent(i)
		var p := sk.get_bone_global_rest(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
		rest[i] = q
		rest_inv[i] = q.inverse()
		up[i] = p
		up_inv[i] = p.inverse()


## 동작의 층마다 보통 움직이는 부위
const PARTS := { full = ["hips", "legs", "core", "right", "left"], upper = ["core", "right", "left"], hands = ["right", "left"], head = ["head"], additive = ["core"] }

## 부위 이름을 뼈 이름으로 편다
static func bones_in(parts: Array) -> Array[StringName]:
	var out: Array[StringName] = []
	for p: String in parts:
		match p:
			"hips": out.append(&"Hips")
			"legs": out.append_array(legs())
			"core": out.append_array(CORE)
			"head": out.append_array([&"Neck", &"Head"] as Array[StringName])
			"shoulders": out.append_array([&"RightShoulder", &"LeftShoulder"] as Array[StringName])
			"right", "left":
				out.append_array(arm_bones(p))
				out.append_array(digits(p))
			"right_fingers", "left_fingers": out.append_array(digits(p.trim_suffix("_fingers")))
	return out


static func side(arm: StringName) -> String:
	return "Right" if arm == &"right" else "Left"


static func digits(arm: StringName) -> Array[StringName]:
	var out: Array[StringName] = []
	for j in THUMB:
		out.append(StringName(side(arm) + j))
	for f in FINGERS:
		for j in JOINTS:
			out.append(StringName(side(arm) + f + j))
	return out


static func arm_bones(arm: StringName) -> Array[StringName]:
	var s := side(arm)
	return [StringName(s + "Shoulder"), StringName(s + "UpperArm"), StringName(s + "LowerArm"), StringName(s + "Hand")]


static func legs() -> Array[StringName]:
	var out: Array[StringName] = []
	for s: String in ["Left", "Right"]:
		for b: String in ["UpperLeg", "LowerLeg", "Foot", "Toes"]:
			out.append(StringName(s + b))
	return out


static func all() -> Array[StringName]:
	var out: Array[StringName] = [&"Hips"]
	out.append_array(CORE)
	for arm in ARMS:
		out.append_array(arm_bones(arm))
		out.append_array(digits(arm))
	out.append_array(legs())
	out.append_array([&"LeftEye", &"RightEye"] as Array[StringName])
	return out


## VRM의 뼈 이름(leftUpperArm)을 Godot 이름(LeftUpperArm)으로 바꾼다
static func from_vrm(name: String) -> StringName:
	return StringName(name.left(1).to_upper() + name.substr(1))


func has(name: StringName) -> bool:
	return index.has(name)


func pose_from_turn(i: int, q: Quaternion) -> Quaternion:
	return (up_inv[i] * q * rest[i]).normalized()


func turn_from_pose(i: int, q: Quaternion) -> Quaternion:
	return (up[i] * q * rest_inv[i]).normalized()


func get_turn(i: int) -> Quaternion:
	return turn_from_pose(i, skeleton.get_bone_pose_rotation(i))


func set_turn(i: int, q: Quaternion) -> void:
	skeleton.set_bone_pose_rotation(i, pose_from_turn(i, q))


func spot(i: int) -> Vector3:
	return skeleton.get_bone_global_pose(i).origin


## 뼈가 지금 보는 방향(T자가 0)
func facing(i: int) -> Quaternion:
	return (skeleton.get_bone_global_pose(i).basis.get_rotation_quaternion() * rest_inv[i]).normalized()


func set_facing(i: int, q: Quaternion) -> void:
	var parent := skeleton.get_bone_parent(i)
	var p := skeleton.get_bone_global_pose(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
	skeleton.set_bone_pose_rotation(i, (p.inverse() * q * rest[i]).normalized())


## 월드 기준으로 더 돌린다
func spin(i: int, by: Quaternion) -> void:
	set_facing(i, by * facing(i))


## x는 숙이기, y는 왼쪽으로 돌기, z는 오른쪽으로 기울기(라디안). three.js의 XYZ 순서와 같다
static func euler(x: float, y := 0.0, z := 0.0) -> Quaternion:
	return Quaternion(Vector3.RIGHT, x) * Quaternion(Vector3.UP, y) * Quaternion(Vector3.BACK, z)

extends RefCounted
## 캐릭터 모듈 없이도 서 있는 모습을 만드는 작은 도구. 숨과 눈 깜빡임만 더한다.

const FINGERS := ["Index", "Middle", "Ring", "Little"]

var skeleton: Skeleton3D
var poses: Dictionary = {}
var current := "stand"
var hip_height := 0.0
var _rest: Dictionary[int, Quaternion] = {}
var _up_inv: Dictionary[int, Quaternion] = {}
var _now: Dictionary[int, Quaternion] = {}
var _want: Dictionary[int, Quaternion] = {}
var _hip := 0
var _drop := 0.0
var _clock := 0.0
var _wide := 0.09


func _init(sk: Skeleton3D) -> void:
	skeleton = sk
	poses = JSON.parse_string(FileAccess.get_file_as_string("res://modules/market/preview/poses.json"))
	poses.erase("_")
	_hip = sk.find_bone("Hips")
	hip_height = sk.get_bone_global_rest(_hip).origin.y if _hip >= 0 else 0.9
	take("stand", true)


func ok() -> bool:
	return _hip >= 0 and skeleton.find_bone("LeftUpperArm") >= 0


func take(name: String, at_once := false) -> void:
	if not poses.has(name):
		return
	current = name
	_want.clear()
	var pose: Dictionary = poses[name]
	for bone: String in pose.bones:
		_set_want(bone, pose.bones[bone])
	var grip: float = pose.get("grip", 0.2)
	for side: String in ["Left", "Right"]:
		var s := -1.0 if side == "Left" else 1.0
		for i in FINGERS.size():
			for joint: String in ["Proximal", "Intermediate", "Distal"]:
				_set_want(side + FINGERS[i] + joint, [0, 0, s * grip * (62.0 + i * 8.0)])
		_set_want(side + "ThumbProximal", [0, -s * 12.0 * grip, 0])
	if at_once:
		_now = _want.duplicate()
		_drop = _seat_drop()
		_write(0.0)


func _set_want(bone: String, deg: Array) -> void:
	var i := skeleton.find_bone(bone)
	if i < 0:
		return
	if not _rest.has(i):
		_rest[i] = skeleton.get_bone_global_rest(i).basis.get_rotation_quaternion()
		var p := skeleton.get_bone_parent(i)
		_up_inv[i] = skeleton.get_bone_global_rest(p).basis.get_rotation_quaternion().inverse() if p >= 0 else Quaternion.IDENTITY
	_want[i] = turn(deg)


static func turn(deg: Array) -> Quaternion:
	return Quaternion(Vector3.RIGHT, deg_to_rad(deg[0])) * Quaternion(Vector3.UP, deg_to_rad(deg[1])) * Quaternion(Vector3.BACK, deg_to_rad(deg[2]))


func _seat_drop() -> float:
	var seat: float = poses[current].get("seat", 0.0)
	return hip_height - seat - _wide if seat > 0.0 else 0.0


## motion이 false면 숨과 흔들기를 멈춘다
func step(dt: float, motion: bool) -> void:
	_clock += dt if motion else 0.0
	var k := 1.0 - exp(-dt * 9.0) if motion else 1.0
	for i in _rest:
		var to: Quaternion = _want.get(i, Quaternion.IDENTITY)
		_now[i] = (_now.get(i, Quaternion.IDENTITY) as Quaternion).slerp(to, k)
	_drop = lerpf(_drop, _seat_drop(), k)
	_write(1.0 if motion else 0.0)


func _write(life: float) -> void:
	var swing: Dictionary = poses[current].get("swing", {})
	for i in _now:
		var q := _now[i]
		var name := skeleton.get_bone_name(i)
		if swing.has(name):
			var w: Array = swing[name]
			q = q * turn([w[0], w[1], w[2] * sin(_clock * TAU * w[3])]) if life > 0.0 else q
		skeleton.set_bone_pose_rotation(i, (_up_inv[i] * q * _rest[i]).normalized())
	for part: Array in [["Chest", 0.9, 0.0], ["Neck", -0.5, 0.8], ["Head", 0.4, 1.7]]:
		var i := skeleton.find_bone(part[0])
		if i >= 0 and not _now.has(i):
			_rest[i] = skeleton.get_bone_global_rest(i).basis.get_rotation_quaternion()
			_up_inv[i] = skeleton.get_bone_global_rest(skeleton.get_bone_parent(i)).basis.get_rotation_quaternion().inverse()
			_now[i] = Quaternion.IDENTITY
		if i >= 0:
			var breath := turn([part[1] * sin(_clock * 1.5 + part[2]) * life, 0.6 * sin(_clock * 0.41 + part[2]) * life, 0])
			skeleton.set_bone_pose_rotation(i, (_up_inv[i] * _now[i] * breath * _rest[i]).normalized())
	var hip := skeleton.get_bone_rest(_hip).origin
	hip.y -= _drop
	skeleton.set_bone_pose_position(_hip, hip)


## 0~1. 눈 깜빡임. 3~5초에 한 번
func blink(motion: bool) -> float:
	if not motion:
		return 0.0
	var at := fmod(_clock + 1.1 * sin(_clock * 0.37), 4.2)
	return clampf(1.0 - absf(at - 0.09) / 0.09, 0.0, 1.0)

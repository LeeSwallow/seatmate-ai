extends RefCounted
## 사람 뼈대에 정해 둔 자세를 놓는다. 옷을 살필 때만 쓴다(움직임은 캐릭터 모듈의 일이다).
## 자세 표(data/poses.json)의 회전은 T자로 섰을 때 0이고, 앞이 +Z, 하린의 왼쪽이 +X다.
## game/scripts/character/human_rig.gd와 같은 기준이라 같은 셈으로 실제 뼈에 옮긴다.
## 표는 tools/blender/outfits/poses.py가 만든다. 옷을 만들 때 살피는 자세와 같다.

const FILE := "res://modules/wardrobe/data/poses.json"
const FINGERS := ["Index", "Middle", "Ring", "Little"]
## 자세마다 손을 쥐는 정도(0 펴기, 1 주먹)와 앉았는지
const LOOK := {
	"stand": { grip = 0.32, seated = false },
	"hips": { grip = 0.3, seated = false },
	"raised": { grip = 0.18, seated = false },
	"typing": { grip = 0.22, seated = true },
	"desk": { grip = 0.25, seated = true },
	"stretch": { grip = 0.2, seated = true },
	"asleep": { grip = 0.4, seated = true },
}
## 앉으면 엉덩이가 놓이는 높이. game/scripts/character/character.gd의 SEAT_HEIGHT와 같다
const SEAT_HEIGHT := 0.605

var skeleton: Skeleton3D
var poses: Dictionary = {}
var current := ""


func _init(sk: Skeleton3D, file := FILE) -> void:
	skeleton = sk
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	poses = read if read is Dictionary else {}
	poses.erase("_")


func has(name: String) -> bool:
	return poses.has(name)


func seated(name: String) -> bool:
	return LOOK.get(name, {}).get("seated", false)


## 엉덩이 뼈가 T자로 섰을 때의 높이
func hip_height() -> float:
	return skeleton.get_bone_global_rest(skeleton.find_bone("Hips")).origin.y


## 앉은 자세라면 캐릭터를 이만큼 내린다(자리 좌표의 y)
func drop(name: String) -> float:
	return SEAT_HEIGHT - hip_height() if seated(name) else 0.0


## 자세를 놓는다. 모르는 자세면 false
func take(name: String) -> bool:
	if not poses.has(name):
		return false
	current = name
	skeleton.reset_bone_poses()
	var turn: Dictionary = poses[name].get("turn", {})
	for bone: String in turn:
		var q: Array = turn[bone]
		_turn(bone, Quaternion(q[0], q[1], q[2], q[3]).normalized())
	var grip: float = LOOK.get(name, {}).get("grip", 0.25)
	for side: String in ["Left", "Right"]:
		var s := -1.0 if side == "Left" else 1.0
		for i in FINGERS.size():
			var bend := deg_to_rad(grip * (58.0 + i * 9.0))
			for joint: String in ["Proximal", "Intermediate", "Distal"]:
				_turn(side + FINGERS[i] + joint, Quaternion(Vector3.BACK, s * bend * (1.0 if joint == "Proximal" else 0.85)))
		# 엄지는 T자에서 옆으로 벌어져 있다. 검지 쪽으로 모으고 손바닥 쪽으로 조금 굽힌다
		_turn(side + "ThumbMetacarpal", Quaternion(Vector3.UP, -s * deg_to_rad(38.0)) * Quaternion(Vector3.RIGHT, deg_to_rad(22.0)))
		_turn(side + "ThumbProximal", Quaternion(Vector3.UP, -s * deg_to_rad(12.0 + 20.0 * grip)))
		_turn(side + "ThumbDistal", Quaternion(Vector3.UP, -s * deg_to_rad(10.0 + 25.0 * grip)))
	return true


## 회전(T자 기준) → 실제 뼈의 회전
func _turn(bone: String, q: Quaternion) -> void:
	var i := skeleton.find_bone(bone)
	if i < 0:
		return
	var up := skeleton.get_bone_parent(i)
	var above := skeleton.get_bone_global_rest(up).basis.get_rotation_quaternion() if up >= 0 else Quaternion.IDENTITY
	var mine := skeleton.get_bone_global_rest(i).basis.get_rotation_quaternion()
	skeleton.set_bone_pose_rotation(i, (above.inverse() * q * mine).normalized())

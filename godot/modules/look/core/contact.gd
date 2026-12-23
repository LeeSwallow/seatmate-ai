extends MeshInstance3D
## 닿는 그림자. 책상 위의 손과 팔 아래를 어둡게 한다. 셈은 shaders/contact.gdshader
##   var contact := Contact.new(HANDS, Vector2(0.9, 0.5))
##   contact.position = 책상 윗면의 가운데    contact.follow(뼈대)
## 뼈의 자리만 읽으므로 어떤 인물, 어떤 옷, 어떤 동작에서도 따로 맞출 것이 없다.

const Tone := preload("tone.gd")

## [시작 뼈, 끝 뼈, 반지름, 세기, 끝을 늘리는 길이]
const HANDS := [
	["LowerArm", "Hand", 0.034, 0.9, 0.0], ["Hand", "MiddleProximal", 0.024, 1.0, 0.0],
	["Hand", "IndexProximal", 0.017, 0.7, 0.0], ["Hand", "LittleProximal", 0.017, 0.7, 0.0],
	["IndexProximal", "IndexIntermediate", 0.009, 1.0, 0.0], ["IndexIntermediate", "IndexDistal", 0.008, 1.0, 0.018],
	["MiddleProximal", "MiddleIntermediate", 0.009, 1.0, 0.0], ["MiddleIntermediate", "MiddleDistal", 0.008, 1.0, 0.018],
	["RingProximal", "RingIntermediate", 0.009, 1.0, 0.0], ["RingIntermediate", "RingDistal", 0.008, 1.0, 0.018],
	["LittleProximal", "LittleIntermediate", 0.008, 1.0, 0.0], ["LittleIntermediate", "LittleDistal", 0.007, 1.0, 0.016],
	["ThumbProximal", "ThumbDistal", 0.010, 1.0, 0.018],
]

var lift := 0.0012 # 면에서 띄우는 높이. 같은 높이에 두면 깜빡인다
var _skeleton: Skeleton3D
var _parts: Array = []
var _mat := ShaderMaterial.new()


func _init(parts: Array, size: Vector2) -> void:
	name = "Contact"
	_parts = parts
	var plane := PlaneMesh.new()
	plane.size = size
	mesh = plane
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var set_: Dictionary = Tone.data().contact
	_mat.shader = preload("../shaders/contact.gdshader")
	_mat.set_shader_parameter("half_size", size / 2)
	_mat.set_shader_parameter("color", Color(set_.color))
	_mat.set_shader_parameter("strength", set_.strength)
	_mat.set_shader_parameter("reach", set_.reach)
	material_override = _mat


func follow(skeleton: Skeleton3D) -> void:
	if _skeleton and _skeleton.skeleton_updated.is_connected(_measure):
		_skeleton.skeleton_updated.disconnect(_measure)
	_skeleton = skeleton
	if skeleton:
		skeleton.skeleton_updated.connect(_measure)
		_measure()


func _measure() -> void:
	if not is_inside_tree() or not is_instance_valid(_skeleton) or not _skeleton.is_inside_tree() or not is_visible_in_tree():
		return
	var into := global_transform.affine_inverse() * _skeleton.global_transform
	var from: Array[Vector4] = []
	var to: Array[Vector4] = []
	for side: String in ["Left", "Right"]:
		for p: Array in _parts:
			var a := _skeleton.find_bone(side + p[0])
			var b := _skeleton.find_bone(side + p[1])
			if a < 0 or b < 0:
				continue
			var start := into * _skeleton.get_bone_global_pose(a).origin
			var end := into * _skeleton.get_bone_global_pose(b).origin
			if p[4] > 0.0:
				end += (end - start).normalized() * p[4]
			if minf(start.y, end.y) - p[2] > float(Tone.data().contact.reach):
				continue # 면에서 멀리 떨어진 것은 보내지 않는다
			from.append(Vector4(start.x, start.y, start.z, p[2]))
			to.append(Vector4(end.x, end.y, end.z, p[3]))
	_mat.set_shader_parameter("count", mini(from.size(), 32))
	if not from.is_empty():
		_mat.set_shader_parameter("from", from)
		_mat.set_shader_parameter("to", to)

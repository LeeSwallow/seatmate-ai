extends Node3D
## 자리에 앉은 하린. 진짜 몸짓은 캐릭터 모듈이 맡고, 여기서는 소품과 나란히 보려고 앉혀 두기만 한다.

func _init() -> void:
	var model: Node3D = (load("res://avatar/character.vrm") as PackedScene).instantiate()
	add_child(model)
	rotation.y = PI / 2
	var s: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var hips := s.find_bone("Hips")
	var rest := s.get_bone_global_rest(hips).origin
	model.position = Vector3(0, 0.50 - rest.y, -0.06)
	for side: float in [1.0, -1.0]:
		var l := "Left" if side > 0 else "Right"
		_turn(s, l + "UpperLeg", Vector3(1, 0, 0), -86)
		_turn(s, l + "LowerLeg", Vector3(1, 0, 0), 84)
		_turn(s, l + "UpperArm", Vector3(0, 0, 1), -66 * side)
		_turn(s, l + "UpperArm", Vector3(1, 0, 0), -34)
		_turn(s, l + "LowerArm", Vector3(1, 0, 0), -58)
		_turn(s, l + "LowerArm", Vector3(0, 1, 0), -28 * side)
		_turn(s, l + "Hand", Vector3(1, 0, 0), 14)
	_turn(s, "Head", Vector3(1, 0, 0), 10)
	_turn(s, "Neck", Vector3(0, 1, 0), -14)


## 몸통 기준의 축으로 돌린다
func _turn(s: Skeleton3D, bone: String, axis: Vector3, degrees: float) -> void:
	var i := s.find_bone(bone)
	if i < 0:
		push_warning("뼈 없음: %s" % bone)
		return
	var now := s.get_bone_global_pose(i)
	var up := s.get_bone_parent(i)
	var turned := Basis(axis, deg_to_rad(degrees)) * now.basis
	s.set_bone_pose_rotation(i, (s.get_bone_global_pose(up).basis.inverse() * turned).get_rotation_quaternion())

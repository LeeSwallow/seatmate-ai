extends RefCounted
## 관절이 접히는 만큼 옷의 바로잡는 모양을 켠다. 뼈만 따라가면 어깨와 팔꿈치, 앉은 무릎의 천이 눌리거나 뜬다.

var _node: MeshInstance3D
var _rig: Skeleton3D
var _shapes := [] # [번호, 종류, 뼈, 윗뼈, 방향]

func _init(node: MeshInstance3D, rig: Skeleton3D) -> void:
	_node = node
	_rig = rig

func follow() -> void:
	pass

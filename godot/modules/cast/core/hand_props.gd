extends RefCounted
## 손에 드는 간단한 물건. 자세에 적힌 것만 보인다(postures.json의 prop, 쥔 모양 pen).

var _sk: Skeleton3D
var _made: Dictionary[String, Node3D] = {}


func _init(sk: Skeleton3D) -> void:
	_sk = sk


func show_for(posture: String, data: Dictionary) -> void:
	var p: Dictionary = data.postures[posture]
	var want: Array[String] = []
	if p.has("prop"):
		want.append(p.prop)
	if p.right.get("grip", "") == "pen":
		want.append("pen")
	for k: String in _made:
		_made[k].visible = k in want
	for k: String in want:
		if not _made.has(k):
			var made := _make(k)
			if made:
				_made[k] = made


func _make(kind: String) -> Node3D:
	match kind:
		"pen":
			var hold := _hang("RightHand")
			var pen := MeshInstance3D.new()
			var c := CylinderMesh.new()
			c.top_radius = 0.0038
			c.bottom_radius = 0.0012
			c.height = 0.135
			c.radial_segments = 8
			c.rings = 1
			pen.mesh = c
			pen.material_override = _paint(Color("#3a4a63"))
			hold.add_child(pen)
			var tip := Vector3(-0.098, -0.060, 0.016)
			var tail := Vector3(-0.036, 0.048, 0.046)
			pen.transform = _in_hand("RightHand", _along((tail - tip).normalized()), tip + (tail - tip).normalized() * 0.0675)
			return hold
		"folder":
			var hold := _hang("LeftHand")
			var board := Node3D.new()
			hold.add_child(board)
			board.transform = _in_hand("LeftHand", Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN), Vector3(0.105, -0.024, 0.040))
			for i in 2:
				var leaf := MeshInstance3D.new()
				var b := BoxMesh.new()
				b.size = Vector3(0.226, 0.305, 0.010 if i == 0 else 0.006)
				leaf.mesh = b
				leaf.material_override = _paint(Color("#5d7a86") if i == 0 else Color("#efe9dd"))
				leaf.position = Vector3(0, 0, 0) if i == 0 else Vector3(0.004, 0.003, 0.0025)
				if i == 1:
					b.size = Vector3(0.215, 0.297, 0.0085)
				board.add_child(leaf)
			return hold
	return null


func _hang(bone: String) -> Node3D:
	var b := BoneAttachment3D.new()
	_sk.add_child(b)
	b.bone_name = bone
	return b


## 손목에서 잰 자리(T자 자세 기준: 오른손은 -X로 뻗고 손바닥이 아래)를 손뼈 기준으로 바꾼다
func _in_hand(bone: String, turn: Basis, at: Vector3) -> Transform3D:
	var rest := _sk.get_bone_global_rest(_sk.find_bone(bone)).basis.orthonormalized().inverse()
	return Transform3D(rest * turn, rest * at)


static func _along(y: Vector3) -> Basis:
	var x := y.cross(Vector3.BACK).normalized()
	return Basis(x, y, x.cross(y))


func _paint(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.7
	return m

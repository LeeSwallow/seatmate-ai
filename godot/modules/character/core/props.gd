extends RefCounted
## 손에 드는 물건. data/props.json에 적힌 단순한 모양을 쓸 때 만들고, 놓으면 치운다.
## 본 앱에 더 좋은 모델이 있으면 replace()로 바꿔 끼운다. 원점과 방향은 표의 설명을 따른다.

const Humanoid := preload("humanoid.gd")

var table: Dictionary
var body: Humanoid
var _scenes: Dictionary[String, PackedScene] = {}
var _held: Dictionary[String, Node3D] = {} # "right/pen" → 노드
var _users: Dictionary[String, int] = {} # 같은 물건을 쓰는 동작의 수. 쓰던 펜을 이어받을 때 사라지지 않게 센다
var _materials: Dictionary[String, StandardMaterial3D] = {}


func _init(humanoid: Humanoid, path: String) -> void:
	body = humanoid
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	table = data if data is Dictionary else {}


func replace(id: String, scene: PackedScene) -> void:
	_scenes[id] = scene


func hold(id: String, hand: String) -> Node3D:
	var key := hand + "/" + id
	if not table.has(id):
		return null
	_users[key] = _users.get(key, 0) + 1
	if _held.has(key):
		return _held[key]
	var spec: Dictionary = table[id]
	var grip: Dictionary = spec.hold.get(hand, _mirror(spec.hold.get("right" if hand == "left" else "left", {})))
	var at := BoneAttachment3D.new()
	at.name = "Prop_%s_%s" % [hand, id]
	body.skeleton.add_child(at)
	var bone: int = body.index[StringName(Humanoid.side(hand) + "Hand")]
	at.bone_idx = bone
	var item: Node3D = _scenes[id].instantiate() if _scenes.has(id) else build(spec)
	var spot: Array = grip.get("at", [0, 0, 0])
	var basis := _basis(grip.get("axis", [0, 1, 0]), grip.get("front", [0, 0, 1]))
	item.transform = Transform3D(Basis(body.rest_inv[bone])) * Transform3D(basis, Vector3(spot[0], spot[1], spot[2]))
	at.add_child(item)
	_held[key] = at
	return at


func drop(id: String, hand: String) -> void:
	var key := hand + "/" + id
	if not _held.has(key):
		return
	_users[key] -= 1
	if _users[key] <= 0:
		_held[key].queue_free()
		_held.erase(key)
		_users.erase(key)


func drop_all() -> void:
	for key: String in _held.keys():
		_held[key].queue_free()
	_held.clear()
	_users.clear()


func holding() -> Array[String]:
	return _held.keys()


## 물건의 위(+Y)가 갈 방향(axis)과 앞(+Z)이 갈 방향(front)으로 회전을 만든다
static func _basis(axis: Array, front: Array) -> Basis:
	var y := Vector3(axis[0], axis[1], axis[2]).normalized()
	var x := y.cross(Vector3(front[0], front[1], front[2])).normalized()
	return Basis(x, y, x.cross(y))


static func _mirror(grip: Dictionary) -> Dictionary:
	var out := grip.duplicate(true)
	for k: String in ["at", "axis", "front"]:
		if out.has(k):
			out[k][0] = -float(out[k][0])
	return out


## 표에 적힌 모양(box, cylinder, cone, ring)으로 물건을 만든다
func build(spec: Dictionary) -> Node3D:
	var root := Node3D.new()
	for p: Dictionary in spec.get("parts", []):
		var m := MeshInstance3D.new()
		var s: Array = p.size
		match p.shape:
			"box":
				var box := BoxMesh.new()
				box.size = Vector3(s[0], s[1], s[2])
				m.mesh = box
			"cylinder", "cone":
				var tube := CylinderMesh.new()
				tube.top_radius = s[0]
				tube.bottom_radius = s[1]
				tube.height = s[2]
				tube.radial_segments = 20
				tube.rings = 1
				m.mesh = tube
			"ring":
				var ring := TorusMesh.new()
				ring.inner_radius = s[0]
				ring.outer_radius = s[1]
				ring.rings = 16
				ring.ring_segments = 8
				m.mesh = ring
		m.material_override = _paint(p.get("color", "#ffffff"), float(p.get("rough", 0.6)))
		var at: Array = p.get("at", [0, 0, 0])
		m.position = Vector3(at[0], at[1], at[2])
		var turn: Array = p.get("turn", [0, 0, 0])
		m.rotation_degrees = Vector3(turn[0], turn[1], turn[2])
		root.add_child(m)
	return root


func _paint(color: String, rough: float) -> StandardMaterial3D:
	var key := "%s/%s" % [color, rough]
	if not _materials.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(color)
		m.roughness = rough
		_materials[key] = m
	return _materials[key]

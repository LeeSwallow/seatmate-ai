class_name DeskSet
extends Node3D
## 책상 위 물건 한 벌. 자리 좌표의 노드(앉은 사람의 앞이 +z) 아래에 붙인다.
##
##   var desk := DeskSet.new()
##   seat.add_child(desk)
##   desk.open("campus")
##   await desk.opened
##   desk.tablet("my_tablet").set_page(viewport.get_texture())
##
## 목록과 배치만 먼저 읽고 모델과 그림은 뒤에서 불러온다. 하나가 빠져도 나머지는 그대로 놓인다.

signal opened(missing: PackedStringArray)

const SOFT := 0.55 ## 닿은 자리 그늘의 진하기
const PER_FRAME := 6 ## 한 프레임에 놓는 물건 수. 놓는 순간 끊기지 않게 한다

## LOD0에서 LOD1로 바뀌는 거리의 배율. 낮은 사양에서는 0.6 정도로 줄인다
var detail := 1.0:
	set(value):
		detail = maxf(value, 0.1)
		for node: Node in _nodes.values():
			_set_ranges(node)
var place := ""
var catalog: Dictionary
var layout: Dictionary

var _base: String = (get_script() as Script).resource_path.get_base_dir()
var _nodes := {} # id -> Node3D 또는 TabletRig
var _items := {} # id -> 배치
var _waiting := {} # 경로 -> 참
var _loaded := {} # 경로 -> Resource
var _queue: Array = []
var _missing := PackedStringArray()
var _materials := {}
var _shadow_quad := PlaneMesh.new()

func _init() -> void:
	catalog = _read("catalog.json")
	layout = _read("layout.json")
	_shadow_quad.size = Vector2.ONE
	set_process(false)

## 장소의 물건을 모두 불러온다. 끝나면 opened가 나온다. 앞의 장소는 먼저 놓는다
func open(where: String) -> void:
	close()
	place = where
	_queue = (layout.get("sets", {}).get(where, {}).get("items", []) as Array).duplicate()
	for item: Dictionary in _queue:
		_items[item.id] = item
		var info: Dictionary = catalog.get("props", {}).get(item.prop, {})
		if info.is_empty():
			continue
		_ask(info.file)
		_ask(_material_path(info, item))
		for slot: String in info.get("slots", []):
			_ask(_page_path(slot, item))
	_ask("screen.gdshader")
	_ask("contact.gdshader")
	set_process(true)

## 불러온 것을 모두 놓는다
func close() -> void:
	set_process(false)
	for node: Node in _nodes.values():
		if is_instance_valid(node):
			node.queue_free()
	for path: String in _waiting: # 부른 것은 받아야 메모리에 남지 않는다
		ResourceLoader.load_threaded_get(path)
	for list: Variant in [_nodes, _items, _waiting, _loaded, _queue, _materials]:
		list.clear()
	_missing.clear()
	place = ""

func item(id: String) -> Node3D:
	return _nodes.get(id)

func tablet(id := "my_tablet") -> TabletRig:
	return _nodes.get(id) as TabletRig

## 물건의 화면 면(휴대폰, 회사 모니터). 태블릿은 tablet(id).set_page를 쓴다
func set_page(id: String, texture: Texture2D) -> void:
	var node: Node3D = _nodes.get(id)
	if node is TabletRig:
		(node as TabletRig).set_page(texture)
	elif node and node.has_meta("glass"):
		var glass: ShaderMaterial = node.get_meta("glass")
		glass.set_shader_parameter("page", texture)
		glass.set_shader_parameter("mipmapped", texture is CompressedTexture2D)

## 물건을 숨기거나 보인다. 손에 든 물건은 책상에서 숨긴다
func show_item(id: String, on: bool) -> void:
	if _nodes.has(id):
		(_nodes[id] as Node3D).visible = on

## 배치 파일의 자리로 돌린다
func put_back(id: String) -> void:
	var data: Dictionary = _items.get(id, {})
	if _nodes.has(id) and data.has("at"):
		(_nodes[id] as Node3D).transform = _spot(data)

## 물건이 놓인 자리(자리 좌표). 손을 뻗을 곳을 정할 때 쓴다
func spot(id: String) -> Vector3:
	var data: Dictionary = _items.get(id, {})
	return _spot(data).origin if data.has("at") else Vector3.ZERO

## 배치 파일에 적은 카메라. { transform: 세계 좌표, fov, pose }
func camera_for(shot: String) -> Dictionary:
	var c: Variant = layout.get("cameras", {}).get(shot)
	if not c is Dictionary:
		return {}
	var rig := tablet(c.tablet)
	if rig == null:
		return {}
	var now := rig.pose
	rig.pose = c.pose # 접히는 중이어도 다 접힌 뒤의 자리를 준다
	var at := rig.view(c.fov, c.fill, c.low, c.tip)
	rig.pose = now
	return { transform = at, fov = float(c.fov), pose = float(c.pose) }

## 책상 위의 높이. 손끝과 손목이 물건에 파묻히지 않게 한다. x, z는 자리 좌표
func ground_at(x: float, z: float) -> float:
	var top := 0.0
	for id: String in _items:
		var data: Dictionary = _items[id]
		var info: Dictionary = catalog.get("props", {}).get(data.prop, {})
		if not data.has("at") or info.is_empty() or not (_nodes.get(id) as Node3D) or not _nodes[id].visible:
			continue
		var p := _spot(data).affine_inverse() * Vector3(x, 0, z)
		var size: Array = info.get("ground_mm", info.size_mm)
		var foot: Array = info.foot_center
		if absf(p.x - foot[0]) < size[0] / 2000.0 and absf(p.z - foot[1]) < size[2] / 2000.0:
			top = maxf(top, _spot(data).origin.y - layout.desk_height + size[1] / 1000.0)
	return layout.desk_height + top

# ---------- 불러오기 ----------
func _read(file: String) -> Dictionary:
	var text := FileAccess.get_file_as_string(_base.path_join(file))
	var data: Variant = JSON.parse_string(text) if text else null
	if data is Dictionary:
		return data
	push_warning("책상: %s을 읽지 못했다" % file)
	return {}

func _ask(file: String) -> void:
	var path := _base.path_join(file)
	if file.is_empty() or _waiting.has(path) or _loaded.has(path):
		return
	if not ResourceLoader.exists(path):
		if not _missing.has(file):
			_missing.append(file)
		return
	if ResourceLoader.load_threaded_request(path) == OK:
		_waiting[path] = true

func _process(_delta: float) -> void:
	for path: String in _waiting.keys():
		match ResourceLoader.load_threaded_get_status(path):
			ResourceLoader.THREAD_LOAD_LOADED:
				_loaded[path] = ResourceLoader.load_threaded_get(path)
				_waiting.erase(path)
			ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				_missing.append(path.trim_prefix(_base + "/"))
				_waiting.erase(path)
	if not _waiting.is_empty():
		return
	for i in mini(PER_FRAME, _queue.size()):
		_put(_queue.pop_front())
	if _queue.is_empty():
		set_process(false)
		if not _missing.is_empty():
			push_warning("책상: 없는 것 %s" % ", ".join(_missing))
		_done.call_deferred() # 받는 쪽이 곧바로 close()를 불러도 되게 한 박자 늦춘다

func _done() -> void:
	opened.emit(_missing)

func _get_loaded(file: String) -> Resource:
	return _loaded.get(_base.path_join(file))

func _material_path(info: Dictionary, data: Dictionary) -> String:
	var name: String = info.atlas
	if data.has("owner"):
		name += "_" + str(data.owner)
	elif info.get("double_sided", false):
		name += "_double"
	return "materials/%s.tres" % name

func _page_path(slot: String, data: Dictionary) -> String:
	match slot:
		"tablet_screen": return "textures/desk_screen_%s.png" % data.get("owner", "mine")
		"phone_screen": return "textures/desk_screen_phone.png"
		"monitor_screen": return "textures/desk_screen_office.png"
	return ""

# ---------- 놓기 ----------
func _spot(data: Dictionary) -> Transform3D:
	var at: Array = data.at
	var lift: float = at[1] if at.size() > 2 else 0.0
	return Transform3D(Basis(Vector3.UP, PI + deg_to_rad(data.get("turn", 0.0))), Vector3(at[0], layout.desk_height + lift, at[-1]))

func _put(data: Dictionary) -> void:
	var info: Dictionary = catalog.get("props", {}).get(data.prop, {})
	if info.is_empty():
		_missing.append(data.prop)
		return
	var scene := _get_loaded(info.file) as PackedScene
	var node: Node3D
	if data.prop == "tablet":
		var rig := TabletRig.new()
		rig.setup(scene, _get_loaded("screen.gdshader"))
		rig.set_page(_get_loaded(_page_path("tablet_screen", data)))
		node = rig
	elif scene:
		node = scene.instantiate()
	else:
		return
	node.name = data.id
	_dress(node, info, data)
	_nodes[data.id] = node
	if data.has("in"):
		var holder := tablet(data["in"])
		if holder:
			holder.stow_pen(node)
		else:
			add_child(node)
	else:
		node.transform = _spot(data)
		add_child(node)
		_ground(node, info, data)
	_set_ranges(node)

## 이름만 있는 재질을 진짜 재질로 바꾼다
func _dress(node: Node3D, info: Dictionary, data: Dictionary) -> void:
	var skin := _get_loaded(_material_path(info, data)) as Material
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if mesh.name.contains("_LOD"):
			mesh.material_override = skin if skin else _plain()
			mesh.set_meta("size", (info.size_mm as Array).max())
			if mesh.name.ends_with("_LOD1"):
				mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		elif mesh.name == "screen" and not node is TabletRig:
			var glass := ShaderMaterial.new()
			glass.shader = _get_loaded("screen.gdshader")
			mesh.material_override = glass
			mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.set_meta("glass", glass)
			var page := _get_loaded(_page_path(info.slots[0], data)) as Texture2D
			if page:
				glass.set_shader_parameter("page", page)
				glass.set_shader_parameter("mipmapped", true)
			else:
				glass.set_shader_parameter("power", 0.0)
		elif mesh.name == "bulb":
			var bulb := StandardMaterial3D.new()
			bulb.albedo_color = Color("fff1d6")
			bulb.emission_enabled = true
			bulb.emission = Color("ffd9a0")
			bulb.emission_energy_multiplier = 2.0
			mesh.material_override = bulb
			node.set_meta("bulb", bulb)

func _plain() -> StandardMaterial3D:
	if not _materials.has("plain"):
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("d8d2c8")
		m.roughness = 0.7
		_materials.plain = m
	return _materials.plain

## 가까우면 LOD0, 멀면 LOD1. 물건이 클수록 멀리까지 LOD0을 쓴다
func _set_ranges(node: Node) -> void:
	if not is_instance_valid(node):
		return
	for mesh: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		if not mesh.has_meta("size"):
			continue
		var near := clampf(float(mesh.get_meta("size")) * 0.011, 1.5, 3.2) * detail
		if mesh.name.ends_with("_LOD0"):
			mesh.visibility_range_end = near
			mesh.visibility_range_end_margin = 0.08
		else:
			mesh.visibility_range_begin = near
			mesh.visibility_range_begin_margin = 0.08

## 닿은 자리의 그늘 한 장. 물건의 네모 크기에서 만들어지므로 그림이 없다
func _ground(node: Node3D, info: Dictionary, data: Dictionary) -> void:
	var shader := _get_loaded("contact.gdshader") as Shader
	if shader == null or info.get("no_ground", false):
		return
	var size: Array = info.get("ground_mm", info.size_mm)
	var foot: Array = info.foot_center
	var blur := clampf(size[1] * 0.0004, 0.003, 0.02)
	var m := ShaderMaterial.new()
	m.shader = shader
	var inside := Vector2(size[0], size[2]) / 1000.0
	m.set_shader_parameter("inside", inside)
	m.set_shader_parameter("blur", blur)
	m.set_shader_parameter("corner", minf(inside.x, inside.y) / 2 if info.get("round", false) else 0.004)
	m.set_shader_parameter("strength", SOFT * clampf(size[1] / 12.0, 0.35, 1.0))
	var quad := MeshInstance3D.new()
	quad.name = "ground"
	quad.mesh = _shadow_quad
	quad.scale = Vector3(inside.x + blur * 2, 1, inside.y + blur * 2)
	quad.position = Vector3(foot[0], 0.0002, foot[1])
	quad.material_override = m
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	quad.visibility_range_end = 3.0
	node.add_child(quad)

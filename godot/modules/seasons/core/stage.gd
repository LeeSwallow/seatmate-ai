extends Node3D
## 묶음 하나를 방에 놓고, 끝나면 남김없이 치운다. 방 좌표(하린 의자가 원점)를 그대로 쓴다.
## 목록만 먼저 읽고 모델과 그림은 뒤에서 불러온다. 하나가 빠져도 나머지는 놓는다.

signal opened(missing: Array[String])
signal touched(id: String, what: Dictionary)

const Pack := preload("pack.gd")
const Anchors := preload("anchors.gd")
const Loader := preload("loader.gd")
const Lights := preload("../parts/string_lights.gd")
const WindowPart := preload("../parts/window.gd") ## Godot의 Window와 이름이 겹치지 않게 Part를 붙인다
const PARTS := {
	"snow_globe": preload("../parts/snow_globe.gd"), "lantern": preload("../parts/lantern.gd"), "cocoa": preload("../parts/cocoa.gd"),
	"gift": preload("../parts/nudge.gd"), "note": preload("../parts/nudge.gd"),
}
const PER_FRAME := 3 ## 한 프레임에 놓는 소품 수
const LIGHTS_MAX := 5 ## 묶음 하나가 켤 수 있는 그림자 없는 등의 수
const APPEAR := 0.45

var pack: Pack
var detail := 1.0 ## LOD가 바뀌는 거리의 배율. 낮은 사양에서는 0.6쯤으로 줄인다
var missing: Array[String] = []
var _anchors: Anchors
var _loader := Loader.new()
var _queue: Array = []
var _facts: Dictionary = {}
var _props: Dictionary = {} # id → { node, body, part, spec }
var _strings: Dictionary = {}
var _glows: Array = [] # [OmniLight3D, 세기, 함께할 것]
var _window: WindowPart
var _live: Array[Node] = [] # tick을 부를 것
var _shown: Dictionary = {} # 함께 꾸민 것
var _all := false
var _still := false
var _air := {night = 0.0, calm = false, room = Vector3.ONE * 0.8, outside = Vector3.ONE * 0.5}
var _fresh := true


func _init() -> void:
	set_process(false)


## shown: 이미 함께 꾸민 것들, all: 남겨 둔 것도 모두 보이기, still: 움직임 줄이기, settled: 눈이 이미 쌓여 있음
func open(which: Pack, where: String, how: Dictionary = {}) -> void:
	close()
	pack = which
	_all = how.get("all", false)
	_still = how.get("still", false)
	_fresh = not how.get("settled", true)
	for what: String in how.get("shown", []):
		_shown[what] = true
	_anchors = Anchors.new()
	_anchors.open(where, how.get("room"))
	_facts = _read_json(pack.path(pack.data.get("facts", "models/props.json")))
	for p: Dictionary in pack.data.props:
		if _anchors.has(p.anchor):
			_loader.ask(pack.path(p.model))
			_queue.append(p)
		else:
			missing.append("%s: '%s'라는 자리가 이 방에 없음" % [p.id, p.anchor])
	for file: Variant in (pack.data.get("materials", {}) as Dictionary).values():
		_loader.ask(pack.path(str(file)))
	var w: Dictionary = pack.data.get("window", {})
	for key in ["frost_map", "paper_material"]:
		if w.get(key) is String:
			_loader.ask(pack.path(w[key]))
	set_process(true)


## 모두 치운다. 부르던 것도 끝까지 받아서 놓는다
func close() -> void:
	set_process(false)
	_loader.clear()
	_queue.clear()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	for d: Variant in [_props, _strings, _glows, _live, _facts, _shown]:
		d.clear()
	missing.clear()
	_window = null
	_anchors = null
	pack = null


func is_open() -> bool:
	return pack != null and _anchors == null


func prop(id: String) -> Node3D:
	return _props[id].node if _props.has(id) else null


func part(id: String) -> Node:
	return _props[id].part if _props.has(id) else null


static func _read_json(path: String) -> Dictionary:
	var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	return got if got is Dictionary else {}


# ---------- 놓기 ----------
func _process(dt: float) -> void:
	if _anchors != null: # 아직 놓는 중
		if not _loader.ready():
			return
		for i in mini(PER_FRAME, _queue.size()):
			_put(_queue.pop_front())
		if _queue.is_empty():
			_finish()
		return
	for n: Node in _live:
		n.call("tick", dt)


func _put(p: Dictionary) -> void:
	var file := pack.path(p.model)
	var scene := _loader.take(file) as PackedScene
	var body: Node3D = scene.instantiate() if scene else null
	if body == null:
		if not file in _loader.missing:
			missing.append("%s: 모델을 열지 못함" % p.id)
		return
	var holder := Node3D.new()
	holder.name = str(p.id).validate_node_name()
	var turn := Basis(Vector3.UP, deg_to_rad(p.get("turn", 0.0))) * Basis(Vector3.RIGHT, deg_to_rad(p.get("tilt", 0.0)))
	holder.transform = _anchors.at(p.anchor) * Transform3D(turn.scaled(Vector3.ONE * float(p.get("scale", 1.0))), Pack.v3(p.get("at")))
	holder.add_child(body)
	_dress(body, p)
	add_child(holder)
	var made := {node = holder, body = body, part = null, spec = p}
	_props[p.id] = made
	if p.has("does"):
		var part: Node3D = PARTS[p.does].new()
		body.add_child(part)
		part.call("build", body, p)
		made.part = part
		if part.has_method("tick"):
			_live.append(part)
		_touchable(holder, p)
	if p.get("shadow", false) is float or p.get("shadow", false) is int:
		_ground(holder, float(p.shadow))
	_together(holder, p)


## 이름이 같은 재질을 묶음의 재질로 바꾼다. 여러 소품이 재질 하나를 나눠 쓴다
func _dress(body: Node3D, p: Dictionary) -> void:
	var skins: Dictionary = pack.data.get("materials", {})
	for m: MeshInstance3D in body.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var own := m.mesh.surface_get_material(i)
			if own and skins.has(own.resource_name):
				var skin := _loader.take(pack.path(skins[own.resource_name])) as Material
				if skin:
					m.set_surface_override_material(i, skin)
		var far := lod_distance(m.get_aabb().size.length() * float(p.get("scale", 1.0)), float(p.get("lod", 1.0))) * detail
		if m.name.contains("_LOD0") and body.find_child(String(m.name).replace("_LOD0", "_LOD1"), true, false):
			m.visibility_range_end = far
			m.visibility_range_end_margin = far * 0.08
		elif m.name.contains("_LOD1"):
			m.visibility_range_begin = far
			m.visibility_range_begin_margin = far * 0.08


## 큰 것일수록 멀리까지 자세히 보인다
static func lod_distance(size: float, factor := 1.0) -> float:
	return (1.6 + size * 2.6) * factor


# 손가락보다 조금 큰 상자. 놓인 물건보다 1cm 크게 잡는다
func _touchable(holder: Node3D, p: Dictionary) -> void:
	var area := Area3D.new()
	area.name = "touch"
	area.monitoring = false
	area.collision_mask = 0
	area.set_meta("season_prop", p.id)
	var boxes: Array = _facts.get(str(p.model).get_file().get_basename(), {}).get("collision", [])
	if boxes.is_empty():
		boxes = [{size = [0.1, 0.1, 0.1], at = [0, 0.05, 0]}]
	for b: Dictionary in boxes:
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Pack.v3(b.size) + Vector3.ONE * 0.01
		shape.shape = box
		shape.position = Pack.v3(b.at)
		area.add_child(shape)
	area.input_event.connect(func(_c: Node, e: InputEvent, _at: Vector3, _n: Vector3, _i: int) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			touch(p.id))
	holder.add_child(area)


func _ground(holder: Node3D, size: float) -> void:
	var node := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2.ONE * size
	node.mesh = plane
	var skin := ShaderMaterial.new()
	skin.shader = preload("../shaders/contact.gdshader")
	node.material_override = skin
	node.position.y = 0.0009 / holder.scale.y
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.sorting_offset = -0.2
	holder.add_child(node)


func _finish() -> void:
	for s: Dictionary in pack.data.strings:
		_hang(s)
	_open_window(pack.data.get("window", {}), pack.data.get("weather", {}))
	for g: Variant in pack.list("glows"):
		if not g is Dictionary or _glows.size() >= LIGHTS_MAX or not (_anchors.has(str(g.get("anchor", ""))) or _props.has(str(g.get("on", "")))):
			continue
		var l := OmniLight3D.new()
		l.light_color = Color(str(g.get("color", "#ffb877")))
		l.omni_range = g.get("range", 1.6)
		l.omni_attenuation = 1.4
		l.light_specular = 0.2
		l.position = Pack.v3(g.get("at"))
		if g.has("on"):
			_props[g.on].node.add_child(l)
		else:
			l.transform = _anchors.at(g.anchor) * Transform3D(Basis.IDENTITY, Pack.v3(g.get("at")))
			add_child(l)
		_glows.append([l, float(g.get("power", 0.3))])
	missing.append_array(_loader.missing)
	_loader.clear() # 장면이 들고 있으므로 여기서는 놓는다
	_anchors = null
	set_motion(not _still)
	_tell_mood()
	set_process(not _live.is_empty())
	opened.emit(missing)


func _hang(s: Dictionary) -> void:
	var node := Lights.new()
	var points := PackedVector3Array()
	var line := PackedVector3Array()
	var spec := s
	if s.has("on"):
		if not _props.has(s.on):
			node.free()
			return
		var owner_: Dictionary = _props[s.on]
		for p: Array in _facts.get(str(owner_.spec.model).get_file().get_basename(), {}).get("lights", []):
			points.append(Pack.v3(p))
		line = points
		var shrink: float = owner_.spec.get("scale", 1.0)
		spec = s.merged({size = float(s.get("size", 1.0)) / shrink}, true)
		owner_.node.add_child(node)
	else:
		if not _anchors.has(s.anchor):
			missing.append("%s: '%s'라는 자리가 이 방에 없음" % [s.id, s.anchor])
			node.free()
			return
		var nails: Array = (s.get("path", []) as Array).map(func(a: Variant) -> Vector3: return Pack.v3(a))
		var made := Lights.swags(nails, float(s.get("swags", 0.1)), float(s.get("every", 0.12)))
		line = made.line
		points = made.bulbs
		node.transform = _anchors.at(s.anchor) * Transform3D(Basis.IDENTITY, Pack.v3(s.get("at")))
		add_child(node)
	if points.is_empty():
		node.queue_free()
		return
	node.build(points, spec, line)
	_strings[s.id] = node
	_live.append(node)
	if s.get("with") is String and not (_all or _shown.has(s.with)):
		node.set_meta("with", s.with)
		node.switch_on(false)


func _open_window(w: Dictionary, sky: Dictionary) -> void:
	if not _anchors.has("window.glass") or (w.is_empty() and sky.is_empty()):
		return
	var glass := _anchors.about("window.glass")
	_window = WindowPart.new()
	add_child(_window)
	var frost := _loader.take(pack.path(str(w.get("frost_map", "-")))) as Texture2D
	if frost and float(w.get("frost", 0.0)) > 0.0:
		_window.frost(glass, frost, w.frost)
	var skin := _loader.take(pack.path(str(w.get("paper_material", "-")))) as Material
	if skin and w.get("papers") is Array and w.get("paper_cells") is Array:
		_window.papers(w.papers, skin, w.paper_cells, glass.top)
	var out := _anchors.about("outside")
	if out.has("snow_area") and float(sky.get("snow", 0.0)) > 0.0:
		_window.snowfall(out.snow_area, sky.snow)
	if out.has("ledges") and float(sky.get("pile", 0.0)) > 0.0:
		_window.snowcaps(out.ledges, sky.pile, not _fresh)
	_live.append(_window)


# ---------- 함께 꾸미기 ----------
func _together(node: Node3D, p: Dictionary) -> void:
	if p.get("with") is String and not (_all or _shown.has(p.with)):
		node.set_meta("with", p.with)
		node.visible = false


## 남겨 둔 것을 보인다. 처음 나타날 때만 살짝 커지며 놓인다
func reveal(what: String) -> bool:
	_shown[what] = true
	var any := false
	for made: Dictionary in _props.values():
		var node: Node3D = made.node
		if node.get_meta("with", "") == what and not node.visible:
			any = true
			node.visible = true
			if not _still and is_inside_tree():
				var full := node.scale
				node.scale = full * 0.6
				create_tween().tween_property(node, "scale", full, APPEAR).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for s: Node in _strings.values():
		if s.get_meta("with", "") == what:
			any = true
			s.call("switch_on", true)
	return any


func touch(id: String) -> Dictionary:
	var made: Dictionary = _props.get(id, {})
	if made.is_empty() or not (made.node as Node3D).visible or made.part == null or not (made.part as Node).has_method("touch"):
		return {}
	var what: Dictionary = made.part.touch()
	what.does = made.spec.does
	touched.emit(id, what)
	return what


## 불을 켜고 끈다. id를 비우면 묶음의 불 모두
func switch_on(on: bool, id := "") -> void:
	for key: String in _strings:
		if (id == "" or id == key) and (not on or not _strings[key].has_meta("with") or _shown.has(_strings[key].get_meta("with"))):
			_strings[key].switch_on(on)
	for key: String in _props:
		if (id == "" or id == key) and _props[key].part and _props[key].part.has_method("switch_on"):
			_props[key].part.switch_on(on)
	if id == "":
		for g: Array in _glows:
			(g[0] as Light3D).visible = on


# ---------- 둘레의 사정 ----------
func set_motion(on: bool) -> void:
	_still = not on
	_each("motion", on)


## night: 0(낮)~1(밤), calm: 집중 중, room과 outside: 방과 창밖의 밝기(선형)
func set_air(air: Dictionary) -> void:
	_air.merge(air, true)
	_tell_mood()


func weather(snow: float, pile: float) -> void:
	if _window:
		_window.weather(snow, pile)


func _tell_mood() -> void:
	_each("mood", _air)
	for g: Array in _glows:
		(g[0] as Light3D).light_energy = g[1] * lerpf(0.12, 1.0, _air.night) * (0.75 if _air.calm else 1.0)


func _each(method: String, value: Variant) -> void:
	var all: Array = _strings.values() + _props.values().map(func(m: Dictionary) -> Variant: return m.part)
	if _window:
		all.append(_window)
	for n: Variant in all:
		if n is Node and n.has_method(method):
			n.call(method, value)

extends "preview.gd"
## 방과 계절 묶음의 미리보기. 정한 자리에서 고개를 조금 돌려 볼 수 있다. 낮, 노을, 밤을 바꿔 본다.

const LIGHTS := {
	"day": {"label": "낮", "sun": "#fff3e0", "power": 1.3, "from": Vector3(-38, -42, 0), "sky": "#cfdcf0", "fill": 0.75},
	"sunset": {"label": "노을", "sun": "#ffab70", "power": 1.4, "from": Vector3(-14, -62, 0), "sky": "#b59fc4", "fill": 0.5},
	"night": {"label": "밤", "sun": "#8fa8df", "power": 0.25, "from": Vector3(-50, 40, 0), "sky": "#26304a", "fill": 0.45},
}

var _light := "day"
var _view := SubViewportContainer.new()
var _world := SubViewport.new()
var _camera := Camera3D.new()
var _sun := DirectionalLight3D.new()
var _env := Environment.new()
var _from := Vector3(0, 1.4, 3.2)
var _target := Vector3(0, 0.8, 0)
var _yaw := 0.0
var _pitch := 0.0
var _drag := false
var _scene: Node


func _paths() -> Array:
	return [file(entry.item.payload.scene)] if entry.item.payload.has("scene") else []


func _build(found: Dictionary) -> String:
	if not entry.item.payload.has("scene"):
		return "방 모듈의 미리보기가 아직 없어 그림으로 보여 줍니다"
	_view.stretch = true
	_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_view.focus_mode = Control.FOCUS_ALL
	_view.accessibility_name = "방 둘러보기. 화살표로 고개를 돌립니다"
	_view.gui_input.connect(_on_input)
	add_child(_view)
	_world.own_world_3d = true
	_world.msaa_3d = Viewport.MSAA_4X
	_world.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	_world.gui_disable_input = true
	_view.add_child(_world)
	var we := WorldEnvironment.new()
	we.environment = _env
	_env.background_mode = Environment.BG_COLOR
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_AGX
	_env.glow_enabled = true
	_env.glow_intensity = 0.5
	_env.glow_bloom = 0.03
	_world.add_child(we)
	_sun.shadow_enabled = true
	_world.add_child(_sun)
	_world.add_child(_camera)
	_scene = found.values()[0].instantiate()
	_world.add_child(_scene)
	var box := _bounds(_scene)
	var cam: Dictionary = entry.item.payload.get("camera", {})
	if cam.has("position"):
		_from = _v3(cam.position)
		_target = _v3(cam.get("target", [0, 1, 0]))
		_camera.fov = cam.get("fov", 40)
	elif box.size.length() > 0.01: # 자리를 적지 않았으면 다 들어오게 물러난다
		_target = box.get_center()
		_camera.fov = 35
		_from = _target + Vector3(0.45, 0.3, 1.0).normalized() * box.size.length() * 1.25
	put("light", entry.item.payload.get("light", "day"))
	_aim()
	return ""


static func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


static func _bounds(root: Node) -> AABB:
	var out := AABB()
	var first := true
	for m: Node in root.find_children("*", "VisualInstance3D", true, false):
		if m is Light3D:
			continue
		var t: Transform3D = m.global_transform if m.is_inside_tree() else m.transform
		var b: AABB = t * m.get_aabb()
		out = b if first else out.merge(b)
		first = false
	return out


func _on_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_drag = ev.pressed
	elif ev is InputEventMouseMotion and _drag:
		_yaw = clampf(_yaw - ev.relative.x * 0.15, -40, 40)
		_pitch = clampf(_pitch - ev.relative.y * 0.1, -14, 18)
		_aim()
	elif ev.is_pressed() and (ev.is_action("ui_left") or ev.is_action("ui_right")):
		_yaw = clampf(_yaw + (8.0 if ev.is_action("ui_right") else -8.0), -40, 40)
		_aim()
		_view.accept_event()


func _aim() -> void:
	var arm := Basis(Vector3.UP, deg_to_rad(_yaw)) * (_from - _target)
	arm.y += tan(deg_to_rad(-_pitch)) * arm.length() * 0.5
	_camera.look_at_from_position(_target + arm, _target)


func controls() -> Array[Dictionary]:
	if not ready_now:
		return []
	return [{"id": "light", "label": "빛", "type": "choice", "items": LIGHTS.keys().map(func(k: String) -> Dictionary: return {"id": k, "label": LIGHTS[k].label}), "value": _light}]


func put(id: String, value: Variant) -> void:
	if id == "light" and LIGHTS.has(value):
		_light = value
		var l: Dictionary = LIGHTS[value]
		_sun.light_color = Color(l.sun)
		_sun.light_energy = l.power
		_sun.rotation_degrees = l.from
		_env.background_color = Color(l.sky)
		_env.ambient_light_color = Color(l.sky)
		_env.ambient_light_energy = l.fill
		if _scene and _scene.has_method("set_time"): # 스스로 불을 켜는 방이면 때를 알려 준다
			_scene.set_time(value)
		controls_changed.emit()

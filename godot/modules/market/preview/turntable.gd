extends SubViewportContainer
## 돌려 보는 무대. 끌면 돌고, 휠로 다가가고, 화살표로도 돈다. 만지기 전까지는 천천히 돈다.
## 아래에서 올려다보는 각도는 막아 둔다.

# from은 얼굴의 한쪽 뺨이 부드럽게 그늘지는 각도다(modules/look). 45도를 넘으면 얼굴 반쪽이 어두워진다
# 흰 옷이 희게 보일 만큼 비춘다. 그늘의 보랏빛이 옷에 남지 않게 key와 ambient를 초록 쪽으로 조금 기울였다. 살은 doll.gd의 SKIN이 맞춘다
const LIGHTS := {
	"day": {"label": "낮", "key": "#fffaf0", "power": 1.65, "from": Vector3(-26, -34, 0), "ambient": "#e0ecea", "fill": 0.55, "back": ["#eef2f8", "#cfd9e8"]},
	"sunset": {"label": "노을", "key": "#ffd8b8", "power": 1.55, "from": Vector3(-20, -38, 0), "ambient": "#d2c8ca", "fill": 0.6, "back": ["#f7dcc4", "#b99bb4"]},
	"night": {"label": "밤", "key": "#ffdeba", "power": 1.2, "from": Vector3(-26, 36, 0), "ambient": "#8ea0ba", "fill": 0.55, "back": ["#33405c", "#161d2e"]},
}
# 이름, 바라보는 높이(m), 거리(m), 앉았을 때 머리를 따라 내려가는 정도
const VIEWS := {"full": ["전신", 0.74, 2.72, 0.4], "upper": ["상반신", 1.27, 1.12, 1.0], "face": ["얼굴", 1.38, 0.72, 1.0], "low": ["신발", 0.22, 1.05, 0.0]}
const PITCH := Vector2(-3, 38)

var world := SubViewport.new()
var camera := Camera3D.new()
var turning := true
var light := "day"
var view := "full"
var tall := 1.6 # 캐릭터의 키(m)
var _yaw := 0.0
var _pitch := 6.0
var _near := 1.0
var low := Callable() # 머리가 서 있을 때보다 얼마나 내려와 있는지(m)를 돌려주는 함수
var _goal := {"yaw": 0.0, "pitch": 6.0, "near": 1.0, "y": 0.74, "far": 2.72}
var _at := {"y": 0.74, "far": 2.72, "low": 0.0}
var _snap := 0.4 # 처음 잠깐은 천천히 따라가지 않고 바로 맞춘다
var _drag := false
var _sun := DirectionalLight3D.new()
var _env := Environment.new()
var _back := GradientTexture2D.new()
var _touched := false


func _init() -> void:
	stretch = true
	focus_mode = Control.FOCUS_ALL
	accessibility_name = "돌려 보기. 좌우 화살표로 돌립니다"
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	world.own_world_3d = true
	world.msaa_3d = Viewport.MSAA_4X
	world.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	world.handle_input_locally = false
	world.gui_disable_input = true
	add_child(world)
	var back := TextureRect.new()
	_back.gradient = Gradient.new()
	_back.fill = GradientTexture2D.FILL_RADIAL
	_back.fill_from = Vector2(0.5, 0.42)
	_back.fill_to = Vector2(1.05, 1.0)
	_back.width = 256
	_back.height = 256
	back.texture = _back
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var layer := CanvasLayer.new()
	layer.layer = -10
	layer.add_child(back)
	world.add_child(layer)
	_env.background_mode = Environment.BG_CANVAS
	_env.background_canvas_max_layer = -10
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = _env
	world.add_child(we)
	_sun.shadow_enabled = true
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	_sun.directional_shadow_max_distance = 6.0
	_sun.shadow_blur = 2.4
	world.add_child(_sun)
	camera.fov = 30
	camera.near = 0.05
	world.add_child(camera)
	world.add_child(_make_floor())
	set_light("day")


func _make_floor() -> Node3D:
	var disc := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.5
	mesh.bottom_radius = 0.52
	mesh.height = 0.04
	mesh.radial_segments = 96
	disc.mesh = mesh
	disc.position.y = -0.021
	var m := StandardMaterial3D.new()
	m.albedo_color = Color("#bab2b2") # 흰 신발보다 어두워야 신발이 희게 보인다
	m.roughness = 0.85
	m.metallic_specular = 0.0 # 앞쪽 옆면이 하얗게 날아가지 않게
	disc.material_override = m
	disc.name = "Floor"
	return disc


func put_in(node: Node3D) -> void:
	world.add_child(node)


func set_light(name: String) -> void:
	if not LIGHTS.has(name):
		return
	light = name
	var l: Dictionary = LIGHTS[name]
	_sun.light_color = Color(l.key)
	_sun.light_energy = l.power
	_sun.rotation_degrees = l.from
	_env.ambient_light_color = Color(l.ambient)
	_env.ambient_light_energy = l.fill
	_back.gradient.set_color(0, Color(l.back[0]))
	_back.gradient.set_color(1, Color(l.back[1]))


func set_view(name: String) -> void:
	if not VIEWS.has(name):
		return
	view = name
	var k := tall / 1.6
	_goal.y = VIEWS[name][1] * k
	_goal.far = VIEWS[name][2] * k
	_goal.near = 1.0


func turn_to(degrees: float) -> void:
	turning = false
	_goal.yaw = _yaw + wrapf(degrees - _yaw, -180.0, 180.0)


func _want_low() -> float:
	return low.call() * VIEWS[view][3] if low.is_valid() else 0.0


## 움직임 없이 바로 그 자리로 간다
func settle() -> void:
	_at.low = _want_low()
	_yaw = _goal.yaw
	_pitch = _goal.pitch
	_near = _goal.near
	_at.y = _goal.y
	_at.far = _goal.far
	_aim()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton:
		if ev.button_index == MOUSE_BUTTON_LEFT:
			_drag = ev.pressed
			if ev.pressed:
				grab_focus()
				turning = false
			accept_event()
		elif ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_goal.near = clampf(_goal.near * (0.9 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.11), 0.55, 1.35)
			accept_event()
	elif ev is InputEventMouseMotion and _drag:
		_goal.yaw += ev.relative.x * 0.45
		_goal.pitch = clampf(_goal.pitch + ev.relative.y * 0.2, PITCH.x, PITCH.y)
		accept_event()
	elif ev is InputEventMagnifyGesture:
		_goal.near = clampf(_goal.near / ev.factor, 0.55, 1.35)
		accept_event()
	elif ev.is_action("ui_left") or ev.is_action("ui_right"):
		if ev.is_pressed():
			turning = false
			_goal.yaw += -20.0 if ev.is_action("ui_left") else 20.0
		accept_event()


func _process(dt: float) -> void:
	if turning and is_visible_in_tree():
		_goal.yaw += dt * 14.0
	if _snap > 0.0:
		_snap -= dt
		settle()
		return
	var k := 1.0 - exp(-dt * 11.0)
	_at.low = lerpf(_at.low, _want_low(), 1.0 - exp(-dt * 4.0))
	_yaw = lerpf(_yaw, _goal.yaw, k)
	_pitch = lerpf(_pitch, _goal.pitch, k)
	_near = lerpf(_near, _goal.near, k)
	_at.y = lerpf(_at.y, _goal.y, k)
	_at.far = lerpf(_at.far, _goal.far, k)
	_aim()


func _aim() -> void:
	# 캐릭터 대신 카메라가 돈다. 빛은 카메라를 따라가 어느 쪽을 봐도 얼굴이 어둡지 않다
	var r := Basis(Vector3.UP, deg_to_rad(-_yaw)) * Basis(Vector3.RIGHT, deg_to_rad(-_pitch))
	var wide := size.x / maxf(1.0, size.y)
	var far: float = _at.far * _near * (1.0 if wide > 0.62 else 0.62 / maxf(wide, 0.2))
	var target := Vector3(0, _at.y - _at.low, 0)
	camera.look_at_from_position(target + r * Vector3(0, 0, far * 1.32), target)
	_sun.rotation = LIGHTS[light].from * (PI / 180.0) + Vector3(0, deg_to_rad(-_yaw), 0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_FOCUS_ENTER or what == NOTIFICATION_FOCUS_EXIT:
		queue_redraw()


func _draw() -> void:
	if has_focus() and has_theme_stylebox("focus", "Button"):
		draw_style_box(get_theme_stylebox("focus", "Button"), Rect2(Vector2(4, 4), size - Vector2(8, 8)))

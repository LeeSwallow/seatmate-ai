extends Node3D
## 미리보기와 시험 화면에 놓는 빛과 배경 한 벌. 본 앱의 자리와 같은 주광, 같은 색 보정을 써서 어디서나 같은 사람으로 보인다.
##   var look := LookStage.new()
##   add_child(look)              빛과 환경이 놓인다. 낮으로 시작한다
##   look.dress(model)            인물마다 한 번. 재질을 이 무대의 것으로 바꾼다
## 더 고를 때
##   look.set_hour(18.3)          본 앱의 하루의 빛(app/data/light.json). set_hour(14, "rain")처럼 날씨도 된다
##   look.face_camera(camera)     빛이 늘 보는 사람의 왼쪽 앞에서 들게 한다. 카메라가 돌면 다시 부른다
##   look.cover(가운데, 반지름)     인물이 여럿이거나 전신이면 넓힌다
## 앱의 것(하루의 빛, 필름)은 module.json의 uses에 적힌 경로로만 부른다. 없으면 가운데 값으로 돌아간다.

const Tone := preload("core/tone.gd")
const Rig := preload("core/rig.gd")
const Coat := preload("core/coat.gd")
const NOON := { hour = 13.0, sun = Color(1, 0.88, 0.67), sunPower = 6.2, sunHigh = 34.0, sunSide = 0.22, room = Color(0.81, 0.87, 0.93), roomPower = 1.45, fill = 0.75, lamp = 0.0, night = 0.0 }

var rig := Rig.new()
var back := DirectionalLight3D.new() # 등 뒤의 해. 방을 비추고 그림자를 드리우며, 인물은 테두리만 밝힌다
var environment := Environment.new()
var light: Dictionary = NOON
var view_at := 180.0 # 인물에서 보는 사람 쪽으로 가는 방위(도). 180은 +Z
var coats: Array[Coat] = []

var _uses: Dictionary = {}
var _film: RefCounted
var _set: Dictionary = Tone.data()


func _init() -> void:
	name = "LookStage"
	_uses = JSON.parse_string(FileAccess.get_file_as_string((get_script() as Script).resource_path.get_base_dir() + "/module.json")).get("uses", {})
	add_child(rig)
	back.name = "Back"
	back.light_specular = 0.0
	back.shadow_enabled = true
	back.shadow_blur = 2.0
	back.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	back.directional_shadow_max_distance = 8.0
	add_child(back)
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#c9c2ba")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var world := WorldEnvironment.new()
	world.environment = environment
	add_child(world)
	_add_film()
	set_hour(13.0)


func _ready() -> void:
	_apply() # 무대가 놓인 자리와 방향을 알게 된 뒤 한 번 더 맞춘다


func set_hour(hour: float, theme := "auto") -> void:
	var path: String = _uses.get("daylight", "")
	set_light(load(path).at(hour, theme) if ResourceLoader.exists(path) else NOON)


func set_light(day: Dictionary) -> void:
	light = day
	_apply()


func face_camera(camera: Node3D) -> void:
	var v := to_local(camera.global_position) - rig.center
	view_at = rad_to_deg(atan2(v.x, -v.z))
	_apply()


func cover(center: Vector3, radius: float) -> void:
	rig.cover(center, radius)
	_apply()


func dress(model: Node, own := true) -> Coat:
	var coat := Coat.new(model, own)
	coats.append(coat)
	coat.expose(rig.air)
	return coat


func _apply() -> void:
	var b: Dictionary = _set.back
	var from := Rig.direction(view_at + b.side, b.high)
	back.look_at_from_position(from * 4.0, Vector3.ZERO)
	back.light_color = (light.sun as Color).lerp(Color.WHITE, b.white).linear_to_srgb()
	back.light_energy = light.sunPower / PI * b.power
	rig.back = (global_basis * from).normalized() if is_inside_tree() else from
	rig.light(light, view_at)
	environment.ambient_light_color = (light.room as Color).linear_to_srgb()
	environment.ambient_light_energy = light.roomPower * float(b.room)
	if _film:
		_film.grade(light.night)
	for c in coats:
		c.expose(rig.air)


## 색 보정은 본 앱의 필름을 그대로 쓴다. 여기서 고른 옷이 방에서도 같은 색이다
func _add_film() -> void:
	if not (ResourceLoader.exists(_uses.get("film", "")) and ResourceLoader.exists(_uses.get("veil", ""))):
		environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
		return
	var veil := ColorRect.new()
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.material = ShaderMaterial.new()
	veil.material.shader = load(_uses.veil)
	var glass := CanvasLayer.new()
	glass.layer = 0
	glass.add_child(veil)
	add_child(glass)
	_film = load(_uses.film).new(environment, veil)

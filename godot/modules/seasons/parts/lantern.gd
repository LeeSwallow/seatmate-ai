extends Node3D
## 등불. 누르면 켜고 끈다. 그림자는 만들지 않아 싸다.

const FLAME := 0.0490

var lit := true
var _flame := ShaderMaterial.new()
var _light := OmniLight3D.new()
var _level := 0.0
var _night := 0.0
var _calm := false
var _moving := true
var _clock := 0.0


func build(_body: Node3D, _spec: Dictionary) -> void:
	_flame.shader = preload("../shaders/flame.gdshader")
	var node := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.016, 0.027)
	node.mesh = quad
	node.material_override = _flame
	node.position.y = FLAME + 0.0115
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_light.light_color = Color("#ffb066")
	_light.omni_range = 0.95
	_light.omni_attenuation = 1.5
	_light.position.y = FLAME + 0.05
	_light.light_specular = 0.4
	add_child(_light)
	_apply()


func touch() -> Dictionary:
	lit = not lit
	return {lit = lit}


func switch_on(on: bool) -> void:
	lit = on


func motion(on: bool) -> void:
	_moving = on
	_flame.set_shader_parameter("lively", 1.0 if on else 0.0)
	_apply()


func mood(air: Dictionary) -> void:
	_night = air.night
	_calm = air.calm
	_apply()


func tick(dt: float) -> void:
	_level = move_toward(_level, 1.0 if lit else 0.0, dt * 2.5)
	_clock += dt
	_apply()


func _apply() -> void:
	var waver := 1.0 + (0.05 * sin(_clock * 2.3) + 0.03 * sin(_clock * 5.1) if _moving and not _calm else 0.0)
	_light.light_energy = _level * waver * lerpf(0.05, 0.30, _night)
	_light.visible = _level > 0.01
	_flame.set_shader_parameter("on", _level)

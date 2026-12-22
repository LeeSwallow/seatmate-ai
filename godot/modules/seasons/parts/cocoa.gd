extends Node3D
## 코코아의 김.

var _steam := ShaderMaterial.new()
var _node := MeshInstance3D.new()
var _moving := true
var _calm := false


func build(_body: Node3D, spec: Dictionary) -> void:
	_steam.shader = preload("../shaders/steam.gdshader")
	var quad := QuadMesh.new()
	quad.size = Vector2(0.075, 0.13)
	_node.mesh = quad
	_node.material_override = _steam
	_node.position.y = float(spec.get("top", 0.0785)) + 0.064
	_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_node.visibility_range_end = 3.0
	add_child(_node)


func motion(on: bool) -> void:
	_moving = on
	_node.visible = on and not _calm


func mood(air: Dictionary) -> void:
	_calm = air.calm
	_node.visible = _moving and not _calm
	_steam.set_shader_parameter("tint", (air.room as Vector3) * 0.9 + Vector3.ONE * 0.12)
	_steam.set_shader_parameter("strength", lerpf(0.20, 0.13, air.night))

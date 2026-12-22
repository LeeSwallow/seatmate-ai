extends Node3D
## 스노볼. 누르면 살짝 흔들리고 속의 눈이 떠올랐다가 십여 초에 걸쳐 가라앉는다.

const R := 0.044     # 유리의 반지름(미터)
const MIDDLE := 0.069  # 유리 가운데의 높이
const GROUND := 0.0445 # 속 바닥의 높이
const REST := 17.0     # 이만큼 지나면 모두 가라앉아 있다

var _glass := ShaderMaterial.new()
var _snow := ShaderMaterial.new()
var _age := REST
var _swirl := 0.0
var _spin := 0.0
var _body: Node3D
var _moving := true
var _tween: Tween


func build(body: Node3D, _spec: Dictionary) -> void:
	_body = body
	var ball := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = R
	mesh.height = R * 2
	mesh.radial_segments = 40
	mesh.rings = 20
	ball.mesh = mesh
	_glass.shader = preload("../shaders/glass.gdshader")
	ball.material_override = _glass
	ball.position.y = MIDDLE
	ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ball)
	_snow.shader = preload("../shaders/globe_flakes.gdshader")
	_snow.set_shader_parameter("radius", R * 0.94)
	_snow.set_shader_parameter("ground", GROUND - MIDDLE + 0.0012)
	var flakes := MultiMesh.new()
	flakes.transform_format = MultiMesh.TRANSFORM_3D
	flakes.use_custom_data = true
	flakes.mesh = QuadMesh.new()
	flakes.custom_aabb = AABB(Vector3.ONE * -R, Vector3.ONE * R * 2)
	flakes.instance_count = 160
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 160:
		flakes.set_instance_transform(i, Transform3D.IDENTITY)
		flakes.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	var node := MultiMeshInstance3D.new()
	node.multimesh = flakes
	node.material_override = _snow
	node.position.y = MIDDLE
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)
	_snow.set_shader_parameter("age", _age)


func touch() -> Dictionary:
	_age = 0.0
	_spin = 2.6 if _moving else 0.5
	if _moving and is_inside_tree():
		if _tween:
			_tween.kill()
		_tween = create_tween()
		for a: float in [0.16, -0.13, 0.08, 0.0]:
			_tween.tween_property(_body, "rotation:z", a, 0.13).set_trans(Tween.TRANS_SINE)
	return {shaken = true}


func resting() -> bool:
	return _age >= REST


func motion(on: bool) -> void:
	_moving = on


func mood(air: Dictionary) -> void:
	var bright: float = lerpf(0.9, 0.34, air.night)
	_glass.set_shader_parameter("room", Vector3.ONE * bright)
	_snow.set_shader_parameter("tint", Vector3(1.0, 0.98, 0.95) * lerpf(1.0, 0.72, air.night))


func tick(dt: float) -> void:
	if _age >= REST:
		return
	_age += dt
	_spin *= exp(-dt * 0.35)
	_swirl += _spin * dt
	_snow.set_shader_parameter("age", _age)
	_snow.set_shader_parameter("swirl", _swirl)

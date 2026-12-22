class_name Gloss
extends SubViewport
## 책상에 비치는 모습. 책상 면을 거울로 삼아 장면을 한 번 더 작게 그린다. (웹 stage/gloss.ts)
## 고도에는 거울면으로 자르는 기능이 없다. 책상 아래 물건은 층(Stage.BELOW)으로 빼고, 하린의 다리는 MToon 셰이더에서 버린다.

var height: float
var every := 2 # 몇 장면에 한 번 그리는가. 흐린 그림이라 티가 나지 않는다
var _eye := Camera3D.new()
var _boards: Array[MeshInstance3D] = []
var _plain: Array[Material] = []
var _shiny := ShaderMaterial.new()
var _frame := 0

func setup(desk_height: float, boards: Array[MeshInstance3D], env: Environment) -> void:
	height = desk_height
	size = Vector2i(900, 506)
	msaa_3d = Viewport.MSAA_DISABLED
	positional_shadow_atlas_size = 0
	render_target_update_mode = SubViewport.UPDATE_DISABLED
	add_child(_eye)
	_eye.cull_mask = 1
	_eye.near = 0.05
	_eye.far = 20
	var plain := env.duplicate() as Environment # 비친 그림에는 색 보정과 번짐을 두 번 하지 않는다
	plain.tonemap_exposure = 1.0
	for flag in ["adjustment_enabled", "glow_enabled", "ssr_enabled", "ssao_enabled", "ssil_enabled"]:
		plain.set(flag, false)
	_eye.environment = plain
	_shiny.shader = preload("res://shaders/gloss.gdshader")
	var wood := boards[0].mesh.surface_get_material(0) as StandardMaterial3D
	_shiny.set_shader_parameter("base_map", wood.albedo_texture)
	_shiny.set_shader_parameter("normal_map", wood.normal_texture)
	_shiny.set_shader_parameter("orm_map", wood.roughness_texture)
	_shiny.set_shader_parameter("mirror", get_texture())
	_boards = boards

func enable(on: bool) -> void:
	for b in _boards:
		b.set_surface_override_material(0, _shiny if on else null)
	set_process(on)
	if not on:
		render_target_update_mode = SubViewport.UPDATE_DISABLED

func follow(eye: Camera3D) -> void:
	if not is_processing():
		return
	var b := eye.global_basis
	var flip := func(v: Vector3) -> Vector3: return Vector3(v.x, -v.y, v.z)
	var at := eye.global_position
	at.y = 2 * height - at.y
	_eye.global_transform = Transform3D(Basis(flip.call(b.x), -flip.call(b.y), flip.call(b.z)), at)
	_eye.fov = eye.fov
	_frame += 1
	if _frame % every == 0:
		render_target_update_mode = SubViewport.UPDATE_ONCE

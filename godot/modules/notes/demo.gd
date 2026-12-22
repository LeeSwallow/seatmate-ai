extends Node3D
## 노트 모듈만 켜 보는 장면. 전체 화면과 3D 태블릿을 오간다. 저장은 res://.out/store-demo에 한다.
##   pwsh -File tests/dev.ps1 demo

const Module := preload("notes_module.gd")
const WorldTablet := preload("view/world_tablet.gd")
const FakeCtx := preload("tests/fake_ctx.gd")
const Sample := preload("tests/sample.gd")
const DESK := "res://assets/desk/"

var ctx: Dictionary
var module: Module
var tablet: WorldTablet
var camera := Camera3D.new()
var layer := CanvasLayer.new()
var full := true

var _rig: Node3D


func _ready() -> void:
	Input.use_accumulated_input = true # 본 앱의 보통 상태. 쓰는 동안만 모듈이 끈다
	ctx = FakeCtx.make()
	module = Module.new()
	add_child(module)
	module.setup(ctx)
	if module.library.books.is_empty():
		Sample.fill(module.library)
	ctx.bus.publish(&"task.created", {"id": "t1", "text": "과제 3 풀기"})
	ctx.bus.publish(&"task.created", {"id": "t2", "text": "세미나 발표 자료 만들기"})
	add_child(layer)
	tablet = WorldTablet.new()
	add_child(tablet)
	_build_desk()
	ctx.bus.subscribe(&"notes.full_wanted", func(_d: Dictionary) -> void: show_full(not full))
	ctx.bus.subscribe(&"notes.close_wanted", func(_d: Dictionary) -> void: show_full(false))
	show_full(true)


func show_full(on: bool) -> void:
	full = on
	var screen := module.make_screen()
	if on:
		if screen.get_parent() != null:
			screen.get_parent().remove_child(screen)
		layer.add_child(screen)
		screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		tablet.show_screen(screen)
	screen.set_on_tablet(not on)


func _unhandled_input(event: InputEvent) -> void:
	if not full and tablet.forward(event, camera):
		get_viewport().set_input_as_handled()


func _build_desk() -> void:
	var glass: MeshInstance3D
	if ResourceLoader.exists(DESK + "tablet_rig.gd"):
		_rig = load(DESK + "tablet_rig.gd").new()
		add_child(_rig)
		_rig.setup(load(DESK + "models/tablet.glb"), load(DESK + "screen.gdshader"))
		_rig.pose = 1.0
		tablet.attach(_rig.world_at)
		_rig.set_page(tablet.texture())
		camera.transform = _rig.view(32.0, 0.86)
	else: # 에셋 없이도 볼 수 있게 판 하나를 기울여 놓는다
		glass = MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.272, 0.17)
		glass.mesh = quad
		glass.rotation_degrees.x = -63
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_texture = tablet.texture()
		glass.material_override = m
		add_child(glass)
		tablet.attach(func(uv: Vector2) -> Vector3: return glass.global_transform * Vector3((uv.x - 0.5) * 0.272, (0.5 - uv.y) * 0.17, 0))
		camera.position = Vector3(0, 0.3, 0.17)
		camera.look_at_from_position(camera.position, Vector3.ZERO)
	camera.fov = 32.0
	camera.near = 0.02
	add_child(camera)
	var desk := MeshInstance3D.new()
	var top := BoxMesh.new()
	top.size = Vector3(1.6, 0.03, 0.9)
	desk.mesh = top
	desk.position.y = -0.015 if _rig != null else -0.1
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color("#b08a62")
	wood.roughness = 0.7
	desk.material_override = wood
	add_child(desk)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, 150, 0)
	sun.light_energy = 0.9
	sun.shadow_enabled = true
	add_child(sun)
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#d8dee8")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#dfe6f2")
	env.ambient_light_energy = 0.55
	world.environment = env
	add_child(world)


func _exit_tree() -> void:
	module.teardown()

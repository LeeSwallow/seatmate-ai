extends Node
## 할 일 화면을 크기와 테마별로 찍는다. 결과는 임시 프로젝트의 shots/에 남는다.

const Demo := preload("../demo.gd")
const Fake := preload("fake_ctx.gd")

const LIST := [
	# 이름, 크기, 테마, 하는 일
	["today-1280", Vector2i(1280, 720), {mode = "light"}, "today"],
	["today-1920", Vector2i(1920, 1080), {mode = "light", scale = 1.1}, "today"],
	["today-dark-tablet", Vector2i(1280, 960), {mode = "dark", scale = 1.1}, "today"],
	["empty-1280", Vector2i(1280, 720), {mode = "light"}, "empty"],
	["empty-dark-150", Vector2i(1280, 960), {mode = "dark", scale = 1.5}, "empty"],
	["late-1280", Vector2i(1280, 720), {mode = "light"}, "late"],
	["add-1280", Vector2i(1280, 720), {mode = "light"}, "add"],
	["list-1280", Vector2i(1280, 720), {mode = "light"}, "list"],
	["list-dark-1920", Vector2i(1920, 1080), {mode = "dark", scale = 1.1}, "list"],
	["board-1280", Vector2i(1280, 720), {mode = "light"}, "board"],
	["matrix-tablet", Vector2i(1280, 960), {mode = "light"}, "matrix"],
	["project-1920", Vector2i(1920, 1080), {mode = "light", scale = 1.1}, "project"],
	["project-first", Vector2i(1280, 720), {mode = "light"}, "first"],
	["detail-tablet", Vector2i(1280, 960), {mode = "light"}, "detail"],
	["today-150-hc", Vector2i(1280, 960), {mode = "light", scale = 1.5, contrast = true}, "today"],
	["board-150-dark", Vector2i(1280, 960), {mode = "dark", scale = 1.5}, "board"],
	["today-narrow", Vector2i(820, 1180), {mode = "light"}, "today"],
	["drag-time", Vector2i(1280, 720), {mode = "light"}, "drag", Vector2(1000, 560)],
	["drag-pick", Vector2i(1280, 720), {mode = "dark"}, "drag", Vector2(300, 285)],
	["help", Vector2i(1280, 720), {mode = "dark"}, "help"],
	# 방 안 태블릿. 화면은 1280x960으로 그려 비스듬한 판에 붙이고, 창은 1920x1080이다
	["room-near", Vector2i(1280, 960), {mode = "light", scale = 1.25}, "today", 0.30],
	["room-dark", Vector2i(1280, 960), {mode = "dark", scale = 1.25}, "board", 0.30],
	["room-far", Vector2i(1280, 960), {mode = "light", scale = 1.25}, "today", 0.48],
]


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://shots")
	var only := OS.get_cmdline_user_args()
	for spec: Array in LIST:
		if only.is_empty() or only.has(spec[0]):
			await _shot(spec)
	get_tree().quit()


func _shot(spec: Array) -> void:
	var view := SubViewport.new()
	view.size = spec[1]
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var demo := Demo.new()
	demo.ctx = Fake.make("2026-12-22 14:20")
	demo.ctx.store.write("theme", spec[2])
	if spec[3] == "first":
		demo.ctx.store.write("tasks", {version = 1, tasks = [{id = "a", text = "하나"}]})
	view.add_child(demo)
	await get_tree().create_timer(0.15).timeout
	var s: Control = demo.screen
	match spec[3]:
		"list", "board": s.show_view(spec[3])
		"project", "first": s.show_view("project")
		"matrix":
			demo.tasks.book.set_setting("split", "matrix")
			s.show_view("board")
		"add":
			s._add.field.grab_focus()
			s._add.field.text = "내일 3시 세미나 발표 연습 뽀모 2 #세미나"
			s._add.field.caret_column = 99
			s._add.read()
		"detail":
			for t: Dictionary in demo.tasks.book.tasks:
				if t.text == "한 편씩 읽고 표로 정리":
					s.open_detail(t.id)
		"drag": await _drag(view, s._cards()[3], spec[4])
		"help": s.open_help()
		"empty": # 처음 켠 화면
			demo.tasks.book.load_from(null)
			s.refresh()
		"late": # 저녁에야 비는 긴 일을 B로 넣으면 시간표가 따라간다
			s.schedule(demo.tasks.book.add("기말 보고서 쓰기", {due = "2026-12-22", est = 6}).id)
		"today":
			var cards: Array = s._cards()
			if spec[0] == "today-1280":
				cards[1].grab_focus()
				s.schedule(cards[3].task.id)
	await get_tree().create_timer(0.6).timeout
	var room := _room(view, spec[4]) if spec.size() > 4 and spec[4] is float else null
	if room:
		await get_tree().create_timer(0.2).timeout
	await RenderingServer.frame_post_draw
	if room:
		room.get_texture().get_image().save_png("res://shots/%s.png" % spec[0])
		room.queue_free()
		view.queue_free()
		await get_tree().process_frame
		return
	view.get_texture().get_image().save_png("res://shots/%s.png" % spec[0])
	view.queue_free()
	await get_tree().process_frame


# 잡고 옮기는 도중의 모습
func _drag(view: SubViewport, card: Control, to: Vector2) -> void:
	view.notify_mouse_entered()
	var from := card.get_global_rect().position + Vector2(150, 25)
	for i in 10:
		var ev: InputEventMouse = InputEventMouseMotion.new()
		if i == 0:
			ev = InputEventMouseButton.new()
			ev.button_index = MOUSE_BUTTON_LEFT
			ev.pressed = true
		else:
			ev.relative = (to - from) / 9.0
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT
		ev.position = from.lerp(to, i / 9.0)
		ev.global_position = ev.position
		view.push_input(ev, true)
		await get_tree().process_frame


# 책상에 세워 둔 태블릿을 내려다보는 장면. 글이 읽히는지 보려고 판과 카메라만 둔다
func _room(screen: SubViewport, far: float) -> SubViewport:
	var world := SubViewport.new()
	world.size = Vector2i(1920, 1080)
	world.own_world_3d = true
	world.msaa_3d = Viewport.MSAA_4X
	world.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(world)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("6d6257")
	world.add_child(env)
	var plate := MeshInstance3D.new()
	var quad := QuadMesh.new()
	quad.size = Vector2(0.24, 0.18)
	plate.mesh = quad
	var skin := StandardMaterial3D.new()
	skin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skin.albedo_texture = screen.get_texture()
	skin.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	plate.material_override = skin
	plate.rotation_degrees.x = -35
	world.add_child(plate)
	var eye := Camera3D.new()
	eye.fov = 38
	world.add_child(eye)
	eye.look_at_from_position(Vector3(0.03, 0.32, 0.95).normalized() * far, Vector3.ZERO)
	return world

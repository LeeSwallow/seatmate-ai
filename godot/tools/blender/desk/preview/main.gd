extends Node3D
## 책상 물건을 놓고 카메라마다 찍는다.
## godot --path . -- set=campus size=1920x1080 shots=my_tablet,writing out=C:/어디 [prefix=a_]

const MORE := {
	# 자리 좌표가 아니라 방 좌표(본 앱의 camera.json과 같다)
	"wide": [Vector3(-0.75, 1.5, 2.7), Vector3(0.35, 1.08, -0.5), 40.0],
	"seat": [Vector3(0.5, 1.14, 1.32), Vector3(0.1, 0.98, 0), 36.0],
	"desk": [Vector3(0.16, 1.3, 1.0), Vector3(0.5, 0.76, 0.16), 30.0],
	"harin_desk": [Vector3(-0.12, 1.42, 0.12), Vector3(0.52, 0.76, -0.10), 46.0],
	"harin_side": [Vector3(0.12, 1.12, 0.62), Vector3(0.52, 0.80, 0.02), 34.0],
	"my_desk": [Vector3(-0.16, 1.36, 1.44), Vector3(0.50, 0.75, 1.46), 58.0],
	"my_side": [Vector3(0.05, 0.98, 0.85), Vector3(0.52, 0.79, 1.42), 32.0],
	"behind": [Vector3(1.25, 1.12, 1.05), Vector3(0.52, 0.80, 1.42), 32.0],
}

var desk := DeskSet.new()
var seat := Node3D.new()
var camera := Camera3D.new()
var page := SubViewport.new()
var stage := SubViewport.new() # 창 크기와 상관없이 정한 크기로 그린다
var options := { size = "1920x1080", set = "campus", shots = "my_tablet", out = "user://", prefix = "" }

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		if kv.size() == 2:
			options[kv[0]] = kv[1]
	stage.size = Vector2i(int((options.size as String).get_slice("x", 0)), int((options.size as String).get_slice("x", 1)))
	stage.msaa_3d = Viewport.MSAA_4X
	stage.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(stage)
	_room()
	stage.add_child(seat)
	seat.rotation.y = PI / 2
	seat.add_child(desk)
	stage.add_child(camera)
	camera.near = 0.03
	camera.current = true
	desk.open(options.set)
	var missing: PackedStringArray = await desk.opened
	print("없는 것: ", missing)
	_live_page()
	var last := ""
	for shot: String in (options.shots as String).split(","):
		var c := desk.camera_for(shot)
		if c.is_empty() and MORE.has(shot):
			var m: Array = MORE[shot]
			var mine := desk.tablet("my_tablet")
			if mine:
				mine.pose = float(options.get("pose", "0"))
				_pen_for(mine.pose)
			camera.global_transform = Transform3D(Basis.IDENTITY, m[0]).looking_at(m[1])
			camera.fov = m[2]
		elif not c.is_empty():
			var rig := desk.tablet(layout_tablet(shot))
			rig.pose = c.pose
			camera.global_transform = c.transform
			camera.fov = c.fov
			_pen_for(c.pose)
			var from: Vector3 = seat.to_local(camera.global_position)
			var to: Vector3 = seat.to_local(rig.world_at(Vector2(0.5, 0.5)))
			print(shot, " 자리 좌표 from ", from.snapped(Vector3.ONE * 0.001), " 화면 가운데 ", to.snapped(Vector3.ONE * 0.001), " fov ", c.fov)
		for i in 12:
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		last = (options.out as String).path_join("%s%s_%dx%d.png" % [options.prefix, shot, stage.size.x, stage.size.y])
		stage.get_texture().get_image().save_png(last)
		print("찍음 ", last)
	print("그리는 삼각형 ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), ", 그리기 ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	get_tree().quit()

func layout_tablet(shot: String) -> String:
	return desk.layout.cameras[shot].tablet

## 눕히면 펜을 고리에서 빼 화면 옆에 둔다
func _pen_for(pose: float) -> void:
	var pen := desk.item("my_stylus")
	if pen == null:
		return
	if pose > 0.5:
		pen.reparent(seat, false)
		pen.transform = Transform3D(Basis(Vector3.UP, PI + deg_to_rad(-24)), Vector3(-1.225, 0.745, 0.315))
	else:
		desk.tablet("my_tablet").stow_pen(pen)

## 진짜 앱처럼 살아 있는 화면을 붙인다
func _live_page() -> void:
	var rig := desk.tablet("my_tablet")
	if rig == null:
		return
	page.size = TabletRig.PIXELS
	page.disable_3d = true
	page.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var art := TextureRect.new()
	art.texture = load("res://assets/desk/textures/desk_screen_mine.png")
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.size = page.size
	page.add_child(art)
	add_child(page)
	rig.set_page(page.get_texture())

# ---------- 방 ----------
func _paint(color: String, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color)
	m.roughness = rough
	return m

func _box(size: Vector3, at: Vector3, material: Material, parent: Node = stage) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	parent.add_child(node)

func _room() -> void:
	_box(Vector3(8.2, 0.05, 6), Vector3(-0.2, -0.025, 1.4), _paint("#b9a795"))
	_box(Vector3(0.1, 3.3, 6), Vector3(3.9, 1.65, 1.4), _paint("#ece8e0"))
	_box(Vector3(8.2, 3.3, 0.1), Vector3(-0.2, 1.65, 4.4), _paint("#ece8e0"))
	_box(Vector3(8.2, 0.92, 0.1), Vector3(-0.2, 0.46, -1.6), _paint("#ece8e0"))
	_box(Vector3(8.2, 0.05, 6), Vector3(-0.2, 3.3, 1.4), _paint("#f6f4ef"))
	var table: PackedScene = load("res://campus/table.glb") if ResourceLoader.exists("res://campus/table.glb") else null
	for x: float in [0.36, -1.5]:
		if table:
			var t: Node3D = table.instantiate()
			for m: MeshInstance3D in t.find_children("*_LOD1", "MeshInstance3D"):
				m.hide()
			t.position = Vector3(x, 0, 0.5)
			seat.add_child(t)
		else:
			_box(Vector3(1.84, 0.03, 0.8), Vector3(x, 0.73, 0.5), _paint("#d9c3a5", 0.55), seat)
			_box(Vector3(1.7, 0.4, 0.02), Vector3(x, 0.5, 0.86), _paint("#e8e6e1"), seat)
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("c9d3df")
	sky.sky_horizon_color = Color("f3eee6")
	sky.ground_horizon_color = Color("e9e4dc")
	sky.ground_bottom_color = Color("cfc6ba")
	var env := Environment.new()
	env.sky = Sky.new()
	env.sky.sky_material = sky
	env.background_mode = Environment.BG_SKY
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.42
	env.tonemap_mode = Environment.TONE_MAPPER_AGX if options.get("tone") == "agx" else Environment.TONE_MAPPER_LINEAR
	env.ssao_enabled = options.get("ssao", "1") == "1"
	env.ssao_radius = 0.12
	env.ssao_intensity = 1.4
	var world := WorldEnvironment.new()
	world.environment = env
	stage.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("fff0dc")
	sun.light_energy = 0.55
	sun.light_angular_distance = 2.0
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 6.0
	sun.shadow_bias = 0.02
	sun.shadow_normal_bias = 0.6
	stage.add_child(sun)
	sun.look_at_from_position(Vector3(-1.4, 3.0, -2.6), Vector3(0.3, 0.75, 0.6))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(-0.2, 2.9, 1.6)
	lamp.light_energy = 0.4
	lamp.omni_range = 7
	lamp.light_color = Color("fff7ec")
	stage.add_child(lamp)

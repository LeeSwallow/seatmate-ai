extends SceneTree
## 자세를 하나씩 찍는다: -s pose.gd -- <인물id> <자세나 몸짓...> [--face] [--hand]
const Human := preload("res://modules/cast/core/human.gd")
const Rig := preload("res://modules/cast/core/person_rig.gd")
var cam := Camera3D.new()
var rigs := {}
func _init() -> void: _run.call_deferred()
func box(size: Vector3, at: Vector3, c: Color) -> void:
	var m := MeshInstance3D.new(); m.mesh = BoxMesh.new(); m.mesh.size = size; m.position = at
	var k := StandardMaterial3D.new(); k.albedo_color = c; k.roughness = 0.8; m.material_override = k; root.add_child(m)
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var who := a[0]
	root.size = Vector2i(1100, 900)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.66,0.64,0.62)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.9,0.92,1); env.environment.ambient_light_energy = 0.42
	root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-38, 35, 0); sun.light_energy = 0.62; sun.shadow_enabled = true; sun.directional_shadow_max_distance = 6; root.add_child(sun)
	box(Vector3(6,0.02,6), Vector3(0,-0.01,0), Color(0.55,0.5,0.45))
	var p: Node3D = load("res://assets/cast/%s/%s.vrm" % [who, who]).instantiate(); root.add_child(p)
	for x: AnimationPlayer in p.find_children("*", "AnimationPlayer", true, false): x.active = false
	var sk: Skeleton3D = p.find_children("*", "Skeleton3D", true, false)[0]
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://modules/cast/data/postures.json"))
	var rig := Rig.new(); sk.add_child(rig); sk.move_child(rig, 0)
	rig.start(Human.new(sk), data, {}, {})
	print("키 ", rig.human.size, " missing ", rig.human.missing())
	var chair: Node3D = load("res://assets/campus/models/chair.glb").instantiate(); root.add_child(chair)
	var desk := Node3D.new(); root.add_child(desk)
	var top := MeshInstance3D.new(); top.mesh = BoxMesh.new(); top.mesh.size = Vector3(1.5, 0.025, 0.5); top.position = Vector3(0, 0.745-0.0125, 0.16+0.25); var tm := StandardMaterial3D.new(); tm.albedo_color = Color(0.72,0.55,0.4); top.material_override = tm; desk.add_child(top)
	root.add_child(cam); cam.fov = 26
	DirAccess.make_dir_absolute("res://shots")
	var ids := a.slice(1)
	var close := "--hand" in ids
	for id in ids:
		if id.begins_with("--"): continue
		var post := id
		if data.gestures.has(id): post = "sit_listen"
		rig.stand_or_sit(post, false)
		var seat: bool = data.postures[post].base == "seat"
		chair.visible = seat
		desk.visible = seat or post == "stand_desk"
		rig.look = Vector3(0.0, 1.25, 2.0) if post != "sit_write" else Vector3(-0.1, 0.75, 0.42)
		if data.gestures.has(id):
			for i in 5: await process_frame
			rig.gesture(id); rig._gesture_at = float(data.gestures[id].length) * 0.42; rig.style.tempo = 0.0
		else: rig.style.tempo = 1.0
		for i in 50: await process_frame
		print(id, " 모자란 거리 ", rig.shortage, " 손 높이 L", snappedf(rig.lowest("Left"),0.0001), " R", snappedf(rig.lowest("Right"),0.0001), " us ", rig.spent)
		var y := 0.72 if seat else 0.86
		var views := {front=[Vector3(0,y+0.35,3.3),Vector3(0,y,0)], side=[Vector3(-3.1,y+0.35,0.9),Vector3(0,y,0.1)], q=[Vector3(1.9,y+0.7,2.4),Vector3(0,y+0.1,0.1)]}
		if close: views = {h1=[Vector3(0.5,1.25,1.0),Vector3(0,0.82,0.3)], h2=[Vector3(-0.75,1.0,0.75),Vector3(-0.05,0.8,0.28)], face=[Vector3(0.12,1.28,1.1),Vector3(0,1.18,0)]}
		for v in views:
			cam.position = views[v][0]; cam.look_at(views[v][1]); cam.fov = 26 if not close else 30
			for i in 3: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://shots/p_%s_%s.png" % [id, v])
	quit()

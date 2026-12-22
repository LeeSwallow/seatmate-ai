extends SceneTree
## 하린 옆에 인물을 앉히거나 세워 찍는다: -s stage.gd -- <인물> 자세... [--hand|--face|--duo] [--say]
const Person := preload("res://modules/cast/core/person.gd")
const Look := preload("res://modules/cast/core/look.gd")
var cam := Camera3D.new()
func _init() -> void: _run.call_deferred()
static func read(p: String) -> Dictionary: return JSON.parse_string(FileAccess.get_file_as_string(p))
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	var who := a[0]
	root.size = Vector2i(1100, 900)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.66,0.64,0.62)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.9,0.92,1); env.environment.ambient_light_energy = 0.42
	root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-38, 35, 0); sun.light_energy = 0.62; sun.shadow_enabled = true; sun.directional_shadow_max_distance = 6; root.add_child(sun)
	var floor_ := MeshInstance3D.new(); floor_.mesh = BoxMesh.new(); floor_.mesh.size = Vector3(6, .02, 6); floor_.position.y = -.01; var fm := StandardMaterial3D.new(); fm.albedo_color = Color(.55,.5,.45); floor_.material_override = fm; root.add_child(floor_)
	var tables := { postures = read("res://modules/cast/data/postures.json"), faces = read("res://modules/cast/data/faces.json"), look = read("res://modules/cast/data/look.json") }
	var p := Person.new(); p.auto_detail = false
	var mf := "res://modules/cast/people/%s/manifest.json" % who
	p.setup(who, read(mf) if FileAccess.file_exists(mf) else {}, tables); root.add_child(p)
	p.wear_body(load("res://assets/cast/%s/%s.vrm" % [who, who]))
	var chair: Node3D = load("res://assets/campus/models/chair.glb").instantiate(); root.add_child(chair)
	var top := MeshInstance3D.new(); top.mesh = BoxMesh.new(); top.mesh.size = Vector3(1.5, 0.025, 0.5); top.position = Vector3(0, 0.745-0.0125, 0.16+0.25); var tm := StandardMaterial3D.new(); tm.albedo_color = Color(0.72,0.55,0.4); top.material_override = tm; root.add_child(top)
	root.add_child(cam)
	DirAccess.make_dir_absolute("res://shots")
	var post := tables.postures as Dictionary
	for id in a.slice(1):
		if id.begins_with("--"): continue
		var g: bool = post.gestures.has(id)
		var pose := "stand_idle" if g and "--stand" in a else "sit_listen" if g else id
		p.pose(pose, false)
		var seat: bool = post.postures[pose].base == "seat"
		chair.visible = seat; top.visible = seat or pose == "stand_desk"
		p.target = Vector3(0, 1.3, 2.2) if not pose in ["sit_write", "sit_type"] else null
		p.rig.style.tempo = 1.0
		await create_timer(1.3).timeout
		if g:
			p.gesture(id); p.rig._gesture_at = float(post.gestures[id].length) * 0.42; p.rig.style.tempo = 0.0
			for i in 20: await process_frame
		if "--say" in a: p.say("안녕하세요, 자료는 여기 있어요."); for i in 20: await process_frame
		p._off = Vector2.ZERO; p._meet = true; p._meet_left = 5.0
		for i in 3: await process_frame
		print(id, " ", p.rig.shortage, " ", p.rig.spent, "us")
		var y := 0.72 if seat else 0.88
		var views := {front=[Vector3(0,y+0.35,3.3),Vector3(0,y,0)], side=[Vector3(-3.1,y+0.35,0.9),Vector3(0,y,0.1)], q=[Vector3(1.9,y+0.7,2.4),Vector3(0,y+0.1,0.1)]}
		var h := 0.0 if seat else 0.33
		if "--hand" in a: views = {h1=[Vector3(0.5,1.25+h,1.0),Vector3(0,0.82+h,0.3)], h2=[Vector3(-0.75,1.0+h,0.75),Vector3(-0.05,0.8+h,0.28)], face=[Vector3(0.12,1.28+h,1.1),Vector3(0,1.18+h,0)]}
		for v in views:
			cam.position = views[v][0]; cam.look_at(views[v][1]); cam.fov = 26 if not "--hand" in a else 30
			for i in 3: await process_frame
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("res://shots/s_%s_%s.png" % [id, v])
	quit()

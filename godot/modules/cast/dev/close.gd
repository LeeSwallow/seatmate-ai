extends SceneTree
## 가까이 찍기: -s close.gd -- <vrm> <이름> x y z(카메라) x y z(볼 곳) [자세] [noline]
const Human := preload("res://modules/cast/core/human.gd")
const Rig := preload("res://modules/cast/core/person_rig.gd")
func _init() -> void: _run.call_deferred()
func _run() -> void:
	var a := OS.get_cmdline_user_args()
	root.size = Vector2i(900, 800)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.66,0.64,0.62)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.9,0.92,1); env.environment.ambient_light_energy = 0.42
	root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-38, 35, 0); sun.light_energy = 0.62; sun.shadow_enabled = true; sun.directional_shadow_max_distance = 6; root.add_child(sun)
	var p: Node3D = load("res://assets/cast/%s/%s.vrm" % [a[0], a[0]]).instantiate(); root.add_child(p)
	var sk: Skeleton3D = p.find_children("*", "Skeleton3D", true, false)[0]
	for x: AnimationPlayer in p.find_children("*", "AnimationPlayer", true, false): x.active = false
	if a.size() > 8:
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://modules/cast/data/postures.json"))
		var rig := Rig.new(); sk.add_child(rig); sk.move_child(rig, 0)
		rig.start(Human.new(sk), data, {}, {}); rig.stand_or_sit(a[8], false); rig.look = Vector3(0, 1.2, 2)
	if "noline" in a:
		for m: MeshInstance3D in p.find_children("*", "MeshInstance3D", true, false):
			for i in m.mesh.get_surface_count(): (m.mesh.surface_get_material(i) as Material).next_pass = null
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 26
	cam.position = Vector3(float(a[2]), float(a[3]), float(a[4])); cam.look_at(Vector3(float(a[5]), float(a[6]), float(a[7])))
	for i in 40: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://shots/c_%s.png" % a[1]); quit()

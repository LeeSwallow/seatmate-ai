extends SceneTree
func _init() -> void:
	_run.call_deferred()
func _run() -> void:
	root.size = Vector2i(1500, 900)
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.62,0.6,0.58)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.9,0.92,1); env.environment.ambient_light_energy = 0.42
	root.add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-35, 30, 0); sun.light_energy = 0.62; sun.shadow_enabled = true; root.add_child(sun)
	var a: Node3D = (load("res://assets/character/character.vrm") as PackedScene).instantiate(); root.add_child(a); a.position.x = -0.32
	var b: Node3D = (load("res://assets/cast/cha_doyeon/cha_doyeon.vrm") as PackedScene).instantiate(); root.add_child(b); b.position.x = 0.32
	for m in [a, b]:
		var sk: Skeleton3D = m.find_children("*", "Skeleton3D", true, false)[0]
		print(sk.get_path(), " bones ", sk.get_bone_count(), " scale ", sk.motion_scale, " hips ", sk.get_bone_global_rest(sk.find_bone("Hips")).origin, " foot ", sk.get_bone_global_rest(sk.find_bone("LeftFoot")).origin)
		for s in ["Left", "Right"]:
			var i := sk.find_bone(s + "UpperArm")
			sk.set_bone_pose_rotation(i, sk.get_bone_pose_rotation(i) * Quaternion(Vector3.RIGHT, deg_to_rad(68)) if false else sk.get_bone_pose_rotation(i))
		if m == b:
			for c in m.get_children(): print(c.name, " ", c.get_class(), " ", c.get_script().resource_path if c.get_script() else "")
			for x: MeshInstance3D in m.find_children("*", "MeshInstance3D", true, false):
				print(x.name, " surf ", x.mesh.get_surface_count(), " ", x.mesh.surface_get_material(0).get_class(), " ", (x.mesh.surface_get_material(0) as ShaderMaterial).shader.resource_path if x.mesh.surface_get_material(0) is ShaderMaterial else "")
			for i in sk.get_bone_count(): if sk.get_bone_name(i).begins_with("J_"): printraw(sk.get_bone_name(i), "<", sk.get_bone_name(sk.get_bone_parent(i)), " ")
			print()
	var cam := Camera3D.new(); root.add_child(cam); cam.fov = 28
	DirAccess.make_dir_absolute("res://shots")
	for v in [["full", Vector3(0, 0.95, 3.9), Vector3(0, 0.82, 0)], ["face", Vector3(0, 1.45, 1.6), Vector3(0, 1.42, 0)], ["close", Vector3(0.15, 1.42, 0.95), Vector3(0.32, 1.42, 0)]]:
		cam.position = v[1]; cam.look_at(v[2]); 
		for i in 12: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://shots/pair_%s.png" % v[0])
	quit()

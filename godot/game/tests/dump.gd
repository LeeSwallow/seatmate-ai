extends SceneTree
func _init():
	for p in ["res://assets/character/character.vrm","res://assets/props/tablet.glb","res://assets/props/lecture_desk.glb","res://assets/furniture.glb"]:
		var s: Node = load(p).instantiate()
		print("== ", p); walk(s, 0)
	quit()
func walk(n: Node, d: int):
	var t := ""
	if n is MeshInstance3D:
		var m: Mesh = n.mesh
		var tris := 0
		for i in m.get_surface_count():
			tris += m.surface_get_array_index_len(i) / 3
		t = " surfaces=%d tris=%d blend=%d aabb=%s" % [m.get_surface_count(), tris, m.get_blend_shape_count(), m.get_aabb()]
		for i in m.get_surface_count():
			var mat = m.surface_get_material(i)
			t += "\n" + "  ".repeat(d+2) + "[%d] %s %s %s next=%s" % [i, m.surface_get_name(i), mat.resource_name if mat else "-", (mat.shader.resource_path.get_file() if mat is ShaderMaterial else mat.get_class()) if mat else "-", mat.next_pass.shader.resource_path.get_file() if mat and mat.next_pass else "-"]
	if n is Skeleton3D:
		t = " bones=%d" % n.get_bone_count()
		if d < 4 and n.get_bone_count() > 50:
			for b in ["Hips","Spine","Chest","UpperChest","Neck","Head","LeftEye","LeftShoulder","LeftUpperArm","LeftLowerArm","LeftHand","LeftIndexProximal","LeftThumbMetacarpal","LeftUpperLeg","LeftLowerLeg"]:
				var i = n.find_bone(b)
				if i < 0: t += "\n   MISSING " + b
				else: t += "\n   %s parent=%s pos=%s rot=%s" % [b, n.get_bone_name(n.get_bone_parent(i)), n.get_bone_global_rest(i).origin, n.get_bone_global_rest(i).basis.get_euler() * 180/PI]
	if n is AnimationPlayer:
		t = " " + str(n.get_animation_list())
	print("  ".repeat(d), n.name, " (", n.get_class(), ")", t)
	for c in n.get_children(): walk(c, d+1)

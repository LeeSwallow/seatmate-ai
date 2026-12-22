extends SceneTree
func _init():
	var s: Node = load("res://assets/cast/cha_doyeon/cha_doyeon.vrm").instantiate()
	for m: MeshInstance3D in s.find_children("*","MeshInstance3D",true,false):
		var o := []
		for i in m.mesh.get_blend_shape_count(): o.append(m.mesh.get_blend_shape_name(i))
		if o: print(m.name, o)
		var mb := 0
		for i in m.mesh.get_surface_count(): mb += m.mesh.surface_get_array_len(i)
		print(m.name, " verts ", mb, " aabb ", m.mesh.get_aabb())
	print(s.get_meta_list(), s.get("vrm_meta"))
	quit()

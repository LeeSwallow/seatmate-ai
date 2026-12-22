extends SceneTree
func _init():
	for p in ["res://assets/character/character.vrm", "res://assets/cast/cha_doyeon/cha_doyeon.vrm"]:
		var s: Node = load(p).instantiate()
		for m: MeshInstance3D in s.find_children("*","MeshInstance3D",true,false):
			for i in m.mesh.get_surface_count():
				var x := m.mesh.surface_get_material(i) as ShaderMaterial
				if x == null: print(m.name, i, " none"); continue
				var o := x.next_pass as ShaderMaterial
				var a := []
				for k in ["_ShadeColor","_ShadeShift","_ShadeToony","_LightColorAttenuation","_IndirectLightIntensity","_RimColor","_Cutoff","_ReceiveShadowRate","_ShadingGradeRate"]: a.append("%s=%s" % [k.trim_prefix("_"), str(x.get_shader_parameter(k)).left(38)])
				print(m.name, " ", x.resource_name, " ", x.shader.resource_path.get_file(), " ", ", ".join(a), " | 외곽선 ", [o.get_shader_parameter("_OutlineWidth"), o.get_shader_parameter("_OutlineColor"), o.get_shader_parameter("_OutlineLightingMix")] if o else "없음")
				if i > 1 and m.name.begins_with("Hair"): break
		for m: MeshInstance3D in s.find_children("*","MeshInstance3D",true,false):
			var sm := m.mesh as ArrayMesh
			var lods := []
			for i in mini(sm.get_surface_count(), 4): lods.append((RenderingServer.mesh_get_surface(sm.get_rid(), i).get("lods", []) as Array).size())
			print(m.name, " 단계 ", lods, " 셰이프 ", sm.get_blend_shape_count(), " skin ", m.skin != null)
	quit()

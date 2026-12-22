@tool
extends EditorScenePostImport
## character.vrm을 가져올 때 한 번 한다.
##  1. 같은 재질의 면을 합친다. 머리카락만 73조각이라 그대로 두면 그리는 횟수가 그만큼 늘어난다
##  2. 한쪽 입꼬리만 올린 모양(MTH_Fun_Left)을 만든다. 웹에서는 face.ts의 addHalfSmile이 실행 중에 만든다

func _post_import(scene: Node) -> Object:
	for node: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var before: int = node.mesh.get_surface_count()
		node.mesh = _rebuild(node.mesh)
		print("[post] %s: 면 %d → %d, 모양 %d" % [node.name, before, node.mesh.get_surface_count(), node.mesh.get_blend_shape_count()])
	return scene

func _rebuild(old: ArrayMesh) -> ArrayMesh:
	var smile := -1
	for i in old.get_blend_shape_count():
		if str(old.get_blend_shape_name(i)).to_lower().ends_with("fcl_mth_fun"):
			smile = i
	var groups := {} # 재질 → 면 번호들
	for i in old.get_surface_count():
		var m := old.surface_get_material(i)
		if not groups.has(m):
			groups[m] = []
		groups[m].append(i)
	var made := ArrayMesh.new()
	made.resource_name = old.resource_name
	made.blend_shape_mode = old.blend_shape_mode
	for i in old.get_blend_shape_count():
		made.add_blend_shape(old.get_blend_shape_name(i))
	if smile >= 0:
		made.add_blend_shape(str(old.get_blend_shape_name(smile)) + "_Left")
	for m: Material in groups:
		var arrays := []
		var shapes: Array[Array] = []
		for i: int in groups[m]:
			var part := old.surface_get_arrays(i)
			var part_shapes := old.surface_get_blend_shape_arrays(i)
			if smile >= 0:
				part_shapes.append(_half(part, part_shapes[smile], old.blend_shape_mode))
			if arrays.is_empty():
				arrays = part
				shapes = part_shapes
				continue
			var count: int = arrays[Mesh.ARRAY_VERTEX].size()
			for k in Mesh.ARRAY_MAX:
				if arrays[k] == null or part[k] == null:
					continue
				if k == Mesh.ARRAY_INDEX:
					var index: PackedInt32Array = part[k]
					for n in index.size():
						index[n] += count
					arrays[k] += index
				else:
					arrays[k] += part[k]
			for s in shapes.size():
				for k in shapes[s].size():
					if shapes[s][k] != null and part_shapes[s][k] != null:
						shapes[s][k] += part_shapes[s][k]
		# 뼈를 8개씩 쓰는 면이면 그 표시를 남겨야 한다
		var flags := 0
		if arrays[Mesh.ARRAY_BONES] != null and arrays[Mesh.ARRAY_BONES].size() == arrays[Mesh.ARRAY_VERTEX].size() * 8:
			flags |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes, {}, flags)
		made.surface_set_material(made.get_surface_count() - 1, m)
		made.surface_set_name(made.get_surface_count() - 1, m.resource_name)
	return made

## 왼쪽 입꼬리만 남긴다. 반대쪽도 아주 조금 움직여야 자연스럽다
func _half(base: Array, full: Array, mode: int) -> Array:
	var out := full.duplicate(true)
	var at: PackedVector3Array = base[Mesh.ARRAY_VERTEX]
	for k in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
		if out[k] == null:
			continue
		var moved: PackedVector3Array = out[k]
		var rest: PackedVector3Array = base[k]
		for i in moved.size():
			var keep := 0.12 + 0.88 * smoothstep(-0.008, 0.008, -at[i].x) # 웹과 같은 쪽: 보는 사람의 왼쪽
			moved[i] = rest[i].lerp(moved[i], keep) if mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED else moved[i] * keep
		out[k] = moved
	return out

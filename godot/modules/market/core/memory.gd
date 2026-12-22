extends RefCounted
## 들고 있는 것의 크기를 잰다. 그림과 모델이 GPU에서 차지하는 크기를 형식과 점의 수로 계산한다.

const MB := 1048576.0


## 노드 아래에 있는 그림과 모델을 한 번씩만 센다
static func of_node(root: Node, seen := {}) -> int:
	var total := 0
	var all: Array = [root]
	all.append_array(root.find_children("*", "", true, false))
	for n: Node in all:
		if n is MeshInstance3D and n.mesh:
			total += of_mesh(n.mesh, seen)
			for i in n.get_surface_override_material_count():
				total += of_material(n.get_surface_override_material(i), seen)
			total += of_material(n.material_override, seen)
		elif n is MultiMeshInstance3D and n.multimesh and n.multimesh.mesh:
			total += of_mesh(n.multimesh.mesh, seen) + n.multimesh.instance_count * 64
		elif n is TextureRect or n is Sprite2D or n is Sprite3D:
			total += of_texture(n.texture, seen)
		elif n is SubViewport:
			total += n.size.x * n.size.y * 8 * (1 if n.msaa_3d == Viewport.MSAA_DISABLED else 2)
	return total


static func of_mesh(mesh: Mesh, seen := {}) -> int:
	if seen.has(mesh):
		return 0
	seen[mesh] = true
	var total := 0
	for i in mesh.get_surface_count():
		if mesh is ArrayMesh:
			total += mesh.surface_get_array_len(i) * (52 + mesh.get_blend_shape_count() * 20) + mesh.surface_get_array_index_len(i) * 4
		else:
			total += 65536
		total += of_material(mesh.surface_get_material(i), seen)
	return total


static func of_material(m: Material, seen := {}) -> int:
	if m == null or seen.has(m):
		return 0
	seen[m] = true
	var total := 0
	if m is ShaderMaterial and m.shader:
		for p: Dictionary in m.shader.get_shader_uniform_list():
			var v: Variant = m.get_shader_parameter(p.name)
			if v is Texture2D:
				total += of_texture(v, seen)
	else:
		for p: Dictionary in m.get_property_list():
			if p.type == TYPE_OBJECT and p.usage & PROPERTY_USAGE_STORAGE:
				var v: Variant = m.get(p.name)
				if v is Texture2D:
					total += of_texture(v, seen)
	total += of_material(m.next_pass, seen)
	return total


static func of_texture(t: Texture2D, seen := {}) -> int:
	if t == null or seen.has(t):
		return 0
	seen[t] = true
	if t is ViewportTexture:
		return 0
	var pixels := t.get_width() * t.get_height()
	var bits := 32.0
	var mips := false
	if t is CompressedTexture2D or t is ImageTexture or t is PortableCompressedTexture2D:
		var f: int = t.get_format() if t.has_method("get_format") else Image.FORMAT_RGBA8
		bits = _bits(f)
		mips = t.has_mipmaps() if t.has_method("has_mipmaps") else true
	return int(pixels * bits / 8.0 * (1.34 if mips else 1.0))


static func of_resource(res: Variant, seen := {}) -> int:
	if res is Texture2D:
		return of_texture(res, seen)
	if res is Mesh:
		return of_mesh(res, seen)
	if res is Material:
		return of_material(res, seen)
	if res is AudioStreamWAV:
		return res.data.size()
	return 0


static func _bits(format: int) -> float:
	match format:
		Image.FORMAT_L8, Image.FORMAT_R8:
			return 8.0
		Image.FORMAT_LA8, Image.FORMAT_RG8, Image.FORMAT_RGBA4444, Image.FORMAT_RGB565:
			return 16.0
		Image.FORMAT_RGB8, Image.FORMAT_RGBA8:
			return 32.0
		Image.FORMAT_DXT1, Image.FORMAT_RGTC_R, Image.FORMAT_ETC, Image.FORMAT_ETC2_RGB8, Image.FORMAT_ETC2_R11:
			return 4.0
		Image.FORMAT_DXT3, Image.FORMAT_DXT5, Image.FORMAT_RGTC_RG, Image.FORMAT_BPTC_RGBA, Image.FORMAT_BPTC_RGBF, Image.FORMAT_BPTC_RGBFU, Image.FORMAT_ETC2_RGBA8, Image.FORMAT_DXT5_RA_AS_RG, Image.FORMAT_ETC2_RA_AS_RG:
			return 8.0
		Image.FORMAT_RGBAH:
			return 64.0
		Image.FORMAT_RGBAF:
			return 128.0
	return 32.0

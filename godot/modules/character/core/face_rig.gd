extends RefCounted
## 얼굴. 세부 모양의 이름과 세기를 받아 블렌드 셰이프에 옮긴다.
## 모델 파일은 고치지 않는다. 한쪽만 웃는 입처럼 모델에 없는 모양은 켤 때 메모리에서 만든다.

const PREFIX := "fcl_"
const EASE := 0.008 # 얼굴 한가운데에서 양쪽이 섞이는 폭(미터)
const REST := 0.12 # 반대쪽도 아주 조금 움직여야 자연스럽다

var targets: Dictionary[String, Array] = {} # 모양 이름(소문자) → [[메시, 번호], ...]
var presets: Dictionary[String, Dictionary] = {} # VRM 표준 표정 → { 모양: 세기 }
var values: Dictionary[String, float] = {}
var built_ms := 0
var shape_bytes := 0
var _shown: Dictionary[String, float] = {}
var _blush: Array[MeshInstance3D] = []
var _material: StandardMaterial3D


## halves: 양쪽으로 나눌 모양(MTH_Fun ...), keep: 쓸 모양의 목록. 비우면 모두 남긴다
func setup(avatar: Node, skeleton: Skeleton3D, halves: PackedStringArray, keep: PackedStringArray) -> void:
	var began := Time.get_ticks_msec()
	_read_presets(avatar)
	for m: MeshInstance3D in avatar.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null or m.mesh.get_blend_shape_count() == 0:
			continue
		m.mesh = _rebuild(m.mesh, halves, keep)
		for i in m.mesh.get_blend_shape_count():
			var name := short(m.mesh.get_blend_shape_name(i))
			if not targets.has(name):
				targets[name] = []
			targets[name].append([m, i])
	_add_blush(avatar, skeleton)
	built_ms = Time.get_ticks_msec() - began


static func short(name: String) -> String:
	var low := name.to_lower()
	var at := low.rfind(PREFIX)
	return low.substr(at + PREFIX.length()) if at >= 0 else low


## 모델에 한쪽만 움직이는 모양이 이미 있으면 그것을 쓰고, 없으면 나눠 만든다. 안 쓰는 모양은 뺀다
func _rebuild(mesh: Mesh, halves: PackedStringArray, keep: PackedStringArray) -> Mesh:
	if not mesh is ArrayMesh:
		return mesh
	var source := mesh as ArrayMesh
	var names: Array[StringName] = []
	var own: Dictionary[String, int] = {}
	for i in source.get_blend_shape_count():
		own[short(source.get_blend_shape_name(i))] = i
	var plan: Array[Dictionary] = [] # { from, side }
	for i in source.get_blend_shape_count():
		var name := short(source.get_blend_shape_name(i))
		if keep.is_empty() or keep.has(name):
			names.append(source.get_blend_shape_name(i))
			plan.append({ from = i, side = 0 })
	for h in halves:
		var from: int = own.get(h.to_lower(), -1)
		if from < 0:
			continue
		for side: int in [1, -1]: # 하린의 왼쪽이 +X
			var name := "%s_%s" % [h.to_lower(), "l" if side > 0 else "r"]
			if own.has(name):
				continue
			names.append(StringName("Fcl_" + name))
			plan.append({ from = from, side = side })
	if plan.is_empty():
		return mesh
	var out := ArrayMesh.new()
	out.resource_name = source.resource_name
	out.blend_shape_mode = source.blend_shape_mode
	for n in names:
		out.add_blend_shape(n)
	for s in source.get_surface_count():
		var arrays := source.surface_get_arrays(s)
		var base: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var shapes := source.surface_get_blend_shape_arrays(s)
		var made: Array[Array] = []
		for p in plan:
			made.append(shapes[p.from] if p.side == 0 else _half(shapes[p.from], arrays, base, p.side, source.blend_shape_mode))
		out.add_surface_from_arrays(source.surface_get_primitive_type(s), arrays, made, {}, source.surface_get_format(s) & (Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS))
		out.surface_set_material(s, source.surface_get_material(s))
		out.surface_set_name(s, source.surface_get_name(s))
		shape_bytes += base.size() * made.size() * 24
	return out


static func _half(shape: Array, arrays: Array, base: PackedVector3Array, side: int, mode: int) -> Array:
	var out := shape.duplicate(true)
	var relative := mode == Mesh.BLEND_SHAPE_MODE_RELATIVE
	for kind: int in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL]:
		if shape[kind] == null:
			continue
		var from: PackedVector3Array = arrays[kind]
		var to: PackedVector3Array = shape[kind]
		var mixed := PackedVector3Array()
		mixed.resize(to.size())
		for i in to.size():
			var k := REST + (1 - REST) * smoothstep(-EASE, EASE, base[i].x * side)
			mixed[i] = to[i] * k if relative else from[i].lerp(to[i], k)
		out[kind] = mixed
	return out


## VRM 표준 표정(happy, aa ...)이 어떤 모양으로 되어 있는지 애니메이션에서 읽는다
func _read_presets(avatar: Node) -> void:
	for player: AnimationPlayer in avatar.find_children("*", "AnimationPlayer", true, false):
		for name in player.get_animation_list():
			var anim := player.get_animation(name)
			var parts := {}
			for i in anim.get_track_count():
				if anim.track_get_type(i) == Animation.TYPE_BLEND_SHAPE and anim.track_get_key_count(i) > 0:
					var v := float(anim.track_get_key_value(i, anim.track_get_key_count(i) - 1))
					if v > 0:
						parts[short(String(anim.track_get_path(i).get_concatenated_subnames()))] = v
			if not parts.is_empty():
				presets[String(name).to_lower()] = parts


## 표정에 적힌 모양이 이 모델에 있으면 그대로, 없으면 표준 표정으로 바꿔 준다
func resolve(x: Resource) -> Dictionary[String, float]:
	var out: Dictionary[String, float] = {}
	var missing := false
	for name: String in x.parts:
		if targets.has(name.to_lower()):
			out[name.to_lower()] = float(x.parts[name])
		else:
			missing = true
	if missing and not (x.instead as Dictionary).is_empty():
		out.clear()
		for name: String in x.instead:
			for part: String in presets.get(name.to_lower(), {}):
				out[part] = maxf(out.get(part, 0.0), float(presets[name.to_lower()][part]) * float(x.instead[name]))
	return out


func set_value(name: String, v: float) -> void:
	values[name] = v


func apply() -> void:
	for name in values:
		var v := clampf(values[name], 0, 1)
		if absf(v - _shown.get(name, 0.0)) < 0.0005:
			continue
		_shown[name] = v
		for t: Array in targets.get(name, []):
			(t[0] as MeshInstance3D).set_blend_shape_value(t[1], v)


## 볼의 홍조. 얼굴 표면을 앞에서 찾아 그 위에 부드러운 빛을 붙인다
func _add_blush(avatar: Node, skeleton: Skeleton3D) -> void:
	var head := skeleton.find_bone("Head")
	var eyes := [skeleton.find_bone("LeftEye"), skeleton.find_bone("RightEye")]
	if head < 0 or eyes.has(-1):
		return
	var triangles := PackedVector3Array()
	for m: MeshInstance3D in avatar.find_children("*", "MeshInstance3D", true, false):
		if m.mesh != null and m.mesh.get_blend_shape_count() > 0:
			triangles.append_array(m.mesh.get_faces())
	var gradient := Gradient.new()
	gradient.offsets = PackedFloat32Array([0, 0.5, 1])
	gradient.colors = PackedColorArray([Color(1, 0.376, 0.408, 0.6), Color(1, 0.43, 0.455, 0.35), Color(1, 0.47, 0.47, 0)])
	var glow := GradientTexture2D.new()
	glow.gradient = gradient
	glow.width = 64
	glow.height = 64
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	_material = StandardMaterial3D.new()
	_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_material.albedo_texture = glow
	_material.render_priority = 2
	_material.albedo_color.a = 0.0
	var holder := BoneAttachment3D.new()
	holder.name = "Blush"
	skeleton.add_child(holder)
	holder.bone_name = "Head"
	var rest := skeleton.get_bone_global_rest(head)
	for b: int in eyes:
		var eye := skeleton.get_bone_global_rest(b).origin
		var x := rest.origin.x + (eye.x - rest.origin.x) * 1.5
		var from := Vector3(x, eye.y - 0.036, eye.z + 0.5)
		var best := INF
		for i in range(0, triangles.size(), 3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(from, Vector3(0, 0, -1), triangles[i], triangles[i + 1], triangles[i + 2])
			if hit != null:
				best = minf(best, from.z - (hit as Vector3).z)
		if best == INF:
			continue
		var patch := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.058, 0.034)
		patch.mesh = quad
		patch.material_override = _material
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		patch.visible = false
		holder.add_child(patch)
		var side := signf(x - rest.origin.x)
		patch.transform = rest.affine_inverse() * Transform3D(Basis(Vector3.UP, side * 0.5), Vector3(x, from.y, from.z - best + 0.004))
		_blush.append(patch)


func set_blush(amount: float) -> void:
	for p in _blush:
		p.visible = amount > 0.01
	if _material:
		_material.albedo_color.a = clampf(amount, 0, 1) * 0.72

extends Node
## 캐릭터 하나에 옷을 입힌다. 옷장(wardrobe.gd)과 마켓의 미리보기가 함께 쓴다.
##
## 캐릭터의 뼈대와 재질은 고치지 않는다. 옷은 뼈대 아래에 새 노드로 붙고, 몸은 옷에 덮인 면을 뺀 사본으로 바꿔 끼운다.
## release()를 부르면 처음 모습으로 돌아간다.

const BodyMap := preload("body_map.gd")
const Follower := preload("follower.gd")
const Shapes := preload("shapes.gd")
const CLOTH := preload("../shaders/cloth.gdshader")
const CLOTH_FUR := preload("../shaders/fur.gdshader")
const OUTLINE := preload("../shaders/outline.gdshader")

const Look := preload("res://modules/look/look.gd")

## 캐릭터 재질에서 옷으로 옮기는 값. 앱이 빛에 맞춰 노출을 바꾸면 옷도 따라간다
const TONE := Look.Tone.SHARED
## 모델이 처음부터 입고 있는 옷. 자리마다 재질 이름에 들어 있는 글자
const OWN := { top = "Tops", bottom = "Bottoms", shoes = "Shoes" }

## 겉옷에 덮인 안쪽 옷의 점을 안으로 넣는 깊이(미터). 안쪽 옷과 살갗 사이의 여유(13mm쯤)보다 작다
const TUCK := 0.004

var skeleton: Skeleton3D
var body: MeshInstance3D
var worn := {} # 자리 → { item, variant, nodes }
var floor_offset := 0.0 # 신발 굽의 높이. 서 있을 때 몸을 이만큼 올린다

var _whole: Mesh # 자르기 전의 몸
var _surfaces: Array[Dictionary] = [] # 몸의 면마다 { arrays, material, name, own, cells }
var _binds := {} # 뼈 이름 → 몸의 bind pose
var _part_of_bind := PackedInt32Array()
var _joints := {}
var _tone: ShaderMaterial # 노출을 베껴 올 재질
var _toned: Array[ShaderMaterial] = []
var _last_tone := []
var _active: Array[Object] = [] # 프레임마다 움직이는 것(흔들리는 뼈, 바로잡는 모양)

## character: godot-vrm이 읽은 캐릭터. 뼈대와 Body라는 메시가 있어야 한다. 되면 true
func setup(character: Node) -> bool:
	skeleton = character if character is Skeleton3D else character.find_child("GeneralSkeleton", true, false)
	if skeleton == null:
		var found := character.find_children("*", "Skeleton3D", true, false)
		skeleton = found[0] if found else null
	if skeleton == null:
		push_error("옷장: 뼈대를 찾지 못했다")
		return false
	for m: MeshInstance3D in skeleton.get_parent().find_children("*", "MeshInstance3D", true, false):
		if m.mesh and _has_surface(m.mesh, "_SKIN") and not _has_surface(m.mesh, "Face_"):
			body = m
	if body == null or body.skin == null:
		push_error("옷장: 몸의 메시를 찾지 못했다")
		return false
	_read_body()
	skeleton.skeleton_updated.connect(_follow)
	return true

func release() -> void:
	if skeleton and skeleton.skeleton_updated.is_connected(_follow):
		skeleton.skeleton_updated.disconnect(_follow)
	for slot in worn.keys():
		_drop(slot)
	if is_instance_valid(body) and _whole:
		_set_body(_whole)
	_whole = null

func _exit_tree() -> void:
	release()

## 입을 것을 한 번에 정한다. set: 자리 → { item: Dictionary, variant: String, scene: PackedScene, textures: Dictionary }
## 지금 입은 것과 같은 것은 다시 만들지 않는다
func dress(set_: Dictionary) -> void:
	for slot: String in worn.keys():
		if not set_.has(slot) or set_[slot].item.id != worn[slot].item.id or set_[slot].variant != worn[slot].variant:
			_drop(slot)
	for slot: String in set_:
		if not worn.has(slot):
			worn[slot] = _put(set_[slot])
	_mask()

func _drop(slot: String) -> void:
	for n: Node in worn[slot].nodes:
		if is_instance_valid(n):
			_active.erase(n)
			n.queue_free()
	for s in worn[slot].shapes:
		_active.erase(s)
	for m in worn[slot].materials:
		_toned.erase(m)
	worn.erase(slot)

func _put(piece: Dictionary) -> Dictionary:
	var out := { item = piece.item, variant = piece.variant, nodes = [], meshes = [], materials = [], shapes = [] }
	if piece.get("scene") == null: # 모델이 처음부터 입고 있는 옷
		return out
	var scene: Node = (piece.scene as PackedScene).instantiate() if piece.scene is PackedScene else (piece.scene as Node).duplicate()
	var rig: Skeleton3D = scene.find_children("*", "Skeleton3D", true, false)[0]
	var springs: Array = piece.item.get("springs", [])
	var holder: Skeleton3D = skeleton
	if springs:
		var f := Follower.new()
		f.name = "Outfit_" + piece.item.id
		skeleton.add_child(f)
		f.setup(skeleton, rig, _binds, springs, piece.item.get("sway", {}))
		holder = f
		out.nodes.append(f)
		_active.append(f)
	for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var n := MeshInstance3D.new()
		n.name = piece.item.id + "_" + m.name
		n.mesh = m.mesh
		n.skin = m.skin if springs else _rebind(m.skin, rig)
		n.extra_cull_margin = 0.6
		n.layers = body.layers # 인물만 비추는 빛이 옷에도 닿게
		holder.add_child(n)
		n.skeleton = n.get_path_to(holder)
		for i in m.mesh.get_surface_count():
			var name: String = m.mesh.surface_get_material(i).resource_name if m.mesh.surface_get_material(i) else ""
			var mat := _material(piece, "fur" in name)
			n.set_surface_override_material(i, mat)
			out.materials.append(mat)
			_toned.append(mat)
		out.nodes.append(n)
		out.meshes.append(n)
		if m.mesh.get_blend_shape_count():
			var s := Shapes.new(n, skeleton)
			out.shapes.append(s)
			_active.append(s)
	scene.free()
	_last_tone.clear()
	_copy_tone()
	return out

func _material(piece: Dictionary, fur: bool) -> ShaderMaterial:
	var item: Dictionary = piece.item
	var look: Dictionary = item.get("look", {}).duplicate()
	var variant: Dictionary = item.get("variants", {}).get(piece.variant, {})
	look.merge(variant.get("look", {}), true)
	var mat := ShaderMaterial.new()
	mat.shader = CLOTH_FUR if fur else CLOTH
	var tints: Array = variant.get("tints", [])
	for i in tints.size():
		mat.set_shader_parameter("tint_%d" % (i + 1), Color(tints[i]))
	if fur:
		mat.set_shader_parameter("fur_color", Color(variant.get("fur", "#fffaf2")))
	else:
		for k: String in piece.textures:
			mat.set_shader_parameter(k + "_tex", piece.textures[k])
	for k: String in look:
		mat.set_shader_parameter(k, Color(look[k]) if look[k] is String else look[k])
	if not fur and item.get("outline", true):
		var line := ShaderMaterial.new()
		line.shader = OUTLINE
		mat.next_pass = line
	return mat

## 옷의 뼈 이름을 캐릭터의 뼈에 잇는다. 묶는 자세는 몸의 것을 그대로 써서, 뼈대를 어떻게 읽어 왔든 어긋나지 않는다
func _rebind(from: Skin, rig: Skeleton3D) -> Skin:
	var out := Skin.new()
	for i in from.get_bind_count():
		var name := from.get_bind_name(i)
		if name.is_empty():
			name = rig.get_bone_name(from.get_bind_bone(i))
		var to: String = name if _binds.has(name) else "Hips"
		out.add_named_bind(to, _binds.get(to, from.get_bind_pose(i)))
	return out

# ---------- 몸 ----------
func _read_body() -> void:
	_whole = body.mesh
	for i in body.skin.get_bind_count():
		var name := body.skin.get_bind_name(i)
		if name.is_empty():
			name = skeleton.get_bone_name(body.skin.get_bind_bone(i))
		_binds[name] = body.skin.get_bind_pose(i)
		_part_of_bind.append(BodyMap.part_of(name))
	_joints = BodyMap.joints_of(func(n: String) -> Vector3: return (_binds[n] as Transform3D).affine_inverse().origin if _binds.has(n) else Vector3.ZERO)
	_surfaces.clear()
	for i in _whole.get_surface_count():
		var mat := _whole.surface_get_material(i)
		var name := mat.resource_name if mat else ""
		var own := ""
		for k: String in OWN:
			if OWN[k] in name:
				own = k
		if own == "top" and mat is ShaderMaterial:
			_tone = body.get_active_material(i) # 미리보기는 제 사본을 덮어쓴다. 원래 재질에는 본 앱의 노출이 들어 있다
		var arrays := _whole.surface_get_arrays(i)
		_surfaces.append({ arrays = arrays, material = mat, name = name, own = own, cells = BodyMap.locate(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_BONES], arrays[Mesh.ARRAY_WEIGHTS], _part_of_bind, _joints) if own == "" else PackedInt32Array() })
	if _tone == null and _whole.surface_get_material(0) is ShaderMaterial:
		_tone = body.get_active_material(0)

func _has_surface(mesh: Mesh, text: String) -> bool:
	for i in mesh.get_surface_count():
		var m := mesh.surface_get_material(i)
		if m and text in m.resource_name:
			return true
	return false

## 옷에 덮인 살과, 겉옷에 덮인 안쪽 옷의 면을 뺀다
func _mask() -> void:
	var skin := PackedByteArray() # 살을 가리는 칸
	var hide := {}
	for slot: String in worn:
		var item: Dictionary = worn[slot].item
		if worn[slot].meshes.is_empty():
			continue
		for s in item.get("replaces", [item.slot]):
			hide[s] = true
		skin = _merge(skin, BodyMap.read_cover(item.get("cover", {})))
	if hide.is_empty() and skin.is_empty():
		_set_body(_whole)
	else:
		var made := ArrayMesh.new()
		for s in _surfaces:
			if s.own != "" and hide.has(s.own):
				continue
			var index: PackedInt32Array = s.arrays[Mesh.ARRAY_INDEX]
			if s.own == "" and not skin.is_empty():
				index = _cut(index, s.cells, skin)
			if index.is_empty():
				continue
			var arrays: Array = s.arrays.duplicate()
			arrays[Mesh.ARRAY_INDEX] = index
			made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
			made.surface_set_material(made.get_surface_count() - 1, s.material)
			made.surface_set_name(made.get_surface_count() - 1, s.name)
		_set_body(made)
	for slot: String in worn:
		_mask_inner(slot)

## 몸의 메시를 바꿔 끼운다. 미리보기처럼 면마다 재질을 덮어쓴 캐릭터도 있어서, 덮어쓴 재질을 원래 재질에 맞춰 옮겨 준다
func _set_body(mesh: Mesh) -> void:
	var keep := {}
	if body.mesh:
		for i in body.mesh.get_surface_count():
			var own := body.get_surface_override_material(i)
			if own and body.mesh.surface_get_material(i):
				keep[body.mesh.surface_get_material(i)] = own
	body.mesh = mesh
	for i in mesh.get_surface_count():
		body.set_surface_override_material(i, keep.get(mesh.surface_get_material(i)))

func _merge(a: PackedByteArray, b: PackedByteArray) -> PackedByteArray:
	if a.is_empty():
		return b
	for i in a.size():
		a[i] = a[i] | b[i]
	return a

static func _cut(index: PackedInt32Array, cells: PackedInt32Array, hidden: PackedByteArray) -> PackedInt32Array:
	var out := PackedInt32Array()
	for i in range(0, index.size(), 3):
		var a := cells[index[i]]
		var b := cells[index[i + 1]]
		var c := cells[index[i + 2]]
		if a >= 0 and b >= 0 and c >= 0 and hidden[a] and hidden[b] and hidden[c]:
			continue
		out.append(index[i])
		out.append(index[i + 1])
		out.append(index[i + 2])
	return out

## 덮인 칸의 점을 안으로 넣는다
static func _tuck(points: PackedVector3Array, normals: PackedVector3Array, cells: PackedInt32Array, hidden: PackedByteArray) -> PackedVector3Array:
	var out := points.duplicate()
	for i in out.size():
		if cells[i] >= 0 and hidden[cells[i]]:
			out[i] -= normals[i] * TUCK
	return out

## 더 바깥에 입은 옷이 덮는 자리를 지운다.
## 덮인 칸과 드러난 칸에 걸친 면은 남는데, 그 면에서 덮인 쪽의 점은 TUCK만큼 안으로 넣는다. 그러지 않으면 겉옷을 뚫고 나온 조각이 보인다
func _mask_inner(slot: String) -> void:
	var me: Dictionary = worn[slot]
	var layer: int = me.item.get("layer", 1)
	var over := PackedByteArray()
	for other: String in worn:
		if other != slot and int(worn[other].item.get("layer", 1)) > layer and not worn[other].meshes.is_empty():
			over = _merge(over, BodyMap.read_cover(worn[other].item.get("cover_inner", worn[other].item.get("cover", {}))))
	for n: MeshInstance3D in me.meshes:
		var whole: ArrayMesh = n.get_meta("whole", n.mesh)
		if over.is_empty():
			n.mesh = whole
			continue
		n.set_meta("whole", whole)
		var made := ArrayMesh.new()
		made.blend_shape_mode = whole.blend_shape_mode
		for i in whole.get_blend_shape_count():
			made.add_blend_shape(whole.get_blend_shape_name(i))
		for i in whole.get_surface_count():
			var arrays := whole.surface_get_arrays(i)
			var part := PackedInt32Array()
			for b in n.skin.get_bind_count():
				part.append(BodyMap.part_of(n.skin.get_bind_name(b)))
			var cells := BodyMap.locate(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_BONES], arrays[Mesh.ARRAY_WEIGHTS], part, _joints)
			arrays[Mesh.ARRAY_INDEX] = _cut(arrays[Mesh.ARRAY_INDEX], cells, over)
			arrays[Mesh.ARRAY_VERTEX] = _tuck(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], cells, over)
			if arrays[Mesh.ARRAY_INDEX].is_empty(): # 모두 덮이면 보이지 않는 면 하나만 남긴다. 재질의 차례를 지키기 위해서다
				arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 0, 0])
			made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, whole.surface_get_blend_shape_arrays(i))
			made.surface_set_material(i, whole.surface_get_material(i))
		n.mesh = made

# ---------- 프레임마다 ----------
func _follow() -> void:
	for a in _active:
		a.follow()

func _process(_dt: float) -> void:
	_copy_tone()

func _copy_tone() -> void:
	if _tone == null or _toned.is_empty():
		return
	var now := []
	for k: String in TONE:
		now.append(_tone.get_shader_parameter(k))
	if now == _last_tone:
		return
	_last_tone = now
	for m in _toned:
		for i in TONE.size():
			if now[i] != null:
				m.set_shader_parameter(TONE[i], now[i])
		if m.next_pass and _tone.next_pass is ShaderMaterial:
			m.next_pass.set_shader_parameter("_OutlineWidth", _tone.next_pass.get_shader_parameter("_OutlineWidth"))
			m.next_pass.set_shader_parameter("_OutlineColor", _tone.next_pass.get_shader_parameter("_OutlineColor"))

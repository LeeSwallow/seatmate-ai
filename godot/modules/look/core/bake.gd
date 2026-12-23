@tool
extends RefCounted
## VRM을 가져올 때 한 번, 명암에 쓸 것을 메시와 재질에 굽는다. 인물마다 적어 줄 것은 없다. 실행 중에는 비용이 없다.
##  1. 얼굴의 법선을 매끈한 달걀 모양으로 눕힌다. 점이 적은 얼굴은 콧등과 입가의 법선이 튀어, 부드러운 빛에서 얼룩이 진다
##  2. 얼굴의 접선을 얼굴이 향하는 쪽으로 바꾼다. 셰이더가 고개의 방향을 따로 묻지 않고 안다(soft_skin의 face_key)
##  3. 점마다 가려진 정도를 COLOR.r에, 얼굴인 정도를 COLOR.g에 적는다. 턱 아래, 앞머리 밑, 머리칼 속이 어두워진다. 색이 없는 메시는 1로 읽힌다
##  4. 통 넓은 바지에는 치마를 그려 입힌다. 가랑이마다 따로 도는 법선을 두 다리를 두른 타원 하나로 눕혀, 가운데에 골이 지지 않게 한다.
##     COLOR.b에는 치마의 겉면까지 떨어진 거리를 적는다. 그림자를 겉면에서 받아 한쪽 가랑이의 그림자가 다른 쪽에 지지 않는다
##  5. 처음 옷에서 통째로 투명한 조각(가디건 속의 후드 끈)은 버린다. 다른 옷을 그려 입히면 그 자리까지 칠해져 셔츠 위에 끈이 떠 보인다
##  6. 목의 살빛을 얼굴에 맞출 값을 그림에서 잰다. 그림의 목에는 턱 그늘이 주황으로 칠해져 있어 진짜 그늘과 겹치면 탄 것처럼 보인다
## 달걀의 자리와 크기는 얼굴의 점에서, 얼굴의 높이는 눈 뼈와 머리 뼈에서 스스로 찾는다.

const Tone := preload("tone.gd")
const LIFT := 0.2 # COLOR.b가 0일 때의 거리(m). 셰이더(mtoon_common)의 LIFT와 같아야 한다


static func run(scene: Node) -> void:
	var skeleton := scene.find_child("GeneralSkeleton", true, false) as Skeleton3D
	if skeleton == null:
		return
	var set_: Dictionary = Tone.data().bake
	var nodes := scene.find_children("*", "MeshInstance3D", true, false)
	var egg := _egg(nodes, skeleton)
	var walls := _walls(nodes)
	var gain := _gain(nodes, egg)
	var leg := skeleton.find_bone("LeftUpperLeg")
	var hip := skeleton.get_bone_global_rest(leg).origin.y if leg >= 0 else -INF
	for node: MeshInstance3D in nodes:
		node.mesh = _rebuild(node.mesh, egg, walls, hip, set_)
		for i in node.mesh.get_surface_count():
			var m := node.mesh.surface_get_material(i) as ShaderMaterial
			if m == null:
				continue
			var kind := Tone.kind_of(m.resource_name)
			m.set_meta(Tone.GAIN, gain)
			m.set_meta(Tone.TURNED, kind in ["face", "line"] and not egg.is_empty())
			Tone.start(m, m.resource_name)
	print("[look] 명암을 구웠다: 얼굴 가운데 %s, 반지름 %s, 살빛 맞춤 %s" % [egg.get("at", "없음"), egg.get("size", "없음"), gain])


## 얼굴에 맞는 달걀. at 가운데, size 반지름, chin 턱 끝의 높이, brow 이마 끝의 높이
static func _egg(nodes: Array, skeleton: Skeleton3D) -> Dictionary:
	var head := skeleton.find_bone("Head")
	var eye := skeleton.find_bone("LeftEye")
	if head < 0 or eye < 0:
		return {}
	var eyes := skeleton.get_bone_global_rest(eye).origin
	var neck := skeleton.get_bone_global_rest(head).origin
	# 눈높이의 너비와, 앞쪽 가운데의 턱 끝을 잰다
	var wide := 0.0
	var front := -INF
	var chin := INF
	for node: MeshInstance3D in nodes:
		for i in node.mesh.get_surface_count():
			var m := node.mesh.surface_get_material(i)
			if m == null or Tone.kind_of(m.resource_name) != "face":
				continue
			var at: PackedVector3Array = node.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
			for v in at:
				if absf(v.y - eyes.y) < 0.012 and v.z > neck.z:
					wide = maxf(wide, absf(v.x))
				if absf(v.x) < 0.02 and v.y < eyes.y and v.y > neck.y - 0.05:
					front = maxf(front, v.z)
			for v in at: # 턱 끝: 앞쪽 가운데에서 가장 낮은 점
				if absf(v.x) < 0.012 and v.z > lerpf(neck.z, front, 0.6):
					chin = minf(chin, v.y)
	if wide <= 0.0 or not is_finite(chin) or not is_finite(front):
		return {}
	var tall := eyes.y - chin
	return { at = Vector3(0, eyes.y - tall * 0.08, front - wide * 1.4), size = Vector3(wide * 1.05, tall * 1.42, wide * 1.24), chin = chin, brow = eyes.y + tall * 0.6, back = neck.z }


static func _rebuild(old: ArrayMesh, egg: Dictionary, walls: TriangleMesh, hip: float, set_: Dictionary) -> ArrayMesh:
	var made := ArrayMesh.new()
	made.resource_name = old.resource_name
	made.blend_shape_mode = old.blend_shape_mode
	for i in old.get_blend_shape_count():
		made.add_blend_shape(old.get_blend_shape_name(i))
	for i in old.get_surface_count():
		var m := old.surface_get_material(i)
		var kind := Tone.kind_of(m.resource_name if m else "")
		var arrays := old.surface_get_arrays(i)
		var shapes := old.surface_get_blend_shape_arrays(i)
		var base: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var face := PackedFloat32Array()
		if kind in ["face", "line"] and not egg.is_empty():
			for v in base:
				face.append(_faceness(v, egg))
			arrays[Mesh.ARRAY_NORMAL] = _smooth(base, arrays[Mesh.ARRAY_NORMAL], face, egg, set_.egg)
			arrays[Mesh.ARRAY_TANGENT] = _ahead(base.size())
			for s in shapes:
				if s[Mesh.ARRAY_NORMAL] != null and old.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED:
					s[Mesh.ARRAY_NORMAL] = _smooth(s[Mesh.ARRAY_VERTEX], s[Mesh.ARRAY_NORMAL], face, egg, set_.egg)
				if s[Mesh.ARRAY_TANGENT] != null:
					s[Mesh.ARRAY_TANGENT] = _ahead(base.size()) if old.blend_shape_mode == Mesh.BLEND_SHAPE_MODE_NORMALIZED else _none(base.size())
		var one := _one_piece(arrays, hip, set_.skirt) if m and "bottoms" in m.resource_name.to_lower() else PackedVector2Array()
		arrays[Mesh.ARRAY_COLOR] = _shade(arrays, walls, face, one, set_)
		var lods := _lods(old, i, base.size())
		var gone := _unseen(arrays, m as ShaderMaterial) if kind == "cloth" else {}
		if not gone.is_empty():
			arrays[Mesh.ARRAY_INDEX] = _without(arrays[Mesh.ARRAY_INDEX], gone)
			for far: float in lods:
				lods[far] = _without(lods[far], gone)
		var flags := 0
		if arrays[Mesh.ARRAY_BONES] != null and arrays[Mesh.ARRAY_BONES].size() == base.size() * 8:
			flags |= Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
		made.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, shapes, lods, flags)
		made.surface_set_material(i, m)
		made.surface_set_name(i, old.surface_get_name(i))
	return made


## 멀리서 쓰는 거친 면은 그대로 옮긴다
static func _lods(mesh: ArrayMesh, i: int, points: int) -> Dictionary:
	var out := {}
	for row: Dictionary in RenderingServer.mesh_get_surface(mesh.get_rid(), i).get("lods", []):
		var data: PackedByteArray = row.index_data
		var index := PackedInt32Array()
		if points <= 65536:
			for n in data.size() / 2:
				index.append(data.decode_u16(n * 2))
		else:
			index = data.to_int32_array()
		out[row.edge_length] = index
	return out


## 이어진 조각 가운데 처음 그림에서 한 점도 보이지 않는 것의 점들
static func _unseen(arrays: Array, m: ShaderMaterial) -> Dictionary:
	var out := {}
	if m == null or not float(m.get_shader_parameter("_AlphaCutoutEnable") if m.get_shader_parameter("_AlphaCutoutEnable") != null else 0.0) > 0.5:
		return out
	var img := _picture(m)
	if img == null:
		return out
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var index: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	# 이음매에서 갈라진 점은 자리가 같으면 하나로 친다
	var same := {}
	var piece: Array[int] = []
	for i in at.size():
		var id := at[i].snapped(Vector3.ONE * 0.00001)
		piece.append(same.get_or_add(id, i))
	for t in range(0, index.size(), 3):
		for e in 2:
			piece[_first(piece, index[t + e + 1])] = _first(piece, index[t + e])
	var seen := {}
	for t in range(0, index.size(), 3):
		var own := _first(piece, index[t])
		for w: Vector3 in [Vector3(0.34, 0.33, 0.33), Vector3(0.8, 0.1, 0.1), Vector3(0.1, 0.8, 0.1), Vector3(0.1, 0.1, 0.8)]:
			if not seen.has(own) and _pixel(img, uv[index[t]] * w.x + uv[index[t + 1]] * w.y + uv[index[t + 2]] * w.z).a > 0.5:
				seen[own] = true
	for i in index:
		if not seen.has(_first(piece, i)):
			out[i] = true
	return out


## 같은 조각의 대표 점
static func _first(piece: Array[int], i: int) -> int:
	while piece[i] != i:
		piece[i] = piece[piece[i]]
		i = piece[i]
	return i


static func _without(index: PackedInt32Array, gone: Dictionary) -> PackedInt32Array:
	var out := PackedInt32Array()
	for t in range(0, index.size(), 3):
		if not gone.has(index[t]):
			out.append_array(index.slice(t, t + 3))
	return out


static func _picture(m: ShaderMaterial) -> Image:
	var t := m.get_shader_parameter("_MainTex") as Texture2D
	var img: Image = t.get_image() if t else null
	if img and img.is_compressed():
		img.decompress()
	return img


static func _pixel(img: Image, uv: Vector2) -> Color:
	return img.get_pixelv(Vector2i((uv.posmod(1.0) * Vector2(img.get_size())).clamp(Vector2.ZERO, Vector2(img.get_size()) - Vector2.ONE)))


## 얼굴의 앞면이면 1. 턱 아래의 목, 귀 뒤, 이마 위로 갈수록 0
static func _faceness(v: Vector3, egg: Dictionary) -> float:
	return smoothstep(egg.chin - 0.006, egg.chin + 0.016, v.y) * smoothstep(egg.brow + 0.05, egg.brow, v.y) * smoothstep(egg.back - 0.005, egg.back + 0.045, v.z)


static func _smooth(at: PackedVector3Array, normals: PackedVector3Array, face: PackedFloat32Array, egg: Dictionary, amount: float) -> PackedVector3Array:
	var out := normals.duplicate()
	for i in out.size():
		var d: Vector3 = (at[i] - egg.at) / (egg.size * egg.size)
		out[i] = normals[i].lerp(d.normalized(), amount * face[i]).normalized()
	return out


## 두 가랑이가 맞닿은 높이에서만 법선과 접선을 한 벌의 치마처럼 돌린다. 가랑이가 떨어진 바지는 그대로 둔다.
## 골반 위는 본래 한 벌이라 서서히 원래 법선으로 돌아간다. 돌려주는 것은 점마다 (한 벌인 정도, 치마의 겉면까지 떨어진 거리)
static func _one_piece(arrays: Array, hip: float, set_: Dictionary) -> PackedVector2Array:
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var tangents: PackedFloat32Array = arrays[Mesh.ARRAY_TANGENT] if arrays[Mesh.ARRAY_TANGENT] != null else PackedFloat32Array()
	var cuts := _cuts(at, arrays[Mesh.ARRAY_INDEX], set_.step)
	var out := PackedVector2Array()
	out.resize(at.size())
	for i in at.size():
		var h := roundi(at[i].y / float(set_.step))
		var k := smoothstep(hip + set_.above[1], hip + set_.above[0], at[i].y)
		if k <= 0.0 or not cuts.has(h):
			continue
		# 위아래 두 칸씩 고르게 섞는다. 잘린 면은 높이마다 조금씩 튄다
		var gap := 0.0
		var wide := 0.0
		var side := 0.0 # 가장 넓은 곳의 앞뒤 자리
		var back := 0.0
		var front := 0.0
		var lean := 0.0 # 아래로 퍼진 기울기
		var n := 0
		for d in range(-2, 3):
			var c: Dictionary = cuts.get(h + d, cuts[h])
			gap += c.gap
			wide += c.wide
			side += c.side
			back += c.back
			front += c.front
			lean -= (c.wide + (c.front - c.back) / 2.0) / 2.0 * d / 10.0 / float(set_.step)
			n += 1
		k *= smoothstep(set_.gap[1], set_.gap[0], gap / n)
		if k <= 0.0:
			continue
		var z := at[i].z - side / n
		var deep := (front - side if z > 0.0 else side - back) / n
		var made := Vector2(at[i].x / (wide / n) ** 2, z / deep ** 2).normalized()
		var goal := Vector3(made.x, lean, made.y).normalized()
		if not goal.is_normalized():
			continue
		var old := normals[i].normalized()
		var turn := Quaternion.IDENTITY.slerp(Quaternion(old, goal), k)
		normals[i] = turn * old
		if tangents.size():
			var t := turn * Vector3(tangents[i * 4], tangents[i * 4 + 1], tangents[i * 4 + 2])
			for a in 3:
				tangents[i * 4 + a] = t[a]
		var reach := 0.0
		for q: Vector2 in cuts[h].points:
			reach = maxf(reach, (q - Vector2(at[i].x, at[i].z)).dot(made))
		out[i] = Vector2(k, reach * k)
		# 가랑이 바로 밑에는 두 통 사이로 뒤가 비치는 틈이 있다. 안쪽 면만 서로 겹치게 민다
		at[i] += old * absf(old.x) * float(set_.close) * k * smoothstep(0.03, 0.01, absf(at[i].x))
	arrays[Mesh.ARRAY_VERTEX] = at
	arrays[Mesh.ARRAY_NORMAL] = normals
	if tangents.size():
		arrays[Mesh.ARRAY_TANGENT] = tangents
	return out


## 높이마다 자른 면: 점들(x, z), 가운데에서 가장 가까운 점과 먼 점, 뒤와 앞의 끝
static func _cuts(at: PackedVector3Array, index: PackedInt32Array, step: float) -> Dictionary:
	var cuts := {}
	for t in range(0, index.size(), 3):
		for e in 3:
			var a := at[index[t + e]]
			var b := at[index[t + (e + 1) % 3]]
			for h in range(ceili(minf(a.y, b.y) / step), floori(maxf(a.y, b.y) / step) + 1):
				var p := a.lerp(b, inverse_lerp(a.y, b.y, h * step) if absf(a.y - b.y) > 0.00001 else 0.0)
				if not cuts.has(h):
					cuts[h] = { points = PackedVector2Array(), gap = INF, wide = 0.0, side = 0.0, back = INF, front = -INF }
				var c: Dictionary = cuts[h]
				c.points.append(Vector2(p.x, p.z))
				c.gap = minf(c.gap, absf(p.x))
				c.wide = maxf(c.wide, absf(p.x))
				c.back = minf(c.back, p.z)
				c.front = maxf(c.front, p.z)
	for c: Dictionary in cuts.values():
		var n := 0
		for q: Vector2 in c.points:
			if absf(q.x) > c.wide * 0.97:
				c.side += q.y
				n += 1
		c.side /= n
	return cuts


static func _ahead(n: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	for i in n:
		out.append_array([0.0, 0.0, 1.0, 1.0])
	return out


static func _none(n: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(n * 4)
	return out


## 옷은 갈아입으므로 가리는 것으로 치지 않는다. 몸, 얼굴, 머리칼만 본다
static func _walls(nodes: Array) -> TriangleMesh:
	var faces := PackedVector3Array()
	for node: MeshInstance3D in nodes:
		for i in node.mesh.get_surface_count():
			var m := node.mesh.surface_get_material(i)
			if m == null or not Tone.kind_of(m.resource_name) in ["hair", "face", "skin"]:
				continue
			var a := node.mesh.surface_get_arrays(i)
			for k: int in a[Mesh.ARRAY_INDEX]:
				faces.append(a[Mesh.ARRAY_VERTEX][k])
	var made := TriangleMesh.new()
	made.create_from_faces(faces)
	return made


static func _shade(arrays: Array, walls: TriangleMesh, face: PackedFloat32Array, one: PackedVector2Array, set_: Dictionary) -> PackedColorArray:
	var at: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var rays := int(set_.rays)
	var out := PackedColorArray()
	out.resize(at.size())
	var known := {} # 같은 자리, 같은 법선의 점은 한 번만 잰다. 이음매도 생기지 않는다
	for i in at.size():
		var id := "%.4f %.4f %.4f %.1f %.1f %.1f" % [at[i].x, at[i].y, at[i].z, normals[i].x, normals[i].y, normals[i].z]
		if not known.has(id):
			var up := normals[i].normalized()
			var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.8 else Vector3.UP).normalized()
			var turn := up.cross(side)
			var open := 0.0
			for r in rays: # 법선 쪽에 몰린 고른 방향(황금각)
				var h := sqrt((r + 0.5) / rays)
				var a := r * 2.399963
				var dir := (side * cos(a) + turn * sin(a)) * h + up * sqrt(1.0 - h * h)
				var from := at[i] + up * 0.0025 + dir * 0.001
				var hit := walls.intersect_ray(from, dir)
				open += 1.0 if hit.is_empty() else smoothstep(0.0, 1.0, from.distance_to(hit.position) / float(set_.reach))
			known[id] = open / rays
		out[i] = Color(known[id], face[i] if face.size() else 1.0, 1, 1)
		if one.size(): # 치마 속의 다리는 치마를 가리지 않는다
			out[i].r = lerpf(known[id], 1.0, one[i].x)
			out[i].b = 1.0 - (one[i].y + float(set_.skirt.lift) * one[i].x) / LIFT
	return out


## 얼굴의 살빛을 목의 살빛으로 나눈 값. 다 쓰지는 않는다(skin_match). 다 쓰면 목이 납작해진다
static func _gain(nodes: Array, egg: Dictionary) -> Vector3:
	if egg.is_empty():
		return Vector3.ONE
	var pale := _skin_color(nodes, "face", egg)
	var deep := _skin_color(nodes, "skin", egg)
	if pale == Vector3.ZERO or deep == Vector3.ZERO:
		return Vector3.ONE
	var k: float = Tone.data().skin_match
	var g := Vector3(pale.x / deep.x, pale.y / deep.y, pale.z / deep.z)
	return Vector3(g.x ** k, g.y ** k, g.z ** k).clamp(Vector3.ONE * 0.7, Vector3.ONE * 1.8)


## 점이 놓인 자리의 그림색 가운데값(선형). 얼굴은 볼과 이마, 몸은 턱 바로 아래의 목 앞쪽을 잰다
static func _skin_color(nodes: Array, kind: String, egg: Dictionary) -> Vector3:
	var found: Array[Color] = []
	for node: MeshInstance3D in nodes:
		for i in node.mesh.get_surface_count():
			var m := node.mesh.surface_get_material(i) as ShaderMaterial
			if m == null or Tone.kind_of(m.resource_name) != kind:
				continue
			var img := _picture(m)
			if img == null:
				continue
			var a := node.mesh.surface_get_arrays(i)
			var at: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
			for n in at.size():
				var ok: bool = _faceness(at[n], egg) > 0.9 and absf(at[n].x) < egg.size.x * 0.6 if kind == "face" else absf(at[n].x) < 0.045 and at[n].z > egg.back and at[n].y > egg.chin - 0.06 and at[n].y < egg.chin
				if not ok:
					continue
				var c := _pixel(img, uv[n])
				if c.a > 0.9 and c.r > 0.35 and c.r > c.g and c.g > c.b: # 그려진 옷과 손톱은 뺀다
					found.append(c.srgb_to_linear())
	if found.size() < 8:
		return Vector3.ZERO
	var out := Vector3.ZERO
	for k in 3:
		var row := PackedFloat32Array()
		for c in found:
			row.append(c[k])
		row.sort()
		out[k] = row[row.size() / 2]
	return out

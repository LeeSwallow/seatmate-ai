extends SkeletonModifier3D
## 계산이 끝난 뼈의 자리를 받아 두고, 살과 옷의 점이 실제로 어디에 있는지 잰다.
## 시험, 맞춤값 재기(tools/measure_fit.gd), 뒷자리 학생 굽기에만 쓴다. 평소에는 붙이지 않는다.

var poses: Array[Transform3D] = []


func _process_modification_with_delta(_dt: float) -> void:
	var sk := get_skeleton()
	poses.resize(sk.get_bone_count())
	for i in poses.size():
		poses[i] = sk.get_bone_global_pose(i)


## 뼈를 따라 움직인 점(뼈대 기준). normals를 주면 법선도 채운다
func skin(m: MeshInstance3D, surface: int, normals: PackedVector3Array = PackedVector3Array(), only := PackedInt32Array()) -> PackedVector3Array:
	var sk := get_skeleton()
	var a := (m.mesh as ArrayMesh).surface_get_arrays(surface)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	@warning_ignore("integer_division")
	var per := bones.size() / v.size()
	var binds: Array[Transform3D] = []
	for i in m.skin.get_bind_count():
		var b := m.skin.get_bind_bone(i)
		if b < 0:
			b = sk.find_bone(m.skin.get_bind_name(i))
		binds.append(poses[b] * m.skin.get_bind_pose(i))
	var out := PackedVector3Array()
	out.resize(v.size())
	normals.resize(v.size())
	for i in v.size():
		var p := Vector3.ZERO
		var q := Vector3.ZERO
		for k in per:
			var w := weights[i * per + k]
			if w > 0.0:
				var t := binds[bones[i * per + k]]
				p += t * v[i] * w
				q += t.basis * n[i] * w
		out[i] = p
		normals[i] = q.normalized()
	return out


## 이 점을 가장 크게 움직이는 뼈의 이름
func owner_bones(m: MeshInstance3D, surface: int) -> PackedStringArray:
	var sk := get_skeleton()
	var a := (m.mesh as ArrayMesh).surface_get_arrays(surface)
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var count: int = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	@warning_ignore("integer_division")
	var per := bones.size() / count
	var out := PackedStringArray()
	out.resize(count)
	for i in count:
		var best := 0
		for k in per:
			if weights[i * per + k] > weights[i * per + best]:
				best = k
		var bind := bones[i * per + best]
		var b := m.skin.get_bind_bone(bind)
		out[i] = String(m.skin.get_bind_name(bind)) if b < 0 else sk.get_bone_name(b)
	return out


## 몸이 의자, 책상, 바닥과 닿는 곳의 틈(미터). 음수면 파고든 것이다
##   seat: 엉덩이와 허벅지 아래, left_hand/right_hand: 손, left_foot/right_foot: 신발 바닥
func contacts(meshes: Array[Node], place: Dictionary) -> Dictionary:
	var low := { wrist = INF, fingers = INF, seat = INF, left_hand = INF, right_hand = INF, left_foot = INF, right_foot = INF }
	var under := PackedFloat32Array()
	for m: MeshInstance3D in meshes:
		if m.skin == null or m.name.to_lower().contains("hair"):
			continue
		for s in m.mesh.get_surface_count():
			var v := skin(m, s)
			var own := owner_bones(m, s)
			for i in v.size():
				var b := own[i]
				var side := "left" if b.begins_with("Left") else "right"
				if b == "Hips" or b.ends_with("UpperLeg"):
					# 의자 앉는 판 위에 있는 점만. 판의 앞쪽 끝을 지나면 다리가 내려간다
					if absf(v[i].x) < 0.19 and v[i].z > -0.17 and v[i].z < 0.17:
						under.append(v[i].y)
				elif b.ends_with("Foot") or b.ends_with("Toes") or b.ends_with("LowerLeg"):
					low[side + "_foot"] = minf(low[side + "_foot"], v[i].y)
				elif b.ends_with("Hand") or b.contains("Index") or b.contains("Middle") or b.contains("Ring") or b.contains("Little") or b.contains("Thumb"):
					if v[i].z > float(place.desk_front) - 0.01:
						low[side + "_hand"] = minf(low[side + "_hand"], v[i].y)
						if side == "left":
							var part := "wrist" if b.ends_with("Hand") else "fingers"
							low[part] = minf(low[part], v[i].y)
	# 옷은 의자에 눌린다. 가장 낮은 점 하나가 아니라 아래쪽 넓은 면의 높이를 본다
	under.sort()
	if under.size() > 20:
		low.seat = under[int(under.size() * 0.06)]
	return {
		seat = low.seat - float(place.seat), left_hand = low.left_hand - float(place.desk), right_hand = low.right_hand - float(place.desk),
		left_foot = low.left_foot, right_foot = low.right_foot,
		wrist = low.wrist - float(place.desk), fingers = low.fingers - float(place.desk), # 왼손을 손목(소매)과 손가락으로 나눈 값
	}

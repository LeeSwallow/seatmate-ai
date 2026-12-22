extends SceneTree
## 책상 물건 시험. godot --headless --path . -s res://tests/run.gd
## 실패하면 1로 끝난다.

const BASE := "res://assets/desk/"
const BUDGET_TRIS := { campus = 14000, office = 9000 } # LOD0만 셌을 때
const BUDGET_MB := 64.0

var fails := 0
var checks := 0

func _initialize() -> void:
	await process_frame
	_files()
	_models()
	_fold()
	_budget()
	await _sets()
	await _broken()
	print("검사 %d개, 실패 %d개" % [checks, fails])
	quit(1 if fails else 0)

func ok(good: bool, what: String) -> void:
	checks += 1
	if not good:
		fails += 1
		printerr("실패: ", what)

func near(a: float, b: float, by: float, what: String) -> void:
	ok(absf(a - b) <= by, "%s: %.5f이어야 하는데 %.5f" % [what, b, a])

func json(file: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(BASE + file))

# ---------- 파일 ----------
func _files() -> void:
	var catalog := json("catalog.json")
	var layout := json("layout.json")
	for id: String in catalog.props:
		var p: Dictionary = catalog.props[id]
		ok(ResourceLoader.exists(BASE + p.file), id + " 모델이 있다")
	for place: String in layout.sets:
		var seen := {}
		for item: Dictionary in layout.sets[place].items:
			ok(catalog.props.has(item.prop), "%s의 %s가 목록에 있다" % [item.id, item.prop])
			ok(not seen.has(item.id), item.id + " 이름이 하나뿐이다")
			ok(item.has("at") or seen.has(item.get("in", "")), item.id + "의 자리가 있다")
			seen[item.id] = true
	var campus := JSON.stringify(layout.sets.campus)
	for word: String in ["office_", "desk_mat", "pen_cup"]:
		ok(not campus.contains(word), "세미나실에 회사 물건이 없다: " + word)

# ---------- 모델 ----------
func _models() -> void:
	var catalog := json("catalog.json")
	for id: String in catalog.props:
		var p: Dictionary = catalog.props[id]
		var scene: Node3D = (load(BASE + p.file) as PackedScene).instantiate()
		root.add_child(scene)
		var tris := [0, 0]
		var box := AABB()
		var first := true
		for m: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
			var count := 0
			for s in m.mesh.get_surface_count():
				count += m.mesh.surface_get_array_index_len(s) / 3
				var a := m.mesh.surface_get_arrays(s)
				ok((a[Mesh.ARRAY_TEX_UV] as PackedVector2Array).size() > 0, id + "/" + m.name + " 그림 좌표가 있다")
				ok(a[Mesh.ARRAY_TANGENT] != null and (a[Mesh.ARRAY_TANGENT] as PackedFloat32Array).size() > 0, id + "/" + m.name + " 접선이 있다")
				if m.name == "bulb": # 전구는 그림을 쓰지 않는다
					continue
				for uv: Vector2 in a[Mesh.ARRAY_TEX_UV]:
					if uv.x < -0.001 or uv.y < -0.001 or uv.x > 1.001 or uv.y > 1.001:
						ok(false, id + "/" + m.name + " 그림 좌표가 0~1을 벗어난다")
						break
			var lod := 1 if m.name.ends_with("_LOD1") else 0
			tris[lod] += count
			if not m.name.contains("_LOD"):
				tris[1] += count
			if lod == 0:
				var b := m.global_transform * m.get_aabb()
				box = b if first else box.merge(b)
				first = false
		ok(tris[0] == int(p.tris[0]), "%s 삼각형 %d, 목록에는 %d" % [id, tris[0], p.tris[0]])
		ok(tris[1] <= tris[0] and tris[1] > 0, id + " LOD1이 더 가볍다")
		for i in 3:
			near(box.size[i] * 1000, p.size_mm[i], 0.6, "%s 크기 %s(mm)" % [id, "xyz"[i]])
		if id != "bag_hook":
			ok(box.position.y > -0.0006 and box.position.y < 0.004, "%s 바닥이 0에 있다 (%.4f)" % [id, box.position.y])
		scene.free()

# ---------- 접히는 태블릿 ----------
func _rig() -> TabletRig:
	var rig := TabletRig.new()
	rig.setup(load(BASE + "models/tablet.glb"), load(BASE + "screen.gdshader"))
	root.add_child(rig)
	return rig

func _fold() -> void:
	var catalog := json("catalog.json")
	near(TabletRig.SCREEN.x, catalog.tablet.screen_m[0], 1e-6, "화면 너비 상수")
	near(TabletRig.gap_for(TabletRig.LEAN), catalog.tablet.gap_stand_m, 1e-4, "세운 틈")
	near(TabletRig.GAP_WRITE, catalog.tablet.gap_write_m, 1e-6, "눕힌 틈")
	var rig := _rig()
	near(rig.lean(), 24.0, 0.05, "세운 각도")
	ok(rig.lean() >= 15 and rig.lean() <= 25, "세운 각도가 15~25도 안이다")
	# 화면 면: 그림 좌표 0~1이 272x170에 꼭 맞고 왼쪽 위가 (0, 0)이다
	var a := rig.screen.mesh.surface_get_arrays(0)
	var lo := Vector2.ONE * 9
	var hi := -lo
	for i in (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
		var uv: Vector2 = a[Mesh.ARRAY_TEX_UV][i]
		lo = lo.min(uv)
		hi = hi.max(uv)
		var want := rig.world_at(uv)
		var got: Vector3 = rig.screen.global_transform * (a[Mesh.ARRAY_VERTEX][i] as Vector3)
		ok(want.distance_to(got) < 0.00006, "화면 꼭짓점 %d의 그림 좌표가 자리와 맞는다 (%.6f)" % [i, want.distance_to(got)])
	ok(lo.length() < 0.001 and (hi - Vector2.ONE).length() < 0.001, "화면 그림 좌표가 0~1을 채운다")
	ok(rig.world_at(Vector2(0, 0)).y > rig.world_at(Vector2(0, 1)).y, "그림의 위가 화면의 위다")
	var legs := []
	for step in 21:
		rig.pose = step / 20.0
		# 다리 끝이 접히는 줄에 닿는다
		var panel: Node3D = rig.model.find_child("panel", true, false)
		var leg: Node3D = rig.model.find_child("leg", true, false)
		var crease := panel.global_transform * Vector3(0, TabletRig.CREASE, -TabletRig.SHEET / 2)
		var tip := leg.global_transform * Vector3(0, TabletRig.LEG, 0)
		legs.append(crease.distance_to(tip))
		# 화면에서 나온 광선이 같은 자리로 돌아온다
		var uv := Vector2(0.13, 0.81)
		var eye := rig.world_at(uv, 0.3) + Vector3(0.05, 0.02, 0)
		ok(rig.uv_at(eye, (rig.world_at(uv) - eye).normalized()).distance_to(uv) < 1e-4, "광선이 닿은 자리 (pose %.2f)" % rig.pose)
	ok(legs.max() < 0.0012, "접히는 동안 다리와 화면이 떨어지지 않는다 (가장 큰 틈 %.2fmm)" % (legs.max() * 1000))
	near(90 - rig.lean(), catalog.tablet.rise_write, 0.1, "눕힌 각도")
	ok(rig.uv_at(rig.world_at(Vector2(0.5, 0.5), 0.2), Vector3.UP) == -Vector2.ONE, "화면을 비껴간 광선은 (-1, -1)")
	ok(rig.uv_at(rig.world_at(Vector2(1.05, 0.5), 0.2), -rig.screen.global_transform.basis.z) == -Vector2.ONE, "화면 밖은 (-1, -1)")
	# 카메라가 화면을 똑바로 본다
	rig.pose = 0
	var view := rig.view(36, 0.6)
	near((-view.basis.z).dot(rig.screen.global_transform.basis.z), -1.0, 1e-4, "카메라와 화면이 마주 본다")
	rig.free()

# ---------- 예산 ----------
func _budget() -> void:
	var total := 0.0
	var seen := {}
	for f in DirAccess.get_files_at(BASE + "textures"):
		if not f.ends_with(".import"):
			continue
		var tex: Texture2D = load(BASE + "textures/" + f.trim_suffix(".import"))
		var image := tex.get_image()
		var mb := image.get_data().size() / 1048576.0
		seen[f] = mb
		var name := f.get_slice(".", 0)
		ok(image.is_compressed() and image.has_mipmaps(), name + " 압축되고 밉맵이 있다")
		if name.ends_with("_normal"):
			ok(image.get_format() == Image.FORMAT_RGTC_RG, "%s는 BC5다 (%d)" % [name, image.get_format()])
		else:
			ok(image.get_format() == Image.FORMAT_BPTC_RGBA, "%s는 BC7이다 (%d)" % [name, image.get_format()])
		if not name.contains("office"):
			total += mb
		print("  %-28s %dx%d  %.2fMB" % [name, image.get_width(), image.get_height(), mb])
	print("세미나실 그림 %.1fMB, 회사까지 모두 %.1fMB" % [total, seen.values().reduce(func(a: float, b: float) -> float: return a + b, 0.0)])
	ok(total < BUDGET_MB, "세미나실 그림이 %.0fMB 안쪽이다" % BUDGET_MB)

# ---------- 배치 ----------
func _sets() -> void:
	var desk := DeskSet.new()
	root.add_child(desk)
	for place: String in ["campus", "office", "campus"]:
		desk.open(place)
		var missing: PackedStringArray = await desk.opened
		ok(missing.is_empty(), "%s에 빠진 것이 없다: %s" % [place, missing])
		var wanted: Array = desk.layout.sets[place].items
		ok(wanted.all(func(i: Dictionary) -> bool: return desk.item(i.id) != null), place + "의 물건이 모두 놓인다")
		var tris := 0
		for item: Dictionary in wanted:
			tris += int(desk.catalog.props[item.prop].tris[0])
		ok(tris < BUDGET_TRIS[place], "%s 삼각형 %d" % [place, tris])
		print("%s: 물건 %d개, LOD0 삼각형 %d" % [place, wanted.size(), tris])
		_overlaps(desk, wanted)
	var c := desk.camera_for("my_tablet")
	ok(not c.is_empty() and c.fov == 36, "태블릿 카메라")
	ok(desk.camera_for("없는 카메라").is_empty(), "없는 카메라는 빈 값")
	near(desk.ground_at(0, 0.44), 0.745 + 0.0061, 0.0005, "하린 글쇠 위의 높이")
	near(desk.ground_at(-0.75, 0.2), 0.745, 1e-6, "빈 책상의 높이")
	desk.close()
	ok(desk.item("my_tablet") == null, "닫으면 놓는다")
	desk.queue_free()
	await process_frame

## 책상에 바로 놓인 물건끼리 겹치지 않는다. 돌아간 네모끼리 본다
func _overlaps(desk: DeskSet, items: Array) -> void:
	var flat: Array = []
	for item: Dictionary in items:
		if not item.has("at") or (item.at as Array).size() > 2 or item.prop in ["desk_mat", "bag_hook"]:
			continue
		var info: Dictionary = desk.catalog.props[item.prop]
		var t: Transform3D = desk.item(item.id).transform
		var size: Array = info.get("ground_mm", info.size_mm)
		var foot: Array = info.foot_center
		var pts := PackedVector2Array()
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var p := t * Vector3(foot[0] + q.x * (size[0] / 2000.0 - 0.002), 0, foot[1] + q.y * (size[2] / 2000.0 - 0.002))
			pts.append(Vector2(p.x, p.z))
			ok(p.z > 0.09 and p.z < 0.91, "%s가 책상 안에 있다 (z %.3f)" % [item.id, p.z])
			ok(p.x < 1.31 and p.x > -2.41 and not (p.x > -0.59 and p.x < -0.57), "%s가 책상 안에 있다 (x %.3f)" % [item.id, p.x])
		flat.append([item.id, pts, info.size_mm[1]])
	for i in flat.size():
		for j in range(i + 1, flat.size()):
			if minf(flat[i][2], flat[j][2]) < 1.5 or "draft_page" in flat[i][0] + flat[j][0]: # 종이는 겹쳐도 된다
				continue
			ok(Geometry2D.intersect_polygons(flat[i][1], flat[j][1]).is_empty(), "%s와 %s가 겹친다" % [flat[i][0], flat[j][0]])

## 모델이 빠져도 화면은 쓸 수 있다
func _broken() -> void:
	var desk := DeskSet.new()
	root.add_child(desk)
	desk.catalog.props.tablet.file = "models/없음.glb"
	desk.catalog.props.can_redbean.file = "models/없음.glb"
	desk.open("campus")
	var missing: PackedStringArray = await desk.opened
	ok(missing.has("models/없음.glb"), "빠진 것을 알려 준다")
	var rig := desk.tablet("my_tablet")
	ok(rig != null and rig.uv_at(rig.world_at(Vector2(0.2, 0.3), 0.1), -rig.screen.global_transform.basis.z).distance_to(Vector2(0.2, 0.3)) < 1e-4, "모델이 없어도 화면은 쓸 수 있다")
	ok(desk.item("harin_can") == null and desk.item("harin_phone") != null, "나머지는 그대로 놓인다")
	desk.queue_free()
	await process_frame
	await process_frame

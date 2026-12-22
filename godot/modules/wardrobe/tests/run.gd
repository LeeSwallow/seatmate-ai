extends SceneTree
## 옷장 모듈의 시험. 실패하면 1로 끝난다.
##   godot_console --headless --path godot/modules/wardrobe/dev -s res://modules/wardrobe/tests/run.gd
## (dev 폴더는 dev/link.ps1이 옷장, 마켓, 옷 폴더, 캐릭터를 이어 둔다)

const Fake := preload("fake_ctx.gd")
const Module := preload("../wardrobe_module.gd")
const Closet := preload("../core/closet.gd")
const Plans := preload("../core/plans.gd")
const BodyMap := preload("../core/body_map.gd")
const Dresser := preload("../core/dresser.gd")
const AVATAR := "res://assets/character/character.vrm"
const OUTFITS := "res://assets/outfits"
const MARKET_ITEMS := "res://modules/market/items"
const VALIDATOR := "res://modules/market/schema/validator.gd"
const CATALOG := "res://modules/market/core/catalog.gd"
const MARKET := "res://modules/market/market.gd"
const TMP := "user://wardrobe_test"
const MAX_TEXTURE := 2048
## 옷 하나가 넘지 말아야 할 것
const MAX_TRIANGLES := 20000
const MAX_DISK_MB := 12.0
## 그려 넣은 그늘의 하위 1%가 이보다 밝아야 한다(밝은 천, 어두운 천)
const LIGHT_SHADE := 0.8
const DARK_SHADE := 0.35
## 옷 겉면에서 물들지 않은 자리의 몫. wear.json에 undyed를 적지 않은 옷은 이보다 적어야 한다
const UNDYED := 0.005
const CLOTH := "res://modules/wardrobe/shaders/cloth.gdshader"

var passed := 0
var broken: Array[String] = []
var _made: Array[Node] = []
var _avatar: PackedScene


func _initialize() -> void:
	create_timer(300.0).timeout.connect(func() -> void:
		print("시간이 다 되어 멈춥니다")
		quit(2))
	_run.call_deferred()


func _run() -> void:
	_avatar = load(AVATAR)
	if _avatar == null:
		print("캐릭터가 없습니다. dev/link.ps1을 먼저 돌리세요")
		quit(1)
		return
	for name: String in get_method_list().map(func(m: Dictionary) -> String: return m.name):
		if name.begins_with("test_"):
			print("· ", name)
			_wipe(TMP)
			await call(name)
			for n in _made:
				if is_instance_valid(n):
					if n.has_method("teardown"):
						n.teardown()
					n.free()
			_made.clear()
			await process_frame
	_wipe(TMP)
	print("\n통과 %d, 실패 %d" % [passed, broken.size()])
	for b in broken:
		print("  실패: ", b)
	quit(1 if broken else 0)


func ok(value: bool, what: String) -> void:
	if value:
		passed += 1
	else:
		broken.append(what)
		print("  실패: ", what)


func same(a: Variant, b: Variant, what: String) -> void:
	ok(a == b, "%s (나온 값 %s, 바란 값 %s)" % [what, str(a), str(b)])


# ── 도우미 ──

func _model() -> Node3D:
	var m: Node3D = _avatar.instantiate()
	root.add_child(m)
	_made.append(m)
	return m


func _wardrobe(ctx: Dictionary, model: Node3D) -> Module:
	var w := Module.new()
	root.add_child(w)
	_made.push_front(w) # 캐릭터보다 먼저 놓는다
	w.setup(ctx)
	ok(w.attach(model), "옷장이 캐릭터에 이어진다")
	return w


func _wait(until: Callable, seconds := 20.0) -> bool:
	var end := Time.get_ticks_msec() + seconds * 1000
	while not until.call() and Time.get_ticks_msec() < end:
		await process_frame
	return until.call()


func _item(id: String) -> Dictionary:
	for root_: String in [OUTFITS, MARKET_ITEMS]:
		var found := _find(root_, id, 0)
		if not found.is_empty():
			return found
	return {}


func _find(path: String, id: String, depth: int) -> Dictionary:
	var file := path.path_join("item.json")
	if FileAccess.file_exists(file):
		var item: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
		return { kind = "outfit", id = id, folder = path, payload = item.payload, item = item } if item is Dictionary and item.get("id") == id else {}
	if depth > 4:
		return {}
	for sub in DirAccess.get_directories_at(path):
		var found := _find(path.path_join(sub), id, depth + 1)
		if not found.is_empty():
			return found
	return {}


func _use(ctx: Dictionary, id: String) -> void:
	var e := _item(id)
	ok(not e.is_empty(), "마켓 항목이 있다: " + id)
	ctx.bus.publish(&"market.use", { kind = "outfit", id = id, ids = [id], on = true, item = e.get("item", {}), folder = e.get("folder", ""), payload = e.get("payload", {}), previous = [] })


func _garment_nodes(model: Node3D) -> Array:
	var skel: Skeleton3D = model.find_child("GeneralSkeleton", true, false)
	return skel.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D and not n.is_queued_for_deletion() and str(n.name).contains("_LOD"))


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)


func _wipe(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for d in DirAccess.get_directories_at(path):
		_wipe(path.path_join(d))
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)


## 사방이 덮였는데 혼자 비어 있는 칸의 수
func _pinholes(table: Dictionary) -> int:
	var map := BodyMap.read_cover(table)
	var n := 0
	for part in BodyMap.PARTS.size():
		for r in range(1, BodyMap.ROWS - 1):
			for c in BodyMap.COLS:
				var at := func(row: int, col: int) -> bool: return map[(part * BodyMap.ROWS + row) * BodyMap.COLS + posmod(col, BodyMap.COLS)] == 1
				if not at.call(r, c) and at.call(r - 1, c) and at.call(r + 1, c) and at.call(r, c - 1) and at.call(r, c + 1):
					n += 1
	return n


## 주색으로 물드는 자리(tint의 R)에서 ORM R의 하위 1%. 기본 색(첫 색)이 밝은 천인지도 돌려준다
func _shade_low(textures: Dictionary, wear: Dictionary) -> Dictionary:
	var orm := Image.load_from_file(ProjectSettings.globalize_path(textures.orm))
	var tint := Image.load_from_file(ProjectSettings.globalize_path(textures.tint))
	var first: Dictionary = (wear.variants as Dictionary).values()[0]
	var main := Color(str(first.tints[0]))
	var out := { low = 1.0, light = main.get_luminance() > 0.7 }
	if orm == null or tint == null or orm.get_size() != tint.get_size():
		out.low = 0.0
		return out
	var values := PackedFloat32Array()
	for y in range(0, orm.get_height(), 3):
		for x in range(0, orm.get_width(), 3):
			if tint.get_pixel(x, y).r > 0.5:
				values.append(orm.get_pixel(x, y).r)
	if values.is_empty():
		return out
	values.sort()
	out.low = values[int(values.size() * 0.01)]
	return out


## 옷 겉면을 고르게 짚은 자리의 그림 좌표와 넓이. 면마다 네 곳(가운데와 꼭짓점 쪽 셋)을 짚는다
func _surface_points(scene: PackedScene) -> Dictionary:
	var out := { uv = PackedVector2Array(), area = PackedFloat32Array(), total = 0.0 }
	var made := scene.instantiate()
	for m: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
		for s in m.mesh.get_surface_count():
			var arrays := m.mesh.surface_get_arrays(s)
			var p: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var uv: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
			var f: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for i in range(0, f.size(), 3):
				var a := f[i]
				var b := f[i + 1]
				var c := f[i + 2]
				var area := (p[b] - p[a]).cross(p[c] - p[a]).length() / 8.0
				var mid := (uv[a] + uv[b] + uv[c]) / 3.0
				for at: Vector2 in [mid, uv[a].lerp(mid, 0.4), uv[b].lerp(mid, 0.4), uv[c].lerp(mid, 0.4)]:
					out.uv.append(at)
					out.area.append(area)
					out.total += area
	made.free()
	return out


## 물들일 자리(tint)를 겉면에서 읽는다.
## bare: 물들지 않은 몫(넓이), slots: 색마다 차지하는 몫,
## leak: 다 물든 자리에서 GPU용으로 눌러 담은 그림의 합이 1에 못 미치는 가장 큰 값(밉맵 셋까지)
func _dye(scene: PackedScene, tint: String) -> Dictionary:
	var out := { bare = 1.0, slots = [0.0, 0.0, 0.0], leak = 1.0 }
	var img := Image.load_from_file(ProjectSettings.globalize_path(tint))
	var packed := (load(tint) as Texture2D).get_image()
	if img == null or packed == null or (packed.is_compressed() and packed.decompress() != OK):
		return out
	var levels: Array[Image] = [packed]
	for i in range(1, mini(3, packed.get_mipmap_count() + 1)):
		var w := maxi(1, packed.get_width() >> i)
		var h := maxi(1, packed.get_height() >> i)
		var size := w * h * packed.get_data().size() / _pixels(packed)
		levels.append(Image.create_from_data(w, h, false, packed.get_format(), packed.get_data().slice(packed.get_mipmap_offset(i), packed.get_mipmap_offset(i) + size)))
	var points := _surface_points(scene)
	var pick := func(from: Image, uv: Vector2) -> Color: return from.get_pixel(clampi(int(uv.x * from.get_width()), 0, from.get_width() - 1), clampi(int(uv.y * from.get_height()), 0, from.get_height() - 1))
	var bare := 0.0
	out.leak = 0.0
	for i in points.uv.size():
		var c: Color = pick.call(img, points.uv[i])
		var part: float = points.area[i] / points.total
		out.slots[0] += c.r * part
		out.slots[1] += c.g * part
		out.slots[2] += c.b * part
		if c.r8 + c.g8 + c.b8 < 250:
			bare += part
			continue
		for level in levels:
			var t: Color = pick.call(level, points.uv[i])
			out.leak = maxf(out.leak, 1.0 - t.r - t.g - t.b)
	out.bare = bare
	return out


## 밉맵까지 더한 점의 수
func _pixels(img: Image) -> int:
	var n := 0
	for i in img.get_mipmap_count() + 1:
		n += maxi(1, img.get_width() >> i) * maxi(1, img.get_height() >> i)
	return n


## cloth.gdshader의 const float 값
func _shader_const(name: String) -> float:
	var found := RegEx.create_from_string("const float %s = ([0-9.]+);" % name).search((load(CLOTH) as Shader).code)
	return found.get_string(1).to_float() if found else 0.0


## 마켓 화면에 그대로 나오는 글에서 개발용 글(폴더 경로, 파일 이름)을 찾는다
func _dev_words(item: Dictionary) -> Array[String]:
	var texts: Array = [item.get("name", ""), item.get("summary", ""), item.get("description", ""), item.get("license", {}).get("name", ""), item.get("license", {}).get("note", "")]
	texts.append_array(item.get("tags", []))
	for c: Dictionary in item.get("credits", []):
		texts.append_array(c.values())
	for v: Dictionary in item.get("payload", {}).get("variants", []):
		texts.append(v.get("name", ""))
	var path := RegEx.create_from_string("[A-Za-z0-9_.]+[/\\\\][A-Za-z0-9_.]*|\\.(py|gd|json|glb|png|webp|blend)\\b")
	var out: Array[String] = []
	for t: Variant in texts:
		if path.search(str(t)):
			out.append(str(t))
	return out


func _import_param(png: String, key: String) -> String:
	var cfg := ConfigFile.new()
	if cfg.load(png + ".import") != OK:
		return ""
	return str(cfg.get_value("params", key, ""))


# ── 옷 폴더마다 ──

func test_every_outfit_folder() -> void:
	var folders := Closet.find([OUTFITS])
	ok(folders.size() >= 5, "옷 폴더가 다섯 개 이상 있다 (%d)" % folders.size())
	var bones := {}
	var skel: Skeleton3D = _model().find_child("GeneralSkeleton", true, false)
	for i in skel.get_bone_count():
		bones[skel.get_bone_name(i)] = true
	var Validator: Script = load(VALIDATOR) if ResourceLoader.exists(VALIDATOR) else null
	for id: String in folders:
		var folder: String = folders[id]
		var wrong := Closet.check(folder)
		ok(wrong.is_empty(), "%s: wear.json과 파일이 갖춰졌다 %s" % [id, wrong])
		var wear := Closet.read(folder)
		same(wear.get("id"), folder.get_file(), "%s: 폴더 이름과 id가 같다" % id)
		var parts := Closet.covered_parts(wear)
		ok(not parts.is_empty(), "%s: 덮는 부위가 있다" % id)
		same(_pinholes(wear.get("cover", {})), 0, "%s: 덮는 칸에 외톨이 구멍이 없다(그 틈으로 살이 비어져 나온다)" % id)
		print("    %s(%s, 겹 %d): 덮는 곳 %s, 색 %s" % [id, wear.slot, int(wear.layer), ", ".join(parts), ", ".join((wear.variants as Dictionary).keys())])
		var files := Closet.files(folder, wear)
		var scene := load(files.scene) as PackedScene
		ok(scene != null, "%s: GLB를 불러온다" % id)
		if scene:
			var made := scene.instantiate()
			var meshes := made.find_children("*", "MeshInstance3D", true, false)
			ok(not meshes.is_empty(), "%s: GLB에 모양이 있다" % id)
			for m: MeshInstance3D in meshes:
				ok(m.skin != null, "%s: %s가 뼈대에 묶였다" % [id, m.name])
				if m.skin:
					for b in m.skin.get_bind_count():
						ok(bones.has(m.skin.get_bind_name(b)), "%s: 뼈 %s가 하린의 뼈대에 있다" % [id, m.skin.get_bind_name(b)])
			made.free()
		for k: String in Closet.MAPS:
			var t := load(files.textures[k]) as Texture2D
			ok(t != null, "%s: %s 그림을 불러온다" % [id, k])
			if t:
				ok(t.get_width() <= MAX_TEXTURE and t.get_height() <= MAX_TEXTURE, "%s: %s 그림이 %d 이하다 (%dx%d)" % [id, k, MAX_TEXTURE, t.get_width(), t.get_height()])
			same(_import_param(files.textures[k], "compress/mode"), "2", "%s: %s 그림을 GPU용으로 눌러 담는다" % [id, k])
			same(_import_param(files.textures[k], "mipmaps/generate"), "true", "%s: %s 그림에 밉맵이 있다" % [id, k])
		ok(int(wear.size.triangles) <= MAX_TRIANGLES, "%s: 면이 %d개 이하다 (%d)" % [id, MAX_TRIANGLES, int(wear.size.triangles)])
		# 그려 넣은 그늘(ORM의 R)은 셰이더가 보랏빛 그늘 색과 섞는다. 밝은 천에서 너무 짙으면 때나 얼룩처럼 보인다
		var shade := _shade_low(files.textures, wear)
		var light: bool = shade.light
		var need := LIGHT_SHADE if light else DARK_SHADE
		ok(shade.low >= need, "%s: %s 천의 그늘이 얼룩지지 않는다 (주색 자리의 ORM R 하위 1%% = %.2f, 바란 값 %.2f 이상)" % [id, "밝은" if light else "어두운", shade.low, need])
		# 색을 고르면 옷이 정말 그 색이 되는지. 양말의 목이 물들지 않아 남색을 골라도 흰 양말이던 일이 있었다
		if scene:
			var dye := _dye(scene, files.textures.tint)
			var may := float(wear.get("undyed", 0.0)) + UNDYED
			print("      물들지 않는 겉면 %.1f%%, 물감이 차지하는 몫 %s, 눌러 담은 그림의 틈 %.3f" % [dye.bare * 100, dye.slots.map(func(x: float) -> String: return "%.0f%%" % (x * 100)), dye.leak])
			ok(dye.bare <= may, "%s: 색을 고르면 옷 전체가 물든다 (물들지 않는 겉면 %.1f%%, 바란 값 %.1f%% 이하)" % [id, dye.bare * 100, may * 100])
			for v: String in wear.variants:
				var tints: Array = wear.variants[v].tints
				for slot in 3:
					ok(dye.slots[slot] < 0.001 or (slot < tints.size() and Color.html_is_valid(str(tints[slot]))), "%s: 색 %s에 %d번째 물감이 있다(겉면의 %.1f%%)" % [id, v, slot + 1, dye.slots[slot] * 100])
			# 눌러 담은 그림의 합이 모자란 틈은 셰이더가 메운다. 넘치면 짙은 민무늬 천에 흰 줄이 비친다
			ok(dye.leak <= _shader_const("TINT_LEAK"), "%s: 눌러 담은 물들일 자리의 틈(%.3f)을 셰이더가 메운다(TINT_LEAK %.2f)" % [id, dye.leak, _shader_const("TINT_LEAK")])
		# 마켓 항목
		ok(FileAccess.file_exists(folder.path_join("item.json")), "%s: item.json이 있다" % id)
		if Validator:
			var result: Dictionary = Validator.check_folder(folder, true)
			ok(result.ok, "%s: item.json이 마켓 규칙에 맞는다 %s" % [id, result.errors])
			same(result.warnings.size(), 0, "%s: item.json에 알림이 없다 %s" % [id, result.warnings])
			var item: Dictionary = result.item
			var payload: Dictionary = item.get("payload", {})
			same(item.get("kind"), "outfit", "%s: 옷 갈래다" % id)
			same(_dev_words(item), [] as Array[String], "%s: 마켓에 나오는 글에 폴더 경로나 파일 이름이 없다" % id)
			same(payload.get("manifest"), "wear.json", "%s: 마켓 항목이 wear.json을 가리킨다" % id)
			ok(payload.get("covers", []).has(wear.slot), "%s: 마켓의 covers에 자리(%s)가 있다" % [id, wear.slot])
			same(payload.get("variants", []).size(), mini((wear.variants as Dictionary).size(), 8), "%s: 마켓의 색 수가 옷과 같다" % id)
			ok(float(item.get("size", {}).get("disk_mb", 99)) <= MAX_DISK_MB, "%s: 파일이 %.0fMB 이하다" % [id, MAX_DISK_MB])
			ok(item.has("thumbnail") and FileAccess.file_exists(folder.path_join(str(item.get("thumbnail", "")))), "%s: 대표 그림이 있다" % id)
			for w: Variant in payload.get("x-with", []):
				ok(folders.has(str(w).get_slice(":", 0)), "%s: 함께 입는 옷 %s가 있다" % [id, w])


## 탈의실(demo.gd)은 자세를 바꿀 때마다 머리카락의 흔들리는 뼈를 새로 늘어뜨린다(_restart_hair).
## 그 손잡이(godot-vrm의 vrm_secondary.gd)가 캐릭터에 있어야 하고, 구도마다 자세가 있어야 한다
func test_fitting_room_views() -> void:
	var m := _model()
	var springs := m.find_children("*", "", true, false).filter(func(n: Node) -> bool: return "colliders_changed" in n and "spring_bones" in n)
	ok(not springs.is_empty(), "캐릭터에 머리카락의 흔들리는 뼈를 새로 세울 손잡이가 있다")
	var Demo: Script = load("res://modules/wardrobe/demo.gd")
	var poser = load("res://modules/wardrobe/core/poser.gd").new(m.find_child("GeneralSkeleton", true, false))
	for name: String in Demo.VIEWS:
		ok(poser.has(str(Demo.VIEWS[name].pose)), "탈의실 구도 %s의 자세(%s)가 있다" % [name, Demo.VIEWS[name].pose])
	for name: String in Demo.DEFAULT_VIEWS:
		ok(Demo.VIEWS.has(name), "기본 구도 %s가 있다" % name)


func test_market_finds_outfits() -> void:
	if not ResourceLoader.exists(CATALOG):
		print("    마켓 모듈이 없어 건너뜁니다")
		return
	var catalog: RefCounted = load(CATALOG).new()
	catalog.scan([OUTFITS, MARKET_ITEMS], TMP.path_join("mine"))
	for id: String in Closet.find([OUTFITS]):
		var market_id := "outfit." + id.replace("_", "-")
		ok(catalog.has(market_id), "마켓이 %s를 찾는다" % market_id)
	ok(catalog.has("outfit.cardigan") and catalog.has("outfit.campus") and catalog.has("outfit.office"), "기본 옷과 그림 옷도 그대로 있다")
	same(catalog.problems.size(), 0, "읽지 못한 항목이 없다 %s" % [catalog.problems])


# ── 입기 ──

func test_market_use_dresses_harin() -> void:
	var ctx := Fake.make()
	var model := _model()
	var w := _wardrobe(ctx, model)
	var body_before: Mesh = w.dresser.body.mesh
	_use(ctx, "outfit.varsity-jacket")
	ok(w.loading, "무거운 파일은 따로 불러온다")
	ok(await _wait(func() -> bool: return w.wearing == "outfit.varsity-jacket"), "마켓의 점퍼를 입는다")
	var slots: Array = w.dresser.worn.keys()
	slots.sort()
	same(slots, ["bottom", "outer", "shoes", "socks", "top"], "함께 입는 옷까지 다섯 자리를 입는다")
	same(_garment_nodes(model).size(), 5, "옷 다섯 벌이 하린의 뼈대 아래에 붙는다")
	ok(w.dresser.body.mesh != body_before, "옷에 덮인 살과 원래 옷은 뺀다")
	same(ctx.bus.last(&"wardrobe.changed").get("garments", []), ["varsity_jacket", "stripe_tee", "straight_jeans", "crew_socks", "court_sneakers"], "다 입었다고 알린다")
	# 뼈를 움직이면 옷도 따라간다
	var skel: Skeleton3D = model.find_child("GeneralSkeleton", true, false)
	var jacket: MeshInstance3D = _garment_nodes(model).filter(func(n: MeshInstance3D) -> bool: return str(n.name).begins_with("varsity"))[0]
	same(jacket.skin.get_bind_count() > 0 and skel.find_bone(jacket.skin.get_bind_name(0)) >= 0, true, "옷의 뼈가 하린의 뼈에 이어진다")


func test_switch_releases_previous() -> void:
	var ctx := Fake.make()
	var model := _model()
	var w := _wardrobe(ctx, model)
	_use(ctx, "outfit.varsity-jacket")
	await _wait(func() -> bool: return w.wearing == "outfit.varsity-jacket")
	_use(ctx, "outfit.stripe-tee")
	ok(await _wait(func() -> bool: return w.wearing == "outfit.stripe-tee"), "다른 옷으로 바꾼다")
	await process_frame
	var slots: Array = w.dresser.worn.keys()
	slots.sort()
	same(slots, ["bottom", "shoes", "socks", "top"], "점퍼를 벗는다")
	same(_garment_nodes(model).size(), 4, "앞의 옷은 뼈대에서 떨어진다")
	# 그림 옷으로 바꾸면 만든 옷을 모두 벗는다
	_use(ctx, "outfit.campus")
	ok(await _wait(func() -> bool: return w.wearing == "outfit.campus"), "그림만 바꾸는 옷(대학 캠퍼스룩)도 입는다")
	await process_frame
	same(_garment_nodes(model).size(), 0, "만든 옷은 모두 벗는다")
	same(w.look, "textures", "그림을 갈아 끼운 모습이다")
	ok(w.painter.painted(), "모델의 재질에 그림을 칠했다")
	_use(ctx, "outfit.cardigan")
	ok(await _wait(func() -> bool: return w.wearing == "outfit.cardigan"), "기본 옷(카디건)으로 돌아간다")
	same(w.look, "default", "처음 모습이다")
	ok(not w.painter.painted(), "칠한 그림을 걷는다")
	ok(w.dresser.body.mesh == w.dresser._whole, "몸도 처음 것이다")


## 겹쳐 입기: 안에 입은 티셔츠가 점퍼를 뚫고 나오지 않는다.
## 티셔츠 겉면의 점에서 몸 쪽으로 광선을 쏘아 몸보다 점퍼가 먼저 닿으면, 그 점은 점퍼보다 바깥에 있는 것이다
## (밑단과 목둘레의 접은 안감은 몸을 보므로 광선이 몸에 닿지 않는다. 겉에서 보이지 않으니 세지 않는다)
func test_inner_layer_stays_inside() -> void:
	var ctx := Fake.make()
	var model := _model()
	var w := _wardrobe(ctx, model)
	_use(ctx, "outfit.varsity-jacket")
	ok(await _wait(func() -> bool: return w.wearing == "outfit.varsity-jacket"), "점퍼와 티셔츠를 겹쳐 입는다")
	var tee: MeshInstance3D = w.dresser.worn.top.meshes[0]
	var jacket: MeshInstance3D = w.dresser.worn.outer.meshes[0]
	var solid := jacket.mesh.generate_triangle_mesh()
	# 몸에 붙은 처음 옷(카디건, 치마)은 빼고 맨살만 쓴다
	var bare := ArrayMesh.new()
	for s: Dictionary in w.dresser._surfaces:
		if s.own == "":
			bare.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, s.arrays)
	var skin := bare.generate_triangle_mesh()
	var arrays := tee.mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var drawn := {}
	for i: int in arrays[Mesh.ARRAY_INDEX]:
		drawn[i] = true
	var faces := 0
	var out := 0
	for i: int in drawn:
		var from := points[i] + normals[i] * 0.0005
		var flesh := skin.intersect_ray(from, -normals[i])
		if flesh.is_empty() or (flesh.position as Vector3).distance_to(from) > 0.06:
			continue
		faces += 1
		var hit := solid.intersect_ray(from, -normals[i])
		if not hit.is_empty() and (hit.position as Vector3).distance_to(from) < (flesh.position as Vector3).distance_to(from):
			out += 1
	ok(faces > 300, "티셔츠의 겉면에서 견줄 점이 넉넉하다(%d개)" % faces)
	same(out, 0, "그려지는 티셔츠 겉면의 점 가운데 점퍼 바깥에 있는 것이 없다")
	# 덮인 칸의 점은 안으로 넣고, 점퍼를 벗으면 처음 옷으로 돌아간다
	var whole: ArrayMesh = tee.get_meta("whole")
	var before: PackedVector3Array = whole.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var moved := 0
	var far := 0.0
	for i in points.size():
		var d := before[i].distance_to(points[i])
		far = maxf(far, d)
		if d > 0.0005:
			moved += 1
	ok(moved > 0 and absf(far - Dresser.TUCK) < 0.0005, "덮인 점 %d개를 %.1fmm 안으로 넣는다" % [moved, far * 1000.0])
	_use(ctx, "outfit.stripe-tee")
	ok(await _wait(func() -> bool: return w.wearing == "outfit.stripe-tee"), "점퍼를 벗는다")
	ok((w.dresser.worn.top.meshes[0] as MeshInstance3D).mesh == whole, "티셔츠는 처음 모양으로 돌아간다")


## 신발과 양말은 두 짝이다. 두 짝을 잇는 면이나 양쪽 다리를 함께 따르는 점이 있으면 발을 벌릴 때 엿가락처럼 이어진다
func test_pairs_stay_apart() -> void:
	var folders := Closet.find([OUTFITS])
	var seen := 0
	for id: String in folders:
		var wear := Closet.read(folders[id])
		if wear.slot not in ["shoes", "socks"]:
			continue
		var made: Node = (load(Closet.files(folders[id], wear).scene) as PackedScene).instantiate()
		var bridge := 0
		var both := 0
		for m: MeshInstance3D in made.find_children("*", "MeshInstance3D", true, false):
			for s in m.mesh.get_surface_count():
				seen += 1
				var a := m.mesh.surface_get_arrays(s)
				var points: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
				var index: PackedInt32Array = a[Mesh.ARRAY_INDEX]
				var per := (a[Mesh.ARRAY_BONES] as PackedInt32Array).size() / points.size()
				for i in range(0, index.size(), 3):
					var x: Array = [points[index[i]].x, points[index[i + 1]].x, points[index[i + 2]].x]
					if x.min() < 0.0 and x.max() > 0.0:
						bridge += 1
				for i in points.size():
					var left := 0.0
					var right := 0.0
					for k in per:
						var bone := str(m.skin.get_bind_name(a[Mesh.ARRAY_BONES][i * per + k]))
						if bone.is_empty():
							bone = (made.find_child("*Skeleton*", true, false) as Skeleton3D).get_bone_name(m.skin.get_bind_bone(a[Mesh.ARRAY_BONES][i * per + k]))
						if bone.begins_with("Left"):
							left += a[Mesh.ARRAY_WEIGHTS][i * per + k]
						elif bone.begins_with("Right"):
							right += a[Mesh.ARRAY_WEIGHTS][i * per + k]
					if left > 0.01 and right > 0.01:
						both += 1
		same([bridge, both], [0, 0], "%s: 두 짝이 이어지지 않는다(잇는 면, 양쪽을 따르는 점)" % id)
		made.free()
	ok(seen >= 2, "신발과 양말을 살폈다")


func test_broken_outfit_falls_back() -> void:
	var ctx := Fake.make()
	var model := _model()
	var w := _wardrobe(ctx, model)
	_use(ctx, "outfit.stripe-tee")
	await _wait(func() -> bool: return w.wearing == "outfit.stripe-tee")
	# 모양 파일이 빠진 옷
	var folder := TMP.path_join("holey")
	_write(folder.path_join("wear.json"), JSON.stringify({ id = "holey", name = "구멍", slot = "top", layer = 2, variants = { a = { name = "a", swatch = "#ffffff", tints = ["#ffffff"] } }, cover = { torso = "f".repeat(160) }, size = { triangles = 1 } }))
	ctx.bus.publish(&"market.use", { kind = "outfit", id = "outfit.holey", folder = folder, payload = { manifest = "wear.json", fits = ["*"] } })
	same(w.wearing, "", "입지 못한다")
	same(w.look, "default", "기본 옷으로 돌아간다")
	same(_garment_nodes(model).size(), 0, "입던 옷도 놓는다")
	ok(str(ctx.bus.last(&"wardrobe.failed").get("reason", "")).contains("모양 파일"), "까닭을 알린다: %s" % ctx.bus.last(&"wardrobe.failed"))
	same(ctx.bus.last(&"market.current"), { kind = "outfit", id = Module.DEFAULT }, "마켓에 기본 옷으로 돌아갔다고 알린다")
	# 깨진 GLB
	for k: String in Closet.MAPS:
		_write(folder.path_join("holey_%s.png" % k), "png 아님")
	_write(folder.path_join("holey.glb"), "glb 아님")
	ctx.bus.publish(&"market.use", { kind = "outfit", id = "outfit.holey", folder = folder, payload = { manifest = "wear.json", fits = ["*"] } })
	ok(await _wait(func() -> bool: return not w.loading), "깨진 파일도 끝까지 불러 본다")
	same(w.wearing, "", "깨진 파일이면 입지 않는다")
	ok(str(ctx.bus.last(&"wardrobe.failed").get("reason", "")).contains("불러오지 못했"), "불러오지 못했다고 알린다")
	# wear.json 없이 GLB만 있는 옷
	ctx.bus.publish(&"market.use", { kind = "outfit", id = "outfit.bare", folder = folder, payload = { scene = "holey.glb", fits = ["*"] } })
	ok(str(ctx.bus.last(&"wardrobe.failed").get("reason", "")).contains("wear.json"), "wear.json이 없는 옷은 입지 않는다")
	# 없는 짝 옷
	ctx.bus.publish(&"market.use", { kind = "outfit", id = "outfit.lonely", folder = "res://assets/outfits/stripe_tee", payload = { "manifest": "wear.json", "x-with": ["no_such_thing"], "fits": ["*"] } })
	ok(str(ctx.bus.last(&"wardrobe.failed").get("reason", "")).contains("no_such_thing"), "함께 입는 옷이 없으면 알린다")
	same(_garment_nodes(model).size(), 0, "실패한 뒤에는 아무것도 붙어 있지 않다")
	# 다시 멀쩡한 옷은 입는다
	_use(ctx, "outfit.court-sneakers")
	ok(await _wait(func() -> bool: return w.wearing == "outfit.court-sneakers"), "실패한 뒤에도 다른 옷은 입는다")


func test_wear_by_garment_ids() -> void:
	var ctx := Fake.make()
	var model := _model()
	var w := _wardrobe(ctx, model)
	ok(w.wear(["stripe_tee:red", "straight_jeans:black"], {}, true), "옷 id와 색으로 바로 입는다")
	same(w.dresser.worn.top.variant, "red", "고른 색을 입는다")
	same(w.dresser.worn.bottom.variant, "black", "바지도 고른 색이다")
	ctx.bus.publish(&"wardrobe.wear", { garments = ["varsity_jacket"], variants = { varsity_jacket = "green" } })
	ok(await _wait(func() -> bool: return w.garments == ["varsity_jacket"]), "통로로도 입는다")
	same(w.dresser.worn.outer.variant, "green", "통로로 고른 색")
	ctx.bus.publish(&"wardrobe.reset", {})
	same(w.look, "default", "통로로 기본 옷으로 돌아간다")
	ok(not w.wear(["no_such_thing"], {}, true), "없는 옷은 입지 않는다")


func test_store_roundtrip() -> void:
	var ctx := Fake.make()
	var w := _wardrobe(ctx, _model())
	_use(ctx, "outfit.varsity-jacket")
	await _wait(func() -> bool: return w.wearing == "outfit.varsity-jacket")
	var saved: Dictionary = ctx.store.read(Module.STORE)
	same(int(saved.get("version", 0)), Module.DATA_VERSION, "저장에 판이 있다")
	same(saved.get("entry", {}).get("id"), "outfit.varsity-jacket", "입은 옷을 저장한다")
	# 다시 켜면 그 옷을 입는다
	var model2 := _model()
	var w2 := _wardrobe(ctx, model2)
	ok(await _wait(func() -> bool: return w2.wearing == "outfit.varsity-jacket"), "다시 켜면 입던 옷을 입는다")
	same(_garment_nodes(model2).size(), 5, "다섯 벌 모두")
	# 옛 판(판 번호가 없던 때)도 읽는다
	var old := Module._upgrade({ garments = ["stripe_tee"], keep_me = 1 })
	same(old.version, Module.DATA_VERSION, "판 번호를 붙인다")
	same(old.keep_me, 1, "모르는 값은 버리지 않는다")
	same(old.entry, {}, "빠진 칸을 채운다")


func test_teardown_releases_everything() -> void:
	var ctx := Fake.make()
	var model := _model()
	var w := _wardrobe(ctx, model)
	var whole: Mesh = w.dresser._whole
	var body: MeshInstance3D = w.dresser.body
	_use(ctx, "outfit.varsity-jacket")
	await _wait(func() -> bool: return w.wearing == "outfit.varsity-jacket")
	_use(ctx, "outfit.stripe-tee") # 부르는 도중에 끝낸다
	w.teardown()
	await process_frame
	same(_garment_nodes(model).size(), 0, "끝내면 옷을 모두 벗는다")
	ok(body.mesh == whole, "몸을 처음 것으로 돌린다")
	same(ctx.bus.heard.get(&"market.use", []).size(), 0, "통로에서 떨어진다")
	same(w._orphans.size(), 0, "부르던 것을 모두 거둔다")


func test_failure_before_character() -> void:
	var ctx := Fake.make()
	var w := Module.new()
	root.add_child(w)
	_made.append(w)
	w.setup(ctx)
	_use(ctx, "outfit.stripe-tee")
	ok(str(ctx.bus.last(&"wardrobe.failed").get("reason", "")).contains("캐릭터"), "캐릭터가 없으면 까닭을 알리고 멈추지 않는다")


# ── 마켓의 미리보기 ──

func test_market_preview_uses_wardrobe() -> void:
	if not ResourceLoader.exists(MARKET):
		print("    마켓 모듈이 없어 건너뜁니다")
		return
	var ctx := Fake.make()
	var market: Node = load(MARKET).new()
	market._roots = [OUTFITS, MARKET_ITEMS]
	market._user_root = TMP.path_join("mine")
	market._feeds = false
	root.add_child(market)
	_made.append(market)
	market.setup(ctx)
	var w := Module.new()
	root.add_child(w)
	_made.push_front(w)
	w.setup(ctx)
	same(str((market.providers["outfit"].get_script() as Script).resource_path).get_file(), "outfit_provider.gd", "옷장이 마켓의 옷 미리보기를 맡는다")
	var facts: Array = market.providers["outfit"].facts(market.catalog.get_entry("outfit.varsity-jacket"))
	ok(not facts.is_empty() and str(facts[0][1]).contains("몸통"), "자세히 보기에 덮는 곳을 보여 준다 %s" % [facts])
	var host := Control.new()
	root.add_child(host)
	market.open("outfit.varsity-jacket")
	market.stage.show(market.catalog.get_entry("outfit.varsity-jacket"), host)
	ok(await _wait(func() -> bool: return market.stage.state == "shown"), "점퍼의 미리보기가 뜬다 (%s %s)" % [market.stage.state, market.stage.message])
	var p: Node = market.stage.current
	if p and p.get("dresser"):
		var slots: Array = p.dresser.worn.keys()
		slots.sort()
		same(slots, ["bottom", "outer", "shoes", "socks", "top"], "미리보기의 인형도 다섯 벌을 입는다")
		ok(p.dresser.skeleton == p.doll.skeleton, "옷이 인형의 뼈대에 붙는다")
		p.put("variant", "green")
		same(p.dresser.worn.outer.variant, "green", "미리보기에서 색을 바꾼다")
		p.put("pose", "sit")
		ok(p.dresser.worn.has("bottom"), "앉혀도 옷을 입고 있다")
	else:
		ok(false, "미리보기에 옷 입히개가 있다")
	same(w.wearing, "", "미리보기는 본 앱의 하린에게 입히지 않는다")
	market.stage.leave()
	same(market.stage.state, "empty", "닫으면 비워진다")
	# 그림 옷과 기본 옷은 마켓의 인형이 그대로 보여 준다
	market.stage.show(market.catalog.get_entry("outfit.cardigan"), host)
	ok(await _wait(func() -> bool: return market.stage.state in ["shown", "failed"]), "기본 옷의 미리보기도 끝난다")
	ok(market.stage.current == null or market.stage.current.get("dresser") == null, "기본 옷은 옷 입히개 없이 보인다")
	market.stage.leave()
	host.free()

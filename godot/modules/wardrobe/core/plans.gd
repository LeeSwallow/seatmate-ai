extends RefCounted
## 마켓 항목이나 옷 id를 "입을 것"(plan)으로 바꾸고, 불러온 파일을 dresser.gd가 받는 모양으로 묶는다.
## 옷장 모듈과 마켓의 미리보기(market/fitting_preview.gd)가 함께 쓴다.
##
## plan: { id, kind: "default" | "garments" | "textures", garments: [{ id, folder, wear, variant, files }], textures: { 재질 글자: 그림 경로 } }
## 틀리면 { error: 까닭 }

const Closet := preload("closet.gd")

var closet: Dictionary = {} # 옷 id → 폴더. 처음 찾을 때 채운다


## 마켓 항목 → plan. entry: { id, folder, payload } (market.use와 같은 모양) 또는 { id, folder, item }. variant를 주면 그 색을 입는다
func of_entry(entry: Dictionary) -> Dictionary:
	var id := str(entry.get("id", ""))
	var payload: Dictionary = payload_of(entry)
	var folder := str(entry.get("folder", ""))
	if payload.is_empty():
		return { error = "옷의 내용(payload)이 비었습니다" }
	if payload.has("builtin"):
		return { id = id, kind = "default", garments = [], textures = {} }
	if payload.has("manifest"):
		var at := resolve(folder, str(payload.manifest)).get_base_dir()
		var wear := Closet.read(at)
		if wear.is_empty():
			return { error = "옷 목록(wear.json)을 읽을 수 없습니다: %s" % at }
		closet[wear.id] = at
		var ids: Array = [wear.id]
		for w: Variant in payload.get("x-with", []):
			ids.append(str(w))
		return of_garments(id, ids, { wear.id: str(entry.get("variant", "")) })
	if payload.has("textures"):
		var textures := {}
		for slot: String in payload.textures:
			var set_: Variant = payload.textures[slot]
			if set_ is Dictionary and set_.has("albedo"):
				textures[slot] = resolve(folder, str(set_.albedo))
		if textures.is_empty():
			return { error = "갈아 끼울 그림이 없습니다" }
		return { id = id, kind = "textures", garments = [], textures = textures }
	if payload.has("scene"):
		return { error = "wear.json이 없는 옷 모양은 입힐 수 없습니다. tools/blender/outfits/build.py로 다시 만드세요" }
	return { error = "입는 법을 모르는 옷입니다" }


## ids: 옷 id 또는 "id:색". 앞에 적은 것이 먼저 자리를 차지하고, 함께 입는 옷이 이미 찬 자리면 건너뛴다
func of_garments(id: String, ids: Array, variants: Dictionary = {}) -> Dictionary:
	var out := { id = id, kind = "garments", garments = [], textures = {} }
	var taken := {}
	for raw: Variant in ids:
		var name := str(raw).get_slice(":", 0)
		var color := str(raw).get_slice(":", 1) if ":" in str(raw) else str(variants.get(name, ""))
		var folder := folder_of(name)
		if folder == "":
			return { error = "옷 폴더를 찾지 못했습니다: %s" % name }
		var wrong := Closet.check(folder)
		if not wrong.is_empty():
			return { error = "%s: %s" % [name, wrong[0]] }
		var wear := Closet.read(folder)
		if taken.has(wear.slot):
			continue
		taken[wear.slot] = true
		if color == "" or not (wear.variants as Dictionary).has(color):
			color = Closet.first_variant(wear)
		out.garments.append({ id = wear.id, folder = folder, wear = wear, variant = color, files = Closet.files(folder, wear) })
	if out.garments.is_empty():
		return { error = "입을 옷이 없습니다" }
	return out


func folder_of(id: String) -> String:
	if not closet.has(id):
		closet.merge(Closet.find(), false)
	return closet.get(id, "")


## plan을 입히는 데 불러올 파일
static func paths(plan: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for g: Dictionary in plan.get("garments", []):
		out.append(g.files.scene)
		for k: String in Closet.MAPS:
			out.append(g.files.textures[k])
	for k: String in plan.get("textures", {}):
		out.append(plan.textures[k])
	return out


## 불러온 파일(경로 → 자원)을 묶는다. { set: dresser.dress()에 줄 것, textures: { 재질 글자: 그림 } } 또는 { error }
static func assemble(plan: Dictionary, found: Dictionary) -> Dictionary:
	var set_ := {}
	for g: Dictionary in plan.get("garments", []):
		var scene: Variant = found.get(g.files.scene)
		if not scene is PackedScene:
			return { error = "옷 모양을 읽을 수 없습니다: %s" % str(g.files.scene).get_file() }
		var probe: Node = (scene as PackedScene).instantiate()
		var meshes := probe.find_children("*", "MeshInstance3D", true, false)
		var skinned := meshes.size() > 0 and meshes.all(func(m: MeshInstance3D) -> bool: return m.skin != null)
		probe.free()
		if not skinned:
			return { error = "뼈대에 묶이지 않은 옷입니다: %s" % g.id }
		var textures := {}
		for k: String in Closet.MAPS:
			var t: Variant = found.get(g.files.textures[k])
			if not t is Texture2D:
				return { error = "그림을 읽을 수 없습니다: %s" % str(g.files.textures[k]).get_file() }
			textures[k] = t
		set_[str(g.wear.slot)] = { item = g.wear, variant = g.variant, scene = scene, textures = textures }
	var paint := {}
	for k: String in plan.get("textures", {}):
		var t: Variant = found.get(plan.textures[k])
		if not t is Texture2D:
			return { error = "그림을 읽을 수 없습니다: %s" % str(plan.textures[k]).get_file() }
		paint[k] = t
	return { set = set_, textures = paint }


## 바로 불러온다. 앱에 든 것은 고도 자료로, 사용자가 넣은 것(user://)은 원본 파일로 읽는다
static func load_now(path: String) -> Variant:
	if ResourceLoader.exists(path):
		return ResourceLoader.load(path)
	return read_plain(path) if FileAccess.file_exists(path) else null


## 고도가 들여오지 않은 원본 파일(GLB, PNG)을 읽는다. 마켓의 loader.gd와 같은 방법이다
static func read_plain(path: String) -> Variant:
	match path.get_extension().to_lower():
		"png", "jpg", "jpeg", "webp":
			var image := Image.load_from_file(path)
			if image == null or image.is_empty():
				return null
			image.generate_mipmaps()
			return ImageTexture.create_from_image(image)
		"glb", "gltf":
			var state := GLTFState.new()
			var doc := GLTFDocument.new()
			if doc.append_from_file(path, state) != OK:
				return null
			var made := doc.generate_scene(state)
			if made == null:
				return null
			for n in made.find_children("*", "", true, false):
				n.owner = made
			var scene := PackedScene.new()
			var ok := scene.pack(made)
			made.free()
			return scene if ok == OK else null
	return null


static func payload_of(entry: Dictionary) -> Dictionary:
	var p: Variant = entry.get("payload", entry.get("item", {}).get("payload", {}))
	return p if p is Dictionary else {}


static func resolve(folder: String, name: String) -> String:
	return name if name.begins_with("res://") or name.begins_with("user://") else folder.path_join(name)

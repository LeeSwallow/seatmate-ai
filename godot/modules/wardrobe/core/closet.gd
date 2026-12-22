extends RefCounted
## 옷 폴더를 읽는다. 폴더 하나가 옷 한 벌이다.
##   <폴더>/wear.json            옷의 자리, 겹, 색, 덮는 칸(tools/blender/outfits/build.py가 만든다)
##   <폴더>/<id>.glb             사람 뼈대에 묶인 옷의 모양
##   <폴더>/<id>_albedo.png 등   그림 네 장(albedo, normal, orm, tint)
##   <폴더>/item.json            마켓에 보이는 목록(있으면 마켓이 저절로 찾는다)
## 무엇이 빠졌는지는 check()가 쉬운 말로 돌려준다. 하나라도 빠지면 그 옷은 입지 않는다.

const ROOTS := ["res://assets/outfits", "user://market"]
const WEAR := "wear.json"
const MAPS := ["albedo", "normal", "orm", "tint"]
## 옷이 놓이는 자리. 같은 자리에는 하나만 입는다
const SLOTS := ["top", "bottom", "dress", "outer", "socks", "shoes", "head", "face", "neck", "hands", "bag"]
## 모델이 처음부터 입은 옷 가운데 이 자리의 옷을 입으면 숨기는 것(dresser.gd의 OWN과 같은 이름)
const OWN_SLOTS := ["top", "bottom", "shoes"]
const COVER_PARTS := ["torso", "arm_l", "arm_r", "leg_l", "leg_r"]
const DEPTH := 4


## 옷 id → 폴더. 같은 id가 둘이면 앞의 뿌리(앱에 든 것)가 먼저다
static func find(roots: Array = ROOTS) -> Dictionary:
	var out := {}
	for root: String in roots:
		if DirAccess.dir_exists_absolute(root):
			_walk(root, 0, out)
	return out


static func _walk(path: String, depth: int, out: Dictionary) -> void:
	if FileAccess.file_exists(path.path_join(WEAR)):
		var wear := read(path)
		if wear.has("id") and not out.has(wear.id):
			out[wear.id] = path
		return
	if depth >= DEPTH:
		return
	for sub in DirAccess.get_directories_at(path):
		if not sub.begins_with(".") and sub != "dev" and sub != "tests":
			_walk(path.path_join(sub), depth + 1, out)


## wear.json을 읽는다. 없거나 깨졌으면 빈 것
static func read(folder: String) -> Dictionary:
	var file := folder.path_join(WEAR)
	if not FileAccess.file_exists(file):
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
	return data if data is Dictionary else {}


## 입는 데 필요한 파일. { scene, textures: { albedo, normal, orm, tint } }
static func files(folder: String, wear: Dictionary) -> Dictionary:
	var id: String = str(wear.get("id", folder.get_file()))
	var textures := {}
	for k: String in MAPS:
		textures[k] = folder.path_join("%s_%s.png" % [id, k])
	return { scene = folder.path_join(str(wear.get("scene", id + ".glb"))), textures = textures }


static func exists(path: String) -> bool:
	return ResourceLoader.exists(path) or FileAccess.file_exists(path)


## 폴더 하나를 살핀다. 틀린 곳을 쉬운 말로 돌려준다. 비었으면 입을 수 있다
static func check(folder: String) -> Array[String]:
	var wrong: Array[String] = []
	if not FileAccess.file_exists(folder.path_join(WEAR)):
		wrong.append("wear.json이 없습니다")
		return wrong
	var wear := read(folder)
	if wear.is_empty():
		wrong.append("wear.json을 읽을 수 없습니다")
		return wrong
	for k: String in ["id", "name", "slot", "layer", "variants", "cover", "size"]:
		if not wear.has(k):
			wrong.append("wear.json에 %s가 없습니다" % k)
	if not wrong.is_empty():
		return wrong
	if not str(wear.id).is_valid_ascii_identifier():
		wrong.append("id는 영어 소문자, 숫자, 밑줄로만 짓습니다: %s" % wear.id)
	if not wear.slot in SLOTS:
		wrong.append("모르는 자리입니다: %s (쓸 수 있는 것: %s)" % [wear.slot, ", ".join(SLOTS)])
	if not (wear.layer is float or wear.layer is int) or int(wear.layer) < 0 or int(wear.layer) > 9:
		wrong.append("layer는 0~9의 정수입니다(안에 입을수록 작다)")
	if not wear.variants is Dictionary or (wear.variants as Dictionary).is_empty():
		wrong.append("색(variants)이 하나는 있어야 합니다")
	else:
		for v: String in wear.variants:
			var it: Variant = wear.variants[v]
			if not it is Dictionary or not it.has("name") or not it.has("swatch") or not it.has("tints"):
				wrong.append("색 %s에 name, swatch, tints가 모두 있어야 합니다" % v)
			elif not Color.html_is_valid(str(it.swatch)):
				wrong.append("색 %s의 swatch가 색이 아닙니다" % v)
	if not wear.cover is Dictionary or (wear.cover as Dictionary).is_empty():
		wrong.append("덮는 칸(cover)이 비었습니다. 살이 옷을 뚫고 나옵니다")
	else:
		for part: String in wear.cover:
			if not part in COVER_PARTS:
				wrong.append("cover의 모르는 부위: %s" % part)
			elif str(wear.cover[part]).length() != 40 * 4 or not str(wear.cover[part]).is_valid_hex_number():
				wrong.append("cover.%s는 16진수 160글자여야 합니다" % part)
	var f := files(folder, wear)
	if not exists(f.scene):
		wrong.append("모양 파일이 없습니다: %s" % f.scene.get_file())
	for k: String in MAPS:
		if not exists(f.textures[k]):
			wrong.append("그림이 없습니다: %s" % f.textures[k].get_file())
	return wrong


## 덮는 부위의 이름. 사람이 읽을 목록이다
static func covered_parts(wear: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var cover: Dictionary = wear.get("cover", {})
	for part: String in COVER_PARTS:
		var text: String = cover.get(part, "")
		if text.replace("0", "") != "":
			out.append(part)
	return out


## 첫 번째 색의 이름
static func first_variant(wear: Dictionary) -> String:
	var v: Dictionary = wear.get("variants", {})
	return v.keys()[0] if not v.is_empty() else ""

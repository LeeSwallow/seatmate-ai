extends RefCounted
## 항목 폴더를 찾아 읽고, 찾기와 정렬을 맡는다. 여는 일과 화면은 모른다.
## 항목 하나(entry): { id, kind, item, folder, shipped, warnings, words }

signal changed

const Validator := preload("../schema/validator.gd")
const Korean := preload("korean.gd")
const ROOTS := ["res://modules", "res://assets"]
const USER_ROOT := "user://market"
const DEPTH := 6
const SKIP := ["dev", "tests", "tools", "addons", "node_modules", "schema"]
const SORTS := {"new": "최근 등록순", "name": "이름순", "size": "용량 작은 순"}

var entries: Dictionary[String, Dictionary] = {}
var problems: Array[Dictionary] = [] # 읽지 못한 항목. 화면의 '문제 있는 항목'에 나온다
var collections: Dictionary = {}
var kinds: Dictionary = {}
var scan_ms := 0.0
var _hidden: Array


## hidden: 본 앱이 아직 쓰지 못하는 갈래. 골라도 아무 일이 없는 것을 보여 주지 않는다
func _init(hidden: Array = []) -> void:
	_hidden = hidden
	kinds = Validator.kinds().duplicate()
	for kind: String in hidden:
		kinds.erase(kind)
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(Validator.HOME.path_join("collections.json")))
	collections = read if read is Dictionary else {}
	collections.erase("_")


## 폴더를 다시 훑는다. 불러오지 않고 목록 파일만 읽는다.
func scan(roots: Array = ROOTS, user_root := USER_ROOT) -> void:
	var from := Time.get_ticks_usec()
	entries.clear()
	problems.clear()
	for folder in find_folders(roots):
		_take(Validator.check_folder(folder, true))
	for folder in find_folders([user_root]):
		_take(Validator.check_folder(folder, false))
	scan_ms = (Time.get_ticks_usec() - from) / 1000.0
	changed.emit()


## 모듈이 자기 자료를 항목으로 바꿔 줄 때 쓴다. 같은 id의 폴더가 있으면 폴더가 먼저다.
func add(item: Dictionary, folder: String) -> Dictionary:
	if entries.has(str(item.get("id", ""))):
		return {"ok": true, "errors": []}
	var result := Validator.check(item, folder, true)
	_take(result)
	return result


func find_folders(roots: Array = ROOTS) -> Array[String]:
	var out: Array[String] = []
	for root: String in roots:
		if DirAccess.dir_exists_absolute(root):
			_walk(root, 0, out)
	return out


func _walk(path: String, depth: int, out: Array[String]) -> void:
	if depth > 0 and FileAccess.file_exists(path.path_join("project.godot")):
		return
	if FileAccess.file_exists(path.path_join(Validator.MANIFEST)):
		out.append(path)
		return
	if depth >= DEPTH or FileAccess.file_exists(path.path_join(".gdignore")):
		return
	var subs := DirAccess.get_directories_at(path)
	subs.sort()
	for sub in subs:
		if not sub.begins_with(".") and not sub in SKIP:
			_walk(path.path_join(sub), depth + 1, out)


func _take(result: Dictionary) -> void:
	if not result.ok:
		problems.append(result)
		return
	var item: Dictionary = result.item
	if item.kind in _hidden:
		return
	# 다른 모듈의 진짜 항목이 들어오기 전까지 자리를 지키는 항목은 조용히 물러난다
	if entries.has(item.id) and item.get("x-standin", false):
		return
	if entries.has(item.id) and not entries[item.id].item.get("x-standin", false):
		problems.append({"ok": false, "item": item, "folder": result.folder, "shipped": result.shipped, "warnings": [],
			"errors": [{"at": "id", "message": "같은 id가 이미 있습니다: %s (%s)" % [item.id, entries[item.id].folder], "fix": "id를 다르게 지으세요"}]})
		return
	entries[item.id] = {"id": item.id, "kind": item.kind, "item": item, "folder": result.folder, "shipped": result.shipped, "warnings": result.warnings, "words": _words(item)}


# 찾을 때 볼 글. 앞에 있을수록 먼저 나온다
func _words(item: Dictionary) -> Array[String]:
	var out: Array[String] = [Korean.plain(item.name)]
	for t: String in item.get("tags", []):
		out.append(Korean.plain(t))
	for c: String in item.get("collections", []):
		out.append(Korean.plain(collections.get(c, {}).get("label", c)))
	out.append(Korean.plain(kinds[item.kind].label))
	for c: Dictionary in item.credits:
		out.append(Korean.plain(c.name))
	out.append(Korean.plain(item.summary))
	return out


func has(id: String) -> bool:
	return entries.has(id)


func get_entry(id: String) -> Dictionary:
	return entries.get(id, {})


## want: { kind, text, collection, tag, owned(Callable), fits, new_since("2026-11-22"), sort, only(Array of id) }
func query(want: Dictionary = {}) -> Array[Dictionary]:
	var terms := Array(str(want.get("text", "")).strip_edges().split(" ", false)).map(func(t: String) -> String: return Korean.plain(t)).filter(func(t: String) -> bool: return t != "")
	var whole := Korean.plain(str(want.get("text", "")))
	var found: Array[Dictionary] = []
	var score := {}
	for id in entries:
		var e := entries[id]
		var item: Dictionary = e.item
		if want.get("kind", "") != "" and e.kind != want.kind:
			continue
		if want.get("collection", "") != "" and not want.collection in item.get("collections", []):
			continue
		if want.get("tag", "") != "" and not want.tag in item.get("tags", []):
			continue
		if want.get("fits", "") != "" and not fits(e, want.fits):
			continue
		if want.get("new_since", "") != "" and str(item.get("released", "")) < str(want.new_since):
			continue
		if want.get("owned") is Callable and not want.owned.call(id):
			continue
		if want.get("only") is Array and not id in want.only:
			continue
		if not terms.is_empty():
			var s := _score(e.words, terms, whole)
			if s < 0:
				continue
			score[id] = s
		found.append(e)
	var sort: String = want.get("sort", "")
	if sort == "" and not terms.is_empty():
		found.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return score[a.id] < score[b.id] if score[a.id] != score[b.id] else a.item.name.naturalnocasecmp_to(b.item.name) < 0)
	else:
		found.sort_custom(_order(sort))
	return found


# 낮을수록 먼저. 낱말이 모두 들어 있어야 한다. "산타코트"처럼 붙여 써도 찾는다
func _score(words: Array[String], terms: Array, whole: String) -> int:
	var at := Korean.find(words[0], whole)
	if at >= 0:
		return at
	var total := 0
	for t: String in terms:
		var best := -1
		for i in words.size():
			if Korean.find(words[i], t) >= 0:
				best = i
				break
		if best < 0:
			return -1
		total += 100 + best * 10
	return total


static func _order(sort: String) -> Callable:
	match sort:
		"name":
			return func(a: Dictionary, b: Dictionary) -> bool: return a.item.name.naturalnocasecmp_to(b.item.name) < 0
		"size":
			return func(a: Dictionary, b: Dictionary) -> bool: return bytes_on_disk(a) < bytes_on_disk(b)
	return func(a: Dictionary, b: Dictionary) -> bool:
		var x := str(a.item.get("released", ""))
		var y := str(b.item.get("released", ""))
		return x > y if x != y else a.item.name.naturalnocasecmp_to(b.item.name) < 0


## 이 캐릭터가 입거나 쓸 수 있는가. 적지 않았으면 누구나 쓸 수 있다
static func fits(entry: Dictionary, character: String) -> bool:
	var list: Variant = entry.item.payload.get("fits", ["*"])
	return not list is Array or "*" in list or character in list


## 갈래에서 많이 쓰인 꼬리표부터
func tags(kind := "") -> Array[String]:
	var count := {}
	for id in entries:
		if kind == "" or entries[id].kind == kind:
			for t: String in entries[id].item.get("tags", []):
				count[t] = count.get(t, 0) + 1
	var out: Array[String] = []
	out.assign(count.keys())
	out.sort_custom(func(a: String, b: String) -> bool: return count[a] > count[b] if count[a] != count[b] else a < b)
	return out


## 어울리는 것: 적어 둔 것 먼저, 그다음 같은 모음에서 다른 갈래
func related(id: String, limit := 6) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var me := get_entry(id)
	if me.is_empty():
		return out
	for other: String in me.item.get("goes_with", []):
		if other != id and entries.has(other):
			out.append(entries[other])
	for c: String in me.item.get("collections", []):
		for e in query({"collection": c}):
			if e.id != id and e.kind != me.kind and not e in out:
				out.append(e)
	return out.slice(0, limit)


## 폴더의 크기. 적어 두지 않았으면 재고 기억한다
static func bytes_on_disk(entry: Dictionary) -> int:
	if entry.has("bytes"):
		return entry.bytes
	var total := 0
	var size: Variant = entry.item.get("size")
	if size is Dictionary and size.has("disk_mb"):
		total = int(size.disk_mb * 1048576.0)
	else:
		var files := _files_under(entry.folder)
		var scene: String = entry.item.payload.get("scene", "") # 모델은 assets 폴더에 있을 때가 많다
		if scene != "" and not Validator.resolve(entry.folder, scene) in files:
			files.append(Validator.resolve(entry.folder, scene))
		for f in files:
			var file := FileAccess.open(f, FileAccess.READ)
			total += file.get_length() if file else 0
	entry["bytes"] = total
	return total


static func _files_under(folder: String) -> PackedStringArray:
	var out := PackedStringArray()
	for f in DirAccess.get_files_at(folder):
		if not f.get_extension() in ["import", "uid"]:
			out.append(folder.path_join(f))
	for d in DirAccess.get_directories_at(folder):
		out.append_array(_files_under(folder.path_join(d)))
	return out

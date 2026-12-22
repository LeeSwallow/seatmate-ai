extends RefCounted
## 이벤트 파일을 모아 한 권으로 만든다. 폴더에 JSON을 넣기만 하면 읽힌다.
##   res://modules/events/data/<장소>/*.json   함께 들어 있는 것
##   user://events/*.json                      사용자가 나중에 넣는 것. 앱을 다시 만들지 않아도 된다
## 같은 id가 또 나오면 뒤의 것이 앞의 것을 그 자리에서 바꾼다.

const Checker := preload("checker.gd")

var events: Array = []
var issues: Array[Dictionary] = []


static func home() -> String:
	return (Checker as Script).resource_path.get_base_dir().path_join("../data").simplify_path()


static func folders(place: String) -> Array[String]:
	return [home().path_join(place), home().path_join("common"), "user://events"]


## place에서 쓰는 것만 읽는다
func open(place: String, extra: Array = []) -> void:
	var checker := Checker.new()
	var files := []
	for folder: String in folders(place) + extra:
		for name in files_in(folder):
			files.append(folder.path_join(name))
	var got := []
	for path: String in files:
		var shown := path.trim_prefix(home() + "/")
		for e: Dictionary in checker.read(path, shown):
			e.file = shown
			got.append(e)
	events = _stack(got.filter(func(e: Dictionary) -> bool: return not e.has("place") or place in (e.place if e.place is Array else [e.place])))
	checker.together(events)
	issues = checker.issues


## order가 작은 것부터, 같으면 읽은 순서. 같은 id는 처음 자리에서 갈아 끼운다
static func _stack(list: Array) -> Array:
	var keyed := []
	for i in list.size():
		keyed.append([list[i].get("order", 0), i, list[i]])
	keyed.sort()
	var at := {}
	var out := []
	for k: Array in keyed:
		var e: Dictionary = k[2]
		if at.has(e.id):
			out[at[e.id]] = e
		else:
			at[e.id] = out.size()
			out.append(e)
	return out


static func files_in(folder: String) -> Array:
	var out := []
	if DirAccess.dir_exists_absolute(folder):
		for name in DirAccess.get_files_at(folder):
			if name.ends_with(".json") and not name.begins_with("_"):
				out.append(name)
	out.sort()
	return out


func find(id: String) -> Dictionary:
	for e: Dictionary in events:
		if e.id == id:
			return e
	return {}

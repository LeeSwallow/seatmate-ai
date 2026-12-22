extends RefCounted
## 저장 파일을 안전하게 쓰고 읽는다. 쓰다가 꺼져도 앞의 것이 남고, 깨졌으면 마지막으로 멀쩡했던 것을 되살린다.
## 본 앱의 저장소(ctx.store)가 이 함수들을 쓰면 된다. 깨진 파일은 지우지 않고 이름만 바꿔 둔다.

## 앞의 것은 하나만 남긴다. 장기 기억은 잊을 때 두 번 써서 앞의 것까지 지운다. 더 남기면 잊은 것이 남는다.
const COPY := ".bak"


## 새 파일에 먼저 쓰고, 다시 읽어 확인한 뒤에 바꿔 놓는다.
static func write(folder: String, id: String, data: Dictionary) -> Error:
	DirAccess.make_dir_recursive_absolute(folder)
	var path := folder.path_join(id + ".json")
	var temp := path + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	var ok := file.store_string(JSON.stringify(data))
	file.flush()
	file.close()
	if not ok or inspect(temp) != &"ok":
		DirAccess.remove_absolute(temp)
		return ERR_FILE_CANT_WRITE
	# 지금 파일이 멀쩡할 때만 뒤로 물린다. 깨진 것이 멀쩡한 사본을 덮으면 안 된다
	if inspect(path) == &"ok":
		DirAccess.copy_absolute(path, path + COPY)
	return DirAccess.rename_absolute(temp, path)


## { data, from } — from: main 그대로 / bak 되살림 / none 처음 / lost 모두 깨짐
## 되살렸으면 lost_s에 얼마나 전 것인지 담는다.
static func read(folder: String, id: String) -> Dictionary:
	var path := folder.path_join(id + ".json")
	var state := inspect(path)
	if state == &"ok":
		return { data = _parse(path), from = &"main" }
	var broken_at := FileAccess.get_modified_time(path) if state == &"broken" else 0
	if state == &"broken":
		DirAccess.rename_absolute(path, folder.path_join("%s.broken-%d.json" % [id, int(Time.get_unix_time_from_system())]))
	if inspect(path + COPY) == &"ok":
		var age := maxi(0, broken_at - FileAccess.get_modified_time(path + COPY)) if broken_at else 0
		DirAccess.copy_absolute(path + COPY, path)
		return { data = _parse(path), from = &"bak", lost_s = age }
	return { data = {}, from = &"lost" if state == &"broken" else &"none" }


## 파일을 바꾸지 않고 상태만 본다: ok, missing, broken
static func inspect(path: String) -> StringName:
	if not FileAccess.file_exists(path):
		return &"missing"
	return &"broken" if _parse(path).is_empty() else &"ok"


## 따로 둔 깨진 파일에도 잊은 내용이 들어 있을 수 있다. 사용자가 무언가를 잊게 하면 함께 지운다.
static func drop_broken(folder: String, id := "") -> void:
	for name in DirAccess.get_files_at(folder):
		if name.contains(".broken-") and (id == "" or name.begins_with(id + ".broken-")):
			DirAccess.remove_absolute(folder.path_join(name))


## 폴더 안의 저장 파일을 모두 본다. [{ name, state, copy(되살릴 사본이 있는지) }]
static func sweep(folder: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for name in DirAccess.get_files_at(folder):
		if not name.ends_with(".json") or name.contains(".broken-"):
			continue
		var path := folder.path_join(name)
		out.append({ name = name.get_basename(), state = inspect(path), copy = inspect(path + COPY) == &"ok" })
	return out


# JSON.parse_string은 깨진 글을 엔진 오류로 찍는다. 조용히 읽으려고 JSON을 따로 만든다
static func _parse(path: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	return json.data

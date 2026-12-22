extends RefCounted
## 앱이 제대로 끝났는지 안다. 켤 때 표를 하나 남기고 끌 때 지운다. 표가 남아 있으면 갑자기 꺼진 것이다.
## 엔진이 죽을 때는 스크립트가 돌지 못하므로, 다음에 켤 때 엔진 기록에서 충돌 부분만 읽어 온다.

const EARLY := 90.0 # 켜고 이 시간(초) 안에 꺼지면 켜다가 죽은 것으로 본다
const STALE := 150.0 # 맥박이 이만큼 끊기면 죽은 것으로 본다. 같은 번호를 다른 프로그램이 물려받을 수 있다

var folder: String
var data: Dictionary = {}
var _path := ""


## 이전 실행을 살피고 표를 남긴다. { crashed, early, streak, ran_s, version, children }
func begin(where: String, version: String, now: float) -> Dictionary:
	folder = where
	DirAccess.make_dir_recursive_absolute(folder)
	var out := { crashed = false, early = false, streak = 0, ran_s = 0, version = "", children = [] }
	for name in DirAccess.get_files_at(folder):
		if not (name.begins_with("session-") and name.ends_with(".json")):
			continue
		var path := folder.path_join(name)
		var old: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		if not old is Dictionary:
			DirAccess.remove_absolute(path)
			continue
		var pid := int(old.get("pid", 0))
		var beat := float(old.get("beat", 0))
		if pid != OS.get_process_id() and now - beat < STALE and OS.is_process_running(pid):
			continue # 지금 함께 켜져 있는 다른 창이다
		DirAccess.remove_absolute(path)
		out.crashed = true
		out.ran_s = maxi(int(out.ran_s), int(beat - float(old.get("start", beat))))
		out.version = str(old.get("version", ""))
		out.early = beat - float(old.get("start", beat)) < EARLY
		out.streak = maxi(int(out.streak), int(old.get("streak", 0)) + (1 if out.early else 0))
		if not out.early:
			out.streak = 0
		out.children.append_array(old.get("children", []) if old.get("children") is Array else [])
	data = { pid = OS.get_process_id(), start = now, beat = now, version = version, streak = out.streak, children = [] }
	_path = folder.path_join("session-%d-%d.json" % [data.pid, int(now)])
	_save()
	return out


func beat(now: float, children: Array = []) -> void:
	data.beat = now
	data.children = children
	if now - float(data.start) > EARLY:
		data.streak = 0 # 여기까지 왔으면 켜는 데는 문제가 없다
	_save()


func finish() -> void:
	if _path != "":
		DirAccess.remove_absolute(_path)
	_path = ""


func _save() -> void:
	if _path == "":
		return
	var file := FileAccess.open(_path, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(data))


## 엔진이 남긴 지난 기록에서 충돌만 꺼낸다. 대화가 섞여 있을 수 있는 나머지는 읽고 버린다.
## clean이면 지난 엔진 기록을 지운다. 지금 쓰는 파일은 건드리지 않는다. [{ code(신호 번호), frames }]
static func harvest(log_path: String, clean: bool) -> Array:
	var out: Array = []
	var dir := log_path.get_base_dir()
	var stem := log_path.get_file().get_basename()
	for name in DirAccess.get_files_at(dir):
		if name == log_path.get_file() or not name.begins_with(stem) or name.get_extension() != "log":
			continue
		var path := dir.path_join(name)
		var found := read_crash(FileAccess.get_file_as_string(path))
		if not found.is_empty():
			out.append(found)
		if clean:
			DirAccess.remove_absolute(path)
	return out


static func read_crash(text: String) -> Dictionary:
	var at := text.rfind("Program crashed with signal ")
	if at < 0:
		return {}
	var tail := text.substr(at)
	var frames: Array[Dictionary] = []
	var script := tail.find("GDScript backtrace")
	if script >= 0:
		for m in RegEx.create_from_string("\\[\\d+\\] ([A-Za-z0-9_@<> ]+) \\((res://[A-Za-z0-9_\\-./]+):(\\d+)\\)").search_all(tail.substr(script)):
			frames.append({ function = m.get_string(1), file = m.get_string(2), line = m.get_string(3).to_int() })
	return {
		code = tail.trim_prefix("Program crashed with signal ").get_slice("\n", 0).to_int(),
		frames = frames,
	}

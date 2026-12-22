extends RefCounted
## 시험과 시연에 쓰는 가짜 ctx. 저장은 실제 파일에 하며, 본 앱과 웹 버전처럼 직전 저장본(.bak)을 하나 남긴다.


class Bus:
	var sent: Array = []
	var heard: Dictionary = {}

	func publish(name: StringName, data: Dictionary) -> void:
		sent.append([name, data])
		for c: Callable in heard.get(name, []).duplicate():
			if c.is_valid():
				c.call(data)

	func subscribe(name: StringName, callable: Callable) -> void:
		heard.get_or_add(name, []).append(callable)

	func unsubscribe(name: StringName, callable: Callable) -> void:
		if heard.has(name):
			heard[name].erase(callable)

	func names() -> Array:
		return sent.map(func(x: Array) -> StringName: return x[0])

	func last(name: StringName) -> Dictionary:
		for i in range(sent.size() - 1, -1, -1):
			if sent[i][0] == name:
				return sent[i][1]
		return {}


## 메모리에만 두는 빠른 저장
class Store:
	var files: Dictionary = {}
	var writes := 0

	func read(id: String) -> Dictionary:
		return files.get(id, {}).duplicate(true)

	func write(id: String, data: Dictionary) -> void:
		writes += 1
		files[id] = JSON.parse_string(JSON.stringify(data)) # 파일에 다녀온 것처럼 만든다


## 파일에 쓰는 저장. 임시 파일에 쓴 뒤 이름을 바꾸고, 직전 것은 .bak으로 남긴다
class FileStore:
	var dir := ""
	var crash_after := -1 # 이만큼 쓴 뒤로는 쓰지 못한다. 도중에 꺼진 것을 흉내 낸다
	var writes := 0

	func _init(where: String) -> void:
		dir = where
		DirAccess.make_dir_recursive_absolute(dir)

	func path(id: String) -> String:
		return dir.path_join(id + ".json")

	func read(id: String) -> Dictionary:
		if not FileAccess.file_exists(path(id)):
			return {}
		var json := JSON.new()
		if json.parse(FileAccess.get_file_as_string(path(id))) != OK or not (json.data is Dictionary):
			return {}
		return json.data

	func write(id: String, data: Dictionary) -> void:
		if crash_after >= 0 and writes >= crash_after:
			return
		writes += 1
		var temp := path(id) + ".tmp"
		var file := FileAccess.open(temp, FileAccess.WRITE)
		file.store_string(JSON.stringify(data))
		file.close()
		if FileAccess.file_exists(path(id)):
			DirAccess.copy_absolute(path(id), path(id) + ".bak")
		DirAccess.rename_absolute(temp, path(id))

	## 폴더 안의 모든 파일에 이 글이 남아 있는가
	func contains(text: String) -> Array:
		var out: Array = []
		for name in DirAccess.get_files_at(dir):
			var body := FileAccess.get_file_as_string(dir.path_join(name))
			if body.contains(text):
				out.append(name)
		return out

	func clear() -> void:
		for name in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(name))


class Clock:
	var fixed := 0.0 # 0이면 진짜 시각

	func now_unix() -> float:
		return fixed if fixed > 0.0 else Time.get_unix_time_from_system()

	## 이 컴퓨터의 시각으로 맞춘다. "2026-12-22 10:00"
	func put(text: String) -> void:
		fixed = Time.get_unix_time_from_datetime_string(text.replace(" ", "T") + ":00") - Time.get_time_zone_from_system().bias * 60


static func make(at := "", store: Object = null) -> Dictionary:
	var clock := Clock.new()
	if at != "":
		clock.put(at)
	return {bus = Bus.new(), store = store if store else Store.new(), clock = clock, settings = {}}

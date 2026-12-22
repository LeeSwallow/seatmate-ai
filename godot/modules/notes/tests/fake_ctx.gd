extends RefCounted
## 본 앱이 건네는 ctx의 가짜. 시험과 시연에서 쓴다.


class Bus extends RefCounted:
	var heard: Array[Dictionary] = []
	var _ears := {}

	func publish(name: StringName, data: Dictionary) -> void:
		heard.append({"name": name, "data": data})
		for c: Callable in _ears.get(name, []).duplicate():
			c.call(data)

	func subscribe(name: StringName, callable: Callable) -> void:
		if not _ears.has(name):
			_ears[name] = []
		_ears[name].append(callable)

	func unsubscribe(name: StringName, callable: Callable) -> void:
		_ears.get(name, []).erase(callable)

	func said(name: StringName) -> Array:
		return heard.filter(func(h: Dictionary) -> bool: return h.name == name).map(func(h: Dictionary) -> Dictionary: return h.data)


## 파일 하나에 하나씩 JSON으로 적는다. 본 앱의 저장이 더 허술할 때도 견디는지 보려고 안전장치를 두지 않았다.
class Store extends RefCounted:
	var dir: String
	var writes := 0
	var bytes := 0

	func _init(path := "res://.out/store-demo") -> void:
		dir = path
		DirAccess.make_dir_recursive_absolute(dir)

	func path_of(id: String) -> String:
		return dir.path_join(id + ".json")

	func read(id: String) -> Variant:
		if not FileAccess.file_exists(path_of(id)):
			return null
		var j := JSON.new()
		return j.data if j.parse(FileAccess.get_file_as_string(path_of(id))) == OK else null

	func write(id: String, data: Dictionary) -> void:
		var text := JSON.stringify(data)
		writes += 1
		bytes += text.length()
		var f := FileAccess.open(path_of(id), FileAccess.WRITE)
		f.store_string(text)
		f.close()

	func wipe() -> void:
		for f in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(f))


class Clock extends RefCounted:
	var fixed := 0.0

	func now() -> float:
		return fixed if fixed > 0.0 else Time.get_unix_time_from_system()


static func make(path := "res://.out/store-demo") -> Dictionary:
	return {"bus": Bus.new(), "store": Store.new(path), "clock": Clock.new(), "settings": {}}

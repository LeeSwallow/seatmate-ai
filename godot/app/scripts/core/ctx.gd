extends RefCounted
## 모듈에 건네는 네 가지: 통로, 저장, 시각, 설정. (docs/MODULE-CONTRACT.md의 '모듈의 모양')
## 여기에는 모듈마다 다른 것을 넣지 않는다.


class Bus:
	var _heard := {}

	func publish(name: StringName, data: Dictionary) -> void:
		for c: Callable in _heard.get(name, []).duplicate(): # 듣다가 그만 듣는 모듈이 있어도 나머지가 빠지지 않는다
			if c.is_valid():
				c.call(data)

	func subscribe(name: StringName, callable: Callable) -> void:
		_heard.get_or_add(name, []).append(callable)

	func unsubscribe(name: StringName, callable: Callable) -> void:
		if _heard.has(name):
			_heard[name].erase(callable)


class Store:
	var folder: String

	func _init(at := "user://saves") -> void:
		folder = at
		DirAccess.make_dir_recursive_absolute(at)

	func read(id: String) -> Dictionary:
		var json := JSON.new()
		var path := folder.path_join(id + ".json")
		if not FileAccess.file_exists(path) or json.parse(FileAccess.get_file_as_string(path)) != OK:
			return {}
		return json.data if json.data is Dictionary else {}

	## 다 쓴 뒤에 이름을 바꾼다. 쓰다가 꺼져도 예전 파일이 남는다
	func write(id: String, data: Dictionary) -> void:
		var path := folder.path_join(id + ".json")
		var file := FileAccess.open(path + ".new", FileAccess.WRITE)
		if file == null:
			push_error("저장하지 못했다: %s (%s)" % [id, error_string(FileAccess.get_open_error())])
			return
		var fine := file.store_string(JSON.stringify(data, "\t"))
		file.close()
		if fine:
			DirAccess.rename_absolute(path + ".new", path)


class Clock:
	func now_unix() -> float:
		return Time.get_unix_time_from_system()


static func make(folder := "user://saves") -> Dictionary:
	return { bus = Bus.new(), store = Store.new(folder), clock = Clock.new(), settings = {} }


## 모듈을 차례로 붙인다. 하나가 읽히지 않아도 나머지는 돈다. 돌려주는 것은 { 이름: 노드 }
static func attach(names: Array[String], ctx: Dictionary, parent: Node) -> Dictionary:
	var made := {}
	for name in names:
		var home := "res://modules/%s" % name
		var about: Variant = JSON.parse_string(FileAccess.get_file_as_string(home + "/module.json"))
		var script: Variant = load(home.path_join(about.entry)) if about is Dictionary and about.has("entry") else null
		if not script is GDScript or not script.can_instantiate():
			push_error("모듈을 붙이지 못했다: " + name)
			continue
		var node: Node = script.new()
		node.name = name.to_pascal_case()
		parent.add_child(node)
		node.setup(ctx)
		made[name] = node
	return made

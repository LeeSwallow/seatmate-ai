extends RefCounted
## 모듈 하나를 조심해서 연다. 하나가 망가져도 앱은 나머지로 계속 돈다.
## GDScript에는 예외가 없어서, 여는 동안 엔진 기록에 스크립트 오류가 생겼는지로 실패를 안다.

const EngineLogger := preload("engine_logger.gd")


## { node, stage, errors } — 실패하면 node가 null이고 stage에 어디서 막혔는지 들어 있다.
static func open(folder: String, ctx: Dictionary, logger: EngineLogger, parent: Node) -> Dictionary:
	var info := read_info(folder)
	if info.has("stage"):
		return { node = null, stage = info.stage, errors = [] }
	var id := StringName(str(info.id))
	var entry := folder.path_join(str(info.entry))
	logger.during = id
	var waiting := logger.take() # 앞에서 난 오류와 섞이지 않게 먼저 비운다
	var node: Node = null
	var stage := &""
	var script := load(entry) as Script if ResourceLoader.exists(entry) else null
	if script == null or not script.can_instantiate():
		stage = &"script"
	else:
		var made: Object = script.new()
		if not (made is Node and made.has_method("setup") and made.has_method("teardown")):
			stage = &"shape"
			if made is Node:
				made.free()
		else:
			node = made
			node.name = str(info.id)
			parent.add_child(node)
			node.setup(ctx)
	var errors := logger.take().filter(func(e: Dictionary) -> bool: return e.during == id)
	logger.during = &""
	if stage == &"" and errors.any(func(e: Dictionary) -> bool: return e.type == Logger.ERROR_TYPE_SCRIPT):
		stage = &"setup"
		node.teardown()
		node.queue_free()
		logger.take() # 덜 열린 채 정리하다 난 오류는 같은 문제다
		node = null
	return { node = node, stage = stage, errors = errors, before = waiting }


## module.json을 읽는다. 빠진 것이 있으면 { stage: "info" }
static func read_info(folder: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(folder.path_join("module.json"))) != OK or not json.data is Dictionary:
		return { stage = &"info" }
	var info: Dictionary = json.data
	for key in ["id", "version", "entry"]:
		if not info.get(key) is String or info[key] == "":
			return { stage = &"info" }
	return info


## modules/ 안의 모듈 폴더. module.json이 있는 것만 센다.
static func list(root: String) -> PackedStringArray:
	var out := PackedStringArray()
	for name in DirAccess.get_directories_at(root):
		if FileAccess.file_exists(root.path_join(name).path_join("module.json")):
			out.append(root.path_join(name))
	return out

extends Node
## 카드의 그림. 화면에 보이는 것만 부르고, 정한 크기를 넘으면 오래 안 본 것부터 놓는다.

const Memory := preload("memory.gd")
const HOME := "res://modules/market/thumbs"

var limit := 48 * 1048576
var held := 0
var _loader: Node
var _made: Dictionary[String, Texture2D] = {} # 뒤에 있을수록 최근에 본 것
var _waiting: Dictionary = {} # 경로: Ticket


func _init(loader: Node = null, limit_mb := 48.0) -> void:
	_loader = loader
	limit = int(limit_mb * 1048576.0)


## 항목의 그림이 있는 곳. 없으면 마켓이 찍어 둔 그림, 그것도 없으면 빈 글
static func path_of(entry: Dictionary) -> String:
	var name: String = entry.item.get("thumbnail", "")
	if name != "":
		return name if name.begins_with("res://") else entry.folder.path_join(name)
	var ours := HOME.path_join("%s.webp" % entry.id)
	return ours if ResourceLoader.exists(ours) or FileAccess.file_exists(ours) else ""


## 그림이 준비되면 put(그림)을 부른다. 이미 있으면 바로 부른다
func want(entry: Dictionary, put: Callable) -> void:
	var path := path_of(entry)
	if path == "":
		return
	if _made.has(path):
		var t := _made[path]
		_made.erase(path)
		_made[path] = t
		put.call(t)
		return
	if not _waiting.has(path):
		var ticket: RefCounted = _loader.load_all([path])
		_waiting[path] = ticket
		ticket.done.connect(func(found: Dictionary) -> void:
			_waiting.erase(path)
			_keep(path, found[path]))
		ticket.failed.connect(func(_m: String) -> void: _waiting.erase(path))
	_waiting[path].done.connect(func(found: Dictionary) -> void:
		if put.is_valid():
			put.call(found.get(path)))


func _keep(path: String, t: Texture2D) -> void:
	_made[path] = t
	held += Memory.of_texture(t)
	while held > limit and _made.size() > 1:
		var oldest: String = _made.keys()[0]
		held -= Memory.of_texture(_made[oldest])
		_made.erase(oldest)


func clear() -> void:
	for t: RefCounted in _waiting.values():
		t.cancel()
	_waiting.clear()
	_made.clear()
	held = 0

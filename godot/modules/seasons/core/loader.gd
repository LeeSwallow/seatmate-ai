extends RefCounted
## 뒤에서 불러오기. 부른 것은 꼭 받아야 메모리에 남지 않으므로, 그만둘 때도 끝까지 받아서 놓는다.

var missing: Array[String] = []
var _waiting: Dictionary = {}
var _got: Dictionary = {}


func ask(path: String) -> void:
	if path == "" or _waiting.has(path) or _got.has(path):
		return
	if not ResourceLoader.exists(path):
		if not path in missing:
			missing.append(path)
		return
	if ResourceLoader.load_threaded_request(path) == OK:
		_waiting[path] = true
	else:
		missing.append(path)


## 다 왔으면 참
func ready() -> bool:
	for path: String in _waiting.keys():
		match ResourceLoader.load_threaded_get_status(path):
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				continue
			ResourceLoader.THREAD_LOAD_LOADED:
				_got[path] = ResourceLoader.load_threaded_get(path)
			_:
				missing.append(path)
		_waiting.erase(path)
	return _waiting.is_empty()


func take(path: String) -> Resource:
	return _got.get(path)


func clear() -> void:
	for path: String in _waiting:
		ResourceLoader.load_threaded_get(path)
	_waiting.clear()
	_got.clear()
	missing.clear()

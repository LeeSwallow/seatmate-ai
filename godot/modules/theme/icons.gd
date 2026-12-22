extends RefCounted
## icons.json의 선 그림을 필요한 것만 만들어 쓴다. 벡터라서 크게 보아도 흐려지지 않는다.

static var _paths: Dictionary = {}
static var _made: Dictionary = {}


static func get_icon(name: StringName, size := 22) -> Texture2D:
	var key := "%s %d" % [name, size]
	if _made.has(key):
		return _made[key]
	if _paths.is_empty():
		var file := _folder().path_join("icons.json")
		var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
		_paths = read if read is Dictionary else {"missing": ""}
	if not _paths.has(name):
		push_warning("그림이 없습니다: %s" % name)
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='24' height='24' viewBox='0 0 24 24' fill='none' stroke='#fff' stroke-width='1.8' stroke-linecap='round' stroke-linejoin='round'>%s</svg>" % _paths.get(name, "<circle cx='12' cy='12' r='8'/>")
	var made := DPITexture.create_from_string(svg, size / 24.0)
	_made[key] = made
	return made


static func names() -> Array:
	get_icon(&"plus")
	return _paths.keys().filter(func(k: String) -> bool: return k != "_")


static func release() -> void:
	_made.clear()


static func _folder() -> String:
	return (preload("tokens.gd") as Script).resource_path.get_base_dir()

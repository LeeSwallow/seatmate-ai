extends RefCounted
## 게임 하나를 뒤에서 불러온다. 코드 한 장, art/의 그림, sounds/의 소리, lines.json.
## 닫을 때 이 객체를 놓으면 모두 메모리에서 나간다. 그래서 게임 코드에서는 그림을 preload하지 않는다.

const PICTURES := ["png", "webp", "jpg"]
const SOUNDS := ["wav", "ogg"]
const SHARED := "../assets/sounds"

var manifest: Dictionary
var script_file: GDScript
var art: Dictionary = {}
var sounds: Dictionary = {}
var lines: Dictionary = {}
var error := ""
var _wait: Dictionary = {} # 경로: [담을 곳, 이름]
var _all := 1


func start(m: Dictionary) -> void:
	manifest = m
	var folder: String = m.folder
	var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("lines.json"))) if FileAccess.file_exists(folder.path_join("lines.json")) else {}
	lines = got if got is Dictionary else {}
	_ask(folder.path_join(m.entry), "script", "")
	var shared := (get_script() as Script).resource_path.get_base_dir().path_join(SHARED).simplify_path()
	for x: Array in [[folder.path_join("art"), PICTURES, "art"], [shared, SOUNDS, "sounds"], [folder.path_join("sounds"), SOUNDS, "sounds"]]:
		for name in _files(x[0], x[1]):
			_ask(x[0].path_join(name), x[2], name.get_basename())
	_all = maxi(1, _wait.size())


static func _files(folder: String, kinds: Array) -> Array:
	var names := Array(ResourceLoader.list_directory(folder)) if folder.begins_with("res://") else Array(DirAccess.get_files_at(folder)) if DirAccess.dir_exists_absolute(folder) else []
	return names.filter(func(n: String) -> bool: return n.get_extension().to_lower() in kinds)


func _ask(path: String, kind: String, name: String) -> void:
	if path.begins_with("res://") or kind == "script":
		if ResourceLoader.load_threaded_request(path) != OK:
			error = "'%s'를 불러오지 못했습니다." % path.get_file()
			return
		_wait[path] = [kind, name]
		return
	# 사용자가 넣은 그림과 소리는 변환되지 않은 원본이라 바로 읽는다
	match path.get_extension().to_lower():
		"wav": sounds[name] = AudioStreamWAV.load_from_file(path)
		"ogg": sounds[name] = AudioStreamOggVorbis.load_from_file(path)
		_:
			var image := Image.load_from_file(path)
			if image:
				art[name] = ImageTexture.create_from_image(image)


## 다 불렀으면 참. 한 프레임에 한 번 부른다
func ready() -> bool:
	for path: String in _wait.keys():
		var state := ResourceLoader.load_threaded_get_status(path)
		if state == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		var to: Array = _wait[path]
		_wait.erase(path)
		var res := ResourceLoader.load_threaded_get(path) if state == ResourceLoader.THREAD_LOAD_LOADED else null
		if to[0] == "script":
			script_file = res as GDScript
			if script_file == null or not script_file.can_instantiate():
				error = "게임 코드 '%s'를 읽지 못했습니다." % path.get_file()
		elif res: # 그림이나 소리 하나가 없어도 게임은 돌아간다
			(art if to[0] == "art" else sounds)[to[1]] = res
	return _wait.is_empty()


func progress() -> float:
	return 1.0 - _wait.size() / float(_all)


## 게임을 만든다. 실패하면 null이고 error에 까닭이 있다
func make() -> Control:
	if error != "":
		return null
	var game: Variant = script_file.new()
	if not game is Control or not game.has_method("start_run"):
		error = "게임 코드의 첫 줄은 extends \"res://modules/minigames/core/minigame.gd\"여야 합니다."
		if game is Node:
			game.free()
		return null
	game.manifest = manifest
	game.art = art
	game.lines = lines
	return game


## 불러오던 것을 거둔다. 요청해 둔 것은 받아 와야 엔진이 놓아준다
func drop() -> void:
	for path: String in _wait:
		ResourceLoader.load_threaded_get(path)
	_wait.clear()
	art = {}
	sounds = {}
	script_file = null

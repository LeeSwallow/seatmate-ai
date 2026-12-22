extends "preview.gd"
## 미니게임의 짧은 시연. 게임이 혼자 노는 모습을 보여 주고, 누르면 직접 해 볼 수 있다.
## 게임 무대만 빌려 쓰므로 점수와 기록은 남지 않는다.

const LOADER := "res://modules/minigames/core/loader.gd"
const STAGE := "res://modules/minigames/ui/stage.gd"
const PICTURES := ["png", "webp", "jpg"]
const SOUNDS := ["wav", "ogg"]
const REST := 2.5 # 끝난 뒤 다시 시작할 때까지

var _parts: RefCounted # 미니게임 모듈의 loader. 부른 것을 담아 게임을 만든다
var _stage: Control
var _how := "demo" # demo, play, stop
var _runs := 0
var _wait := 0.0


func _paths() -> Array:
	if not ResourceLoader.exists(LOADER) or not ResourceLoader.exists(STAGE):
		return []
	var out := [entry.folder.path_join(_manifest().get("entry", "game.gd"))]
	for x: Array in _shelves():
		out.append_array(x.slice(1).map(func(f: String) -> String: return x[0].path_join(f)))
	return out


# 그림과 소리가 든 폴더와 그 안의 파일
func _shelves() -> Array:
	var out := []
	for x: Array in [[entry.folder.path_join("art"), PICTURES], ["res://modules/minigames/assets/sounds", SOUNDS], [entry.folder.path_join("sounds"), SOUNDS]]:
		if DirAccess.dir_exists_absolute(x[0]):
			out.append([x[0]] + Array(ResourceLoader.list_directory(x[0])).filter(func(f: String) -> bool: return f.get_extension().to_lower() in x[1]))
	return out


func _manifest() -> Dictionary:
	var m: Variant = JSON.parse_string(FileAccess.get_file_as_string(entry.folder.path_join("manifest.json")))
	return m if m is Dictionary else {}


func _build(found: Dictionary) -> String:
	if found.is_empty():
		return "미니게임 모듈이 없어 그림으로 보여 줍니다"
	var m := _manifest()
	m.folder = entry.folder
	m.entry = m.get("entry", "game.gd")
	_parts = load(LOADER).new()
	_parts.manifest = m
	var lines: Variant = JSON.parse_string(FileAccess.get_file_as_string(entry.folder.path_join("lines.json"))) if FileAccess.file_exists(entry.folder.path_join("lines.json")) else {}
	_parts.lines = lines if lines is Dictionary else {}
	for path: String in found:
		if found[path] is GDScript:
			_parts.script_file = found[path]
		elif found[path] is AudioStream:
			_parts.sounds[path.get_file().get_basename()] = found[path]
		else:
			_parts.art[path.get_file().get_basename()] = found[path]
	if _parts.script_file == null or not _parts.script_file.can_instantiate():
		return "게임을 읽지 못했습니다"
	_stage = load(STAGE).new()
	_stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage.offset_left = 16
	_stage.offset_top = 16
	_stage.offset_right = -16
	_stage.offset_bottom = -16
	_stage.touched.connect(func() -> void: put("how", "play"))
	add_child(_stage)
	_start()
	return "" if _stage.game else _parts.error


func _start() -> void:
	var game: Control = _parts.make()
	if game == null:
		return
	_stage.put(game, _parts.sounds)
	_stage.sound_on = _how == "play" # 시연은 소리를 내지 않는다
	game.finished.connect(func(_r: Dictionary) -> void: _wait = REST)
	var today := Time.get_datetime_dict_from_system()
	game.start_run(7 + _runs, 1, "%04d-%02d-%02d" % [today.year, today.month, today.day], 14)
	game.autoplay = _how != "play"
	_stage.running = _how != "stop"
	_wait = 0.0
	_runs += 1
	if _how == "play":
		_stage.grab_focus()


func _process(dt: float) -> void:
	if _wait > 0.0:
		_wait -= dt
		if _wait <= 0.0:
			_start()


func controls() -> Array[Dictionary]:
	if not ready_now:
		return []
	return [
		{"id": "how", "label": "보기", "type": "choice", "items": [{"id": "demo", "label": "시연"}, {"id": "play", "label": "해 보기"}, {"id": "stop", "label": "멈춤"}], "value": _how},
		{"id": "again", "label": "처음부터", "type": "action"},
	]


func put(id: String, value: Variant) -> void:
	if id == "how":
		var was := _how
		_how = value
		if _how == "stop":
			_stage.running = false
		elif was == "stop" and _how == "demo" and _stage.game.autoplay:
			_stage.running = true
		else:
			_start()
	else:
		_start()
	controls_changed.emit()


func bytes() -> int:
	var seen := {}
	var total := Memory.of_node(self, seen)
	if _parts:
		for t: Variant in _parts.art.values() + _parts.sounds.values():
			total += Memory.of_resource(t, seen)
	return total


func _release() -> void:
	if _stage:
		_stage.clear()
	_parts = null

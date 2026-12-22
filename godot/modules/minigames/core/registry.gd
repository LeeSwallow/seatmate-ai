extends RefCounted
## 미니게임 목록. 폴더마다 있는 manifest.json만 읽고, 그림과 코드는 열 때 불러온다.
##   res://modules/minigames/games/<이름>/     함께 들어 있는 것
##   user://minigames/<이름>/                  사용자가 나중에 넣는 것
## _로 시작하는 폴더는 건너뛴다.

const KEYS: Array[String] = ["_", "id", "version", "name", "about", "entry", "minutes", "controls", "how", "keys", "levels", "daily", "icon", "tint", "license"]
const CONTROLS := {"mouse": "마우스", "keyboard": "키보드", "pen": "펜"}
const USER := "user://minigames"

var games: Dictionary = {} # id → manifest. folder와 icon_path를 더해 둔다
var issues: Array[Dictionary] = []


func scan(folders: Array = []) -> void:
	games = {}
	issues = []
	for root: String in folders if folders else [_home(), USER]:
		if not DirAccess.dir_exists_absolute(root):
			continue
		var names := Array(DirAccess.get_directories_at(root))
		names.sort()
		for name: String in names:
			if not name.begins_with("_") and not name.begins_with("."):
				_read(root.path_join(name))


func _home() -> String:
	return (get_script() as Script).resource_path.get_base_dir().path_join("../games").simplify_path()


func ids(only_daily := false) -> Array:
	return games.keys().filter(func(id: String) -> bool: return not only_daily or games[id].get("daily", true))


func _read(folder: String) -> void:
	var path := folder.path_join("manifest.json")
	if not FileAccess.file_exists(path):
		return _bad(folder, "", "manifest.json이 없습니다. games/_template 폴더의 것을 복사해 오면 됩니다.")
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return _bad(folder, "manifest.json %d번째 줄 근처" % (json.get_error_line() + 1), "JSON을 읽지 못했습니다. 쉼표, 따옴표, 괄호를 보세요. (%s)" % json.get_error_message())
	var m: Dictionary = json.data
	if check(m, folder):
		m.folder = folder
		games[m.id] = m


## 목록 파일 하나를 검사한다. 쓸 수 있으면 참
func check(m: Dictionary, folder: String) -> bool:
	var before := _errors()
	var name := folder.get_file()
	if not m.get("id") is String or m.id != name:
		_bad(folder, "id", "'id'는 폴더 이름과 같아야 합니다. 폴더는 '%s', 적힌 것은 '%s'입니다." % [name, m.get("id", "")])
	elif not RegEx.create_from_string("^[a-z][a-z0-9-]*$").search(name):
		_bad(folder, "id", "'%s'에는 영어 소문자, 숫자, -만 쓸 수 있습니다. 기록을 저장하는 이름이라 나중에 바꾸지 않는 편이 좋습니다." % name)
	elif games.has(name):
		_bad(folder, "id", "'%s'라는 게임이 이미 있습니다(%s). 폴더와 id를 다른 이름으로 바꿔 주세요." % [name, games[name].folder])
	for k: String in m:
		if k not in KEYS:
			_say("warn", folder, k, "'%s'는 모르는 이름이라 쓰지 않습니다. 쓸 수 있는 것: %s" % [k, ", ".join(KEYS.slice(1))])
	for k in ["name", "about"]:
		if not m.get(k) is String or m[k].strip_edges() == "":
			_bad(folder, k, "'%s'이 비어 있습니다. %s" % [k, "목록에 보일 이름입니다." if k == "name" else "무엇을 하는 게임인지 한 줄로 적어 주세요."])
	m.entry = m.get("entry", "game.gd")
	if not m.entry is String or not (ResourceLoader.exists(folder.path_join(m.entry)) or FileAccess.file_exists(folder.path_join(m.entry))):
		_bad(folder, "entry", "'%s' 파일이 폴더에 없습니다." % m.entry)
	var minutes: Variant = m.get("minutes")
	if not (minutes is float or minutes is int) or minutes < 1 or minutes > 3:
		_bad(folder, "minutes", "걸리는 시간은 1에서 3 사이의 수로 적어 주세요. 쉬는 시간을 넘기지 않게 하기 위해서입니다.")
	if not m.get("controls") is Array or m.controls.is_empty() or not m.controls.all(func(c: Variant) -> bool: return c is String and CONTROLS.has(c)):
		_bad(folder, "controls", "조작은 mouse, keyboard, pen 가운데 되는 것을 모두 적어 주세요. 예: [\"mouse\", \"keyboard\", \"pen\"]")
	elif "keyboard" not in m.controls:
		_say("warn", folder, "controls", "키보드로는 할 수 없는 게임입니다. 마우스를 쓰기 어려운 사람도 할 수 있으면 좋습니다.")
	if not m.get("how") is Array or m.how.is_empty() or m.how.size() > 3 or not m.how.all(func(t: Variant) -> bool: return t is String):
		_bad(folder, "how", "하는 방법을 한 줄에서 세 줄까지 적어 주세요. 시작하기 전에 보여 줍니다.")
	if m.has("levels") and (not m.levels is Array or m.levels.size() != 3):
		_bad(folder, "levels", "난이도 이름은 세 개여야 합니다. 예: [\"쉬움\", \"보통\", \"어려움\"]")
	m.levels = m.get("levels", ["쉬움", "보통", "어려움"])
	m.icon = m.get("icon", "icon.png")
	return _errors() == before


func _errors() -> int:
	return issues.filter(func(i: Dictionary) -> bool: return i.level == "error").size()


func _bad(folder: String, where: String, text: String) -> void:
	_say("error", folder, where, text)


func _say(level: String, folder: String, where: String, text: String) -> void:
	issues.append({level = level, file = "minigames/%s" % folder.get_file(), id = "", where = where, text = text})

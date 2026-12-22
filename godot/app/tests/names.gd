extends SceneTree
## 이름 규칙을 확인한다: godot --headless --path godot -s res://app/tests/names.gd
##   1. 우리 스크립트에는 전역 이름(class_name)이 없다. 있어도 되는 것은 ALLOW에 적은 SeatMate 이름뿐이다
##   2. const, class, enum의 이름이 Godot의 기본 클래스나 전역 이름과 같지 않다
##   3. 모든 스크립트가 읽힌다. 이름이 겹치면 여기서 읽히지 않는다
## 앱, 모듈, 에셋이 한 프로젝트에 들어와도 그대로 돈다. 규칙은 docs/MODULE-CONTRACT.md의 '이름'에 있다.
## 틀린 것이 하나라도 있으면 1로 끝난다.

## 전역 이름을 꼭 써야 할 때만 여기에 더한다. SeatMate로 시작해야 한다.
const ALLOW: PackedStringArray = []
## 규칙보다 먼저 있던 것. 틀린 것으로 세지 않고 알리기만 한다. 고치면 여기서 지운다.
const PENDING := {
	"res://assets/desk/desk_set.gd": "DeskSet",
	"res://assets/desk/tablet_rig.gd": "TabletRig",
}
## 남이 만든 애드온은 고치지 않으므로 이름 규칙에서 뺀다. 읽히는지는 본다.
const VENDOR := "res://addons/"

var _global_name := RegEx.create_from_string("(?m)^[ \\t]*(?:@[\\w.]+(?:\\([^)\\n]*\\))?[ \\t]+)*class_name[ \\t]+([A-Za-z_]\\w*)")
var _local_name := RegEx.create_from_string("(?m)^[ \\t]*(const|class|enum)[ \\t]+([A-Za-z_]\\w*)")
var _globals := {} # 전역 이름 → 스크립트
var _fails: PackedStringArray = []
var _notes: PackedStringArray = []
var _seen := 0


func _init() -> void:
	for row: Dictionary in ProjectSettings.get_global_class_list():
		_globals[String(row.class)] = String(row.path)
	var files: PackedStringArray = []
	_walk("res://", files)
	for path in files:
		_check_names(path)
	for path in files:
		_check_load(path)
	for path: String in PENDING:
		if not _globals.has(PENDING[path]) and FileAccess.file_exists(path):
			_notes.append("%s: 이제 전역 이름이 아니다. PENDING에서 지운다(%s)" % [path, PENDING[path]])
	for line in _notes:
		print("[names] 알림 ", line)
	for line in _fails:
		print("[names] 실패 ", line)
	print("[names] 스크립트 %d개, 전역 이름 %d개(애드온 포함), 실패 %d개" % [_seen, _globals.size(), _fails.size()])
	quit(1 if _fails.size() > 0 else 0)


## 프로젝트가 읽는 폴더만 돈다. 숨은 폴더, .gdignore가 있는 곳, 따로 project.godot이 있는 곳(다른 프로젝트)은 뺀다.
func _walk(dir: String, into: PackedStringArray) -> void:
	for f in DirAccess.get_files_at(dir):
		if f.get_extension() == "gd":
			into.append(dir.path_join(f))
	for d in DirAccess.get_directories_at(dir):
		var sub := dir.path_join(d)
		if d.begins_with(".") or FileAccess.file_exists(sub.path_join(".gdignore")) or FileAccess.file_exists(sub.path_join("project.godot")):
			continue
		_walk(sub, into)


func _check_names(path: String) -> void:
	_seen += 1
	var text := FileAccess.get_file_as_string(path)
	if not path.begins_with(VENDOR):
		for m in _global_name.search_all(text):
			var name := m.get_string(1)
			if PENDING.get(path, "") == name:
				_notes.append("%s: 전역 이름이 아직 남아 있다(class_name %s)" % [path, name])
			elif not (name in ALLOW and name.begins_with("SeatMate")):
				_fails.append("%s: 전역 이름을 쓴다(class_name %s). preload 상수로 부른다" % [path, name])
	for m in _local_name.search_all(text):
		var name := m.get_string(2)
		if ClassDB.class_exists(name) or Engine.has_singleton(name):
			_fails.append("%s: Godot의 기본 클래스와 이름이 같다(%s %s)" % [path, m.get_string(1), name])
		elif _globals.has(name) and _globals[name] != path:
			_fails.append("%s: 전역 이름과 같다(%s %s, %s)" % [path, m.get_string(1), name, _globals[name]])


func _check_load(path: String) -> void:
	var script := load(path) as Script
	if script == null:
		_fails.append("%s: 읽히지 않는다" % path)
	elif script is GDScript and not script.can_instantiate() and (script as GDScript).reload() != OK:
		_fails.append("%s: 읽히지 않는다" % path)

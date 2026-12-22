extends RefCounted
## 기록에 남겨도 되는 글만 통과시킨다.
## 나쁜 것을 찾아 지우는 방식이 아니라, 허락한 것만 남기고 나머지를 모두 가리는 방식이다.
## 그래서 대화, 노트, 할 일, 기억의 내용은 어느 길로 들어와도 남지 않는다.

const WordList: JSON = preload("../data/safe_words.json")
const Codes: JSON = preload("../data/codes.json")
const MASK := "…"
const LONGEST := 300

## 짧은 이름을 담는 칸. 값은 data/safe_words.json의 낱말로만 지을 수 있다(slow_start, no_model).
## 옷이나 동작의 이름은 넣지 않는다. 앱 안의 파일은 path로 알 수 있고, 사용자가 지은 이름일 수도 있다.
const TEXT_FIELDS: Array[StringName] = [
	&"service", &"kind", &"stage", &"reason", &"state", &"step", &"mode", &"action", &"result", &"module", &"during", &"fallback", &"copy",
]
## 부품 이름. 빈칸과 괄호가 들어 있어 따로 둔다.
const PART_FIELDS: Array[StringName] = [&"os", &"cpu", &"gpu", &"driver", &"engine"]
const PATH_FIELDS: Array[StringName] = [&"path", &"file", &"where"]
## user:// 바로 아래에서 이름을 남겨도 되는 폴더. 공책 이름처럼 사용자가 지은 폴더도 있어서 앱이 정한 것만 적는다.
const FOLDERS: PackedStringArray = [
	"saves", "save", "logs", "diagnostics", "notes", "memory", "tasks", "calendar", "events", "market", "minigames", "wardrobe", "theme", "music", "shader_cache",
]
## 엔진이 C++ 매크로로 만드는 글. 실행 중의 값이 들어가지 않는다.
const FIXED := "^(Condition \"[^\"]*\" is true\\.|Parameter \"[^\"]*\" is null\\.|Method/function failed\\.)( (Returning|Breaking|Continuing|Aborting)[^가-힣]*)?$"


## 거른 글. engine()만 만든다. 기록 파일과 문제 모음은 이것이 아닌 글을 받으면 처음부터 다시 거른다.
## 거르지 않은 글을 실수로 넘겨도 새지 않게 하려고 자료형으로 구별한다.
class Clean:
	var text := ""


static var _words: Dictionary = {}
static var _rx: Dictionary = {}
static var _names: PackedStringArray = []


## 엔진이 알려 준 오류를 기록해도 되는 글로 바꾼다. source는 오류가 난 줄의 코드다.
static func engine(function: String, code: String, rationale: String, source := "") -> Clean:
	var out := Clean.new()
	if function in ["push_error", "push_warning"]:
		return out # 사람이 적은 글이라 무엇이 들어 있는지 알 수 없다. [모듈.코드] 표만 tag()로 꺼낸다
	if rationale == "":
		out.text = message(code, source)
	else:
		out.text = "%s %s" % [code if _find("fixed", FIXED).search(code) else message(code), message(rationale)]
	return out


## 글을 조각내서 허락한 것만 남긴다.
static func message(text: String, source := "") -> String:
	var known := {}
	for m in _find("word", "[A-Za-z_][A-Za-z0-9_]*").search_all(source):
		known[m.get_string()] = true
	var out := ""
	var pattern := "(?<hole><경로>|<주소>)|(?<res>res://[A-Za-z0-9_\\-./@]+)|(?<user>user://[^'\"\\n]*)|(?<url>[a-z]+://[^\\s'\"]+)|(?<path>([A-Za-z]:[\\\\/]|\\\\\\\\|/[A-Za-z]+/)[^'\"\\n]*)|(?<word>[\\p{L}_][\\p{L}\\p{M}\\p{N}_]*)|(?<number>[\\p{N}]+)|(?<mark>[ -~\\n])|(?<other>.)"
	for m in _find("piece", pattern).search_all(text.left(2000)):
		if m.get_start("word") >= 0:
			var word := m.get_string()
			out += word if known.has(word) or _is_plain(word) else MASK
		elif m.get_start("number") >= 0:
			out += "#" # 전화번호일 수도 있다. 필요한 숫자는 따로 칸에 담는다
		elif m.get_start("res") >= 0 or m.get_start("hole") >= 0:
			out += m.get_string()
		elif m.get_start("user") >= 0 or m.get_start("path") >= 0:
			out += path(m.get_string())
		elif m.get_start("url") >= 0:
			out += "<주소>"
		elif m.get_start("mark") >= 0:
			out += m.get_string().replace("\n", " ")
		else:
			out += MASK
	out = _find("run", "…[\\s…,.!?~\\-]*…").sub(out, MASK, true)
	return gate(out.strip_edges().left(LONGEST))


## 파일이 있는 곳. 앱 안의 파일은 그대로, 사용자의 파일은 폴더와 확장자만 남긴다.
static func path(text: String) -> String:
	var p := text.strip_edges()
	if p.is_absolute_path() and not p.contains("://"):
		p = ProjectSettings.localize_path(p.replace("\\", "/"))
	if p.begins_with("res://"):
		return p if _find("res", "^res://[A-Za-z0-9_\\-./@]*$").search(p) else "res://" + MASK
	if p.begins_with("user://"):
		var parts := p.trim_prefix("user://").split("/")
		var folder := parts[0] + "/" if parts.size() > 1 and parts[0] in FOLDERS else ""
		var ext := p.get_extension()
		return "user://" + folder + MASK + ("." + ext if _find("ext", "^[a-z0-9]{1,5}$").search(ext) else "")
	return "<경로>"


## 다른 모듈이 보낸 자료. 숫자와 참거짓, 정해 둔 칸의 짧은 이름만 남긴다.
static func fields(data: Dictionary) -> Dictionary:
	var out := {}
	for key: Variant in data:
		var name := str(key)
		if _find("key", "^[a-z][a-z0-9_]{0,23}$").search(name) == null:
			continue
		var value: Variant = data[key]
		match typeof(value):
			TYPE_BOOL, TYPE_INT:
				out[name] = value
			TYPE_FLOAT:
				out[name] = snappedf(value, 0.01)
			TYPE_STRING, TYPE_STRING_NAME:
				var text := str(value)
				if StringName(name) in PATH_FIELDS:
					out[name] = path(text)
				elif StringName(name) in PART_FIELDS:
					out[name] = gate(text) if _find("part", "^[A-Za-z0-9_.:()/+\\- ]{1,80}$").search(text) else MASK
				elif StringName(name) in TEXT_FIELDS:
					out[name] = name_of(text)
	return out


## 낱말을 _로 이은 짧은 이름. 한 낱말이라도 목록에 없으면 통째로 가린다.
static func name_of(text: String) -> String:
	if text.is_empty() or text.length() > 40:
		return text.left(0) if text.is_empty() else MASK
	for word in text.split("_"):
		if not (_is_plain(word) and word == word.to_lower()):
			return MASK
	return text


## 진짜로 있는 모듈의 이름만 남긴다.
static func module(name: String) -> String:
	return name if Codes.data.parts.has(name) or (name.is_valid_ascii_identifier() and DirAccess.dir_exists_absolute("res://modules/" + name)) else "app"


## 모듈이 push_error("[NOTE.SAVE] ...")처럼 붙인 코드. 뒤의 글은 버린다.
static func tag(text: String) -> String:
	var m := _find("tag", "^\\[([A-Z][A-Z0-9_]*(\\.[A-Z0-9_]+)+)\\]").search(text)
	return m.get_string(1) if m else ""


static func is_code(text: String) -> bool:
	return _find("code", "^[A-Z][A-Z0-9_]*(\\.[A-Z0-9_]+)+$").search(text) != null


static func text_of(value: Variant) -> String:
	return value.text if value is Clean else message(str(value)) if value != null else ""


## 마지막 문. 계정 이름, 집 폴더, 컴퓨터 이름이 남아 있으면 지운다.
static func gate(text: String) -> String:
	if _names.is_empty():
		for key: String in ["USERPROFILE", "HOME", "HOMEPATH", "APPDATA", "LOCALAPPDATA", "OneDrive"]:
			_add_name(OS.get_environment(key))
		_add_name(OS.get_data_dir())
		for key: String in ["USERNAME", "USER", "LOGNAME", "COMPUTERNAME", "HOSTNAME"]:
			_add_name(OS.get_environment(key))
		_names.append("") # 아무것도 못 찾아도 다시 찾지 않는다
	var out := text
	for name in _names:
		if name != "":
			out = out.replacen(name, MASK)
	return out


static func _add_name(text: String) -> void:
	if text.length() < 3:
		return
	for form: String in [text, text.replace("\\", "/"), text.replace("\\", "\\\\"), text.uri_encode()]:
		if form not in _names:
			_names.append(form)


static func _is_plain(word: String) -> bool:
	if _words.is_empty():
		for w: String in WordList.data.words:
			_words[w] = true
		for t in TYPE_MAX:
			_words[type_string(t).to_lower()] = true
		_words["_"] = true
	return _words.has(word.to_lower()) or ClassDB.class_exists(word)


static func _find(name: String, pattern: String) -> RegEx:
	if not _rx.has(name):
		_rx[name] = RegEx.create_from_string(pattern)
	return _rx[name]


static func release() -> void:
	_rx.clear()
	_words.clear()
	_names.clear()

extends RefCounted
## item.json 하나를 item.schema.json에 비추어 살핀다. 규칙의 원본은 스키마 파일이고, 여기에는 읽는 법만 있다.
## 틀린 곳마다 { at: 자리, message: 무엇이 틀렸는지, fix: 어떻게 고치는지 }를 남긴다.

const HOME := "res://modules/market/schema"
const MANIFEST := "item.json"
const FILES := {
	"image": ["png", "webp", "jpg", "jpeg", "svg"],
	"model": ["glb", "gltf", "vrm", "tscn", "scn"],
	"scene": ["tscn", "scn"],
	"audio": ["ogg", "mp3", "wav"],
	"data": ["json", "tres", "res", "cfg", "gd"],
}
## 사용자가 넣은 폴더에서는 코드가 들어갈 수 있는 파일을 열지 않는다
const CODE := ["gd", "gdc", "tscn", "scn", "tres", "res", "pck", "dll", "so", "gdextension"]
const USER_LIMIT_MB := {"image": 24, "model": 200, "audio": 20, "data": 5}
const NAMES := {
	"schema": "형식", "id": "이름표(id)", "kind": "갈래", "version": "판", "name": "이름", "summary": "한 줄 소개",
	"description": "소개", "price": "값", "released": "나온 날", "tags": "꼬리표", "collections": "모음", "thumbnail": "대표 그림",
	"images": "그림", "credits": "만든 이", "license": "저작권 조건", "requires": "필요한 것", "goes_with": "어울리는 것",
	"size": "크기", "payload": "내용", "age": "나이", "original": "직접 만든 캐릭터인지", "commercial": "상업 이용", "modify": "수정", "redistribute": "재배포",
}
const TYPES := {"object": "이름과 값의 묶음", "array": "목록", "string": "글자", "integer": "정수", "number": "숫자", "boolean": "true나 false"}

static var _schema: Dictionary = {}
static var _kinds: Dictionary = {}
static var _patterns: Dictionary = {}

var folder := ""
var shipped := true
var errors: Array[Dictionary] = []
var warnings: Array[Dictionary] = []


static func schema() -> Dictionary:
	if _schema.is_empty():
		_schema = _read_json(HOME.path_join("item.schema.json"))
	return _schema


static func kinds() -> Dictionary:
	if _kinds.is_empty():
		_kinds = _read_json(HOME.path_join("kinds.json"))
		_kinds.erase("_")
	return _kinds


## 폴더를 읽고 살핀다. shipped가 false면 사용자가 직접 넣은 폴더다.
static func check_folder(path: String, is_shipped := true) -> Dictionary:
	var file := path.path_join(MANIFEST)
	if not FileAccess.file_exists(file):
		return _failed(path, "item.json이 없습니다", "폴더 안에 item.json을 만드세요. docs/modules/market.md에 예가 있습니다")
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(file)) != OK:
		return _failed(path, "item.json의 %d번째 줄을 읽을 수 없습니다" % (json.get_error_line() + 1), "그 줄이나 바로 윗줄에 쉼표나 따옴표가 빠지지 않았는지 보세요")
	if not json.data is Dictionary:
		return _failed(path, "item.json은 { }로 시작해야 합니다", "")
	return check(json.data, path, is_shipped)


## 이미 읽은 목록을 살핀다. 모듈이 자기 자료를 항목으로 바꿔 줄 때도 이 길을 지난다.
static func check(item: Dictionary, path: String, is_shipped := true) -> Dictionary:
	var v := new()
	v.folder = path
	v.shipped = is_shipped
	v._walk(item, schema(), "")
	v._meaning(item)
	return {"ok": v.errors.is_empty(), "item": item, "folder": path, "shipped": is_shipped, "errors": v.errors, "warnings": v.warnings}


## 사람이 읽을 여러 줄로 바꾼다
static func describe(result: Dictionary) -> String:
	var lines: PackedStringArray = []
	var item: Dictionary = result.get("item", {})
	lines.append("%s  %s" % [item.get("name", "이름 없음"), result.folder])
	for e: Dictionary in result.errors:
		lines.append("  [고칠 것] " + line(e))
	for w: Dictionary in result.warnings:
		lines.append("  [알림] " + line(w))
	if result.errors.is_empty() and result.warnings.is_empty():
		lines.append("  문제 없음")
	return "\n".join(lines)


static func line(e: Dictionary) -> String:
	var out: String = ("%s: " % e.at if e.at else "") + e.message
	return out + (". " + e.fix if e.fix else "")


## 항목 안에 적힌 파일의 온전한 경로
static func resolve(path: String, name: String) -> String:
	return name if name.begins_with("res://") else path.path_join(name)


static func exists(path: String) -> bool:
	return ResourceLoader.exists(path) or FileAccess.file_exists(path)


# ── 스키마 읽기 ──

func _walk(value: Variant, rule: Dictionary, at: String) -> void:
	if rule.has("const") and not _same(value, rule["const"]):
		_error(at, "%s이어야 합니다" % JSON.stringify(rule["const"]))
		return
	if rule.has("enum") and not (rule["enum"] as Array).any(func(x: Variant) -> bool: return _same(value, x)):
		_error(at, "쓸 수 없는 값입니다: %s" % str(value), "쓸 수 있는 값: %s" % ", ".join(rule["enum"].map(func(x: Variant) -> String: return str(x))))
		return
	if rule.has("type") and not _is(value, rule["type"]):
		_error(at, "%s 자리입니다" % TYPES[rule["type"]], "지금 값: %s" % JSON.stringify(value).left(40))
		return
	match typeof(value):
		TYPE_DICTIONARY:
			_object(value, rule, at)
		TYPE_ARRAY:
			if value.size() < int(rule.get("minItems", 0)):
				_error(at, "%d개 이상 적어야 합니다" % rule.minItems)
			if rule.has("maxItems") and value.size() > int(rule.maxItems):
				_error(at, "%d개까지만 적을 수 있습니다" % rule.maxItems, "지금 %d개" % value.size())
			if rule.has("items"):
				for i: int in value.size():
					_walk(value[i], rule.items, "%s[%d]" % [at, i])
		TYPE_STRING:
			_text(value, rule, at)
		TYPE_FLOAT, TYPE_INT:
			if rule.has("minimum") and value < rule.minimum:
				_error(at, "%s 이상이어야 합니다" % _num(rule.minimum), "지금 값: %s" % _num(value))
			if rule.has("maximum") and value > rule.maximum:
				_error(at, "%s 이하여야 합니다" % _num(rule.maximum), "지금 값: %s" % _num(value))


func _object(value: Dictionary, rule: Dictionary, at: String) -> void:
	for name: String in rule.get("required", []):
		if not value.has(name):
			_error(_join(at, name), "빠졌습니다", "%s 항목을 넣으세요" % NAMES.get(name, name))
	if rule.has("x-any-of") and not (rule["x-any-of"] as Array).any(func(n: String) -> bool: return value.has(n)):
		_error(at, "%s 가운데 하나는 있어야 합니다" % ", ".join(rule["x-any-of"]))
	var known: Dictionary = rule.get("properties", {})
	for name: String in value:
		if known.has(name):
			_walk(value[name], known[name], _join(at, name))
		elif rule.get("additionalProperties") is Dictionary:
			_walk(value[name], rule.additionalProperties, _join(at, name))
		elif not known.is_empty() and not name.begins_with("x-") and name != "_":
			_warn(_join(at, name), "모르는 이름입니다. 지우지 않고 그대로 둡니다", "철자를 확인하세요")


func _text(value: String, rule: Dictionary, at: String) -> void:
	if value.length() < int(rule.get("minLength", 0)):
		_error(at, "비어 있습니다")
	if rule.has("maxLength") and value.length() > int(rule.maxLength):
		_error(at, "%d글자까지 적을 수 있습니다" % rule.maxLength, "지금 %d글자" % value.length())
	if rule.has("pattern"):
		var p: String = rule.pattern
		if not _patterns.has(p):
			_patterns[p] = RegEx.create_from_string(p)
		if (_patterns[p] as RegEx).search(value) == null:
			_error(at, "적는 방식이 맞지 않습니다: %s" % value.left(40), _pattern_help(at))
	if rule.has("x-file") and value != "":
		_file(value, rule["x-file"], at)


func _file(name: String, type: String, at: String) -> void:
	var inside := not (name.contains("..") or name.contains("\\") or name.contains(":") or name.begins_with("/"))
	if name.begins_with("res://") and shipped and not name.contains(".."):
		inside = true
	if not inside:
		_error(at, "폴더 밖의 파일은 쓸 수 없습니다: %s" % name, "파일을 이 폴더에 넣고 이름만 적으세요")
		return
	var ext := name.get_extension().to_lower()
	if not shipped and ext in CODE:
		_error(at, "직접 넣은 폴더에서는 코드가 들 수 있는 파일(%s)을 열지 않습니다" % ext, "모델은 GLB, 자료는 JSON으로 바꾸세요")
		return
	if not ext in FILES[type]:
		_error(at, "여기에는 %s 파일을 쓸 수 없습니다" % (ext if ext else "확장자 없는"), "쓸 수 있는 것: %s" % ", ".join(FILES[type]))
		return
	var path := resolve(folder, name)
	if not exists(path):
		_error(at, "파일이 없습니다: %s" % name, "파일을 넣거나 이름을 고치세요. 대소문자도 같아야 합니다")
	elif not shipped:
		var f := FileAccess.open(path, FileAccess.READ)
		var mb := f.get_length() / 1048576.0 if f else 0.0
		if mb > USER_LIMIT_MB.get(type, 50):
			_error(at, "파일이 너무 큽니다: %.0fMB" % mb, "%dMB까지 열 수 있습니다" % USER_LIMIT_MB.get(type, 50))


# ── 스키마로 적을 수 없는 약속 ──

func _meaning(item: Dictionary) -> void:
	var kind: String = str(item.get("kind", ""))
	var id: String = str(item.get("id", ""))
	if item.has("kind"):
		if not kinds().has(kind):
			_error("kind", "모르는 갈래입니다: %s" % kind, "쓸 수 있는 갈래: %s" % ", ".join(kinds().keys()))
		elif item.get("payload") is Dictionary:
			_walk(item.payload, schema()["$defs"][kind], "payload")
			if id.contains(".") and id.get_slice(".", 0) != kind:
				_error("id", "id는 갈래 이름으로 시작해야 합니다: %s" % id, "%s.%s처럼 적으세요" % [kind, id.get_slice(".", 1)])
	if item.get("license") is Dictionary:
		var l: Dictionary = item.license
		for name: String in ["commercial", "modify", "redistribute"]:
			if l.get(name) is bool and not l[name]:
				if shipped:
					_error("license." + name, "%s이 안 되는 자료는 앱에 넣을 수 없습니다" % NAMES[name], "조건을 다시 읽어 보고, 안 되면 다른 자료로 바꾸세요")
				else:
					_warn("license." + name, "%s이 안 되는 자료입니다. 이 컴퓨터에서만 쓰세요" % NAMES[name])
		if l.get("redistribute") is String:
			_warn("license.redistribute", "돈을 받고 다시 나눠 주면 안 되는 자료입니다", "유료 앱에 넣어 팔아도 되는지 확인하거나 직접 만든 것으로 바꾸세요")
		if str(l.get("name", "")) != "직접 만듦" and not l.has("url") and not l.has("source"):
			_warn("license.url", "조건을 볼 수 있는 주소가 없습니다", "가져온 자료라면 주소를 적으세요")
	if not item.has("thumbnail") and not FileAccess.file_exists("res://modules/market/thumbs/%s.webp" % id):
		_warn("thumbnail", "대표 그림이 없습니다. 갈래 그림으로 대신 보여 줍니다")
	for ref: String in (item.get("goes_with", []) if item.get("goes_with") is Array else []):
		if ref == id:
			_warn("goes_with", "자기 자신이 들어 있습니다")


# ── 도우미 ──

func _error(at: String, message: String, fix := "") -> void:
	errors.append({"at": at, "message": message, "fix": fix})


func _warn(at: String, message: String, fix := "") -> void:
	warnings.append({"at": at, "message": message, "fix": fix})


static func _failed(path: String, message: String, fix: String) -> Dictionary:
	return {"ok": false, "item": {}, "folder": path, "shipped": true, "errors": [{"at": "", "message": message, "fix": fix}] as Array[Dictionary], "warnings": [] as Array[Dictionary]}


static func _join(at: String, name: String) -> String:
	return name if at == "" else at + "." + name


static func _same(a: Variant, b: Variant) -> bool:
	return typeof(a) == typeof(b) and a == b


static func _num(n: Variant) -> String:
	return str(int(n)) if float(n) == floorf(float(n)) else str(n)


static func _is(value: Variant, type: String) -> bool:
	match type:
		"object": return value is Dictionary
		"array": return value is Array
		"string": return value is String
		"boolean": return value is bool
		"number": return value is float or value is int
		"integer": return value is int or (value is float and value == floorf(value))
	return true


static func _pattern_help(at: String) -> String:
	if at == "id": return "outfit.santa-coat처럼 갈래, 점, 소문자 이름으로 적으세요"
	if at == "version": return "1.0.0처럼 적으세요"
	if at == "released": return "2026-12-22처럼 적으세요"
	if at.ends_with("url") or at.ends_with("source"): return "https://로 시작하는 주소를 적으세요"
	if at.contains("color") or at.contains("swatch") or at.contains("ink"): return "#a8323e처럼 적으세요"
	return ""


static func _read_json(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if data is Dictionary:
		return data
	push_error("마켓: 읽을 수 없습니다: %s" % path)
	return {}

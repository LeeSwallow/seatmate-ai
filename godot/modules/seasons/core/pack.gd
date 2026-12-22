extends RefCounted
## 계절 묶음 하나. 폴더 하나와 season.json 하나다. 읽고, 잘못 적은 곳을 알려 준다.
## 틀린 줄이 있어도 묶음을 버리지 않는다. 그 줄만 빼고 쓴다.

const Dates := preload("dates.gd")

const FILE := "season.json"
const FORMAT := "seatmate.season/1"
const KEYS: Array[String] = ["_", "format", "id", "name", "about", "version", "dates", "place", "priority", "materials", "facts", "props", "strings", "glows", "window", "weather", "light", "together", "outfits", "events", "music", "credits"]
const PROP_KEYS: Array[String] = ["_", "id", "model", "anchor", "at", "turn", "tilt", "scale", "does", "with", "shadow", "lod", "calm"]
const STRING_KEYS: Array[String] = ["_", "id", "anchor", "on", "at", "turn", "path", "swags", "every", "colors", "power", "size", "wire", "with"]
const DOES: Array[String] = ["snow_globe", "lantern", "cocoa", "gift", "note"]

var id := ""
var name := ""
var folder := ""
var data: Dictionary = {}
var issues: Array[String] = []


## 폴더에서 읽는다. 못 쓰는 묶음이면 null
static func read(from: String) -> RefCounted:
	var text := FileAccess.get_file_as_string(from.path_join(FILE))
	return of_text(text, from) if text != "" else null


static func of_text(text: String, from: String) -> RefCounted:
	var p: RefCounted = _me().new()
	p.folder = from
	var json := JSON.new()
	if json.parse(text) != OK:
		p.issues.append("%d번째 줄 근처를 읽지 못했습니다. 바로 앞줄의 쉼표, 따옴표, 괄호를 보세요." % (json.get_error_line() + 1))
		return p
	if not json.data is Dictionary:
		p.issues.append("{ }로 시작해야 합니다.")
		return p
	p.data = json.data
	p._check()
	return p


static func _me() -> GDScript:
	return preload("pack.gd")


func ok() -> bool:
	return id != ""


func dates() -> Array:
	var d: Variant = data.get("dates", [])
	return d if d is Array else [d]


func priority() -> int:
	return int(data.get("priority", 0))


func fits(place: String) -> bool:
	var p: Variant = data.get("place", "")
	return p is String and p in ["", place] or p is Array and place in p


## 묶음 안의 파일. res://나 user://로 시작하면 그대로 쓴다
func path(file: String) -> String:
	return file if file.contains("://") else folder.path_join(file).simplify_path()


func list(name_: String) -> Array:
	var v: Variant = data.get(name_, [])
	return v if v is Array else []


# ---------- 살피기 ----------
func _check() -> void:
	var got: Variant = data.get("id")
	if not got is String or not RegEx.create_from_string("^[a-z0-9][a-z0-9_-]*$").search(got):
		issues.append("'id'가 없거나 쓸 수 없는 글자가 있습니다. 영어 소문자, 숫자, -, _로 적어 주세요. 이 묶음은 쓰지 않습니다.")
		return
	if data.get("format", FORMAT) != FORMAT:
		issues.append("'format'이 %s가 아닙니다. 아는 것만 읽습니다." % FORMAT)
	id = got
	name = str(data.get("name", id))
	for k: String in data:
		if not k in KEYS and not k.begins_with("x-"):
			issues.append("'%s'는 모르는 이름이라 쓰지 않습니다." % k)
	var good := []
	for d: Variant in dates():
		if d is String and Dates.is_range(d):
			good.append(d)
		else:
			issues.append("dates의 '%s'은 없는 날짜입니다. \"12-24\"나 \"12-31~01-07\"처럼 적어 주세요." % d)
	data.dates = good
	data.props = _rows("props", PROP_KEYS, func(p: Dictionary) -> String:
		if not p.get("model") is String:
			return "'model'(GLB 파일)이 없습니다"
		if p.has("does") and not p.does in DOES:
			issues.append("props의 '%s': '%s'라는 동작은 없습니다. 쓸 수 있는 것: %s. 움직이지 않는 소품으로 놓습니다." % [p.get("id", "?"), p.does, ", ".join(DOES)])
			p.erase("does")
		return "" if p.get("anchor") is String else "'anchor'(놓을 자리)가 없습니다")
	data.strings = _rows("strings", STRING_KEYS, func(s: Dictionary) -> String:
		return "" if s.has("on") or s.get("anchor") is String else "'on'(감을 소품)이나 'anchor'(걸 자리)가 있어야 합니다")
	var seen := {}
	for p: Dictionary in data.props:
		if seen.has(p.id):
			issues.append("props의 id '%s'가 두 번 나옵니다." % p.id)
		seen[p.id] = true


func _rows(part: String, keys: Array, fine: Callable) -> Array:
	var out := []
	var rows: Variant = data.get(part, [])
	if not rows is Array:
		issues.append("'%s'는 [ ] 안에 적어야 합니다." % part)
		return out
	for i: int in rows.size():
		var row: Variant = rows[i]
		if not row is Dictionary:
			issues.append("%s의 %d번째는 { }로 적어야 합니다." % [part, i + 1])
			continue
		if not row.get("id") is String:
			row.id = "%s_%d" % [part, i + 1]
		var why: String = fine.call(row)
		if why != "":
			issues.append("%s의 '%s': %s. 이것만 빼고 씁니다." % [part, row.id, why])
			continue
		for k: String in row:
			if not k in keys and not k.begins_with("x-"):
				issues.append("%s의 '%s': '%s'는 모르는 이름이라 쓰지 않습니다." % [part, row.id, k])
		out.append(row)
	return out


static func v3(a: Variant, other := Vector3.ZERO) -> Vector3:
	if a is Array and a.size() == 3:
		return Vector3(a[0], a[1], a[2])
	return other

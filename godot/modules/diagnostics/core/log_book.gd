extends RefCounted
## 기록 파일. 한 줄에 사건 하나(JSON)를 적고, 커지면 다음 파일로 넘어가고, 오래된 것은 지운다.
## 실행할 때마다 파일이 따로라서 앱이 두 개 켜져 있어도 섞이지 않는다.

const Privacy := preload("privacy.gd")

enum Level { DEBUG, INFO, WARN, ERROR, FATAL }
const NAMES: PackedStringArray = ["debug", "info", "warn", "error", "fatal"]

var folder: String
var least := Level.INFO # 이보다 가벼운 것은 적지 않는다
var most_bytes := 512 * 1024 # 파일 하나
var most_files := 8
var most_days := 14
var version := ""
var session := ""
var broken := false # 파일에 쓰지 못하는 중. 메모리에만 남긴다
var recent: Array[Dictionary] = []

var _file: FileAccess
var _part := 0
var _stem := ""


func open(where: String, app_version: String, stamp: String) -> void:
	folder = where
	version = app_version
	session = stamp
	_stem = "app-%s" % stamp
	DirAccess.make_dir_recursive_absolute(folder)
	_next()


func close() -> void:
	if _file:
		_file.flush()
		_file = null


static func level_of(name: Variant) -> int:
	return clampi(int(name), 0, 4) if name is int or name is float else maxi(1, NAMES.find(str(name).to_lower()))


## data와 text는 여기서 한 번 더 걸러진다. 어느 길로 와도 거르지 않은 글은 파일에 닿지 않는다.
func write(level: int, module: String, code: String, data: Dictionary, at: float, text: Variant = null) -> void:
	if level < least:
		return
	var row := {
		t = Time.get_datetime_string_from_unix_time(int(at)) + "Z",
		lv = NAMES[level],
		mod = Privacy.module(module),
		code = code if Privacy.is_code(code) else "LOG.BAD_CODE",
		v = version,
		data = Privacy.fields(data),
	}
	var said := Privacy.text_of(text)
	if said != "":
		row.text = said
	recent.append(row)
	if recent.size() > 200:
		recent.pop_front()
	if _file and _file.get_position() > most_bytes:
		_next()
	if _file == null:
		return
	if not _file.store_line(JSON.stringify(row)):
		broken = true
		_file = null
		return
	if level >= Level.WARN:
		_file.flush() # 앱이 갑자기 꺼져도 중요한 것은 남는다


func flush() -> void:
	if _file:
		_file.flush()


func files() -> PackedStringArray:
	var out := PackedStringArray()
	for name in DirAccess.get_files_at(folder):
		if name.begins_with("app-") and name.ends_with(".jsonl"):
			out.append(name)
	out.sort()
	return out


func _next() -> void:
	close()
	_part += 1
	_prune()
	_file = FileAccess.open(folder.path_join("%s-%02d.jsonl" % [_stem, _part]), FileAccess.WRITE)
	broken = _file == null


## 새 파일 자리를 하나 비워 둔다.
func _prune() -> void:
	var names := files()
	var oldest := Time.get_unix_time_from_system() - most_days * 86400.0
	for i in names.size():
		var path := folder.path_join(names[i])
		if names.size() - i >= most_files or FileAccess.get_modified_time(path) < oldest:
			DirAccess.remove_absolute(path)

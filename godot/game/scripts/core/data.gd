class_name Data
## 웹에서 옮겨 온 표(data/*.json)를 읽는다. 만드는 곳은 tools/godot/export/export.mjs다.

static var _read := {}

static func of(file: String) -> Variant:
	if not _read.has(file):
		_read[file] = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % file))
	return _read[file]

static func v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

## 숫자이거나 [최소, 최대]인 시간
static func pick(span: Variant) -> float:
	return randf_range(span[0], span[1]) if span is Array else float(span)

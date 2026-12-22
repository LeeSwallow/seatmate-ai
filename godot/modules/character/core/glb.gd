extends RefCounted
## GLB 파일에서 뼈의 처음 자세와 움직임만 읽는 작은 도구. 모델과 그림은 건너뛴다.
## VRMA도 속은 GLB라서 같이 읽는다. 엔진의 장면 만들기를 거치지 않아 모델이 없는 파일도 읽을 수 있다.

const SIZES := { "SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16 }
const MAGIC := 0x46546C67 # "glTF"
const LIMIT := 64 * 1024 * 1024 # 이보다 크면 동작 파일이 아니다

var json: Dictionary = {}
var error := ""
var parent: PackedInt32Array = []
var _bin := PackedByteArray()


func open(path: String) -> bool:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return _no("파일을 열 수 없다")
	if f.get_length() < 20 or f.get_length() > LIMIT:
		return _no("크기가 맞지 않는다")
	if f.get_32() != MAGIC or f.get_32() != 2:
		return _no("GLB 2.0 파일이 아니다(.gltf는 .glb로 다시 내보낸다)")
	f.get_32()
	while f.get_position() + 8 <= f.get_length():
		var size := f.get_32()
		var kind := f.get_32()
		if size > f.get_length() - f.get_position():
			return _no("파일이 중간에 끊겼다")
		var data := f.get_buffer(size)
		if kind == 0x4E4F534A: # JSON
			var parsed: Variant = JSON.parse_string(data.get_string_from_utf8())
			if parsed is Dictionary:
				json = parsed
		elif kind == 0x004E4942: # BIN
			_bin = data
	if json.is_empty():
		return _no("내용을 읽을 수 없다")
	var nodes: Array = json.get("nodes", [])
	parent.resize(nodes.size())
	parent.fill(-1)
	for i in nodes.size():
		for c: Variant in nodes[i].get("children", []):
			if int(c) >= 0 and int(c) < nodes.size() and int(c) != i:
				parent[int(c)] = i
	return true


func _no(reason: String) -> bool:
	error = reason
	return false


func node_name(i: int) -> String:
	return json.nodes[i].get("name", "node_%d" % i)


func rest(i: int) -> Transform3D:
	var n: Dictionary = json.nodes[i]
	if n.has("matrix"):
		var m: Array = n.matrix
		return Transform3D(Basis(Vector3(m[0], m[1], m[2]), Vector3(m[4], m[5], m[6]), Vector3(m[8], m[9], m[10])), Vector3(m[12], m[13], m[14]))
	var t: Array = n.get("translation", [0, 0, 0])
	var r: Array = n.get("rotation", [0, 0, 0, 1])
	var s: Array = n.get("scale", [1, 1, 1])
	return Transform3D(Basis(Quaternion(r[0], r[1], r[2], r[3]).normalized()) * Basis.from_scale(Vector3(s[0], s[1], s[2])), Vector3(t[0], t[1], t[2]))


## 숫자 표 하나를 실수 배열로 읽는다
func table(i: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	var accessors: Array = json.get("accessors", [])
	if i < 0 or i >= accessors.size() or accessors[i].has("sparse"):
		return out
	var a: Dictionary = accessors[i]
	var width: int = SIZES.get(a.get("type", ""), 0)
	var kind := int(a.get("componentType", 0))
	var bytes: int = { 5120: 1, 5121: 1, 5122: 2, 5123: 2, 5126: 4 }.get(kind, 0)
	var views: Array = json.get("bufferViews", [])
	var v := int(a.get("bufferView", -1))
	if width == 0 or bytes == 0 or v < 0 or v >= views.size() or int(views[v].get("buffer", 0)) != 0:
		return out
	var stride := int(views[v].get("byteStride", width * bytes))
	var start := int(views[v].get("byteOffset", 0)) + int(a.get("byteOffset", 0))
	var count := int(a.get("count", 0))
	if count <= 0 or start < 0 or start + stride * (count - 1) + width * bytes > _bin.size():
		return out
	out.resize(count * width)
	for k in count:
		for c in width:
			var at := start + k * stride + c * bytes
			var x := 0.0
			match kind:
				5126: x = _bin.decode_float(at)
				5122: x = maxf(_bin.decode_s16(at) / 32767.0, -1.0)
				5123: x = _bin.decode_u16(at) / 65535.0
				5120: x = maxf(_bin.decode_s8(at) / 127.0, -1.0)
				5121: x = _bin.decode_u8(at) / 255.0
			out[k * width + c] = x
	return out


## 움직임 하나를 { length, tracks: { 뼈 번호: { rotation|translation: { times, values, how } } } }로 읽는다
func animation(which := 0) -> Dictionary:
	var list: Array = json.get("animations", [])
	if which < 0 or which >= list.size():
		return {}
	var out := { name = list[which].get("name", ""), length = 0.0, tracks = {} }
	for ch: Dictionary in list[which].get("channels", []):
		var target: Dictionary = ch.get("target", {})
		var path: String = target.get("path", "")
		if not path in ["rotation", "translation"] or not target.has("node"):
			continue
		var s: Dictionary = list[which].samplers[int(ch.sampler)]
		var times := table(int(s.input))
		var values := table(int(s.output))
		var how: String = s.get("interpolation", "LINEAR")
		var need := times.size() * (4 if path == "rotation" else 3) * (3 if how == "CUBICSPLINE" else 1)
		if times.is_empty() or values.size() < need:
			continue
		out.length = maxf(out.length, times[times.size() - 1])
		(out.tracks as Dictionary).get_or_add(int(target.node), {})[path] = { times = times, values = values, how = how }
	return out


## 어느 시각의 값. 회전이면 Quaternion, 위치면 Vector3
static func sample(track: Dictionary, path: String, t: float) -> Variant:
	var times: PackedFloat32Array = track.times
	var last := times.size() - 1
	var i := clampi(times.bsearch(t, false) - 1, 0, last)
	var j := mini(i + 1, last)
	var k := clampf((t - times[i]) / maxf(times[j] - times[i], 1e-6), 0, 1) if j > i else 0.0
	if track.how == "STEP":
		k = 0.0
	if track.how == "CUBICSPLINE":
		return _cubic(track, path, i, j, k)
	var v: PackedFloat32Array = track.values
	if path == "rotation":
		var a := Quaternion(v[i * 4], v[i * 4 + 1], v[i * 4 + 2], v[i * 4 + 3]).normalized()
		return a.slerp(Quaternion(v[j * 4], v[j * 4 + 1], v[j * 4 + 2], v[j * 4 + 3]).normalized(), k)
	return Vector3(v[i * 3], v[i * 3 + 1], v[i * 3 + 2]).lerp(Vector3(v[j * 3], v[j * 3 + 1], v[j * 3 + 2]), k)


static func _cubic(track: Dictionary, path: String, i: int, j: int, k: float) -> Variant:
	var w := 4 if path == "rotation" else 3
	var v: PackedFloat32Array = track.values
	var dt: float = track.times[j] - track.times[i]
	var out: Array[float] = []
	for c in w: # 열쇠마다 [들어오는 기울기, 값, 나가는 기울기]가 있다
		var p0 := v[(i * 3 + 1) * w + c]
		var m0 := v[(i * 3 + 2) * w + c] * dt
		var p1 := v[(j * 3 + 1) * w + c]
		var m1 := v[j * 3 * w + c] * dt
		var k2 := k * k
		var k3 := k2 * k
		out.append((2 * k3 - 3 * k2 + 1) * p0 + (k3 - 2 * k2 + k) * m0 + (3 * k2 - 2 * k3) * p1 + (k3 - k2) * m1)
	return Quaternion(out[0], out[1], out[2], out[3]).normalized() if w == 4 else Vector3(out[0], out[1], out[2])


# ---- 쓰기 ----

## 뼈대와 움직임만 든 GLB를 쓴다. nodes는 glTF 모양, tables는 [{ type, values }]
static func save(path: String, doc: Dictionary, tables: Array[Dictionary]) -> Error:
	var bin := PackedByteArray()
	var accessors: Array[Dictionary] = []
	var views: Array[Dictionary] = []
	for t in tables:
		var values: PackedFloat32Array = t.values
		var bytes := values.to_byte_array()
		var width: int = SIZES[t.type]
		var a := { bufferView = views.size(), componentType = 5126, count = values.size() / width, type = t.type }
		if t.type == "SCALAR":
			a.min = [values[0]]
			a.max = [values[values.size() - 1]]
		accessors.append(a)
		views.append({ buffer = 0, byteOffset = bin.size(), byteLength = bytes.size() })
		bin.append_array(bytes)
	doc.accessors = accessors
	doc.bufferViews = views
	doc.buffers = [{ byteLength = bin.size() }]
	var text := JSON.stringify(doc).to_utf8_buffer()
	while text.size() % 4:
		text.append(0x20)
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		return FileAccess.get_open_error()
	f.store_32(MAGIC)
	f.store_32(2)
	f.store_32(12 + 8 + text.size() + 8 + bin.size())
	f.store_32(text.size())
	f.store_32(0x4E4F534A)
	f.store_buffer(text)
	f.store_32(bin.size())
	f.store_32(0x004E4942)
	f.store_buffer(bin)
	f.close()
	return OK

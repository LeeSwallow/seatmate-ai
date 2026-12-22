extends RefCounted
## 글의 뜻을 숫자로 바꾸는 것의 틀. 없어도 기억은 모두 돌아간다.
## 다른 방법을 붙이려면 이 스크립트를 이어 ready()와 embed()를 만든다. embed_http.gd가 그 예다.

var model := ""


func ready() -> bool:
	return false


## kind는 passage(기억) 또는 query(물음). 길이가 1인 벡터들을 돌려주고, 실패하면 빈 배열
func embed(_texts: PackedStringArray, _kind: String) -> Array:
	return []


static func near(a: PackedFloat32Array, b: PackedFloat32Array) -> float:
	var sum := 0.0
	for i in mini(a.size(), b.size()):
		sum += a[i] * b[i]
	return sum


static func unit(v: PackedFloat32Array) -> PackedFloat32Array:
	var size := sqrt(near(v, v))
	if size > 0.0:
		for i in v.size():
			v[i] /= size
	return v


## 파일에는 한 칸을 1바이트로 줄여 넣는다
static func pack(v: PackedFloat32Array) -> String:
	var bytes := PackedByteArray()
	bytes.resize(v.size())
	var most := 0.0001
	for x in v:
		most = maxf(most, absf(x))
	for i in v.size():
		bytes.encode_s8(i, roundi(v[i] / most * 127.0))
	return Marshalls.raw_to_base64(bytes)


static func unpack(text: String) -> PackedFloat32Array:
	var bytes := Marshalls.base64_to_raw(text)
	var out := PackedFloat32Array()
	out.resize(bytes.size())
	for i in bytes.size():
		out[i] = bytes.decode_s8(i)
	return unit(out)

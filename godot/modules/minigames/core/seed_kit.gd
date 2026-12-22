extends RefCounted
## 씨앗이 같으면 언제 어디서나 같은 문제를 만드는 뽑기.
## Godot의 RandomNumberGenerator는 계산법이 판마다 바뀔 수 있다고 적혀 있어서, 날마다의 문제에는 직접 만든 것을 쓴다(mulberry32).

const MASK := 0xffffffff

var _s := 0


func _init(start: int = 0) -> void:
	_s = (start ^ (start >> 32)) & MASK


## 글자를 고르게 흩어진 수로 바꾼다(FNV-1a에 섞기를 더했다)
static func hash_of(text: String) -> int:
	var h := 0x811c9dc5
	for b in text.to_utf8_buffer():
		h = ((h ^ b) * 0x01000193) & MASK
	h = ((h ^ (h >> 16)) * 0x7feb352d) & MASK
	h = ((h ^ (h >> 15)) * 0x297a2d39) & MASK
	return h ^ (h >> 15)


## 그날 그 게임의 씨앗. 누가 언제 열어도 같은 문제가 나온다
static func daily(day: String, id: String) -> int:
	return hash_of("%s/%s" % [day, id])


## 0 이상 2의 32제곱 미만
func next() -> int:
	_s = (_s + 0x6d2b79f5) & MASK
	var t := _s
	t = ((t ^ (t >> 15)) * (t | 1)) & MASK
	t = (t ^ (t + (((t ^ (t >> 7)) * (t | 61)) & MASK))) & MASK
	return (t ^ (t >> 14)) & MASK


## 0 이상 1 미만
func unit() -> float:
	return next() / 4294967296.0


## a에서 b 사이의 실수
func between(a: float, b: float) -> float:
	return a + (b - a) * unit()


## 0부터 n-1까지
func below(n: int) -> int:
	return int(unit() * n) if n > 0 else 0


func chance(p: float) -> bool:
	return unit() < p


func pick(list: Array) -> Variant:
	return list[below(list.size())] if list else null


## 섞은 새 목록. 원래 것은 그대로 둔다
func shuffled(list: Array) -> Array:
	var out := list.duplicate()
	for i in range(out.size() - 1, 0, -1):
		var j := below(i + 1)
		var keep: Variant = out[i]
		out[i] = out[j]
		out[j] = keep
	return out


## 겹치지 않게 n개
func some(list: Array, n: int) -> Array:
	return shuffled(list).slice(0, n)

## 손 하나의 리그. 손가락마다 굽힘과 벌림을 갖고, 손끝이 책상이나 글쇠에 닿게 푼다. (웹 character/hand.ts)

const Data := preload("../core/data.gd")
const Spring := preload("../core/spring.gd")
const HumanRig := preload("human_rig.gd")

const FINGERS: Array[String] = ["Index", "Middle", "Ring", "Little"]
const JOINTS: Array[String] = ["Proximal", "Intermediate", "Distal"]
const THUMB: Array[String] = ["ThumbMetacarpal", "ThumbProximal", "ThumbDistal"]
static var DIGITS: Array[String] = _digits()

var rig: HumanRig
var ids := PackedInt32Array() # DIGITS와 같은 차례
var _sign: float
var _side: String
var _bends: Array[Spring] = [Spring.new(), Spring.new(), Spring.new(), Spring.new()]
var _touch: Dictionary = Data.of("motion").TOUCH

static func _digits() -> Array[String]:
	var all: Array[String] = THUMB.duplicate()
	for f in FINGERS:
		for j in JOINTS:
			all.append(f + j)
	return all

func _init(human: HumanRig, side: String) -> void:
	rig = human
	_side = side
	_sign = 1.0 if side == "Right" else -1.0
	for d in DIGITS:
		ids.append(rig.id(side + d))

## 손 모양을 마디 열다섯 개의 회전으로 바꾼다. rest는 사람의 편한 엄지
func shape(grip: Dictionary, rest: Callable) -> Array[Quaternion]:
	var out: Array[Quaternion] = []
	var t: Array = grip.thumb
	var beside: float = t[2] if t.size() > 2 else 0.0
	for j in 3:
		var q: Quaternion = (rest.call(_side + THUMB[j]) as Quaternion).slerp(Quaternion.IDENTITY, beside)
		out.append(q * _curl(t[1] * (0.6 if j == 1 else 1.0)) if j else _sway(-t[0]) * q)
	for f in FINGERS:
		var g: Array = grip[f]
		out.append_array([_sway(g[3]) * _curl(g[0]), _curl(g[1]), _curl(g[2])])
	return out

## 손끝을 바닥에 댄다. ground(손끝) → 바닥 높이, lift(손가락) → 띄울 높이
func touch(ground: Callable, lift: Callable, weight: float, dt: float) -> void:
	for f in 4:
		var a := ids[3 + f * 3]
		var b := ids[4 + f * 3]
		var c := ids[5 + f * 3]
		var base_a := rig.local[a]
		var base_b := rig.local[b]
		var want := 0.0
		if weight > 0.01:
			var lo: float = _touch.range[0]
			var hi: float = _touch.range[1]
			var up: float = lift.call(FINGERS[f])
			for i in 7:
				want = (lo + hi) / 2
				_set_bend(a, b, base_a, base_b, want)
				var tip := _tip(b, c)
				if tip.y - ground.call(tip) - _touch.skin - up > 0:
					lo = want
				else:
					hi = want
		_set_bend(a, b, base_a, base_b, _bends[f].to(want * weight, _touch.speed, dt))

func _set_bend(a: int, b: int, base_a: Quaternion, base_b: Quaternion, angle: float) -> void:
	rig.local[a] = base_a * _curl(angle)
	rig.local[b] = base_b * _curl(angle * _touch.follow)
	rig.refresh(a)

func _tip(middle: int, last: int) -> Vector3:
	var end := rig.spot[last]
	return end + rig.turn[last] * Vector3(-_sign, 0, 0) * end.distance_to(rig.spot[middle]) * _touch.tip

func _curl(angle: float) -> Quaternion:
	return Quaternion(Vector3.BACK, angle * _sign)

func _sway(angle: float) -> Quaternion:
	return Quaternion(Vector3.UP, angle * _sign)

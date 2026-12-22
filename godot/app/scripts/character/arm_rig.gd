## 팔 하나의 리그. 손이 갈 곳만 정하면 팔꿈치와 손목이 따라온다. (웹 character/arm.ts)

const HumanRig := preload("human_rig.gd")

const UPPER_TWIST := 0.35 # 위팔에 남길 비틀림. 더 남기면 소매가 늘어난다
const WRIST_TWIST := 0.5 # 손목의 비틀림을 아래팔과 나누는 비율

var rig: HumanRig
var upper: int
var lower: int
var hand: int
var tip: int
var _flat: Quaternion # T자로 섰을 때의 손 방향

func _init(human: HumanRig, side: String) -> void:
	rig = human
	upper = rig.id(side + "UpperArm")
	lower = rig.id(side + "LowerArm")
	hand = rig.id(side + "Hand")
	tip = rig.id(side + "MiddleDistal")
	_flat = facing(Vector3(-1 if side == "Right" else 1, 0, 0), Vector3.DOWN).inverse()

## 뻗은 방향과 손바닥 방향으로 회전을 만든다
static func facing(point: Vector3, palm: Vector3) -> Quaternion:
	var x := point.normalized()
	var z := x.cross(palm).normalized()
	return Basis(x, z.cross(x), z).get_rotation_quaternion()

## weight가 0이면 지금 자세 그대로, 1이면 목표에 닿는다
func reach(wrist: Vector3, point: Vector3, palm: Vector3, pole: Vector3, weight: float) -> void:
	if weight < 0.005:
		return
	var hold := rig.turn[hand]
	_bend(rig.spot[hand].lerp(wrist, weight))
	_swivel(pole, weight)
	_turn_hand(hold.slerp(facing(point, palm) * _flat, weight))
	_relax()

## 손의 방향은 두고 손목만 옮긴다
func shift(by: Vector3) -> void:
	var hold := rig.turn[hand]
	_bend(rig.spot[hand] + by)
	_turn_hand(hold)
	_relax()

func _bend(target: Vector3) -> void:
	var s := rig.spot[upper]
	var e := rig.spot[lower]
	var w := rig.spot[hand]
	var a := s.distance_to(e)
	var b := e.distance_to(w)
	var c := clampf(s.distance_to(target), absf(a - b) + 0.01, (a + b) * 0.995)
	var to_s := (s - e).normalized()
	var to_w := (w - e).normalized()
	var now := acos(clampf(to_s.dot(to_w), -1, 1))
	var want := acos(clampf((a * a + b * b - c * c) / (2 * a * b), -1, 1))
	var hinge := to_s.cross(to_w)
	hinge = Vector3.UP if hinge.length_squared() < 1e-6 else hinge.normalized()
	_spin(lower, Quaternion(hinge, want - now))
	_spin(upper, _between((rig.spot[hand] - s).normalized(), (target - s).normalized()))

## 어깨와 손목은 두고 팔꿈치만 돌려 자연스러운 쪽으로 내린다
func _swivel(pole: Vector3, weight: float) -> void:
	var s := rig.spot[upper]
	var axis := (rig.spot[hand] - s).normalized()
	var now := (rig.spot[lower] - s).slide(axis).normalized()
	var want := pole.slide(axis).normalized()
	if now.length_squared() < 0.5 or want.length_squared() < 0.5:
		return
	_spin(upper, Quaternion(axis, atan2(axis.dot(now.cross(want)), now.dot(want)) * weight))

## 비틀림을 사람처럼 나눈다. 위팔은 조금만, 나머지는 아래팔과 손목이 맡는다
func _relax() -> void:
	var over := _twist(rig.local[upper]).slerp(Quaternion.IDENTITY, UPPER_TWIST)
	rig.local[upper] = rig.local[upper] * over.inverse()
	rig.local[lower] = over * rig.local[lower]
	var share := Quaternion.IDENTITY.slerp(_twist(rig.local[hand]), WRIST_TWIST)
	rig.local[lower] = (rig.local[lower] * share).normalized()
	rig.local[hand] = (share.inverse() * rig.local[hand]).normalized()
	rig.refresh(upper)

func _turn_hand(world: Quaternion) -> void:
	rig.local[hand] = (rig.turn_above(hand).inverse() * world).normalized()
	rig.refresh(hand)

func _spin(i: int, world: Quaternion) -> void:
	var up := rig.turn_above(i)
	rig.local[i] = (up.inverse() * world * up * rig.local[i]).normalized()
	rig.refresh(i)

static func _between(a: Vector3, b: Vector3) -> Quaternion:
	return Quaternion.IDENTITY if a.is_equal_approx(b) else Quaternion(a, b)

## 팔의 축(x)을 따라 비틀린 만큼만 떼어 낸다
static func _twist(q: Quaternion) -> Quaternion:
	var s := -1.0 if q.w < 0 else 1.0
	var t := Quaternion(q.x * s, 0, 0, q.w * s)
	return Quaternion.IDENTITY if t.length_squared() < 1e-8 else t.normalized()

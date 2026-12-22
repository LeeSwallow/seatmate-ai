extends RefCounted
## 팔 하나를 푼다. 손이 갈 곳만 정하면 어깨, 팔꿈치, 손목이 사람처럼 따라온다.
## 비틀림을 위팔, 아래팔, 손목에 나눠 소매와 팔꿈치가 꼬이지 않게 한다. 동작을 구울 때와 앱이 돌 때 모두 쓴다.

const Humanoid := preload("humanoid.gd")
const UPPER_TWIST := 0.35 # 위팔에 남길 비틀림. 더 남기면 소매가 늘어난다
const WRIST_TWIST := 0.5 # 손목의 비틀림을 아래팔과 나누는 비율

var body: Humanoid
var upper: int
var lower: int
var hand: int
var tip: int
var flat: Quaternion # T자로 섰을 때의 손 방향을 되돌리는 회전


func _init(humanoid: Humanoid, arm: StringName) -> void:
	body = humanoid
	var s := Humanoid.side(arm)
	upper = body.index[StringName(s + "UpperArm")]
	lower = body.index[StringName(s + "LowerArm")]
	hand = body.index[StringName(s + "Hand")]
	tip = body.index.get(StringName(s + "MiddleDistal"), hand)
	flat = frame(Vector3(-1 if arm == &"right" else 1, 0, 0), Vector3.DOWN).inverse()


## 손가락이 뻗는 방향(point)과 손바닥이 보는 방향(palm)으로 회전을 만든다
static func frame(point: Vector3, palm: Vector3) -> Quaternion:
	var x := point.normalized()
	var z := x.cross(palm)
	z = z.normalized() if z.length_squared() > 1e-8 else x.cross(Vector3.UP).normalized()
	return Basis(x, z.cross(x), z).get_rotation_quaternion()


func aim(point: Vector3, palm: Vector3) -> Quaternion:
	return frame(point, palm) * flat


## weight가 0이면 지금 자세 그대로, 1이면 목표에 닿는다. facing은 손의 방향, pole은 팔꿈치가 향하는 쪽이다
func reach(wrist: Vector3, facing: Quaternion, pole: Vector3, weight: float) -> void:
	if weight < 0.005:
		return
	var hold := body.facing(hand)
	_bend(body.spot(hand).lerp(wrist, weight))
	if pole != Vector3.ZERO:
		_swivel(pole, weight)
	body.set_facing(hand, hold.slerp(facing, weight))
	_relax()


## 손의 방향은 두고 손목만 옮긴다
func shift(by: Vector3) -> void:
	var hold := body.facing(hand)
	_bend(body.spot(hand) + by)
	body.set_facing(hand, hold)
	_relax()


func _bend(target: Vector3) -> void:
	var s := body.spot(upper)
	var e := body.spot(lower)
	var w := body.spot(hand)
	var a := s.distance_to(e)
	var b := e.distance_to(w)
	var c := clampf(s.distance_to(target), absf(a - b) + 0.01, (a + b) * 0.995)
	var to_s := (s - e).normalized()
	var to_w := (w - e).normalized()
	var now := acos(clampf(to_s.dot(to_w), -1, 1))
	var want := acos(clampf((a * a + b * b - c * c) / (2 * a * b), -1, 1))
	var hinge := to_s.cross(to_w)
	hinge = Vector3.UP if hinge.length_squared() < 1e-6 else hinge.normalized()
	body.spin(lower, Quaternion(hinge, want - now))
	var from := (body.spot(hand) - s).normalized()
	var to := (target - s).normalized()
	if from.dot(to) < 0.999999:
		body.spin(upper, Quaternion(from, to))


## 어깨와 손목은 그대로 두고 팔꿈치만 돌려 자연스러운 쪽으로 내린다
func _swivel(pole: Vector3, weight: float) -> void:
	var s := body.spot(upper)
	var axis := (body.spot(hand) - s).normalized()
	var now := (body.spot(lower) - s).slide(axis).normalized()
	var want := pole.slide(axis).normalized()
	if now.length_squared() < 0.5 or want.length_squared() < 0.5:
		return
	body.spin(upper, Quaternion(axis, atan2(axis.dot(now.cross(want)), now.dot(want)) * weight))


static func _twist(q: Quaternion) -> Quaternion:
	var t := Quaternion(-q.x, 0, 0, -q.w) if q.w < 0 else Quaternion(q.x, 0, 0, q.w)
	return Quaternion.IDENTITY if t.length_squared() < 1e-8 else t.normalized()


## 비틀림을 사람처럼 나눈다. 위팔은 조금만, 나머지는 아래팔과 손목이 맡는다
func _relax() -> void:
	var u := body.get_turn(upper)
	var l := body.get_turn(lower)
	var h := body.get_turn(hand)
	var over := _twist(u).slerp(Quaternion.IDENTITY, UPPER_TWIST)
	u = u * over.inverse()
	l = over * l
	var share := Quaternion.IDENTITY.slerp(_twist(h), WRIST_TWIST)
	l = l * share
	h = share.inverse() * h
	body.set_turn(upper, u)
	body.set_turn(lower, l)
	body.set_turn(hand, h)

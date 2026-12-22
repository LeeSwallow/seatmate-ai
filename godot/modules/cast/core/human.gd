extends RefCounted
## 사람 뼈대 하나. 인물마다 키가 달라도 같은 이름과 같은 축을 쓰므로 회전은 그대로 나눠 쓸 수 있다.
## turn은 T자로 선 자세가 0이고 앞이 +Z, 왼쪽이 +X인 회전이다(VRM의 정규화된 뼈와 같다).

const SIDES: Array[String] = ["Left", "Right"]
const FINGERS: Array[String] = ["Index", "Middle", "Ring", "Little"]
const NEED: Array[StringName] = [&"Hips", &"Spine", &"Chest", &"Neck", &"Head",
	&"LeftUpperArm", &"LeftLowerArm", &"LeftHand", &"RightUpperArm", &"RightLowerArm", &"RightHand",
	&"LeftUpperLeg", &"LeftLowerLeg", &"LeftFoot", &"RightUpperLeg", &"RightLowerLeg", &"RightFoot"]

var sk: Skeleton3D
var index: Dictionary[StringName, int] = {}
var size: Dictionary[String, float] = {} # 뼈에서 잰 길이(미터)
var _rest: Dictionary[int, Quaternion] = {}
var _rest_inv: Dictionary[int, Quaternion] = {}
var _up: Dictionary[int, Quaternion] = {}
var _up_inv: Dictionary[int, Quaternion] = {}


func _init(skeleton: Skeleton3D) -> void:
	sk = skeleton
	for i in sk.get_bone_count():
		var name := StringName(sk.get_bone_name(i))
		if String(name).begins_with("J_"):
			continue
		index[name] = i
		var parent := sk.get_bone_parent(i)
		_rest[i] = sk.get_bone_global_rest(i).basis.get_rotation_quaternion()
		_up[i] = sk.get_bone_global_rest(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
		_rest_inv[i] = _rest[i].inverse()
		_up_inv[i] = _up[i].inverse()
	if missing().is_empty():
		_measure()


func missing() -> Array[StringName]:
	return NEED.filter(func(n: StringName) -> bool: return not index.has(n))


func _measure() -> void:
	var at := func(n: StringName) -> Vector3: return sk.get_bone_global_rest(index[n]).origin
	size.hips = at.call(&"Hips").y
	size.joint = at.call(&"LeftUpperLeg").y # 다리가 붙는 높이
	size.joint_x = absf(at.call(&"LeftUpperLeg").x)
	size.thigh = at.call(&"LeftUpperLeg").distance_to(at.call(&"LeftLowerLeg"))
	size.shin = at.call(&"LeftLowerLeg").distance_to(at.call(&"LeftFoot"))
	size.ankle = at.call(&"LeftFoot").y
	size.shoulder = at.call(&"LeftUpperArm").y
	size.arm = at.call(&"LeftUpperArm").distance_to(at.call(&"LeftLowerArm")) + at.call(&"LeftLowerArm").distance_to(at.call(&"LeftHand"))
	size.head = at.call(&"Head").y
	var tip := &"LeftMiddleDistal"
	size.palm = at.call(&"LeftHand").distance_to(at.call(tip)) if index.has(tip) else 0.14


func has(name: StringName) -> bool:
	return index.has(name)


func spot(name: StringName) -> Vector3:
	return sk.get_bone_global_pose(index[name]).origin


func facing(name: StringName) -> Quaternion:
	var i := index[name]
	return (sk.get_bone_global_pose(i).basis.get_rotation_quaternion() * _rest_inv[i]).normalized()


func set_facing(name: StringName, q: Quaternion) -> void:
	var i := index[name]
	var parent := sk.get_bone_parent(i)
	var p := sk.get_bone_global_pose(parent).basis.get_rotation_quaternion() if parent >= 0 else Quaternion.IDENTITY
	sk.set_bone_pose_rotation(i, (p.inverse() * q * _rest[i]).normalized())


func turn(name: StringName) -> Quaternion:
	var i := index[name]
	return (_up[i] * sk.get_bone_pose_rotation(i) * _rest_inv[i]).normalized()


func set_turn(name: StringName, q: Quaternion) -> void:
	var i := index[name]
	sk.set_bone_pose_rotation(i, (_up_inv[i] * q * _rest[i]).normalized())


## 바깥쪽에서 더 돌린다
func add(name: StringName, q: Quaternion) -> void:
	if index.has(name):
		set_turn(name, q * turn(name))


func spin(name: StringName, by: Quaternion) -> void:
	set_facing(name, by * facing(name))


## x 숙이기, y 왼쪽으로 돌기, z 오른쪽으로 기울기(라디안)
static func euler(x: float, y := 0.0, z := 0.0) -> Quaternion:
	return Quaternion(Vector3.RIGHT, x) * Quaternion(Vector3.UP, y) * Quaternion(Vector3.BACK, z)


## 손이 뻗는 방향(point)과 손바닥이 보는 방향(palm)으로 손의 회전을 만든다. T자에서 왼손은 +X로 뻗고 손바닥이 아래다
static func hand_frame(side: String, point: Vector3, palm: Vector3) -> Quaternion:
	var from := _frame(Vector3(1 if side == "Left" else -1, 0, 0), Vector3.DOWN)
	return (_frame(point, palm) * from.inverse()).normalized()


static func _frame(point: Vector3, palm: Vector3) -> Quaternion:
	var x := point.normalized()
	var z := x.cross(palm)
	z = z.normalized() if z.length_squared() > 1e-8 else x.cross(Vector3.UP).normalized()
	return Basis(x, z.cross(x), z).get_rotation_quaternion()


## 팔이나 다리 하나를 목표에 닿게 한다. 두 뼈 길이로 닿을 수 없으면 뻗을 수 있는 데까지만 간다.
## pole은 팔꿈치나 무릎이 향할 쪽. 돌려주는 값은 목표에서 모자란 거리(미터)
func reach(upper: StringName, lower: StringName, end: StringName, target: Vector3, pole: Vector3, weight := 1.0) -> float:
	if weight < 0.002:
		return 0.0
	var hold := facing(end)
	var goal := spot(end).lerp(target, weight)
	var s := spot(upper)
	var a := s.distance_to(spot(lower))
	var b := spot(lower).distance_to(spot(end))
	var line := goal - s
	var c := clampf(line.length(), absf(a - b) + 0.004, (a + b) * 0.998)
	var dir := line.normalized()
	# 팔꿈치 자리: 지금 자리와 pole 사이. pole이 없으면 지금 굽은 쪽을 지킨다
	var bend := (spot(lower) - s).slide(dir)
	bend = bend.normalized() if bend.length() > 0.004 else Vector3.ZERO
	var want := pole.slide(dir).normalized() if pole.length_squared() > 1e-6 else bend
	if bend == Vector3.ZERO or weight >= 0.999 and pole.length_squared() > 1e-6:
		bend = want
	elif pole.length_squared() > 1e-6:
		bend = bend.slerp(want, weight) if bend.dot(want) > -0.98 else want
	if bend == Vector3.ZERO:
		bend = Vector3.DOWN.slide(dir).normalized()
	var x := (a * a - b * b + c * c) / (2 * c)
	var h := sqrt(maxf(a * a - x * x, 0))
	var elbow := s + dir * x + bend * h
	spin(upper, _between(spot(lower) - s, elbow - s))
	spin(lower, _between(spot(end) - spot(lower), s + dir * c - spot(lower)))
	set_facing(end, hold)
	return maxf(0.0, spot(end).distance_to(goal))


static func _between(a: Vector3, b: Vector3) -> Quaternion:
	a = a.normalized()
	b = b.normalized()
	return Quaternion(a, b) if a.dot(b) < 0.9999995 and a.dot(b) > -0.9999 else Quaternion.IDENTITY


## 손목에 몰린 비틀림을 아래팔이 나눠 맡고, 위팔에 남은 비틀림은 아래로 내려 소매가 꼬이지 않게 한다
func share_twist(side: String) -> void:
	var u := StringName(side + "UpperArm")
	var l := StringName(side + "LowerArm")
	var h := StringName(side + "Hand")
	var qu := turn(u)
	var over := _roll(qu).slerp(Quaternion.IDENTITY, 0.35)
	qu = qu * over.inverse()
	var ql := over * turn(l)
	var qh := turn(h)
	var part := Quaternion.IDENTITY.slerp(_roll(qh), 0.5)
	set_turn(u, qu)
	set_turn(l, ql * part)
	set_turn(h, part.inverse() * qh)


static func _roll(q: Quaternion) -> Quaternion:
	var t := Quaternion(q.x, 0, 0, q.w) if q.w >= 0 else Quaternion(-q.x, 0, 0, -q.w)
	return Quaternion.IDENTITY if t.length_squared() < 1e-8 else t.normalized()


## 손 모양. curl은 손가락마다 [첫 마디, 둘째, 셋째, 벌림](라디안), thumb은 [안쪽으로, 굽힘, 끝 굽힘]
func grip(side: String, shape: Dictionary, weight := 1.0) -> void:
	var s := 1.0 if side == "Left" else -1.0
	for f: String in FINGERS:
		var c: Array = shape.get(f, shape.get("all", [0.1, 0.2, 0.1, 0.0]))
		for k in 3:
			var name := StringName(side + f + ["Proximal", "Intermediate", "Distal"][k])
			if not index.has(name):
				continue
			var q := Quaternion(Vector3.BACK, -float(c[k]) * s)
			if k == 0:
				q = Quaternion(Vector3.UP, float(c[3]) * s) * q
			set_turn(name, turn(name).slerp(q, weight))
	var t: Array = shape.get("thumb", [0.35, 0.15, 0.25])
	var parts := {ThumbMetacarpal = Quaternion(Vector3(0.45 * s, 0, 1).normalized(), -float(t[0]) * s), ThumbProximal = Quaternion(Vector3.UP, float(t[1]) * s), ThumbDistal = Quaternion(Vector3.UP, float(t[2]) * s)}
	for n: String in parts:
		var name := StringName(side + n)
		if index.has(name):
			set_turn(name, turn(name).slerp(parts[n], weight))

extends RefCounted
## 손 모양. 손가락마다 [첫 마디, 가운데 마디, 끝마디를 굽히는 각도, 엄지 쪽으로 벌리는 각도]를 갖는다.
## 엄지는 [검지 쪽으로 모으기, 굽히기, 손 옆에 눕히기]이고 넷째 값(손바닥 쪽으로 내리기)은 물건을 쥘 때 쓴다.

const Humanoid := preload("humanoid.gd")
const TOUCH := { from = -0.6, to = 0.9, follow = 0.45, tip = 0.8, skin = 0.006, speed = 30.0 }

var body: Humanoid
var arm: StringName
var sign: float
var bones: Array[int] = []
var chains: Dictionary[StringName, PackedInt32Array] = {}


func _init(humanoid: Humanoid, which: StringName) -> void:
	body = humanoid
	arm = which
	sign = 1.0 if arm == &"right" else -1.0
	for name in Humanoid.digits(arm):
		bones.append(body.index.get(name, -1))
	for f in Humanoid.FINGERS:
		var chain := PackedInt32Array()
		for j in Humanoid.JOINTS:
			chain.append(body.index.get(StringName(Humanoid.side(arm) + f + j), -1))
		chains[f] = chain


func curl(angle: float) -> Quaternion:
	return Quaternion(Vector3.BACK, angle * sign)


func sway(angle: float) -> Quaternion:
	return Quaternion(Vector3.UP, angle * sign)


## 손 모양을 마디 열다섯 개의 회전으로 바꾼다. 엄지는 사람의 편한 손(loose)과 손 옆에 편 엄지를 섞어 시작한다
func shape(grip: Dictionary, loose: Array[Quaternion]) -> Array[Quaternion]:
	var out: Array[Quaternion] = []
	var t: Array = grip.get("thumb", [0.5, 0.08, 0.9])
	var beside: float = t[2] if t.size() > 2 else 0.0
	var down: float = t[3] if t.size() > 3 else 0.0
	for j in 3:
		var q := loose[j].slerp(Quaternion.IDENTITY, beside) if loose.size() > j else Quaternion.IDENTITY
		if j == 0:
			q = Quaternion(Vector3.RIGHT, down) * sway(-float(t[0])) * q
		else:
			q = q * curl(float(t[1]) * (0.6 if j == 1 else 1.0))
		out.append(q)
	for f in Humanoid.FINGERS:
		var v: Array = grip.get(String(f), [0.1, 0.2, 0.1, 0.0])
		out.append(sway(v[3]) * curl(v[0]))
		out.append(curl(v[1]))
		out.append(curl(v[2]))
	return out


## 손끝의 자리. 끝마디 뼈는 손끝보다 안쪽에 있어 조금 더 나아간다
func tip(finger: StringName) -> Vector3:
	var chain := chains[finger]
	var end := body.spot(chain[2])
	var length := end.distance_to(body.spot(chain[1])) * float(TOUCH.tip)
	return end + body.facing(chain[2]) * Vector3(-sign, 0, 0) * length


## 손가락을 더 굽히거나 펴서 손끝이 바닥에서 lift만큼 뜬 곳에 닿는 각도를 찾는다
func touch_angle(finger: StringName, ground: Callable, lift: float) -> float:
	var chain := chains[finger]
	var a := body.get_turn(chain[0])
	var b := body.get_turn(chain[1])
	var lo: float = TOUCH.from
	var hi: float = TOUCH.to
	var want := 0.0
	for i in 7:
		want = (lo + hi) / 2.0
		_bend(chain, a, b, want)
		var p := tip(finger)
		if p.y - float(ground.call(p)) - float(TOUCH.skin) - lift > 0.0:
			lo = want
		else:
			hi = want
	_bend(chain, a, b, 0.0)
	return want


func bend(finger: StringName, angle: float) -> void:
	var chain := chains[finger]
	_bend(chain, body.get_turn(chain[0]), body.get_turn(chain[1]), angle)


func _bend(chain: PackedInt32Array, a: Quaternion, b: Quaternion, angle: float) -> void:
	body.set_turn(chain[0], a * curl(angle))
	body.set_turn(chain[1], b * curl(angle * float(TOUCH.follow)))

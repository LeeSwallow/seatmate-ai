extends SkeletonModifier3D
## 섞은 동작을 뼈에 옮기고, 그 위에 시선, 숨, 감정의 자세를 더한 뒤, 붙들린 손을 제자리로 다시 푼다.
## 골격의 원점은 의자 아래 바닥이고 앞이 +Z다. 의자가 도는 것은 골반을 돌려 나타낸다.

const Humanoid := preload("humanoid.gd")
const Spring := preload("spring.gd")
const ArmSolver := preload("arm_solver.gd")
const Player := preload("motion_player.gd")
const Gaze := preload("gaze.gd")

var player: Player
var gaze: Gaze
var tuning: Dictionary
var body: Humanoid
var rigs: Dictionary[StringName, ArmSolver] = {}
var camera: Node3D # 나의 눈. 없으면 적어 둔 각도로 본다

## 바깥에서 매 프레임 정해 주는 값
var mood := { tilt = 0.0, nod = 0.0, lean = 0.0 }
var pet := { press = 0.0, sway = 0.0 }
var still := false # 움직임 줄이기
var look_weight := 1.0 # 0이면 시선에 따라 고개를 돌리지 않는다(엎드리거나 졸 때)
var gaze_input := { working = false, busy = false, shy = false, look = "work" }
var desk_offset := 0.0 # 본 앱의 책상이 기준(0.745m)보다 높거나 낮은 만큼
var seat_offset := 0.0

var chair_yaw := 0.0
var clock := 0.0
var spent := 0 # 마지막 계산에 걸린 시간(마이크로초)
var on_step: Callable # 시선을 갱신한 뒤 얼굴 쪽에 알린다

var _s: Dictionary[String, Spring] = {}
var _eye := Vector3(0, 1.2, 2)
var _pins: Dictionary = {}
var _look := 1.0
var _eyes: Array[int] = []


func start(p: Player, g: Gaze, humanoid: Humanoid, values: Dictionary) -> void:
	player = p
	gaze = g
	body = humanoid
	tuning = values
	for name: String in ["turn", "body", "chair", "tilt", "nod", "lean"]:
		_s[name] = Spring.new()
	for arm in Humanoid.ARMS:
		rigs[arm] = ArmSolver.new(body, arm)
	for name: StringName in [&"LeftEye", &"RightEye"]:
		if body.has(name):
			_eyes.append(body.index[name])


func _process_modification_with_delta(dt: float) -> void:
	if player == null:
		return
	var began := Time.get_ticks_usec()
	dt = minf(dt, 0.1)
	clock += dt
	player.advance(dt)
	player.evaluate(_pins)
	_write_pose()
	_posture(dt)
	for arm in Humanoid.ARMS:
		_pin_hand(arm)
	_turn_eyes(dt)
	spent = Time.get_ticks_usec() - began


func _write_pose() -> void:
	var sk := body.skeleton
	for name: StringName in body.index:
		var b := body.index[name]
		sk.set_bone_pose_rotation(b, player.pose[b])
	sk.set_bone_pose_position(body.index[&"Hips"], player.hips + Vector3(0, seat_offset, 0))


func _camera_spot() -> Vector3:
	if camera == null or not is_instance_valid(camera) or not camera.is_inside_tree():
		return Vector3.INF
	return body.skeleton.global_transform.affine_inverse() * camera.global_position


func _add(name: StringName, x: float, y := 0.0, z := 0.0) -> void:
	var b: int = body.index.get(name, -1)
	if b < 0:
		return
	var d := Humanoid.euler(x, y, z)
	# 동작이 정한 회전의 바깥쪽에 더한다. 웹 앱과 같은 순서다
	body.set_turn(b, d * body.get_turn(b))


func _posture(dt: float) -> void:
	var cam := _camera_spot()
	var head := body.spot(body.index[&"Head"])
	var to_seat := body.skeleton.global_transform.affine_inverse()
	gaze.update(dt, gaze_input.working, gaze_input.busy, gaze_input.shy, gaze_input.look)
	if on_step.is_valid():
		on_step.call(dt)
	_look += (look_weight - _look) * (1 - exp(-dt * 6.0))
	var aim := gaze.aim(gaze.body_look(), head, to_seat, cam)
	var speed: Dictionary = tuning.speed
	var follow: Dictionary = tuning.follow
	if gaze.held >= follow.head:
		_s.turn.to_num(aim.turn, speed.turn, dt)
	if gaze.held >= follow.body:
		_s.body.to_num(aim.turn, speed.body, dt)
	if gaze.held >= follow.chair:
		_s.chair.to_num(0.0 if gaze_input.working else float(aim.chair), speed.chair, dt)
	var pp: float = pet.press
	_s.tilt.to_num(mood.tilt + pp * pet.sway * tuning.pet.tilt, speed.tilt, dt)
	_s.nod.to_num(float(aim.nod) * _look + mood.nod + pp * tuning.pet.nod, speed.nod, dt)
	_s.lean.to_num(mood.lean, speed.lean, dt)

	var turn := _s.turn.num() * _look
	var tilt := _s.tilt.num()
	var nod := _s.nod.num()
	chair_yaw = _s.chair.num()
	var breath := 0.0 if still else sin(clock * tuning.breath.speed)
	var drift := 0.0 if still else sin(clock * 0.43) * 0.6 + sin(clock * 0.71 + 2) * 0.4

	var hips: int = body.index[&"Hips"]
	var yaw := Quaternion(Vector3.UP, chair_yaw)
	body.skeleton.set_bone_pose_position(hips, yaw * body.skeleton.get_bone_pose_position(hips))
	body.set_turn(hips, yaw * body.get_turn(hips))
	_add(&"Spine", _s.lean.num(), _s.body.num() * 0.28 * _look)
	_add(&"Chest", -breath * tuning.breath.chest, 0, tilt * 0.2)
	_add(&"RightShoulder", 0, 0, -breath * tuning.breath.shoulder)
	_add(&"LeftShoulder", 0, 0, breath * tuning.breath.shoulder)
	_add(&"Neck", nod * 0.4 + breath * tuning.breath.chest, turn * 0.35, tilt * 0.4)
	_add(&"Head", nod * 0.6 + drift * tuning.drift.nod, turn * 0.5 + drift * tuning.drift.turn, tilt * 0.7)


## 책상에 얹은 손은 책상에, 볼에 댄 손은 볼에 남게 팔을 다시 푼다
func _pin_hand(arm: StringName) -> void:
	var rig := rigs[arm]
	var weight := 0.0
	var at := Vector3.ZERO
	var facing := Quaternion.IDENTITY
	var head: int = body.index[&"Head"]
	var head_at := body.spot(head)
	var head_turn := body.facing(head)
	var slide := Quaternion(Vector3.UP, chair_yaw * 0.5) # 의자가 돌면 손은 책상 위에서 절반쯤 따라간다
	for p: Dictionary in _pins[arm]:
		var both: float = p.desk + p.head
		var strong := minf(both, 1.0)
		var next := lerpf(weight, strong, p.weight)
		if strong > 0.004:
			var a := Vector3.ZERO
			var q := Quaternion.IDENTITY
			if p.desk > 0.004:
				a = slide * (p.desk_at + Vector3(0, desk_offset, 0))
				q = slide * p.desk_turn
			if p.head > 0.004:
				var k: float = p.head / both
				a = a.lerp(head_at + head_turn * p.head_at, k) if p.desk > 0.004 else head_at + head_turn * p.head_at
				q = q.slerp(head_turn * p.head_turn, k) if p.desk > 0.004 else head_turn * p.head_turn
			var mix: float = strong * p.weight / maxf(next, 0.0001) if weight > 0.0 else 1.0
			at = at.lerp(a, clampf(mix, 0, 1))
			facing = facing.slerp(q, clampf(mix, 0, 1))
		weight = next
	rig.reach(at, facing, Vector3.ZERO, weight)
	_keep_above(rig)


const EDGE := Vector2(0.03, 0.11)

## 스며드는 도중에 손이 책상에 파묻히면 책상 위로 올린다
func _keep_above(rig: ArmSolver) -> void:
	var w := body.spot(rig.hand)
	var t := body.spot(rig.tip)
	var over := smoothstep(EDGE.x, EDGE.y, maxf(w.z, t.z))
	var top: float = float(tuning.desk) + desk_offset
	var lift := maxf(maxf(top + 0.016 - w.y, top + 0.006 - t.y), 0) * over
	if lift > 0.0015:
		rig.shift(Vector3(0, lift, 0))


func _turn_eyes(dt: float) -> void:
	if _eyes.is_empty():
		return
	var head: int = body.index[&"Head"]
	var to_seat := body.skeleton.global_transform.affine_inverse()
	var want := gaze.spot(gaze.current, to_seat, _camera_spot())
	_eye = _eye.lerp(want, 1 - exp(-dt * float(tuning.follow.eye)))
	var turned := body.facing(head)
	var limit: Dictionary = tuning.eyes
	for b in _eyes:
		var d := turned.inverse() * (_eye - body.spot(b))
		var yaw := atan2(d.x, d.z) + gaze.jitter.x
		var pitch := atan2(-d.y, Vector2(d.x, d.z).length()) + gaze.jitter.y
		var left := b == _eyes[0]
		var most: float = limit.outer if (yaw > 0) == left else limit.inner
		var top := deg_to_rad(float(limit.range))
		var x := clampf(yaw / top, -1, 1) * deg_to_rad(most)
		var y := clampf(pitch / top, -1, 1) * deg_to_rad(float(limit.down if pitch > 0 else limit.up))
		body.set_turn(b, Quaternion(Vector3.UP, x) * Quaternion(Vector3.RIGHT, y))

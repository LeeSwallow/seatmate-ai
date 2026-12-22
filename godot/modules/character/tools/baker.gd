extends RefCounted
## 동작의 원본(motions_src/*.json)을 뼈의 회전으로 굽는다.
## 원본에는 "몇 초에 손을 어디에 둔다"만 적는다. 팔꿈치, 손목, 손가락 마디는 여기서 풀고,
## 스프링으로 이어 사람처럼 출발하고 멈추게 한다. 자세한 형식은 docs/modules/character.md에 있다.

const Humanoid := preload("../core/humanoid.gd")
const Spring := preload("../core/spring.gd")
const ArmSolver := preload("../core/arm_solver.gd")
const HandShape := preload("../core/hand_shape.gd")
const Mocap := preload("mocap.gd")

const STEP := 1.0 / 60.0
const FPS := 24.0
const WARM := 2.5 # 첫 자세가 자리 잡는 시간
const SEAT := Vector3(0, 0.605, -0.0134) # 앉았을 때 골반의 자리. 웹 앱의 SEAT_HEIGHT와 같다
const DESK := 0.745
const DESK_EDGE := [0.03, 0.11] # 이보다 앞이면 책상이 없다
const DESK_WRIST := 0.016 # 바닥에서 이만큼은 떠 있어야 손이 파묻히지 않는다
const DESK_TIP := 0.008
const APART := 0.075 # 두 손이 몸 한가운데에서 떨어져 있는 거리
const KEYBOARD := { x = 0.0, z = 0.44, width = 0.36, depth = 0.125, height = 0.0195, edge = 0.012 }
const MOUSE := { x = -0.265, z = 0.42, width = 0.06, depth = 0.104, height = 0.032 }
const SPEED := { nod = 7.0, turn = 6.5, tilt = 7.0, lean = 6.0, lift = 6.0, curl = 6.0, twist = 4.5, side = 5.0, shrug_r = 9.0, shrug_l = 9.0, sway_x = 4.0, sway_y = 4.0, sway_z = 4.0 }
const TYPE := { burst = [0.6, 1.9], gap = [0.25, 0.85], key = [0.085, 0.185], press = 0.16, reach = 0.03, speed = 14.0, lift = 0.013, fingers = [0.4, 0.3, 0.2, 0.1] }

var body: Humanoid
var library: Dictionary # 손이 갈 곳(hands), 손 모양(grips), 도구(props)
var mocap: Mocap
var rigs: Dictionary[StringName, ArmSolver] = {}
var hands: Dictionary[StringName, HandShape] = {}
var loose: Dictionary[StringName, Array] = {} # 편한 손의 엄지
var notes: PackedStringArray = [] # 굽는 동안 발견한 문제

# 한 동작을 굽는 동안의 상태
var _src: Dictionary
var _keys: Array[Dictionary]
var _springs: Dictionary[StringName, Spring]
var _goals: Dictionary[StringName, Dictionary]
var _arms: Dictionary[StringName, Array]
var _fingers: Dictionary[StringName, Array]
var _core: Array[Spring]
var _led: Dictionary[StringName, Spring]
var _pins: Dictionary[StringName, Dictionary]
var _touch: Dictionary[StringName, Dictionary]
var _typist: Dictionary
var _length: float
var _loop: bool


func _init(skeleton: Skeleton3D, source_dir: String, clip_file: String) -> void:
	body = Humanoid.new(skeleton)
	library = JSON.parse_string(FileAccess.get_file_as_string(source_dir.path_join("_library.json")))
	mocap = Mocap.new(clip_file)
	for arm in Humanoid.ARMS:
		rigs[arm] = ArmSolver.new(body, arm)
		hands[arm] = HandShape.new(body, arm)
		var thumb: Array[Quaternion] = []
		for j in Humanoid.THUMB:
			thumb.append(mocap.sample("idle", String(arm) + j, 0.0))
		loose[arm] = thumb


# ---- 원본 읽기 ----

func _vec(v: Variant) -> Vector3:
	return Vector3(v[0], v[1], v[2])


## 이름, 고친 값({from, ...}), 반대쪽 손(mirror:이름)을 모두 손의 목표 하나로 바꾼다
func goal(value: Variant) -> Dictionary:
	if value is String:
		var name: String = value
		if name.begins_with("mirror:"):
			return mirror(goal(name.trim_prefix("mirror:")))
		if not library.hands.has(name):
			notes.append("%s: 손의 자리 '%s'이 없다" % [_src.get("id", "?"), name])
			return goal("rest_right")
		return (library.hands[name] as Dictionary).duplicate(true)
	var out: Dictionary = goal(value.from) if value.has("from") else {}
	out.merge(value, true)
	return out


static func mirror(h: Dictionary) -> Dictionary:
	var out := h.duplicate(true)
	for k: String in ["wrist", "point", "palm", "pole", "at"]:
		if out.has(k):
			out[k] = [-float(out[k][0]), out[k][1], out[k][2]]
	return out


func _grip(name: Variant, arm: StringName) -> Array[Quaternion]:
	if name is String and (name as String).begins_with("mocap:"):
		var p := (name as String).split(":") # mocap:기록:팔:시각
		var out: Array[Quaternion] = []
		for bone in Humanoid.digits(arm):
			var part := String(bone).trim_prefix(Humanoid.side(arm))
			var q: Variant = mocap.sample(p[1], p[2] + part, float(p[3]))
			var turn: Quaternion = q if q != null else Quaternion.IDENTITY
			out.append(turn if p[2] == String(arm) else Mocap.flip(turn))
		return out
	var grip: Dictionary = name if name is Dictionary else library.grips.get(name, library.grips.rest)
	if grip.has("from"):
		var base: Dictionary = (library.grips[grip.from] as Dictionary).duplicate(true)
		base.merge(grip, true)
		grip = base
	var thumb: Array[Quaternion] = []
	thumb.assign(loose[arm])
	return hands[arm].shape(grip, thumb)


## 열쇠를 채널마다 "그 시각까지 적힌 마지막 값"으로 편다
func _expand(src: Dictionary) -> void:
	_keys = []
	var now: Dictionary = (library.bases[src.get("base", "rest")] as Dictionary).duplicate(true)
	now.t = -WARM
	now.speed = 1.0
	if not _loop: # 되풀이하는 동작은 첫 열쇠(0초)가 마지막 열쇠에서 이어진다
		_keys.append(now.duplicate(true))
	for k: Dictionary in src.get("keys", []):
		now.erase("clip")
		now.erase("move")
		now.speed = 1.0
		now.merge(k, true)
		_keys.append(now.duplicate(true))
	if not _loop and src.get("back", true):
		var end: Dictionary = (library.bases[src.get("base", "rest")] as Dictionary).duplicate(true)
		end.t = _length - float(src.get("tail", 0.7))
		end.speed = 1.0
		_keys.append(end)
	if _keys.is_empty():
		_keys.append(now.duplicate(true))


func _key_at(t: float) -> int:
	var found := 0
	for i in _keys.size():
		if float(_keys[i].t) <= t + 1e-6:
			found = i
	return found


func _prev(i: int) -> int:
	return i - 1 if i > 0 else (_keys.size() - 1 if _loop else 0)


func _num(i: int, name: String) -> float:
	return float(_keys[i].get(name, 0.0))


# ---- 바닥 ----

func ground(p: Vector3) -> float:
	var top := 0.0
	if _src.get("base", "rest") == "type" or _src.get("keyboard", false):
		var u := absf(p.x - KEYBOARD.x) - KEYBOARD.width / 2
		var v := absf(p.z - KEYBOARD.z) - KEYBOARD.depth / 2
		top = maxf(top, KEYBOARD.height * maxf(0, 1 - maxf(maxf(u, v), 0) / KEYBOARD.edge))
		u = (p.x - MOUSE.x) / (MOUSE.width / 2)
		v = (p.z - MOUSE.z) / (MOUSE.depth / 2)
		top = maxf(top, MOUSE.height * sqrt(maxf(0, 1 - u * u - v * v)))
	for s: Array in _src.get("surfaces", []): # [x, z, 너비, 깊이, 높이]
		if absf(p.x - s[0]) < s[2] / 2 and absf(p.z - s[1]) < s[3] / 2:
			top = maxf(top, s[4])
	return DESK + top


func _keep_above(rig: ArmSolver) -> void:
	var w := body.spot(rig.hand)
	var t := body.spot(rig.tip)
	var over := smoothstep(DESK_EDGE[0], DESK_EDGE[1], maxf(w.z, t.z))
	var lift := maxf(maxf(ground(w) + DESK_WRIST - w.y, ground(t) + DESK_TIP - t.y), 0) * over
	if lift > 0.001:
		rig.shift(Vector3(0, lift, 0))


## 사람 기록은 어깨가 더 넓은 몸에서 나왔다. 두 손이 겹치지 않게 벌린다
func _keep_apart(rig: ArmSolver, arm: StringName, weight: float) -> void:
	var out := -1.0 if arm == &"right" else 1.0
	var chest: int = body.index[&"Chest"]
	var turned := body.facing(chest)
	var hand := (body.spot(rig.hand) + body.spot(rig.tip)) * 0.5
	var short := (APART - (turned.inverse() * (hand - body.spot(chest))).x * out) * weight
	if short > 0.001:
		rig.shift(turned * Vector3(short * out, 0, 0))


# ---- 되풀이하는 움직임 ----

func _wiggle(ch: String, t: float) -> Vector3:
	var sum := Vector3.ZERO
	for w: Dictionary in _src.get("wiggles", []):
		if w.ch != ch:
			continue
		var from: float = w.get("from", -INF if _loop else 0.0)
		var to: float = w.get("to", INF if _loop else _length)
		if t < from or t > to:
			continue
		var fade: float = w.get("fade", 0.2)
		var k := 1.0
		if from > -INF:
			k = clampf((t - from) / fade, 0, 1) * clampf((to - t) / fade, 0, 1)
			k = smoothstep(0, 1, k)
		var hz: float = w.get("hz", 1.0)
		if _loop and from == -INF:
			hz = roundf(hz * _length) / _length # 처음과 끝이 이어지게 한다
		var x := TAU * hz * (t - (from if from > -INF else 0.0)) + float(w.get("phase", 0.0))
		var v := 0.0
		match w.get("shape", "sin"):
			"sin": v = sin(x)
			"half": v = 0.5 - 0.5 * cos(x) # 0에서 1 사이
			"tap": v = pow(maxf(0, sin(x)), 3) # 짧게 들었다 놓는다
			"noise": v = (sin(x) + sin(2 * x + 1.7) * 0.6 + sin(3 * x + 4.1) * 0.4) / 2.0
			"saw": v = fposmod(x / TAU, 1.0) if fposmod(x / TAU, 1.0) < 0.86 else (1.0 - fposmod(x / TAU, 1.0)) / 0.14 * 0.86
		var axis: Vector3 = _vec(w.axis) if w.has("axis") else Vector3(1, 0, 0)
		sum += axis * float(w.amp) * v * k
	return sum


# ---- 타자 ----

func _plan_typing() -> void:
	_typist = {}
	if not _src.has("typing"):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(_src.typing.get("seed", 1))
	var pace: float = _src.typing.get("pace", 1.0)
	var hits: Array = []
	var t := 0.15
	while t < _length - 0.5:
		var stop := minf(t + rng.randf_range(TYPE.burst[0], TYPE.burst[1]), _length - 0.3)
		while t < stop:
			var arm: StringName = Humanoid.ARMS[rng.randi() % 2]
			var roll := rng.randf()
			var finger := &"Index"
			for i in 4:
				roll -= TYPE.fingers[i]
				if roll < 0:
					finger = Humanoid.FINGERS[i]
					break
			hits.append({ t = t, arm = arm, finger = finger, aim = (rng.randf() - 0.5) * TYPE.reach })
			t += rng.randf_range(TYPE.key[0], TYPE.key[1]) / pace
		t += rng.randf_range(TYPE.gap[0], TYPE.gap[1]) / pace
	_typist = { hits = hits, right = Spring.new(), left = Spring.new() }


func _typing_reach(arm: StringName, t: float) -> float:
	if _typist.is_empty():
		return 0.0
	var aim := 0.0
	for h: Dictionary in _typist.hits:
		if h.arm == arm and h.t <= fposmod(t, _length):
			aim = h.aim
	return (_typist[arm] as Spring).to_num(aim, TYPE.speed, STEP)


func _press(arm: StringName, finger: StringName, t: float) -> float:
	var lift := 0.0
	for h: Dictionary in _typist.get("hits", []):
		var x := (fposmod(t, _length) - float(h.t)) / float(TYPE.press)
		if h.arm == arm and h.finger == finger and x >= 0 and x < 1:
			lift = maxf(lift, sin(PI * x) * TYPE.lift)
	for tap: Dictionary in _src.get("taps", []): # 손가락 두드리기: { hand, finger, at: [초...], lift, time }
		if tap.hand == arm and tap.finger == finger:
			for at: float in tap.at:
				var x := (fposmod(t, _length) - at) / float(tap.get("time", 0.2))
				if x >= 0 and x < 1:
					lift = maxf(lift, sin(PI * x) * float(tap.get("lift", 0.02)))
	return lift


# ---- 굽기 ----

func bake(src: Dictionary) -> Animation:
	_src = src
	_length = float(src.length)
	_loop = src.get("loop", false)
	_expand(src)
	_reset()
	_plan_typing()
	var additive: bool = src.layer == "additive"
	var parts: Array = src.get("parts", Humanoid.PARTS[src.layer])
	var bones := Humanoid.bones_in(parts)
	var anim := Animation.new()
	anim.length = _length
	anim.loop_mode = Animation.LOOP_LINEAR if _loop else Animation.LOOP_NONE
	var tracks: Dictionary = {}
	for name: StringName in bones:
		var i := anim.add_track(Animation.TYPE_ROTATION_3D)
		anim.track_set_path(i, NodePath("%%GeneralSkeleton:%s" % name))
		tracks[name] = i
	var hips := -1
	if parts.has("hips"):
		hips = anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(hips, NodePath("%GeneralSkeleton:Hips"))
	var pins: Dictionary = {}
	if not additive:
		for arm in Humanoid.ARMS:
			if parts.has(String(arm)):
				pins[arm] = { desk_at = [], desk_turn = [], desk = [], head_at = [], head_turn = [], head = [] }

	var start := -WARM - (_length if _loop else 0.0)
	var frames := int(round(_length * FPS))
	var next := 0
	var steps := int(round((_length - start) / STEP))
	for s in steps + 1:
		var t := start + s * STEP
		_step(t)
		while next <= frames and t >= next / FPS - STEP * 0.5:
			var at := minf(next / FPS, _length)
			for name: StringName in bones:
				var b: int = body.index[name]
				var q := body.skeleton.get_bone_pose_rotation(b)
				if additive:
					q = body.rest_inv[b] * body.get_turn(b) * body.rest[b]
				anim.rotation_track_insert_key(tracks[name], at, q)
			if hips >= 0:
				anim.position_track_insert_key(hips, at, body.skeleton.get_bone_pose_position(body.index[&"Hips"]) / body.skeleton.motion_scale)
			for arm: StringName in pins:
				_record_pin(pins[arm], arm, at)
			next += 1
	for arm: StringName in pins:
		_write_pins(anim, String(arm), pins[arm])
	return anim


func _reset() -> void:
	body.skeleton.reset_bone_poses()
	_springs = {}
	for name: String in SPEED:
		var s := Spring.new()
		s.snap(Vector4(_num(0, name), 0, 0, 0))
		_springs[name] = s
	_core = []
	for i in 5:
		_core.append(Spring.new(Vector4(0, 0, 0, 1)))
	for arm in Humanoid.ARMS:
		_goals[arm] = { wrist = Spring.new(), point = Spring.new(), palm = Spring.new(), pole = Spring.new(), fresh = true }
		var list: Array[Spring] = []
		for i in 3:
			list.append(Spring.new())
		_arms[arm] = list
		var digits: Array[Spring] = []
		for i in 15:
			digits.append(Spring.new())
		_fingers[arm] = digits
		_led[arm] = Spring.new(Vector4(1, 0, 0, 0))
		_pins[arm] = { desk = Spring.new(), head = Spring.new() }
		_touch[arm] = { on = Spring.new() }
		for f in Humanoid.FINGERS:
			_touch[arm][f] = Spring.new()


func _step(t: float) -> void:
	if _loop:
		t = fposmod(t, _length)
	var i := _key_at(t)
	var key := _keys[i]
	var pace: float = key.get("speed", 1.0)
	var c: Dictionary = {}
	for name: StringName in _springs:
		c[name] = _springs[name].to_num(_target(i, name, t), SPEED[name] * pace, STEP) + _wiggle(name, t).x

	# 골반과 다리
	var hips: int = body.index[&"Hips"]
	var stand: bool = _src.get("posture", "") == "standing"
	var from := body.skeleton.get_bone_rest(hips).origin if stand else SEAT
	body.skeleton.set_bone_pose_position(hips, from + Vector3(c.sway_x, c.sway_y, c.sway_z))
	body.set_turn(hips, Quaternion.IDENTITY)
	_legs(stand)

	# 몸통과 고개. 나누는 비율은 웹 앱(character.ts)과 같다
	var turns: Array[Quaternion] = [
		Humanoid.euler(c.lean, c.twist, c.side),
		Humanoid.euler(c.curl * 0.6, c.twist * 0.3, c.tilt * 0.2 + c.side * 0.4),
		Humanoid.euler(c.curl * 0.4),
		Humanoid.euler(c.nod * 0.4 - c.lift, c.turn * 0.4, c.tilt * 0.4 - c.side * 0.5),
		Humanoid.euler(c.nod * 0.6, c.turn * 0.6, c.tilt * 0.7 - c.side * 0.4),
	]
	var clip: Dictionary = key.get("clip", {})
	var clip_at := float(clip.get("from", 0.0)) + t - float(key.t)
	for k in 5:
		var move: Variant = null
		if not clip.is_empty() and float(clip.get("head", 0.0)) > 0:
			move = mocap.change(clip.name, String(Humanoid.CORE[k]).to_camel_case(), clip_at, clip.get("from", 0.0), clip.get("loop", false))
		var want := Quaternion.IDENTITY.slerp(move, clip.head) if move != null else Quaternion.IDENTITY
		body.set_turn(body.index[Humanoid.CORE[k]], turns[k] * _core[k].to_turn(want, 13.0, STEP))
	body.set_turn(body.index[&"RightShoulder"], Humanoid.euler(0, 0, -c.shrug_r))
	body.set_turn(body.index[&"LeftShoulder"], Humanoid.euler(0, 0, c.shrug_l))

	for arm in Humanoid.ARMS:
		_arm(arm, i, t, clip, clip_at, pace)


## 채널의 목표. move를 적으면 앞 열쇠의 값에서 그 시간(초) 동안 천천히 옮겨 간다
func _target(i: int, name: String, t: float) -> float:
	var v := _num(i, name)
	var move: float = _keys[i].get("move", 0.0)
	if move > 0:
		v = lerpf(_num(_prev(i), name), v, smoothstep(0, 1, clampf((t - float(_keys[i].t)) / move, 0, 1)))
	return v


func _legs(stand: bool) -> void:
	for s: String in ["Left", "Right"]:
		var out := 1.0 if s == "Left" else -1.0
		var hip := body.spot(body.index[StringName(s + "UpperLeg")])
		var thigh := body.skeleton.get_bone_rest(body.index[StringName(s + "LowerLeg")]).origin.length()
		var shin := body.skeleton.get_bone_rest(body.index[StringName(s + "Foot")]).origin.length()
		var ankle := body.skeleton.get_bone_global_rest(body.index[StringName(s + "Foot")]).origin.y
		var target := Vector3(hip.x + out * 0.012, ankle, 0.02 if out > 0 else -0.02) if stand else Vector3(out * 0.085, ankle, 0.37)
		var d := target - hip
		var l := clampf(d.length(), absf(thigh - shin) + 0.01, (thigh + shin) * 0.999)
		var a := acos(clampf((thigh * thigh + l * l - shin * shin) / (2 * thigh * l), -1, 1))
		var dir := d.normalized()
		var bend := dir.cross(Vector3.BACK).normalized() # 무릎은 앞과 위로 굽는다
		var knee := hip + dir.rotated(bend, a) * thigh
		body.set_facing(body.index[StringName(s + "UpperLeg")], Quaternion(Vector3.DOWN, (knee - hip).normalized()))
		body.set_facing(body.index[StringName(s + "LowerLeg")], Quaternion(Vector3.DOWN, (target - knee).normalized()))
		body.set_facing(body.index[StringName(s + "Foot")], Quaternion.IDENTITY)


## 자리, 몸, 머리 기준으로 적은 손의 목표를 골격 좌표로 바꾼다. 이때 골격의 원점은 의자 아래 바닥이다
func _locate(g: Dictionary, arm: StringName) -> Dictionary:
	var turned := Quaternion.IDENTITY
	var origin := Vector3.ZERO
	if g.space == "head":
		turned = body.facing(body.index[&"Head"])
		origin = body.spot(body.index[&"Head"])
	elif g.space == "chest": # 몸이 숙이면 손도 따라간다
		turned = body.facing(body.index[&"UpperChest"])
		origin = body.spot(body.index[&"UpperChest"])
	var point := turned * _vec(g.point)
	var palm := turned * _vec(g.palm)
	var wrist: Vector3
	if g.has("tip"): # 손목 대신 손끝이나 펜촉이 닿을 곳을 적은 목표
		var offset := _vec(library.tips[g.tip])
		if arm == &"left":
			offset.x = -offset.x
		wrist = turned * _vec(g.at) + origin - rigs[arm].aim(point, palm) * offset
	else:
		wrist = turned * _vec(g.wrist) + origin
	return { wrist = wrist, point = point, palm = palm, pole = _vec(g.pole) }


func _arm(arm: StringName, i: int, t: float, clip: Dictionary, clip_at: float, pace: float) -> void:
	var rig := rigs[arm]
	var key := _keys[i]
	var own: bool = not clip.is_empty() and (clip.get("arms", []) as Array).has(String(arm))
	var from := (("left" if arm == &"right" else "right") if clip.get("mirror", false) else String(arm))
	var read := func(name: String) -> Variant:
		if not own:
			return null
		var q: Variant = mocap.sample(clip.name, from + name, clip_at, clip.get("loop", false))
		return Mocap.flip(q) if q != null and from != String(arm) else q
	# 먼저 사람의 기록이나 편한 팔을 얹고, 그 위에서 손이 갈 곳으로 팔을 푼다
	var names: Array[String] = ["UpperArm", "LowerArm", "Hand"]
	for k in 3:
		var q: Variant = read.call(names[k])
		if q == null:
			q = mocap.sample("idle", String(arm) + names[k], 0.0)
		body.set_turn([rig.upper, rig.lower, rig.hand][k], (_arms[arm][k] as Spring).to_turn(q, 13.0 if own else 8.0, STEP))
	var led := clampf(_led[arm].to_num(0.0 if own else 1.0, 8.0, STEP), 0, 1)

	var g := goal(key[arm])
	var want := _locate(g, arm)
	var move: float = key.get("move", 0.0)
	if move > 0:
		var past := _locate(goal(_keys[_prev(i)][arm]), arm)
		var k := smoothstep(0, 1, clampf((t - float(key.t)) / move, 0, 1))
		for part: String in want:
			want[part] = (past[part] as Vector3).lerp(want[part], k)
	var state := _goals[arm]
	var goal_now: Dictionary = {}
	for part: String in ["wrist", "point", "palm", "pole"]:
		var s: Spring = state[part]
		if state.fresh:
			s.snap_vec(want[part])
		goal_now[part] = s.to_vec(want[part], 8.0 * pace, STEP)
	state.fresh = false
	var wrist: Vector3 = goal_now.wrist + _wiggle("%s.wrist" % arm, t)
	wrist.x += _typing_reach(arm, t)
	if g.has("apart"): # 두 손을 벌렸다 모으는 움직임
		wrist -= (goal_now.palm as Vector3).normalized() * _wiggle("apart", t).x
	var facing := rig.aim(goal_now.point, goal_now.palm)
	var twist := _wiggle("%s.turn" % arm, t) # 손목을 까딱이거나 흔든다. 축은 손 기준이다
	if twist.length() > 1e-5:
		facing = facing * Quaternion(twist.normalized(), twist.length())
	rig.reach(wrist, facing, goal_now.pole, led)
	if own and (clip.arms as Array).size() == 2:
		_keep_apart(rig, arm, 1 - led)
	if not g.get("free", false) and _src.get("posture", "") != "standing":
		_keep_above(rig)

	var grip := _grip(key.get("grip_" + arm, key.get("grip", "rest")), arm)
	var digits := Humanoid.digits(arm)
	for k in 15:
		var q: Variant = read.call(String(digits[k]).trim_prefix(Humanoid.side(arm))) if clip.get("fingers", true) else null
		body.set_turn(body.index[digits[k]], (_fingers[arm][k] as Spring).to_turn(q if q != null else grip[k], (13.0 if own else 8.0) * maxf(pace, 1.0), STEP))
	for f in Humanoid.FINGERS:
		var curl := _wiggle("%s.%s" % [arm, f], t).x
		if absf(curl) > 1e-5:
			hands[arm].bend(f, curl)
	var on := clampf((_touch[arm].on as Spring).to_num(1.0 if g.get("touch", false) and not own else 0.0, 8.0, STEP), 0, 1)
	for f in Humanoid.FINGERS:
		var angle := hands[arm].touch_angle(f, ground, _press(arm, f, t)) if on > 0.01 else 0.0
		hands[arm].bend(f, (_touch[arm][f] as Spring).to_num(angle * on, 30.0, STEP))

	_pins[arm].desk_now = clampf((_pins[arm].desk as Spring).to_num(1.0 if g.space == "desk" and not own else 0.0, 9.0 * pace, STEP), 0, 1)
	_pins[arm].head_now = clampf((_pins[arm].head as Spring).to_num(1.0 if g.space == "head" and not own else 0.0, 9.0 * pace, STEP), 0, 1)


# ---- 손이 닿아 있는 곳 ----
# 고개를 돌리거나 숨을 쉬어도 책상에 얹은 손은 책상에, 볼에 댄 손은 볼에 남아야 한다.
# 그래서 손의 자리를 책상 기준과 머리 기준으로 따로 적어 두고, 앱이 돌 때 그 자리로 팔을 다시 푼다.

func _record_pin(p: Dictionary, arm: StringName, _at: float) -> void:
	var rig := rigs[arm]
	var at := body.spot(rig.hand)
	var turn := body.facing(rig.hand)
	var head: int = body.index[&"Head"]
	var undo := body.facing(head).inverse()
	(p.desk_at as Array).append(at)
	(p.desk_turn as Array).append(turn)
	(p.desk as Array).append(_pins[arm].desk_now)
	(p.head_at as Array).append(undo * (at - body.spot(head)))
	(p.head_turn as Array).append(undo * turn)
	(p.head as Array).append(_pins[arm].head_now)


func _write_pins(anim: Animation, arm: String, p: Dictionary) -> void:
	for space: String in ["desk", "head"]:
		var weights: Array = p[space]
		if weights.max() < 0.02:
			continue
		var at := anim.add_track(Animation.TYPE_POSITION_3D)
		var turn := anim.add_track(Animation.TYPE_ROTATION_3D)
		var weight := anim.add_track(Animation.TYPE_BLEND_SHAPE)
		for i: int in [at, turn, weight]:
			anim.track_set_path(i, NodePath("IK:%s_%s" % [arm, space]))
			anim.track_set_enabled(i, false) # 보통의 AnimationPlayer로 틀어도 경고가 나지 않게 한다
		for k in weights.size():
			var t := minf(k / FPS, _length)
			anim.position_track_insert_key(at, t, p[space + "_at"][k])
			anim.rotation_track_insert_key(turn, t, p[space + "_turn"][k])
			anim.blend_shape_track_insert_key(weight, t, weights[k])

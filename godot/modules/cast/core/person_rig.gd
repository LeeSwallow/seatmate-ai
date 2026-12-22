extends SkeletonModifier3D
## 인물의 몸을 움직인다. 자세(손발이 갈 곳) → 불러온 동작 → 몸짓 → 시선 → 숨 → 닿는 곳 맞추기 순서로 쌓는다.
## 뼈대의 원점은 바닥이고 앞이 +Z다. 의자와 책상의 높이는 place로 받는다.

signal gesture_finished(id: String)

const Human := preload("human.gd")
const BLEND := 0.75

var human: Human
var data: Dictionary # data/postures.json
var place := { seat = 0.44, desk = 0.745, desk_front = 0.16 }
var fit := { seat_pad = 0.085, tip = 0.022, finger = 0.0065, palm = 0.014, sole = 0.0 }
var style := { tempo = 1.0, amplitude = 1.0, breath = 1.0, sway = 1.0, lean = 0.0, tilt = 0.0, nod = 0.0 }
var look := Vector3.INF # 볼 곳(뼈대 기준). INF면 정면
var look_weight := 1.0
var eyes_offset := Vector2.ZERO # 눈만 살짝 비킨다(라디안)
var speaking := 0.0 # 말하는 동안 0..1. 고개와 손이 조금 더 움직인다
var detail := 0 # 0: 모두, 1: 손가락과 접촉 보정을 뺀다, 2: 멈춘 자세에 숨만
var clock := 0.0
var spent := 0
var shortage := { left_foot = 0.0, right_foot = 0.0, left_hand = 0.0, right_hand = 0.0 }

var posture := ""
var _old := ""
var _mix := 1.0
var _gesture := ""
var _gesture_at := 0.0
var _clip: Animation
var _clip_at := 0.0
var _clip_out := false
var _clip_weight := 0.0
var _clip_loop := false
var _tracks: Array[Dictionary] = []
var _yaw := 0.0
var _pitch := 0.0
var _seed := 0.0


func start(h: Human, postures: Dictionary, measured: Dictionary, person_style: Dictionary) -> void:
	human = h
	data = postures
	fit.merge(measured, true)
	style.merge(person_style, true)
	_seed = randf() * 100.0


func stand_or_sit(id: String, fade := true) -> bool:
	if not data.postures.has(id):
		return false
	if id != posture:
		_old = posture if fade else ""
		_mix = 0.0 if fade and posture != "" else 1.0
		posture = id
	return true


func gesture(id: String) -> bool:
	if not data.gestures.has(id):
		return false
	_gesture = id
	_gesture_at = 0.0
	return true


## 동작 모듈이 만든 Animation을 그대로 얹는다. 트랙은 %GeneralSkeleton:뼈 회전과 IK:right_desk 같은 손 자리다
func play_clip(anim: Animation, looped := false) -> void:
	_clip = anim
	_clip_at = 0.0
	_clip_out = false
	_clip_loop = looped or anim != null and anim.loop_mode != Animation.LOOP_NONE
	_tracks.clear()
	if anim == null:
		return
	for i in anim.get_track_count():
		var path := String(anim.track_get_path(i))
		var name := path.get_slice(":", 1)
		if path.begins_with("IK:"):
			_tracks.append({ i = i, pin = name, type = anim.track_get_type(i) })
		elif anim.track_get_type(i) == Animation.TYPE_ROTATION_3D and human.has(name):
			_tracks.append({ i = i, bone = human.index[StringName(name)], name = StringName(name) })


func stop_clip() -> void:
	_clip_out = true


func clip_playing() -> bool:
	return _clip != null


func _process_modification_with_delta(dt: float) -> void:
	if human == null or posture == "":
		return
	var began := Time.get_ticks_usec()
	dt = minf(dt, 0.1)
	clock += dt * float(style.tempo)
	_mix = minf(1.0, _mix + dt / BLEND)
	var k := smoothstep(0.0, 1.0, _mix)
	var now: Dictionary = data.postures[posture]
	var was: Dictionary = data.postures.get(_old, now)
	if k >= 1.0:
		was = now
	_core(was, now, k)
	_play_clip(dt)
	var g := _gesture_step(dt)
	_gaze(was, now, k, g, dt)
	_legs(was, now, k)
	_arms(was, now, k, g)
	spent = Time.get_ticks_usec() - began


static func _num(a: Dictionary, b: Dictionary, k: float, key: String, base := 0.0) -> float:
	return lerpf(float(a.get(key, base)), float(b.get(key, base)), k)


func _hips(p: Dictionary) -> Vector3:
	var over: float = human.size.hips - human.size.joint
	if p.base == "seat":
		return Vector3(0, float(place.seat) + float(fit.seat_pad) + over, 0)
	# 서서 굽히면 엉덩이가 뒤로 빠져야 발이 넘어지지 않는 자리에 남는다
	var bend := maxf(0.0, float(p.get("lean", 0.0)))
	return Vector3(0, float(human.size.hips) - 0.008 - bend * 0.03, -0.20 * sin(bend))


func _core(was: Dictionary, now: Dictionary, k: float) -> void:
	var h := human
	for name: StringName in h.index:
		h.sk.set_bone_pose_rotation(h.index[name], h.sk.get_bone_rest(h.index[name]).basis.get_rotation_quaternion())
	var sway := sin(clock * 0.55 + _seed) * float(style.sway)
	var shift := _num(was, now, k, "weight_shift") * sway
	var at := _hips(was).lerp(_hips(now), k)
	at.y -= sin(k * PI) * 0.02 if was.base != now.base else 0.0
	h.sk.set_bone_pose_position(h.index[&"Hips"], at + Vector3(shift, -absf(shift) * 0.10, 0))
	var lean := _num(was, now, k, "lean") + float(style.lean)
	var breath := sin(clock * 1.5 + _seed) * float(style.breath)
	var seated := lerpf(1.0 if was.base == "seat" else 0.0, 1.0 if now.base == "seat" else 0.0, k)
	# 서서 깊이 숙일 때는 등을 말지 않고 엉덩이에서 접는다
	var fold := smoothstep(0.25, 0.6, lean) * (1.0 - seated)
	h.set_turn(&"Hips", Human.euler(-0.05 * seated + lean * lerpf(0.25, 0.66, fold), 0, shift * 0.9))
	h.set_turn(&"Spine", Human.euler(0.05 * seated + lean * lerpf(0.35, 0.18, fold), 0, -shift * 1.4))
	h.set_turn(&"Chest", Human.euler(lean * lerpf(0.25, 0.10, fold) - breath * 0.008, 0, 0))
	if h.has(&"UpperChest"):
		h.set_turn(&"UpperChest", Human.euler(lean * lerpf(0.15, 0.06, fold) - breath * 0.006, 0, 0))
	for s: String in Human.SIDES:
		var x := 1.0 if s == "Left" else -1.0
		h.set_turn(StringName(s + "Shoulder"), Quaternion(Vector3.BACK, (breath * 0.010 - 0.05) * x))
		h.set_turn(StringName(s + "UpperArm"), Quaternion(Vector3.BACK, -1.22 * x))


# ---- 불러온 동작 ----

func _play_clip(dt: float) -> void:
	if _clip == null:
		return
	_clip_at += dt * float(style.tempo)
	if _clip_loop:
		_clip_at = fmod(_clip_at, maxf(_clip.length, 0.01))
	elif _clip_at >= _clip.length - 0.35:
		_clip_out = true
	_clip_weight = move_toward(_clip_weight, 0.0 if _clip_out else 1.0, dt / 0.35)
	if _clip_out and _clip_weight <= 0.0:
		_clip = null
		_tracks.clear()
		return
	var w := smoothstep(0.0, 1.0, _clip_weight)
	var legs := ["Hips", "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes", "RightUpperLeg", "RightLowerLeg", "RightFoot", "RightToes"]
	for t: Dictionary in _tracks:
		if t.has("bone") and not String(t.name) in legs:
			var q := human.sk.get_bone_pose_rotation(t.bone)
			human.sk.set_bone_pose_rotation(t.bone, q.slerp(_clip.rotation_track_interpolate(t.i, _clip_at), w))


## 동작이 책상이나 머리에 붙여 둔 손. 이 사람의 책상 높이와 머리 자리로 옮겨 돌려준다
func _clip_pins(side: String) -> Dictionary:
	var out := {}
	if _clip == null:
		return out
	for t: Dictionary in _tracks:
		if not t.has("pin") or not String(t.pin).begins_with(side.to_lower()):
			continue
		var space := String(t.pin).get_slice("_", 1)
		if not out.has(space):
			out[space] = { weight = 0.0 }
		match int(t.type):
			Animation.TYPE_POSITION_3D: out[space].at = _clip.position_track_interpolate(t.i, _clip_at)
			Animation.TYPE_ROTATION_3D: out[space].turn = _clip.rotation_track_interpolate(t.i, _clip_at)
			_: out[space].weight = float(_clip.value_track_interpolate(t.i, _clip_at) if t.type == Animation.TYPE_VALUE else _clip.bezier_track_interpolate(t.i, _clip_at) if t.type == Animation.TYPE_BEZIER else _clip.blend_shape_track_interpolate(t.i, _clip_at))
	return out


func _clip_moves(side: String) -> float:
	for t: Dictionary in _tracks:
		if t.get("name", &"") == StringName(side + "UpperArm"):
			return smoothstep(0.0, 1.0, _clip_weight)
	return 0.0


# ---- 짧은 몸짓 ----

func _gesture_step(dt: float) -> Dictionary:
	if _gesture == "":
		return {}
	_gesture_at += dt * float(style.tempo)
	var g: Dictionary = data.gestures[_gesture]
	if _gesture_at >= float(g.length):
		var id := _gesture
		_gesture = ""
		gesture_finished.emit.call_deferred(id)
		return {}
	var size := float(style.amplitude)
	var out := { nod = 0.0, tilt = 0.0, lean = 0.0 }
	if g.has("head"):
		out.nod = _curve(g.head, 1) * size
		out.tilt = _curve(g.head, 2) * size
	if g.has("lean"):
		var l := _curve(g.lean, 1) * size
		human.add(&"Spine", Human.euler(l * 0.6))
		human.add(&"Chest", Human.euler(l * 0.4))
	for s: String in ["right", "left"]:
		if g.has(s):
			var hold: Array = g.hold
			out[s] = g[s]
			out[s + "_weight"] = smoothstep(0.0, float(hold[0]), _gesture_at) * (1.0 - smoothstep(float(hold[1]), float(g.length) - 0.05, _gesture_at))
	return out


func _curve(keys: Array, column: int) -> float:
	for i in range(1, keys.size()):
		if _gesture_at < float(keys[i][0]):
			var a: Array = keys[i - 1]
			var b: Array = keys[i]
			return lerpf(a[column], b[column], smoothstep(float(a[0]), float(b[0]), _gesture_at))
	return float(keys[-1][column])


# ---- 시선 ----

func _gaze(was: Dictionary, now: Dictionary, k: float, g: Dictionary, dt: float) -> void:
	var h := human
	var head := h.spot(&"Head")
	var yaw := 0.0
	var pitch := 0.0
	if look != Vector3.INF:
		var d := look - (head + Vector3(0, 0.06, 0.03))
		yaw = atan2(d.x, d.z)
		pitch = atan2(-d.y, Vector2(d.x, d.z).length())
	# 몸은 천천히, 고개는 조금 빨리 따라간다. 뒤쪽은 끝까지 돌리지 않는다
	var want_yaw := clampf(yaw, -1.35, 1.35) * look_weight
	var want_pitch := clampf(pitch, -0.6, 0.75) * look_weight
	var follow := 1.0 - exp(-dt * 5.0 * float(style.tempo))
	_yaw = lerp(_yaw, want_yaw, follow)
	_pitch = lerp(_pitch, want_pitch, follow)
	var talk := speaking * float(style.amplitude)
	var nod := _num(was, now, k, "nod") * (1.0 - 0.7 * look_weight) + float(style.nod) + float(g.get("nod", 0.0)) + sin(clock * 5.1) * 0.022 * talk + sin(clock * 0.8 + _seed) * 0.010
	var tilt := _num(was, now, k, "tilt") + float(style.tilt) + float(g.get("tilt", 0.0)) + sin(clock * 2.3) * 0.020 * talk + sin(clock * 0.47 + _seed) * 0.012
	var lean := _num(was, now, k, "lean") + float(style.lean)
	h.add(&"Spine", Human.euler(0, _yaw * 0.10, 0))
	h.add(&"Chest", Human.euler(0, _yaw * 0.12, 0))
	h.add(&"Neck", Human.euler(_pitch * 0.30 + nod * 0.4 - lean * 0.45, _yaw * 0.26, tilt * 0.4))
	h.add(&"Head", Human.euler(_pitch * 0.45 + nod * 0.6 - lean * 0.45, _yaw * 0.34, tilt * 0.6))
	if detail > 1 or look == Vector3.INF:
		return
	var turned := h.facing(&"Head")
	for s: String in Human.SIDES:
		var eye := StringName(s + "Eye")
		if not h.has(eye):
			continue
		var d := turned.inverse() * (look - h.spot(eye))
		var ex := atan2(d.x, d.z) + eyes_offset.x
		var ey := atan2(-d.y, Vector2(d.x, d.z).length()) + eyes_offset.y
		var inner := (ex < 0) == (s == "Left")
		# 눈동자가 눈 밖으로 나가지 않는 각도. 만화 눈은 조금만 돌아도 크게 보인다
		h.set_turn(eye, Quaternion(Vector3.UP, clampf(ex * 0.42, -0.21, 0.21) * (0.8 if inner else 1.0)) * Quaternion(Vector3.RIGHT, clampf(ey * 0.35, -0.12, 0.13)))


# ---- 다리와 팔 ----

func _legs(was: Dictionary, now: Dictionary, k: float) -> void:
	var h := human
	var hips := h.sk.get_bone_pose_position(h.index[&"Hips"])
	for s: String in Human.SIDES:
		var x := 1.0 if s == "Left" else -1.0
		var spots: Array[Vector3] = []
		for p: Dictionary in [was, now]:
			var y: float = h.size.ankle + float(fit.sole)
			if p.base == "seat":
				# 무릎이 직각보다 조금 펴지는 자리. 의자가 높으면 다리가 닿는 데까지 앞으로 낸다
				spots.append(Vector3((h.size.joint_x + 0.022) * x, y, h.size.thigh * 0.93 + (0.02 if s == "Left" else -0.03)))
			else:
				spots.append(Vector3((h.size.joint_x + 0.004) * x, y, 0.012 if s == "Left" else -0.012))
		var at := spots[0].lerp(spots[1], k)
		var left := h.reach(StringName(s + "UpperLeg"), StringName(s + "LowerLeg"), StringName(s + "Foot"), at, Vector3(0.10 * x, 0.6, 1))
		shortage[s.to_lower() + "_foot"] = left
		h.set_facing(StringName(s + "Foot"), Human.euler(0, 0.10 * x))
	if hips.y <= 0:
		push_warning("골반이 바닥 아래에 있다")


func _goal(spec: Dictionary, side: String) -> Dictionary:
	var w: Array = spec.wrist
	var at := Vector3(w[0], w[1], w[2])
	var point := Vector3(spec.point[0], spec.point[1], spec.point[2])
	var palm := Vector3(spec.palm[0], spec.palm[1], spec.palm[2])
	var pole := Vector3(spec.pole[0], spec.pole[1], spec.pole[2])
	var turn := Human.hand_frame(side, point, palm)
	var arm: float = human.size.arm / 0.434 # 자세를 적을 때의 팔 길이
	match String(spec.space):
		"desk":
			at.y += float(place.desk)
			at.z += float(place.desk_front) - 0.16
		"head":
			var q := human.facing(&"Head")
			at = human.spot(&"Head") + q * at
			turn = q * turn
		"body":
			# 어깨 가운데에서 잰 자리. 팔이 길면 그만큼 멀어진다
			var mid := (human.spot(&"LeftUpperArm") + human.spot(&"RightUpperArm")) * 0.5
			var q := Quaternion.IDENTITY.slerp(human.facing(&"Chest"), 0.7)
			at = mid + q * (at * arm)
			turn = q * turn
	var amp := float(style.amplitude)
	var t := clock
	match String(spec.get("move", "")):
		"write":
			var line := fmod(t * 0.35, 1.0)
			var pause := smoothstep(0.0, 0.1, sin(t * 0.31 + _seed) + 0.75)
			at += Vector3(lerpf(0.035, -0.045, line) + sin(t * 9.0) * 0.0035 * pause, 0.0015 * sin(t * 7), sin(t * 13.0) * 0.003 * pause)
		"type":
			at.y += 0.003 * sin(t * 11 + (0.0 if side == "Left" else 2.0))
		"wave":
			turn = Quaternion(Vector3.BACK, sin(t * 7) * 0.22 * amp) * turn
		"explain":
			at += Vector3(sin(t * 1.7), sin(t * 2.3 + 1), sin(t * 1.3)) * 0.022 * amp * (0.35 + speaking)
			turn = Quaternion(Vector3.BACK, sin(t * 1.9) * 0.14 * amp) * turn
	return { at = at, turn = turn, pole = pole, desk = spec.space == "desk", grip = spec.get("grip", "rest"), touch = spec.get("touch", ""), move = spec.get("move", "") }


func _arms(was: Dictionary, now: Dictionary, k: float, g: Dictionary) -> void:
	for s: String in Human.SIDES:
		var key := s.to_lower()
		var u := StringName(s + "UpperArm")
		var l := StringName(s + "LowerArm")
		var e := StringName(s + "Hand")
		var free := _clip_moves(s) # 불러온 동작이 이 팔을 쓰는 만큼 자세의 손을 놓는다
		var a := _goal(was[key], s)
		var b := _goal(now[key], s) if k < 1.0 or was != now else a
		var at: Vector3 = a.at.lerp(b.at, k)
		at.y += sin(k * PI) * 0.05 if k < 1.0 else 0.0 # 옮기는 동안 책상을 스치지 않게 든다
		var turn: Quaternion = a.turn.slerp(b.turn, k)
		var pole: Vector3 = a.pole.lerp(b.pole, k)
		var gw := float(g.get(key + "_weight", 0.0))
		var c := {}
		if gw > 0.0:
			c = _goal(g[key], s)
			at = at.lerp(c.at, gw)
			turn = turn.slerp(c.turn, gw)
			pole = pole.lerp(c.pole, gw)
		var hold := human.facing(e)
		var left := human.reach(u, l, e, at, pole, 1.0 - free)
		human.set_facing(e, hold.slerp(turn, 1.0 - free))
		shortage[key + "_hand"] = left if free < 0.01 else 0.0
		var pins := _clip_pins(s)
		for space: String in pins:
			var p: Dictionary = pins[space]
			var w: float = p.weight * free
			if w < 0.01 or not p.has("at"):
				continue
			var q := human.facing(&"Head")
			var to: Vector3 = p.at + Vector3(0, float(place.desk) - 0.745, 0) if space == "desk" else human.spot(&"Head") + q * p.at
			var kept := human.facing(e)
			human.reach(u, l, e, to, Vector3.ZERO, w)
			human.set_facing(e, kept.slerp(p.turn if space == "desk" else q * p.turn, w))
		human.share_twist(s)
		if detail > 0:
			continue
		if free < 0.99:
			var grips: Dictionary = data.grips
			human.grip(s, grips[a.grip], 1.0 - free)
			if k > 0.0 and a.grip != b.grip:
				human.grip(s, grips[b.grip], k * (1.0 - free))
			if gw > 0.0:
				human.grip(s, grips[c.grip], gw * (1.0 - free))
			if b.move == "type" and speaking < 0.5:
				_tap(s)
		# 책상에 닿는 손: 가장 낮은 손가락 마디가 책상에 딱 닿게 손목을 올리거나 내린다
		var touching: float = maxf((1.0 - k) * float(a.desk), k * float(b.desk)) * (1.0 - gw) * (1.0 - free)
		for space: String in pins:
			if space == "desk":
				touching = maxf(touching, float(pins[space].weight) * free)
		if touching > 0.5:
			_settle(s, smoothstep(0.5, 1.0, touching))
		else:
			_clear(s)


func _tap(side: String) -> void:
	for i in 4:
		var beat := maxf(0.0, sin(clock * (7.0 + i * 0.9) + i * 1.9 + (0.0 if side == "Left" else 1.1)) - 0.6)
		human.add(StringName(side + Human.FINGERS[i] + "Proximal"), Quaternion(Vector3.BACK, -beat * 0.35 * (1.0 if side == "Left" else -1.0)))


## 손에서 가장 낮은 곳. 마디마다 살의 두께를 더해 잰다
func lowest(side: String) -> float:
	var low := human.spot(StringName(side + "Hand")).y - float(fit.palm)
	for f: String in Human.FINGERS:
		var mid := StringName(side + f + "Intermediate")
		var last := StringName(side + f + "Distal")
		if not human.has(last):
			continue
		low = minf(low, human.spot(mid).y - float(fit.finger))
		low = minf(low, human.spot(last).y - float(fit.finger))
		var along := human.facing(last) * Vector3(1 if side == "Left" else -1, 0, 0)
		low = minf(low, human.spot(last).y + along.y * float(fit.tip) - float(fit.finger) * 0.8)
	return low


func _move_wrist(side: String, by: float) -> void:
	var e := StringName(side + "Hand")
	human.reach(StringName(side + "UpperArm"), StringName(side + "LowerArm"), e, human.spot(e) + Vector3(0, by, 0), Vector3.ZERO)


func _settle(side: String, weight: float) -> void:
	for i in 2:
		var gap := lowest(side) - float(place.desk)
		if absf(gap) < 0.0006:
			break
		_move_wrist(side, -gap * weight)


## 책상 위를 지나는 손이 책상에 파묻히지 않게 한다
func _clear(side: String) -> void:
	var at := human.spot(StringName(side + "Hand"))
	if at.z < float(place.desk_front) or at.y > float(place.desk) + 0.25 or at.y < float(place.desk) - 0.12 or posture.begins_with("stand") and posture != "stand_desk":
		return
	var under := float(place.desk) + 0.004 - lowest(side)
	if under > 0:
		_move_wrist(side, under)

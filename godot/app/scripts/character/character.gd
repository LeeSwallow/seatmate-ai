extends Node3D
## 하린의 몸. 무엇을 할지는 상태 머신들이 정하고, 여기서는 그 결과를 뼈와 얼굴에 옮긴다. (웹 character/character.ts)
## 이 노드는 자리(seat)의 자식이다. 책상, 의자, 시선의 좌표가 모두 자리 기준이라 표의 숫자를 그대로 쓴다.

const Data := preload("../core/data.gd")
const Machine := preload("../core/machine.gd")
const Spring := preload("../core/spring.gd")
const ArmRig := preload("arm_rig.gd")
const DeskMap := preload("desk_map.gd")
const Face := preload("face.gd")
const HandRig := preload("hand_rig.gd")
const HumanRig := preload("human_rig.gd")
const Minds := preload("minds.gd")
const MotionLibrary := preload("motion_library.gd")
const Mouth := preload("mouth.gd")
const Stroke := preload("stroke.gd")

const SEAT_HEIGHT := 0.605
const SIDES: Array[String] = ["Right", "Left"]
const PARTS: Array[String] = ["UpperArm", "LowerArm", "Hand"]
const CORE: Array[String] = ["Spine", "Chest", "Neck", "Head"]
const FACE_KEYS: Array[String] = ["happy", "angry", "sad", "relaxed", "surprised", "smirk", "grin", "pout", "soft"]

var emotion := "neutral"
var still := false # 움직임을 줄인 화면
var pet_press := 0.0
var pet_sway := 0.0 # 손이 머리 가운데에서 옆으로 벗어난 만큼(-1~1)
var pet_dip := 0.0 # 아래로 벗어난 만큼
var pet_comfort := 0.0 # 손을 얹은 동안 편안해진 정도(stroke.gd의 Comfort)
var model: Node3D
var chair: Node3D # 하린이 몸을 돌릴 때 같이 돈다
var camera: Camera3D
var fake_talk := false # 소리 없이 입만 움직인다. 음성을 끈 때

var activity := Minds.activity()
var gaze: Minds.Gaze
var gestures := Minds.Gestures.new()
var typist := Minds.Typist.new()
var mouth := Mouth.new()
var motions := MotionLibrary.new()
var face: Face
var skeleton: Skeleton3D
var rig: HumanRig
var cost_us := 0.0 # 자세를 푸는 데 든 시간. 검증용

var _pose: Dictionary = Data.of("poses")
var _m: Dictionary = Data.of("motion")
var _emotions: Dictionary = Data.of("emotions")
var _blink: Machine
var _s := {} # tilt, nod, lean, turn, body, chair, lift
var _led := { Right = Spring.new(1), Left = Spring.new(1) }
var _landed := { Right = Spring.new(1), Left = Spring.new(1) }
var _arms := {}
var _fingers := {}
var _goals := {}
var _rigs := {}
var _hands := {}
var _core: Array[Spring.Turn] = []
var _face := {}
var _calm := 0.0
var _blush := 0.0
var _blush_material: StandardMaterial3D
var _clock := 0.0
var _handed := -1e9
var _eye := Vector3.ZERO
var _spring_bones: Node

func setup(body: Node3D, looks: Dictionary) -> void:
	model = body
	add_child(model)
	skeleton = model.find_child("GeneralSkeleton")
	_spring_bones = model.find_child("secondary")
	var player := model.find_child("AnimationPlayer") as AnimationPlayer
	player.active = false # 표정은 Face가 직접 움직인다
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		m.extra_cull_margin = 0.5
	rig = HumanRig.new(skeleton)
	gaze = Minds.Gaze.new(looks)
	face = Face.new(model.find_child("Face"))
	for k in ["tilt", "nod", "lean", "turn", "body", "chair", "lift"]:
		_s[k] = Spring.new()
	for k in FACE_KEYS + ["blink"]:
		_face[k] = 0.0
	for i in CORE.size():
		_core.append(Spring.Turn.new())
	for side in SIDES:
		_rigs[side] = ArmRig.new(rig, side)
		_hands[side] = HandRig.new(rig, side)
		_arms[side] = [Spring.Turn.new(), Spring.Turn.new(), Spring.Turn.new()]
		_fingers[side] = _grip(side, _pose.rest).map(func(q): return Spring.Turn.new(q))
		_goals[side] = { wrist = Spring.Move.new(), point = Spring.Move.new(), palm = Spring.Move.new(), pole = Spring.Move.new() }
	_blink = Machine.new("blink", "눈 깜빡임", "open", {
		open = { label = "뜸", on = { BLINK = "shut" }, after = { time = _m.BLINK.open, to = "shut" } },
		shut = { label = "감음", after = { time = _m.BLINK.shut, to = "open" } },
	})
	activity.changed.connect(func(_from, to, _by):
		gaze.machine.send("WORK" if to == "working" else "FACE")
		if to == "working":
			gestures.machine.send("STOP"))
	var hips := skeleton.get_bone_global_rest(skeleton.find_bone("Hips")).origin
	position = Vector3(0, SEAT_HEIGHT - hips.y, -0.02)
	_add_blush()
	_eye = _viewer()
	for i in 90: # 처음 자세를 잡는 동안 머리카락이 튀지 않게 미리 움직여 둔다
		_solve(1.0 / 30)

func talking() -> bool:
	return activity.at(["talking", "answering"])

func play(gesture: String, force := false) -> void:
	if activity.state == "working":
		return
	if gesture in _pose.hand_rest.gestures:
		if not force and _clock - _handed < _pose.hand_rest.gap:
			return
		_handed = _clock
	gestures.play(gesture)

func _process(dt: float) -> void:
	var begun := Time.get_ticks_usec()
	_solve(minf(dt, 0.1))
	cost_us = lerpf(cost_us, Time.get_ticks_usec() - begun, 0.05)

func _solve(dt: float) -> void:
	_clock += dt
	var mood: Dictionary = _emotions[emotion]
	activity.update(dt)
	gestures.machine.update(dt)
	gaze.update(dt, mood.get("away", 0.0) > 0.4, talking() or gestures.machine.state == "play", typist.machine.at(["burst", "gap"]))
	var working := activity.state == "working"
	typist.update(dt, working and gaze.machine.state == "screen")
	var pose: Dictionary = (_pose.browsing if typist.machine.state == "read" else _pose.typing) if working else _pose.gestures[gestures.current]
	_move_body(dt, pose, working)
	_move_face(dt, working)

# ---------- 몸 ----------
func _bone(name: String, x := 0.0, y := 0.0, z := 0.0) -> void:
	rig.local[rig.id(name)] = _xyz(x, y, z)

## three.js의 오일러는 XYZ 차례다. 고도의 기본은 YXZ라 직접 곱한다
static func _xyz(x: float, y: float, z: float) -> Quaternion:
	return Quaternion(Vector3.RIGHT, x) * Quaternion(Vector3.UP, y) * Quaternion(Vector3.BACK, z)

func _grip(side: String, pose: Dictionary) -> Array:
	var now := gestures.current
	if side == "Right" and _pose.grips.has(now) and pose == _pose.gestures[now]:
		var g: Dictionary = _pose.grips[now]
		var from: String = str(g.arm).capitalize()
		return HandRig.DIGITS.map(func(d):
			var q: Variant = motions.sample(g.name, from + d, g.time)
			if q == null: return Quaternion.IDENTITY
			return q if from == side else Quaternion(q.x, -q.y, -q.z, q.w))
	return _hands[side].shape(_pose.hands[pose.hand], func(bone):
		var q: Variant = motions.sample("idle", bone, 0)
		return q if q != null else Quaternion.IDENTITY)

## 자리, 몸, 머리 기준으로 적은 손의 목표를 자리 좌표로 바꾼다
func _locate(h: Dictionary) -> Array[Vector3]:
	var turned := Quaternion(Vector3.UP, _s.chair.value * (0.5 if h.space == "desk" else 1.0))
	var origin := Vector3.ZERO
	if h.space == "head":
		turned = rig.turn[rig.id("Head")]
		origin = rig.spot[rig.id("Head")]
	return [turned * Data.v3(h.wrist) + origin, turned * Data.v3(h.point), turned * Data.v3(h.palm), Quaternion(Vector3.UP, _s.chair.value) * Data.v3(h.pole)]

func _move_body(dt: float, pose: Dictionary, working: bool) -> void:
	var speed: Dictionary = _m.SPEED
	var mood: Dictionary = _emotions["neutral" if working else emotion]
	var aim := gaze.body()
	if gaze.held >= _m.FOLLOW.head: _s.turn.to(aim.turn, speed.turn, dt)
	if gaze.held >= _m.FOLLOW.body: _s.body.to(aim.turn, speed.body, dt)
	if gaze.held >= _m.FOLLOW.chair: _s.chair.to(0.0 if working else aim.chair, speed.chair, dt)
	_s.tilt.to(mood.get("tilt", 0.0) + pet_press * pet_sway * _m.PET.tilt, speed.tilt, dt)
	_s.nod.to(aim.nod + mood.get("nod", 0.0) + pet_press * (_m.PET.nod + pet_dip * _m.PET.dip) + Stroke.melt(_calm) * _m.PET.sink, speed.nod, dt)
	_s.lean.to(pose.lean + mood.get("lean", 0.0), speed.lean, dt)
	_s.lift.to(pose.lean * 0.8 if gestures.current in _pose.lifted else 0.0, speed.lean, dt)
	rotation.y = _s.chair.value
	if chair:
		chair.rotation.y = _s.chair.value
	rig.root = transform

	var breath := 0.0 if still else sin(_clock * _m.BREATH.speed)
	var drift := 0.0 if still else sin(_clock * 0.43) * 0.6 + sin(_clock * 0.71 + 2) * 0.4
	var nod_beat := 0.0 if still else gestures.beat("nod")
	var shake_beat := 0.0 if still else gestures.beat("shake")
	var turn: float = _s.turn.value
	var tilt: float = _s.tilt.value
	var nod: float = _s.nod.value
	_bone("Spine", _s.lean.value, _s.body.value * 0.28)
	_bone("Chest", -breath * _m.BREATH.chest, 0, tilt * 0.2)
	_bone("RightShoulder", 0, 0, -breath * _m.BREATH.shoulder)
	_bone("LeftShoulder", 0, 0, breath * _m.BREATH.shoulder)
	_bone("Neck", nod * 0.4 - _s.lift.value + breath * _m.BREATH.chest + nod_beat, turn * 0.35 + shake_beat, tilt * 0.4)
	_bone("Head", nod * 0.6 + drift * _m.DRIFT.nod, turn * 0.5 + drift * _m.DRIFT.turn, tilt * 0.7)
	for leg in SIDES:
		_bone(leg + "UpperLeg", -1.5)
		_bone(leg + "LowerLeg", 1.5)

	# 사람 모션: 몸짓에 정해진 것이 먼저이고, 없으면 말할 때의 고갯짓을 쓴다
	var clip: Dictionary = pose.get("clip", {})
	var at: float = gestures.machine.time
	if clip.is_empty() and talking() and not working and gestures.current == "none":
		clip = _pose.talk_clip
		at = activity.time
	at += clip.get("from", 0.0)
	for i in CORE.size():
		var move := Quaternion.IDENTITY
		if not clip.is_empty() and not still:
			move = Quaternion.IDENTITY.slerp(motions.change(clip.name, CORE[i], at, clip.from, clip.get("loop", false)), clip.head)
		var id := rig.id(CORE[i])
		rig.local[id] = rig.local[id] * _core[i].to(move, speed.clip, dt)
	rig.refresh()

	for side in SIDES:
		var own: bool = not clip.is_empty() and side.to_lower() in clip.arms
		var arm: ArmRig = _rigs[side]
		var pace: float = speed.clip if own else speed.arm
		# 먼저 사람 모션을 얹고, 그 위에서 손이 갈 곳으로 팔을 푼다
		for i in PARTS.size():
			var q: Variant = _read(clip, side, PARTS[i], at) if own else null
			if q == null:
				q = motions.sample("idle", side + PARTS[i], 0)
			rig.local[rig.id(side + PARTS[i])] = _arms[side][i].to(q if q != null else _arms[side][i].value, pace, dt)
		rig.refresh(arm.upper)
		var led: float = _led[side].to(0.0 if own else 1.0, speed.arm, dt)
		_guide(arm, side, pose, led, dt)
		if clip.get("arms", []).size() == 2:
			_keep_apart(arm, side, 1 - led)
		_keep_above(arm)

		var grip := _grip(side, pose)
		for k in HandRig.DIGITS.size():
			var q: Variant = _read(clip, side, HandRig.DIGITS[k], at) if own and clip.get("fingers", true) else null
			rig.local[_hands[side].ids[k]] = _fingers[side][k].to(q if q != null else grip[k], pace, dt)
		rig.refresh(arm.hand)
		var landed: float = _landed[side].to(1.0 if pose[side.to_lower()].get("touch", false) and not own else 0.0, speed.arm, dt)
		_hands[side].touch(func(tip: Vector3): return DeskMap.ground_at(tip.x, tip.z),
			func(finger: String): return typist.press(side, finger) * _m.TOUCH.lift, clampf(landed, 0, 1), dt)

func _read(clip: Dictionary, side: String, part: String, at: float) -> Variant:
	var mirror: bool = clip.get("mirror", false)
	var from := ("Left" if side == "Right" else "Right") if mirror else side
	var q: Variant = motions.sample(clip.name, from + part, at, clip.get("loop", false))
	return Quaternion(q.x, -q.y, -q.z, q.w) if q != null and mirror else q

## 목표가 바뀌어도 손이 순간이동하지 않게, 몸 기준 좌표에서 스프링으로 따라간다
func _guide(arm: ArmRig, side: String, pose: Dictionary, led: float, dt: float) -> void:
	var goal := _locate(pose[side.to_lower()])
	var undo := rig.root.affine_inverse()
	var g: Dictionary = _goals[side]
	var omega: float = _m.SPEED.arm
	var wrist: Vector3 = rig.root * g.wrist.to(undo * goal[0], omega, dt)
	var point: Vector3 = rig.root.basis * g.point.to(undo.basis * goal[1], omega, dt)
	var palm: Vector3 = rig.root.basis * g.palm.to(undo.basis * goal[2], omega, dt)
	var pole: Vector3 = rig.root.basis * g.pole.to(undo.basis * goal[3], omega, dt)
	wrist.x += typist.reach[side].value
	if pose.has("pulse"):
		wrist -= palm.normalized() * pose.pulse.size * (0.5 - 0.5 * cos(gestures.machine.time * pose.pulse.speed))
	arm.reach(wrist, point, palm, pole, clampf(led, 0, 1))

## 손이 책상에 파묻히면 책상 위로 올린다
func _keep_above(arm: ArmRig) -> void:
	var w := rig.spot[arm.hand]
	var t := rig.spot[arm.tip]
	var over := smoothstep(_m.DESK_REST.edge[0], _m.DESK_REST.edge[1], maxf(w.z, t.z))
	var lift := maxf(maxf(DeskMap.ground_at(w.x, w.z) + _m.DESK_REST.wrist - w.y, DeskMap.ground_at(t.x, t.z) + _m.DESK_REST.tip - t.y), 0) * over
	if lift > 0.001:
		arm.shift(Vector3(0, lift, 0))

## 사람 모션은 어깨가 더 넓은 몸에서 나왔다. 두 손이 겹치지 않게 제 쪽으로 벌린다
func _keep_apart(arm: ArmRig, side: String, weight: float) -> void:
	var out := -1.0 if side == "Right" else 1.0
	var chest := rig.id("Chest")
	var middle := (rig.spot[arm.hand] + rig.spot[arm.tip]) * 0.5
	var short: float = _m.APART - (rig.turn[chest].inverse() * (middle - rig.spot[chest])).x * out
	if short * weight > 0.001:
		arm.shift(rig.turn[chest] * Vector3(short * weight * out, 0, 0))

# ---------- 얼굴 ----------
func _viewer() -> Vector3:
	return get_parent_node_3d().global_transform.affine_inverse() * camera.global_position if camera and is_inside_tree() else Vector3(-0.6, 1.2, 1.2)

func _move_face(dt: float, working: bool) -> void:
	var mood: Dictionary = _emotions[emotion]
	var at: Variant = gaze.look().at
	var target := _viewer() if at == null else Data.v3(at) + Vector3(typist.scan if gaze.current == "work" else 0.0, 0, 0)
	_eye = _eye.lerp(target, 1 - exp(-dt * _m.FOLLOW.eye))
	_aim_eyes()
	rig.apply()

	_blink.update(dt)
	var speed: float = _m.FADE.startle if emotion == "surprised" else _m.FADE.face
	var caught := gaze.machine.state == "caught"
	_calm = lerpf(_calm, pet_comfort, 1 - exp(-dt * _m.FADE.face)) if pet_press > 0.0 else maxf(0.0, _calm - _m.PET.fade * dt)
	var melt := 0.0 if working or caught or emotion != "neutral" else Stroke.melt(_calm) # 손길에 마음을 놓으면 눈을 감고 웃는다
	for key in FACE_KEYS:
		var want: float = (0.8 if key == "soft" else 0.0) if caught else 0.0 if working else mood.face.get(key, 0.0)
		if key == "soft":
			want = maxf(want, melt * _m.PET.smile)
		_face[key] = lerpf(_face[key], want, 1 - exp(-dt * speed))
	_face.blink = lerpf(_face.blink, 0.0 if working else maxf(mood.face.get("blink", 0.0), melt * _m.PET.eyes), 1 - exp(-dt * _m.FADE.sleepy))
	var lids := sin(PI * minf(1, _blink.time / _m.BLINK.shut)) ** 0.5 if _blink.state == "shut" else 0.0
	mouth.update(dt)
	var shown := _face.duplicate()
	shown.blink = 0.0 if _face.happy > 0.5 else maxf(_face.blink, lids) # 웃는 눈과 겹치면 눈이 깨져 보인다
	shown.aa = mouth.aa
	shown.ih = mouth.ih
	if fake_talk and talking():
		shown.aa = maxf(shown.aa, _m.TALK.open + _m.TALK.swing * absf(sin(_clock * 13) * sin(_clock * 5.3)))
	face.show_face(shown)
	_blush = lerpf(_blush, 0.0 if working else maxf(mood.get("blush", 0.0), pet_press * _m.PET.blush + _calm * _m.PET.glow), 1 - exp(-dt * _m.FADE.blush))
	_blush_material.albedo_color.a = _blush * 0.72

## VRM 0.x의 눈: 90도를 볼 때 안쪽 8도, 바깥쪽 12도, 위아래 10도만 돈다 (character.vrm의 firstPerson 값)
func _aim_eyes() -> void:
	var head := rig.id("Head")
	var way := rig.turn[head].inverse() * (_eye - (rig.spot[head] + rig.turn[head] * Vector3(0, 0.06, 0.03)))
	var yaw := rad_to_deg(atan2(way.x, way.z))
	var pitch := rad_to_deg(atan2(-way.y, Vector2(way.x, way.z).length()))
	var turn := func(most: float) -> float: return deg_to_rad(most) * clampf(absf(yaw) / 90, 0, 1) * signf(yaw)
	var nod := deg_to_rad(10) * clampf(absf(pitch) / 90, 0, 1) * signf(pitch)
	rig.local[rig.id("LeftEye")] = Quaternion.from_euler(Vector3(nod, turn.call(12.0 if yaw > 0 else 8.0), 0))
	rig.local[rig.id("RightEye")] = Quaternion.from_euler(Vector3(nod, turn.call(8.0 if yaw > 0 else 12.0), 0))

## 볼의 홍조. 얼굴 표면에서 볼 자리를 찾아 부드러운 그림을 붙인다
func _add_blush() -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 0.376, 0.408, 0.6))
	gradient.set_color(1, Color(1, 0.47, 0.47, 0))
	gradient.add_point(0.5, Color(1, 0.43, 0.455, 0.35))
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1, 0.5)
	_blush_material = StandardMaterial3D.new()
	_blush_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_blush_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_blush_material.albedo_texture = texture
	_blush_material.albedo_color = Color(1, 1, 1, 0)
	_blush_material.render_priority = 1
	var holder := BoneAttachment3D.new()
	holder.bone_name = "Head"
	skeleton.add_child(holder)
	var head := skeleton.get_bone_global_rest(skeleton.find_bone("Head"))
	var points: PackedVector3Array = (skeleton.find_child("Face") as MeshInstance3D).mesh.surface_get_arrays(_skin_surface())[Mesh.ARRAY_VERTEX]
	for bone in ["LeftEye", "RightEye"]:
		var eye := skeleton.get_bone_global_rest(skeleton.find_bone(bone)).origin
		var x := head.origin.x + (eye.x - head.origin.x) * 1.5
		var y := eye.y - 0.036
		var near := Vector3(x, y, -1)
		var best := 1e9
		for p in points:
			var d := Vector2(p.x - x, p.y - y).length()
			if d < best and p.z > 0:
				best = d
				near.z = p.z
		var patch := MeshInstance3D.new()
		var quad := QuadMesh.new()
		quad.size = Vector2(0.058, 0.034)
		patch.mesh = quad
		patch.material_override = _blush_material
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(patch)
		patch.transform = head.affine_inverse() * Transform3D(Basis(Vector3.UP, signf(x) * 0.5), near + Vector3(0, 0, 0.004))

func _skin_surface() -> int:
	var mesh: ArrayMesh = (skeleton.find_child("Face") as MeshInstance3D).mesh
	for i in mesh.get_surface_count():
		if "Face_00_SKIN" in mesh.surface_get_material(i).resource_name:
			return i
	return 0

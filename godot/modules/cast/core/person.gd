extends Node3D
## 화면에 나온 인물 한 명. 원점은 발이나 의자 아래 바닥이고 앞이 +Z다.
## 바깥에서는 이 파일의 함수만 부른다. 모델을 바꿔 끼워도 자세, 표정, 시선은 이어진다.

signal finished_talking
signal gesture_finished(id: String)

const Human := preload("human.gd")
const Rig := preload("person_rig.gd")
const Face := preload("person_face.gd")
const Look := preload("look.gd")
const Sway := preload("hair_sway.gd")
const Props := preload("hand_props.gd")

const STEP := 1.0 / 12.0 # 멀리 있는 사람은 1초에 12번만 움직인다

var id := ""
var manifest: Dictionary
var shared: Dictionary # postures, faces, look
var avatar: Node3D
var human: Human
var rig: Rig
var face: Face
var look: Look
var sway: Sway
var props: Props
var eye_spot: Node3D # 다른 사람이 이 사람을 볼 때 보는 곳
var posture := "stand_idle"
var place := { seat = 0.44, desk = 0.745, desk_front = 0.16 }
var outfit := ""
var auto_detail := true
var stand_in := false # 모델이 없어서 대신 세운 사람인가
var target: Variant = null # 볼 곳: Node3D, Vector3(세계 좌표), null이면 정면
var role := "listen" # 대화에서 하는 일: speak, listen, idle

var _detail := -1
var _wait := 0.0
var _eyes := { contact = 0.72, hold = [2.4, 5.0], away = [0.7, 1.6], away_side = 0.30, away_down = 0.12, jitter = 0.011 }
var _meet := true
var _meet_left := 2.0
var _off := Vector2.ZERO
var _jitter := Vector2.ZERO
var _jitter_left := 0.5
var _look_from := Vector3.INF


func setup(person_id: String, data: Dictionary, tables: Dictionary) -> void:
	id = person_id
	manifest = data
	shared = tables
	name = person_id
	_eyes.merge(data.get("eyes", {}), true)
	outfit = data.get("outfits", {}).get("default", "")


## 모델을 끼운다. 사람 뼈대가 아니면 false를 돌려주고 아무것도 보이지 않는다
func wear_body(scene: PackedScene) -> bool:
	var made := scene.instantiate() as Node3D
	if made == null:
		return false
	return wear_node(made)


func wear_node(made: Node3D) -> bool:
	var found := made.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		made.free()
		return false
	var h := Human.new(found[0])
	if not h.missing().is_empty():
		push_warning("%s: 사람 뼈대가 아니다. 없는 뼈 %s" % [id, h.missing()])
		made.free()
		return false
	take_off()
	avatar = made
	human = h
	avatar.visible = false
	add_child(avatar)
	face = Face.new()
	face.start(avatar, shared.faces)
	face.eyes.merge({ blink_every = _eyes.get("blink_every", [2.4, 6.0]), double = _eyes.get("double_blink", 0.15) }, true)
	face.mouth_gain = float(manifest.get("motion", {}).get("mouth", 1.0))
	rig = Rig.new()
	rig.name = "PersonRig"
	human.sk.add_child(rig)
	human.sk.move_child(rig, 0) # 머리카락보다 먼저 계산한다
	rig.start(human, shared.postures, manifest.get("fit", {}), manifest.get("motion", {}))
	rig.place = place
	rig.stand_or_sit(posture, false)
	rig.gesture_finished.connect(func(g: String) -> void: gesture_finished.emit(g))
	sway = Sway.new()
	sway.start(avatar, human.sk, manifest.get("hair", {}))
	look = Look.new(shared.look)
	look.apply(avatar)
	look.tint(outfit_colors(outfit))
	props = Props.new(human.sk)
	props.show_for(posture, shared.postures)
	var head := BoneAttachment3D.new()
	head.name = "HeadSpot"
	human.sk.add_child(head)
	head.bone_name = "Head"
	eye_spot = Node3D.new()
	eye_spot.name = "EyeSpot"
	head.add_child(eye_spot)
	eye_spot.position = Vector3(0, 0.06, 0.05)
	_detail = -1
	set_detail(0)
	_reveal(avatar)
	return true


## 첫 프레임에는 T자 자세와 덜 만들어진 얼굴이 보일 수 있다. 두 프레임 뒤에 보인다
func _reveal(made: Node3D) -> void:
	if is_inside_tree():
		for i in 2:
			await get_tree().process_frame
	if is_instance_valid(made) and made == avatar:
		sway.settle()
		made.visible = true


func take_off() -> void:
	if avatar:
		avatar.queue_free()
	avatar = null
	human = null
	rig = null
	face = null
	look = null
	sway = null
	props = null
	eye_spot = null


# ---- 자리와 자세 ----

## 의자와 책상의 높이를 알려 준다. 앉는 자세와 손의 높이가 여기에 맞는다
func fit_to(seat_height: float, desk_height := 0.745, desk_front := 0.16) -> void:
	place = { seat = seat_height, desk = desk_height, desk_front = desk_front }
	if rig:
		rig.place = place


func pose(to: String, fade := true) -> bool:
	if not shared.postures.postures.has(to):
		return false
	posture = to
	if rig:
		rig.stand_or_sit(to, fade)
		props.show_for(to, shared.postures)
		if not fade: # 자세가 한 번에 바뀌면 머리카락이 끌려오지 않게 한다
			_settle_soon()
	return true


func _settle_soon() -> void:
	if is_inside_tree():
		await get_tree().process_frame
		if sway:
			sway.settle()


func seated() -> bool:
	return shared.postures.postures[posture].base == "seat"


func gesture(what: String) -> bool:
	return rig != null and rig.gesture(what)


func play(anim: Animation, looped := false) -> void:
	if rig:
		rig.play_clip(anim, looped)


func stop() -> void:
	if rig:
		rig.stop_clip()


# ---- 얼굴과 말 ----

func express(what: String, weight := 1.0, fade := 0.35, hold := 0.0) -> bool:
	return face != null and face.express(what, weight, fade, hold)


## 말한다. 걸리는 시간(초)을 돌려준다
func say(text: String, seconds := 0.0) -> float:
	role = "speak"
	_meet = false # 말을 꺼낼 때는 눈을 잠깐 돌린다
	_meet_left = randf_range(0.5, 1.0)
	_pick_away()
	return face.read(text, seconds) if face else 0.0


func hush() -> void:
	if face:
		face.hush()


func talking() -> bool:
	return face != null and face.talking


func hear(level: float) -> void:
	if face:
		face.hear(level)


## 말이 끝나 갈 때 부른다. 다음 사람을 똑바로 본다
func meet_eyes(seconds := 1.6) -> void:
	_meet = true
	_meet_left = seconds
	_off = Vector2.ZERO


# ---- 옷 ----

func outfit_colors(what: String) -> Dictionary:
	for o: Dictionary in manifest.get("outfits", {}).get("list", []):
		if o.id == what:
			return o.get("colors", {})
	return {}


## 이 인물이 입을 수 있는 옷만 입는다. 모르는 옷이면 기본 옷으로 돌아간다. 옷을 벗은 상태는 없다
func wear(what: String) -> bool:
	var allowed: Dictionary = manifest.get("outfits", {})
	var known: bool = what in allowed.get("allowed", [])
	outfit = what if known else String(allowed.get("default", ""))
	if look:
		look.tint(outfit_colors(outfit))
	return known


# ---- 가까이와 멀리 ----

## 0: 가까이, 1: 중간(손가락 보정을 뺀다), 2: 멀리(1초에 12번, 머리카락과 얼굴은 멈춘다)
func set_detail(level: int) -> void:
	if level == _detail or human == null:
		return
	_detail = level
	rig.detail = level
	human.sk.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL if level >= 2 else Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_IDLE
	sway.run(level < 2)
	for m: MeshInstance3D in avatar.find_children("*", "MeshInstance3D", true, false):
		m.lod_bias = [1.0, 0.8, 0.5][level]


func detail() -> int:
	return _detail


## 화면에서 차지하는 키(0~1)로 정한다. 경계에서 왔다 갔다 하지 않게 여유를 둔다
func _choose_detail(cam: Camera3D) -> void:
	var d := maxf(0.2, cam.global_position.distance_to(global_position + Vector3(0, 1.1, 0)))
	var tall := 1.65 / (2.0 * d * tan(deg_to_rad(cam.fov) * 0.5))
	var level := 0 if tall > 0.55 else 1 if tall > 0.30 else 2
	if level > _detail and _detail >= 0 and tall > [0.48, 0.26, 0.0][_detail]:
		level = _detail
	set_detail(level)


func _process(dt: float) -> void:
	if human == null:
		return
	dt = minf(dt, 0.1)
	var cam := get_viewport().get_camera_3d()
	if auto_detail and cam:
		_choose_detail(cam)
	_gaze(dt)
	var was := face.talking
	if _detail < 2 or was:
		face.update(dt)
	rig.speaking = move_toward(rig.speaking, 1.0 if face.talking else 0.0, dt * 4.0)
	if was and not face.talking:
		role = "listen"
		finished_talking.emit()
	if _detail >= 2:
		_wait += dt
		if _wait >= STEP:
			human.sk.advance(_wait)
			_wait = 0.0


# ---- 눈 ----

func _pick_away() -> void:
	var side := -1.0 if randf() < 0.5 else 1.0
	_off = Vector2(side * float(_eyes.away_side) * randf_range(0.7, 1.2), float(_eyes.away_down) * randf_range(-0.4, 1.2))


func _gaze(dt: float) -> void:
	_meet_left -= dt
	if _meet_left <= 0:
		# 말하는 사람은 듣는 사람보다 눈을 덜 맞춘다
		var contact := float(_eyes.contact) * (0.75 if role == "speak" else 1.0)
		_meet = randf() < contact or not _meet
		var span: Array = _eyes.hold if _meet else _eyes.away
		_meet_left = randf_range(span[0], span[1])
		if _meet:
			_off = Vector2.ZERO
		else:
			_pick_away()
			face.blink_now()
	_jitter_left -= dt
	if _jitter_left <= 0:
		_jitter_left = randf_range(0.5, 1.8)
		_jitter = Vector2(randf_range(-1, 1), randf_range(-0.6, 0.6)) * float(_eyes.jitter)
	var to := Vector3.INF
	if target is Node3D and is_instance_valid(target):
		to = (target as Node3D).global_position
	elif target is Vector3:
		to = target
	var mode: String = shared.postures.postures[posture].get("look", "")
	if to == Vector3.INF or mode in ["work", "screen"] and role != "speak" and target == null:
		to = global_transform * _work_spot(mode)
	rig.look = human.sk.global_transform.affine_inverse() * to
	rig.look_weight = 1.0 if _meet else 0.72
	rig.eyes_offset = _off + _jitter


func _work_spot(mode: String) -> Vector3:
	match mode:
		"work": return Vector3(-0.08, place.desk, place.desk_front + 0.24)
		"screen": return Vector3(0, place.desk + 0.20, place.desk_front + 0.48)
	return Vector3(0, 1.35, 2.2)

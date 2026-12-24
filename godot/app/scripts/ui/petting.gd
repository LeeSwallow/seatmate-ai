extends Control
## 손으로 만지기. 머리 위에서는 손바닥이, 볼과 어깨 위에서는 손가락이 나타난다. (웹 app/petting.ts, app/storyteller.ts의 touch)
## 머리는 누른 채 문지르면 쓰다듬는다. 하린은 손이 있는 쪽으로 고개를 숙이고, 가까운 사이라면 눈을 감고 기댄다.
## 몸에 손대려 하면 거절하고, 한동안 어떤 손길도 받지 않는다.

signal reacted(when: String) # 하린이 한마디 할 때: headpat, poke, cheek, cheekMad, refuse, focusTouch

const Data := preload("../core/data.gd")
const Character := preload("../character/character.gd")
const Stroke := preload("../character/stroke.gd")
const Reach := preload("../stage/reach.gd")

const HANDS := { headpat = "palm", cheek = "finger", poke = "finger" }
const GAP := 1.5 # 한 번 반응한 뒤 쉬는 시간(초)
const TEASING := 15.0 # 이 안에 볼을 거듭 찌르면 점점 발끈한다
const NO_TOUCH := 60.0 # 싫다고 한 뒤에는 이만큼 받지 않는다
const SIZE := 60.0
const SKIN := "fill='#ffe9dc' stroke='#5a3a2e' stroke-width='1.6'"
const FINGERS := "<rect x='19.5' y='5' width='5.5' height='25' rx='2.75'/><rect x='26' y='7' width='5.5' height='23' rx='2.75'/><rect x='32.5' y='12' width='5' height='18' rx='2.5'/>"
const PALM := "<rect x='13' y='8' width='5.5' height='22' rx='2.75'/>%s<rect x='4' y='24' width='6.5' height='16' rx='3.25' transform='rotate(-36 7 32)'/><rect x='12' y='22' width='26' height='21' rx='9'/>"
const HEART := "<svg xmlns='http://www.w3.org/2000/svg' width='32' height='32' viewBox='0 0 24 24'><path fill='#ff7d95' d='M12 20.3S3.8 15.4 3.8 9.4A4.4 4.4 0 0 1 12 7.2a4.4 4.4 0 0 1 8.2 2.2c0 6-8.2 10.9-8.2 10.9z'/></svg>"

var camera: Camera3D
var harin: Character
var close := 0.0 # 얼마나 가까운 사이인지(0~1)
var focusing := false # 집중하는 동안에는 한마디로 말린다
var on := true # 태블릿을 볼 때와 화면을 덮은 판이 있을 때는 끈다
var touch_only := false # 휴대폰. 누르기 전에는 손이 어디 있는지 모른다
var now := func() -> float: return Time.get_ticks_msec() / 1000.0 # 시험에서 바꾼다

var _pet: Dictionary = Data.of("motion").PET
var _comfort := Stroke.Comfort.new()
var _rub: Stroke.Rub # 머리를 누르고 있는 동안에만 있다
var _hand := TextureRect.new()
var _shapes := {}
var _heart: Texture2D
var _sound := AudioStreamPlayer.new()
var _last_touch := -1e9
var _refused_until := -1e9
var _cheeks := 0
var _hidden := false


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shapes.palm = _draw_svg("<svg xmlns='http://www.w3.org/2000/svg' width='96' height='96' viewBox='0 0 48 48'><g %s>%s</g></svg>" % [SKIN, PALM % FINGERS])
	_shapes.finger = _draw_svg("<svg xmlns='http://www.w3.org/2000/svg' width='96' height='96' viewBox='0 0 48 48'><g %s>%s</g></svg>" % [SKIN, PALM % ""])
	_heart = _draw_svg(HEART)
	_hand.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hand.size = Vector2(SIZE, SIZE)
	_hand.pivot_offset = _hand.size / 2
	_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand.visible = false
	add_child(_hand)
	_sound.stream = _rustle()
	_sound.bus = "VoiceOut"
	_sound.volume_db = -20.0
	add_child(_sound)


func petting() -> bool:
	return _rub != null


## 하린을 눌렀으면 true. 머리는 뗄 때까지 손을 얹고 있는 것이다
func press(mouse: Vector2) -> String:
	var where := Reach.body_at(camera, harin.skeleton, mouse) if on else ""
	if where == "headpat" and _willing():
		_rub = Stroke.Rub.new(minf(size.x, size.y) * _pet.stroke)
		harin.pet_press = 1.0
		_lay(mouse)
	return where


## 머리에서 손을 뗀다. 문지르지 않고 눌렀다 떼기만 해도 만진 것이다
func release() -> void:
	if _rub == null:
		return
	var strokes := _rub.strokes
	_rub = null
	_comfort.leave(now.call())
	harin.pet_press = 0.0
	harin.pet_comfort = 0.0
	if strokes == 0:
		touch("headpat")


func _input(event: InputEvent) -> void:
	if _rub == null:
		return
	if event is InputEventMouseMotion:
		var seen: Vector2 = event.position
		if _rub.move(event.relative):
			_stroke(seen)
		_lay(seen)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		release()
		get_viewport().set_input_as_handled()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		release()
	elif what == NOTIFICATION_EXIT_TREE and _hidden:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _process(_dt: float) -> void:
	var mouse := get_viewport().get_mouse_position()
	var kind := "palm" if _rub else ""
	if kind == "" and on and _willing() and get_viewport().gui_get_hovered_control() == null and not touch_only:
		kind = HANDS.get(Reach.body_at(camera, harin.skeleton, mouse), "")
	_hand.visible = kind != ""
	if kind:
		_hand.texture = _shapes[kind]
		_hand.position = mouse - _hand.size / 2
	if _hidden != _hand.visible: # 손이 커서를 대신한다
		_hidden = _hand.visible
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if _hidden else Input.MOUSE_MODE_VISIBLE


## 손길에 반응하면 true
func touch(where: String) -> bool:
	var at: float = now.call()
	if at - _last_touch < GAP or not _willing():
		return false
	if where == "cheek":
		_cheeks = _cheeks + 1 if at - _last_touch < TEASING else 1
	else:
		_cheeks = 0
	_last_touch = at
	if where == "refuse": # 장난으로 받아 주지 않는다
		_refused_until = at + NO_TOUCH
		reacted.emit("refuse")
	elif focusing:
		reacted.emit("focusTouch")
	else:
		reacted.emit("cheekMad" if where == "cheek" and _cheeks > 2 else where)
	return true


func _willing() -> bool:
	return now.call() >= _refused_until


# 손이 머리 가운데에서 벗어난 만큼 고개가 따라간다
func _lay(mouse: Vector2) -> void:
	var head: Variant = Reach.spot(camera, harin.skeleton, "Head", 0.1)
	var far: float = size.y * _pet.reach
	harin.pet_sway = clampf((mouse.x - head.x) / far, -1.0, 1.0) if head != null else 0.0
	harin.pet_dip = clampf((mouse.y - head.y) / far, -1.0, 1.0) if head != null else 0.0
	harin.pet_comfort = _comfort.at(now.call())
	_hand.rotation = harin.pet_sway * deg_to_rad(16.0)


func _stroke(mouse: Vector2) -> void:
	var calm := _comfort.stroke(close, now.call())
	_sound.pitch_scale = 1.0 - calm * 0.4
	_sound.play()
	_puff(mouse, Stroke.melt(calm))
	if _rub.strokes == int(_pet.strokes):
		touch("headpat")


# 마음이 놓인 만큼 하트가 떠오른다
func _puff(at: Vector2, much: float) -> void:
	if much <= 0.0:
		return
	var heart := TextureRect.new()
	heart.texture = _heart
	heart.mouse_filter = Control.MOUSE_FILTER_IGNORE
	heart.scale = Vector2.ONE * (0.5 + much * 0.45)
	heart.position = at - Vector2(16, 40)
	add_child(heart)
	var t := heart.create_tween().set_parallel()
	t.tween_property(heart, "position", heart.position + Vector2(randf_range(-28, 28), -70), 1.0).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(heart, "modulate:a", 0.0, 1.0).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(heart.queue_free)


static func _draw_svg(svg: String) -> Texture2D:
	return DPITexture.create_from_string(svg, 1.0)


# 머리카락이 쓸리는 소리. 짧은 잡음 한 번이라 파일 없이 만든다
static func _rustle() -> AudioStreamWAV:
	const RATE := 22050
	var bytes := PackedByteArray()
	var count := int(RATE * 0.19)
	bytes.resize(count * 2)
	var low := 0.0
	var high := 0.0
	for i in count:
		var raw := randf_range(-1.0, 1.0)
		low += (raw - low) * 0.55 # 높은 쪽과 낮은 쪽을 덜어 사각거리는 가운데만 남긴다
		high += (low - high) * 0.25
		bytes.encode_s16(i * 2, int((low - high) * sin(PI * i / count) * 30000.0))
	var made := AudioStreamWAV.new()
	made.format = AudioStreamWAV.FORMAT_16_BITS
	made.mix_rate = RATE
	made.data = bytes
	return made

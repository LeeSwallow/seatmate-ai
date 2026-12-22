extends Control
## 게임 하나를 하는 동안의 화면: 왼쪽에 무대, 오른쪽에 하린의 말과 진행. 시작 전 설명, 멈춤, 결과 카드도 여기서 띄운다.

const UI := preload("../../theme/ui.gd")
const Loader := preload("../core/loader.gd")
const Records := preload("../core/records.gd")
const Stage := preload("stage.gd")

const SIDE := 224.0
const GAP := 18.0

var module: Node
var stage := Stage.new()
var _loader: RefCounted
var _state := &"" # load, ready, play, paused, done, broken
var _head := HBoxContainer.new()
var _title: Label
var _side: VBoxContainer
var _pips: HBoxContainer
var _step: Label
var _note: Label
var _bubble: PanelContainer
var _words: Label
var _cover := PanelContainer.new() # 무대 위에 뜨는 카드
var _shade := Panel.new()
var _pause_button: Button
var _sound_button: Button
var _keys: Label
var _level := 1


func _ready() -> void:
	_title = UI.line("", &"Heading")
	_sound_button = UI.button("", &"Quiet", _toggle_sound)
	_pause_button = UI.button("멈추기", &"Quiet", pause)
	_head.add_theme_constant_override("separation", 10)
	for c: Control in [UI.icon_button(&"left", "게임 고르기로 (Esc)", _leave), _title, _sound_button, _pause_button]:
		_head.add_child(c)
	add_child(_head)
	add_child(stage)
	_shade.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_shade)
	add_child(_cover)
	_pips = UI.row(6)
	_step = UI.label("", &"Number")
	_note = UI.label("", &"Small", true)
	_words = UI.label("", &"Body", true)
	var name := UI.label("하린", &"Strong")
	UI.tint(name, &"harin")
	_bubble = UI.card(UI.column(4, [name, _words]), &"Card")
	_keys = UI.label("", &"Small", true)
	UI.tint(_keys, &"muted")
	var gap := UI.space()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_side = UI.column(12, [UI.column(6, [_step, _pips, _note]), _bubble, gap, _keys])
	add_child(_side)
	_shade.add_theme_stylebox_override("panel", UI.Builder.box(Color(0.1, 0.13, 0.2, 0.42), 18, Vector4i.ZERO))
	_cover.theme_type_variation = &"Lifted"
	_cover.minimum_size_changed.connect(_place)
	resized.connect(_place)
	theme_changed.connect(_place, CONNECT_DEFERRED) # 신호가 올 때는 아직 예전 글자 크기가 읽힌다
	_place()


func _place() -> void:
	var k := UI.scale(self)
	var side := SIDE * lerpf(1.0, k, 0.8)
	var pad := 20.0
	var top := 60.0 * k
	_head.position = Vector2(12, 8)
	_head.size = Vector2(size.x - 24 - 8, top - 8)
	var room := Vector2(size.x - side - pad * 2 - GAP, size.y - top - pad)
	if room.x < 420.0: # 좁으면 하린의 말을 아래로 내린다
		room = Vector2(size.x - pad * 2, size.y - top - 150.0)
	var s := minf(room.x / 1200.0, room.y / 720.0)
	var real := Vector2(1200, 720) * s
	stage.position = Vector2(pad, top + maxf(0.0, (room.y - real.y) / 2.0) * 0.4)
	stage.size = real
	_shade.position = stage.position
	_shade.size = stage.size
	_cover.reset_size()
	var most := Vector2(minf(real.x - 40.0, 620.0 * k), 0)
	_cover.custom_minimum_size = most
	_cover.position = stage.position + (real - _cover.size) / 2.0
	if room.x == size.x - pad * 2:
		_side.position = Vector2(pad, stage.position.y + real.y + 10)
		_side.size = Vector2(size.x - pad * 2, 130)
	else:
		_side.position = Vector2(pad + real.x + GAP, stage.position.y)
		_side.size = Vector2(maxf(side, size.x - real.x - pad * 2 - GAP), real.y)


# ---------- 흐름 ----------
## module.run에 적힌 게임을 새로 연다
func begin() -> void:
	finish_up()
	_level = module.run.difficulty
	_loader = Loader.new()
	_loader.start(module.registry.games[module.run.id])
	_title.text = _loader.manifest.name
	_keys.text = _loader.manifest.get("keys", "")
	_words.text = ""
	_bubble.modulate.a = 0.0
	_progress(0, 0, "")
	_set_sound(module.state.sound)
	_go(&"load")


## 게임을 놓는다. 그림과 소리도 메모리에서 나간다
func finish_up() -> void:
	stage.clear()
	if _loader:
		_loader.drop()
	_loader = null


func _process(_dt: float) -> void:
	if _state == &"load" and _loader and _loader.ready():
		_prepare()


## 문제를 만들어 첫 장면만 보여 주고, 하는 방법을 띄운다
func _prepare() -> void:
	var game: Control = _loader.make()
	if game == null:
		_go(&"broken")
		return
	stage.put(game, _loader.sounds)
	game.progressed.connect(_progress)
	game.said.connect(_say)
	game.finished.connect(_on_finished)
	var now: Dictionary = preload("../core/day_kit.gd").now(module.ctx)
	game.start_run(module.run.seed, _level, now.day, now.hour)
	_go(&"ready")


func _go(state: StringName) -> void:
	_state = state
	stage.running = state == &"play"
	_shade.visible = state != &"play"
	_cover.visible = state != &"play"
	_pause_button.disabled = state not in [&"play", &"paused"]
	_pause_button.text = "계속하기" if state == &"paused" else "멈추기"
	UI.clear(_cover)
	match state:
		&"load": _cover.add_child(UI.label("불러오는 중", &"Body"))
		&"broken": _cover.add_child(_broken())
		&"ready": _cover.add_child(_how())
		&"paused": _cover.add_child(_paused())
		&"done": _cover.add_child(_result())
		&"play": stage.grab_focus(true)
	_place()
	if _cover.visible:
		var main := _cover.find_child("Main", true, false) as Control
		if main:
			main.grab_focus(true)


func play() -> void:
	_go(&"play")


func pause() -> void:
	if _state == &"play":
		_go(&"paused")
	elif _state == &"paused":
		_go(&"play")


func _leave() -> void:
	module.close()


func _unhandled_key_input(ev: InputEvent) -> void:
	if ev.is_action_pressed(&"ui_cancel") and is_visible_in_tree():
		get_viewport().set_input_as_handled()
		if _state == &"play":
			pause()
		else:
			_leave()


func _notification(what: int) -> void:
	# 창이 가려지거나 다른 창으로 가면 저절로 멈춘다
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_VISIBILITY_CHANGED] and _state == &"play" and (what != NOTIFICATION_VISIBILITY_CHANGED or not is_visible_in_tree()):
		pause()


# ---------- 카드 ----------
func _main(text: String, action: Callable, icon := &"") -> Button:
	var b := UI.button(text, &"Primary", action, icon)
	b.name = "Main"
	return b


func _how() -> Control:
	var m: Dictionary = _loader.manifest
	var steps := UI.column(10)
	for i in m.how.size():
		steps.add_child(UI.row(12, [UI.badge(str(i + 1), m.get("tint", "blue"), &"Strong"), UI.label(m.how[i], &"Body", true)]))
	var pick := UI.Segmented.new(["쉬움", "보통", "어려움"], _level - 1)
	var about := UI.label(str(m.levels[_level - 1]), &"Small", true)
	about.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pick.chosen.connect(func(i: int) -> void:
		about.text = str(m.levels[i])
		_level = i + 1
		module.run.difficulty = _level
		_remake.call_deferred())
	var foot := UI.row(10, [UI.label("%s분쯤 걸림" % String.num(m.minutes, 1).trim_suffix(".0"), &"Small"), UI.space(), _main("시작", play, &"play")])
	return UI.column(16, [UI.label(m.name, &"Title"), steps, UI.column(6, [pick, about]), foot])


# 난이도를 바꾸면 뒤에 보이는 첫 장면도 바꾼다. 카드는 그대로 둔다
func _remake() -> void:
	if _state != &"ready":
		return
	var game: Control = _loader.make()
	stage.put(game, _loader.sounds)
	game.progressed.connect(_progress)
	game.said.connect(_say)
	game.finished.connect(_on_finished)
	var now: Dictionary = preload("../core/day_kit.gd").now(module.ctx)
	game.start_run(module.run.seed, _level, now.day, now.hour)


func _paused() -> Control:
	return UI.column(16, [
		UI.label("잠깐 멈췄습니다", &"Title"), UI.label("그만두어도 기록이나 하린과의 사이에 아무 일도 없습니다.", &"Body", true),
		UI.row(10, [UI.button("그만하기", &"Quiet", _leave), UI.space(), _main("계속하기", play, &"play")]),
	])


func _broken() -> Control:
	return UI.column(12, [UI.label("게임을 열지 못했습니다", &"Heading"), UI.label(_loader.error, &"Body", true), UI.row(10, [UI.space(), _main("돌아가기", _leave)])])


func _on_finished(got: Dictionary) -> void:
	module.finish(got)
	stage.game.say("end")
	_go.call_deferred(&"done")


func _result() -> Control:
	var r: Dictionary = module.result
	var top := UI.row(10, [UI.badge(["쉬움", "보통", "어려움"][r.difficulty - 1], &"slate", &"Small")])
	if r.best:
		top.add_child(UI.badge("가장 잘한 기록", &"green", &"Small"))
	var col := UI.column(16, [top, UI.label(r.line, &"Title", true)])
	if r.detail.get("doodle") is Dictionary and r.detail.doodle:
		var paper := preload("doodle_paper.gd").new()
		paper.doodle = r.detail.doodle
		paper.custom_minimum_size = Vector2(170, 200)
		col.add_child(UI.row(16, [paper, UI.column(4, [UI.label("오늘의 낙서: %s" % r.detail.doodle.word, &"Strong", true), UI.label("달력의 오늘 칸에 남겨 둡니다.", &"Small", true)])]))
	else:
		col.add_child(UI.label("달력의 오늘 칸에 도장을 찍어 둡니다.", &"Body", true))
	col.add_child(UI.row(10, [UI.button("다른 문제로 한 번 더", &"Quiet", func() -> void: module.again(), &"repeat"), UI.space(), _main("닫기", _leave)]))
	return col


# ---------- 옆자리 ----------
func _progress(at: int, count: int, note := "") -> void:
	_step.text = "%d / %d" % [at, count] if count > 0 else ""
	_note.text = note
	_note.visible = note != ""
	UI.clear(_pips)
	for i in count:
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(16, 8)
		var full := i < at
		UI.follow(dot, func() -> void: dot.add_theme_stylebox_override("panel", UI.Builder.box(UI.color(dot, &"good" if full else &"line"), 4, Vector4i.ZERO)))
		_pips.add_child(dot)


func _say(line: Dictionary) -> void:
	_words.text = line.text
	module.say(line)
	var t := create_tween()
	_bubble.modulate.a = 0.35
	t.tween_property(_bubble, "modulate:a", 1.0, UI.seconds(self, 0.18))


func _set_sound(on: bool) -> void:
	stage.sound_on = on
	_sound_button.text = "소리 켬" if on else "소리 끔"


func _toggle_sound() -> void:
	module.set_sound(not stage.sound_on)
	_set_sound(module.state.sound)
	if _state == &"play":
		stage.grab_focus(true)

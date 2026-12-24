extends Node3D
## 부품을 만들어 잇는 곳. 동작은 각 부품에 있다. (웹 main.ts, scene.ts)
## 시험은 tests/run.gd가 이 장면을 띄워 놓고 한다.
## 부품은 전역 이름(class_name) 없이 preload 상수로 부른다. 모듈과 한 프로젝트에 넣어도 이름이 겹치지 않는다(docs/MODULE-CONTRACT.md의 '이름').

const Platform := preload("res://modules/platform/platform.gd")
const UI := preload("res://modules/theme/ui.gd")
const TaskViews := preload("res://modules/tasks/core/views.gd")
const Ctx := preload("core/ctx.gd")
const Data := preload("core/data.gd")
const Character := preload("character/character.gd")
const Wardrobe := preload("character/wardrobe.gd")
const CameraRig := preload("stage/camera_rig.gd")
const Daylight := preload("stage/daylight.gd")
const Film := preload("stage/film.gd")
const Gloss := preload("stage/gloss.gd")
const Reach := preload("stage/reach.gd")
const Session := preload("session.gd")
const Stage := preload("stage/stage.gd")
const Hud := preload("ui/hud.gd")
const Panels := preload("ui/panels.gd")
const Petting := preload("ui/petting.gd")
const Speech := preload("ui/speech.gd")
const TabletScreen := preload("ui/tablet_screen.gd")

const FEATURES := ["outline", "dof", "glow", "gloss", "ssr", "probe", "ssao", "ssil", "shadow", "tablet", "grade"]
const USUAL := ["outline", "dof", "glow", "gloss", "shadow", "tablet", "grade"]
const LIGHT := ["outline", "glow", "shadow", "tablet", "grade"] # 휴대폰과 약한 컴퓨터. 장면을 여러 번 그리는 효과를 뺀다
const LIGHT_HEIGHT := 900
const VIEWS: Array[String] = ["seat", "front", "close", "wide", "window", "hers", "tablet", "monitor"] # 버튼으로 도는 차례
const ON_TABLET: Array[String] = ["tablet", "monitor"] # 태블릿을 들여다보는 구도
const AROUND: Array[String] = ["seat", "front", "close", "wide", "profile"] # 하린과 물건을 누를 수 있는 구도
const MODULES: Array[String] = ["theme", "settings", "voice", "chat", "tasks", "notes", "minigames", "market", "wardrobe"]
const NOT_YET: Array[String] = ["motion_pack", "expression_pack", "voice", "room_pack"] # 마켓에서 골라도 본 앱이 아직 쓰지 못하는 갈래
const HER_TASKS: Array[String] = ["논문 서론 쓰기", "세미나 발표 자료 만들기", "중앙도서관 책 반납"]
const FIRST_OUTFIT := "outfit.campus"
const MOST_TASKS := 30 # 태블릿에 보이는 할 일

var stage := Stage.new()
var rig := CameraRig.new()
var harin := Character.new()
var wardrobe: Wardrobe
var film: Film
var gloss := Gloss.new()
var mine := TabletScreen.new()
var hers := TabletScreen.new()
var voice := AudioStreamPlayer.new()
var on := {}
var hour := 14.0
var hud := Hud.new()
var speech := Speech.new()
var line: Label = hud.line
var ctx := Ctx.make()
var modules := {}
var session := Session.new()
var panels := Panels.new()
var petting := Petting.new()
var _over: Control = hud.over # 설정처럼 화면을 덮는 판이 앉는 곳
var _sheet: Control
var _second := 0.0
var _stale := false # 태블릿의 할 일을 다시 적어야 한다
var _limit := 0

func _ready() -> void:
	add_child(stage)
	add_child(rig)
	var veil := ColorRect.new()
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.material = ShaderMaterial.new()
	veil.material.shader = preload("res://app/shaders/veil.gdshader")
	var below := CanvasLayer.new()
	below.layer = 0
	below.add_child(veil)
	add_child(below)
	film = Film.new(stage.environment, veil)
	rig.environment = stage.environment
	rig.attributes = film.lens

	var looks: Dictionary = Data.of("poses").looks.duplicate(true)
	looks.work.at = [0, 0.84, 0.6] # 비스듬히 누운 태블릿의 화면 가운데
	stage.seat.add_child(harin)
	harin.chair = stage.chair
	harin.camera = rig
	var model: Node3D = preload("res://assets/character/character.vrm").instantiate()
	harin.setup(model, looks)
	stage.contact.follow(harin.skeleton)
	wardrobe = Wardrobe.new(model)

	mine.attach(stage.my_tablet.find_child("tablet_screen"), true)
	hers.attach(stage.her_tablet.find_child("tablet_screen"), false)
	# 내 태블릿을 보는 구도. 화면에 수직으로 내려다본다
	var middle := mine.world_of(Vector2(mine.size) / 2)
	var away := (stage.my_tablet.global_basis * Vector3(0, sin(deg_to_rad(28)), cos(deg_to_rad(28)))).normalized() * 0.36
	rig.shots.monitor = { from = [middle.x + away.x, middle.y + away.y, middle.z + away.z], to = [middle.x, middle.y, middle.z], fov = 34.0 }
	var over := stage.seat.to_global(Vector3(-1.32, 1.42, -0.42))
	# 하린의 태블릿을 어깨 너머로 보는 구도
	var hers_middle := hers.world_of(Vector2(hers.size) / 2)
	var shoulder := stage.seat.to_global(Vector3(-0.3, 1.27, 0.02))
	rig.shots.hers = { from = [shoulder.x, shoulder.y, shoulder.z], to = [hers_middle.x, hers_middle.y, hers_middle.z], fov = 30.0 }
	rig.shots.tablet = { from = [over.x, over.y, over.z], to = [middle.x, middle.y - 0.02, middle.z - 0.06], fov = 40.0 }

	add_child(gloss)
	gloss.setup(Stage.DESK, stage.tops, stage.environment)
	voice.bus = "Voice"
	add_child(voice)
	set_hour(hour)
	set_quality("auto")
	_connect()

func set_hour(value: float, theme := "auto") -> void:
	hour = value
	var light := Daylight.at(value, theme)
	stage.apply(light)
	wardrobe.expose(stage.rig.air)
	film.grade(light.night)

## 효과를 하나씩 켜고 끈다. 비용을 잴 때 쓴다
func feature(name: String, value: bool) -> void:
	on[name] = value
	var env := stage.environment
	match name:
		"outline":
			for h in stage.hulls: h.visible = value
		"glow": env.glow_enabled = value
		"gloss": gloss.enable(value)
		"ssr": env.ssr_enabled = value
		"probe": stage.probe.visible = value
		"ssao": env.ssao_enabled = value
		"ssil": env.ssil_enabled = value
		"shadow":
			stage.sun.shadow_enabled = value
			stage.rig.key.shadow_enabled = value
		"tablet": mine.render_target_update_mode = SubViewport.UPDATE_ALWAYS if value else SubViewport.UPDATE_DISABLED
		"grade":
			env.adjustment_enabled = value
			env.tonemap_exposure = 1.0 / Film.RANGE if value else 1.0
			film.veil.visible = value

func _process(_dt: float) -> void:
	rig.near_by = Data.of("poses").gestures[harin.gestures.current].zoom
	var blur: float = Data.of("camera").blur.get(rig.shot, 0.0)
	film.focus(rig.focus, blur if on.get("dof", true) else 0.0)
	gloss.follow(rig)
	rig.lift = _lift()
	petting.on = rig.shot in AROUND and panels.current == "" and not is_instance_valid(_sheet)
	_second -= _dt
	if _second <= 0.0:
		_second = 0.5
		mine.show_time(ctx.clock.now_unix())
		mine.show_session(session)
	if _stale:
		_stale = false
		_show_tasks()

## 태블릿에 적을 때 휴대폰 자판이 그 줄을 가리지 않게 한다
func _lift() -> float:
	if rig.shot not in ON_TABLET or not DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		return 0.0
	var spot: Variant = mine.typing_at()
	if spot == null:
		return 0.0
	var at: float = rig.unproject_position(spot).y / get_viewport().get_visible_rect().size.y + rig.lifted()
	return CameraRig.lift_for(at, DisplayServer.virtual_keyboard_get_height() / float(get_window().size.y))

func _unhandled_input(event: InputEvent) -> void:
	if rig.shot in ON_TABLET and mine.forward(event, rig):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		press(event.position)
		return
	if event is InputEventKey and event.pressed:
		match event.keycode: # 한글 자판에서도 되게 M은 글쇠의 자리로 본다
			KEY_RIGHT: look_from("monitor")
			KEY_LEFT, KEY_ESCAPE: look_from("seat")
			_ when event.physical_keycode == KEY_M: look_from("seat" if rig.shot in ON_TABLET else "monitor")
		var i: int = event.keycode - KEY_1
		if i >= 0 and i < rig.shots.size():
			rig.set_shot(rig.shots.keys()[i])

## 장면을 눌렀다: 하린이면 손길이고, 물건이면 그것을 들여다본다
func press(mouse: Vector2) -> void:
	if rig.shot not in AROUND:
		return
	match petting.press(mouse):
		"headpat": pass # 손을 뗄 때까지 petting이 맡는다
		"talk": hud.entry.grab_focus()
		"":
			if hers.covers(rig, mouse):
				look_from("hers")
			elif mine.covers(rig, mouse):
				look_from("monitor")
			elif Reach.window_at(rig, mouse):
				look_from("window")
		var where: petting.touch(where)


func say(text: String) -> void:
	hud.say(text)


# ---------- 모듈과 잇기 ----------
func _connect() -> void:
	hud.compact = Platform.here().touch_first()
	hud.camera = rig
	hud.session = session
	add_child(hud)
	petting.camera = rig
	petting.harin = harin
	petting.touch_only = hud.compact
	hud.root.add_child(petting)
	hud.root.move_child(petting, 0)
	panels.room = hud.room
	_over.add_child(panels)
	hers.show_tasks(HER_TASKS.map(func(one: String) -> Dictionary: return { id = "", text = one, done = false }))
	hers.show_time(ctx.clock.now_unix())
	hers.show_session(session)
	hers.render_target_update_mode = SubViewport.UPDATE_ONCE
	speech.harin = harin
	speech.player = voice
	speech.shown.connect(say)
	add_child(speech)
	var bus: Ctx.Bus = ctx.bus
	bus.subscribe(&"dialogue.say", speech.say)
	bus.subscribe(&"chat.state", _on_chat)
	bus.subscribe(&"chat.crisis", func(_d: Dictionary) -> void: hud.show_help())
	bus.subscribe(&"theme.changed", func(d: Dictionary) -> void: _over.theme = d.theme)
	bus.subscribe(&"settings.changed", _on_settings)
	bus.subscribe(&"focus.started", _on_focus_started)
	bus.subscribe(&"focus.finished", _on_focus_ended.bind("complete"))
	bus.subscribe(&"focus.stopped", _on_focus_ended.bind("quit"))
	bus.subscribe(&"rest.finished", func(_d: Dictionary) -> void: cue("breakEnd"))
	bus.subscribe(&"market.closed", func(_d: Dictionary) -> void:
		if panels.current == "market":
			panels.close())
	bus.subscribe(&"notes.close_wanted", func(_d: Dictionary) -> void: panels.close())
	bus.subscribe(&"notes.open", func(_d: Dictionary) -> void: panels.open("notes"))
	bus.subscribe(&"minigame.start", func(_d: Dictionary) -> void: panels.open("minigames"))
	bus.subscribe(&"market.open", func(_d: Dictionary) -> void: panels.open("market"))
	bus.subscribe(&"minigames.refused", func(d: Dictionary) -> void: hud.note(d.text))
	bus.subscribe(&"wardrobe.failed", func(d: Dictionary) -> void: hud.note(d.reason))
	ctx.settings.market = { hide = NOT_YET }
	modules = Ctx.attach(MODULES, ctx, self)
	add_child(session)
	session.setup(ctx)
	panels.modules = modules
	if modules.has("theme"):
		modules.theme.tell() # 뒤에 붙은 모듈도 지금 글꼴과 색을 알아야 한다
	_on_settings(ctx.settings)
	_dress()
	_wire_screens()
	get_viewport().size_changed.connect(_fit)
	look_from(rig.shot)
	get_tree().quit_on_go_back = false # Android의 뒤로 가기는 열린 판부터 닫는다
	get_tree().create_timer(1.2).timeout.connect(func() -> void:
		if get_tree().current_scene == self: # 시험이 장면을 띄웠을 때는 먼저 말을 걸지 않는다
			cue("arrive"))


## 화면의 단추들을 잇는다
func _wire_screens() -> void:
	hud.asked.connect(_ask)
	hud.view_pressed.connect(func() -> void: look_from(VIEWS[(VIEWS.find(rig.shot) + 1) % VIEWS.size()]))
	hud.look_wanted.connect(look_from)
	hud.open_wanted.connect(open)
	hud.focus_pressed.connect(_toggle_focus)
	hud.length_pressed.connect(func() -> void: session.set_length(Session.LENGTHS[(Session.LENGTHS.find(session.length) + 1) % Session.LENGTHS.size()]))
	var head := func(up: float) -> Vector3: return harin.skeleton.global_transform * harin.skeleton.get_bone_global_pose(harin.skeleton.find_bone("Head")).origin + Vector3(0, up, 0)
	hud.add_spot("close", "하린", head.bind(0.34), ["seat", "front", "wide", "profile"])
	hud.add_spot("hers", "하린의 태블릿", func() -> Vector3: return hers.world_of(Vector2(hers.size) / 2), AROUND)
	hud.add_spot("window", "창밖", func() -> Vector3: return Vector3(-1.2, 1.5, Stage.WINDOW.z), AROUND)
	hud.add_spot("monitor", "내 태블릿", func() -> Vector3: return mine.world_of(Vector2(mine.size) / 2), AROUND + (["window", "hers"] as Array[String]), true)
	petting.reacted.connect(func(when: String) -> void:
		speech.hush()
		cue(when))
	mine.focus_pressed.connect(_toggle_focus)
	mine.length_picked.connect(session.set_length)
	mine.app_wanted.connect(open)
	mine.submitted.connect(func(text: String) -> void: ctx.bus.publish(&"task.request", { action = "add", text = text, by = "user" }))
	mine.ticked.connect(func(id: String, done: bool) -> void:
		if modules.has("tasks"):
			modules.tasks.book.finish(id) if done else modules.tasks.book.reopen(id))
	mine.wrote.connect(_keep_diary)
	mine.memo.text = _diary().get(_day(), "")
	session.changed.connect(func() -> void: _second = 0.0)
	if modules.has("tasks"):
		modules.tasks.book.changed.connect(func(_kind: StringName, _ids: Array) -> void: _stale = true)
	_stale = true


## 처음 켰으면 대학생룩을 입힌다. 그다음부터는 마켓에서 고른 옷을 옷장이 기억한다
func _dress() -> void:
	if not modules.has("wardrobe"):
		wardrobe.wear("campus")
		return
	var first: bool = ctx.store.read("wardrobe").is_empty()
	modules.wardrobe.attach(harin.model)
	if first and modules.has("market"):
		modules.market.open(FIRST_OUTFIT)
		modules.market.use(FIRST_OUTFIT)


## 단추나 태블릿에서 고른 것을 연다
func open(what: String) -> void:
	if what == "settings":
		open_settings()
	else:
		panels.open(what)


func _show_tasks() -> void:
	if not modules.has("tasks"):
		return
	var now: Dictionary = TaskViews.today(modules.tasks.book)
	var list: Array = now.picks + now.due + now.next + now.done
	mine.show_tasks(list.slice(0, MOST_TASKS).map(func(t: Dictionary) -> Dictionary: return { id = t.id, text = t.text, done = t.done != null }))


# ---------- 일지 ----------
func _day() -> String:
	return Time.get_date_string_from_system()


func _diary() -> Dictionary:
	var days: Variant = ctx.store.read("diary").get("days")
	return days if days is Dictionary else {}


func _keep_diary(text: String) -> void:
	var days := _diary()
	days[_day()] = text
	ctx.store.write("diary", { version = 1, days = days })


## 정해진 순간의 한마디. 이 말만 소리가 난다
func cue(when: String) -> void:
	ctx.bus.publish(&"voice.cue", { when = when, level = session.level() })


func _ask(text: String) -> void:
	speech.hush()
	ctx.bus.publish(&"chat.context", { tasks = _open_tasks(), mode = "focus" if session.mode == "focus" else "" })
	ctx.bus.publish(&"chat.ask", { text = text })


func _on_chat(data: Dictionary) -> void:
	hud.thinking(data.state == &"thinking")
	if data.state == &"problem":
		hud.note(data.text)


func _open_tasks() -> Array:
	return TaskViews.open_tasks(modules.tasks.book).map(func(t: Dictionary) -> String: return t.text) if modules.has("tasks") else []


func _toggle_focus() -> void:
	if session.mode == "focus":
		session.stop()
	else:
		session.start()


func _on_focus_started(_data: Dictionary) -> void:
	petting.focusing = true
	harin.activity.send("WORK")
	speech.hush()
	cue("start")


func _on_focus_ended(_data: Dictionary, when: String) -> void:
	petting.focusing = false
	petting.close = (session.level() - 1) / float(Session.LEVELS.size() - 1)
	harin.activity.send("REST")
	speech.hush()
	cue(when)


func look_from(shot: String) -> void:
	petting.release()
	if shot not in ON_TABLET and mine.gui_get_focus_owner():
		mine.gui_release_focus()
	rig.set_shot(shot)
	hud.show_shot(shot, shot in ON_TABLET)


func open_settings() -> void:
	if is_instance_valid(_sheet):
		return
	var about: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://modules/settings/module.json"))
	var view: Control = load("res://modules/settings/".path_join(about.view)).new()
	_sheet = UI.sheet(_over, "설정", view.start(ctx), 560.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE: # 적다 만 글까지 저장하고 불러온 것을 놓는다
		if panels.current != "":
			panels.close()
		for name: String in modules:
			modules[name].teardown()
		modules = {}
	elif what == NOTIFICATION_APPLICATION_PAUSED and panels.current == "tasks": # Android는 뒤로 간 앱을 말없이 끌 수 있다
		panels.view.flush()
		modules.tasks.save_now()
	if what == NOTIFICATION_WM_GO_BACK_REQUEST: # 열린 것을 닫고, 자리로 돌아오고, 그다음에 끈다
		if is_instance_valid(_sheet):
			_sheet.close()
		elif hud.close_help() or panels.back():
			pass
		elif rig.shot != "seat":
			look_from("seat")
		else:
			get_tree().quit()


func _on_settings(values: Dictionary) -> void:
	if values.get("voice") is Dictionary:
		AudioServer.set_bus_volume_db(AudioServer.get_bus_index("VoiceOut"), linear_to_db(values.voice.volume))
		if not values.voice.on:
			voice.stop()
	if values.get("view") is Dictionary:
		set_quality(values.view.quality)


# ---------- 그래픽 세기 ----------
func set_quality(quality: String) -> void:
	var here := Platform.here()
	var light := quality == "low" or (quality == "auto" and here.quality() == &"low")
	for f in FEATURES:
		feature(f, f in (LIGHT if light else USUAL))
	get_viewport().msaa_3d = Viewport.MSAA_2X if light else Viewport.MSAA_4X
	_limit = { "high": 0, "low": LIGHT_HEIGHT }.get(quality, here.render_height())
	_fit()


## 화소가 아주 촘촘한 화면에서는 3D만 조금 작게 그려 늘린다. 글자는 그대로 또렷하다
func _fit() -> void:
	var window := get_window()
	var stretch := minf(window.size.x / 1920.0, window.size.y / 1080.0)
	window.content_scale_factor = Platform.here().ui_scale(DisplayServer.screen_get_dpi(window.current_screen), stretch)
	var tall := get_viewport().get_texture().get_size().y
	get_viewport().scaling_3d_scale = clampf(_limit / maxf(tall, 1.0), 0.4, 1.0) if _limit else 1.0

extends Node3D
## 부품을 만들어 잇는 곳. 동작은 각 부품에 있다. (웹 main.ts, scene.ts)
## 시험은 tests/run.gd가 이 장면을 띄워 놓고 한다.
## 부품은 전역 이름(class_name) 없이 preload 상수로 부른다. 모듈과 한 프로젝트에 넣어도 이름이 겹치지 않는다(docs/MODULE-CONTRACT.md의 '이름').

const Data := preload("core/data.gd")
const Character := preload("character/character.gd")
const Wardrobe := preload("character/wardrobe.gd")
const CameraRig := preload("stage/camera_rig.gd")
const Daylight := preload("stage/daylight.gd")
const Film := preload("stage/film.gd")
const Gloss := preload("stage/gloss.gd")
const Stage := preload("stage/stage.gd")
const Look := preload("ui/look.gd")
const TabletScreen := preload("ui/tablet_screen.gd")

const FEATURES := ["outline", "dof", "glow", "gloss", "ssr", "probe", "ssao", "ssil", "shadow", "tablet", "grade"]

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
var hud := CanvasLayer.new()
var line := Label.new()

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
	wardrobe.wear("campus")

	mine.attach(stage.my_tablet.find_child("tablet_screen"), true)
	hers.attach(stage.her_tablet.find_child("tablet_screen"), false)
	# 내 태블릿을 보는 구도. 화면에 수직으로 내려다본다
	var middle := mine.world_of(Vector2(mine.size) / 2)
	var away := (stage.my_tablet.global_basis * Vector3(0, sin(deg_to_rad(28)), cos(deg_to_rad(28)))).normalized() * 0.36
	rig.shots.monitor = { from = [middle.x + away.x, middle.y + away.y, middle.z + away.z], to = [middle.x, middle.y, middle.z], fov = 34.0 }
	var over := stage.seat.to_global(Vector3(-1.32, 1.42, -0.42))
	rig.shots.tablet = { from = [over.x, over.y, over.z], to = [middle.x, middle.y - 0.02, middle.z - 0.06], fov = 40.0 }

	add_child(gloss)
	gloss.setup(Stage.DESK, stage.tops, stage.environment)
	voice.bus = "Voice"
	add_child(voice)
	_build_hud()
	set_hour(hour)
	for f in FEATURES:
		feature(f, f in ["outline", "dof", "glow", "gloss", "shadow", "tablet", "grade"])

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

func _unhandled_input(event: InputEvent) -> void:
	if mine.forward(event, rig):
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed:
		var i: int = event.keycode - KEY_1
		if i >= 0 and i < rig.shots.size():
			rig.set_shot(rig.shots.keys()[i])

func say(text: String) -> void:
	line.text = text
	line.get_parent().visible = text != ""

func _build_hud() -> void:
	hud.layer = 2
	add_child(hud)
	var root := Control.new()
	root.theme = Look.theme(20)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(root)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", Look.box(Color(Look.INK, 0.86), 26, 28, 14))
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	panel.offset_left = -520
	panel.offset_right = 520
	panel.offset_top = -170
	panel.offset_bottom = -48
	panel.visible = false
	root.add_child(panel)
	line.add_theme_font_override("font", Look.SPEECH)
	line.add_theme_font_size_override("font_size", 32)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(line)

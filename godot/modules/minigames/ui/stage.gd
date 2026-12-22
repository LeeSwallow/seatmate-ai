extends Control
## 게임이 놓이는 무대. 게임은 1200×720만 알고, 창이 얼마든 이 무대가 맞춰 그린다.
## 펜, 마우스, 키보드를 하나로 모아 게임에 넘긴다. 게임이 보이는 동안에만 그림판(SubViewport)을 가진다.

signal touched # 혼자 노는 중에 사용자가 눌렀다

const Game := preload("../core/minigame.gd")
const SHADER := preload("round_screen.gdshader")
const MOUSE_PRESS := 0.5 # 압력을 모르는 마우스는 늘 이만큼 누른 것으로 친다
const KEYS := {
	KEY_LEFT: &"left", KEY_RIGHT: &"right", KEY_UP: &"up", KEY_DOWN: &"down", KEY_A: &"left", KEY_D: &"right", KEY_W: &"up", KEY_S: &"down",
	KEY_SPACE: &"act", KEY_ENTER: &"act", KEY_KP_ENTER: &"act", KEY_BACKSPACE: &"back", KEY_DELETE: &"back", KEY_TAB: &"next",
}

var game: Control
var running := false:
	set(v):
		running = v
		_view.render_target_update_mode = SubViewport.UPDATE_ALWAYS if v else SubViewport.UPDATE_ONCE
var sound_on := true
var _view := SubViewport.new()
var _screen := TextureRect.new()
var _hand := Control.new() # 혼자 놀 때 보이는 손끝
var _players: Array[AudioStreamPlayer] = []
var _sounds: Dictionary = {}
var _pressed := false
var _press := MOUSE_PRESS
var _eraser := false
var _flipped := false # 펜을 뒤집었는지. 누르기 전의 움직임이 알려 준다


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	clip_contents = true
	_view.size_2d_override = Vector2i(Game.SIZE)
	_view.size_2d_override_stretch = true
	_view.msaa_2d = Viewport.MSAA_4X
	_view.disable_3d = true
	_view.gui_disable_input = true # 입력은 아래에서 직접 넘긴다. 단추와 게임이 같은 키를 함께 받는 일을 막는다
	_view.transparent_bg = true
	add_child(_view)
	_screen.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_screen.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_screen.texture = _view.get_texture()
	var m := ShaderMaterial.new()
	m.shader = SHADER
	_screen.material = m
	add_child(_screen)
	_hand.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hand.draw.connect(_draw_hand)
	add_child(_hand)
	resized.connect(_fit)


func _ready() -> void:
	_fit()


func _fit() -> void:
	var s := minf(size.x / Game.SIZE.x, size.y / Game.SIZE.y)
	_screen.size = (Game.SIZE * s).floor()
	_screen.position = ((size - _screen.size) / 2.0).floor()
	_hand.size = size
	var real := _screen.size * get_global_transform_with_canvas().get_scale()
	if is_inside_tree(): # 화면이 늘어나 보이면 그만큼 촘촘히 그린다
		real *= get_viewport().get_final_transform().get_scale().abs()
	_view.size = Vector2i(real.round()).clamp(Vector2i(16, 16), Vector2i(3840, 2304))
	(_screen.material as ShaderMaterial).set_shader_parameter("box", _screen.size)
	(_screen.material as ShaderMaterial).set_shader_parameter("radius", 18.0)
	if not running:
		_view.render_target_update_mode = SubViewport.UPDATE_ONCE


## 게임 화면이 실제로 차지하는 자리
func area() -> Rect2:
	return Rect2(_screen.position, _screen.size)


func put(new_game: Control, sounds: Dictionary) -> void:
	clear()
	game = new_game
	_sounds = sounds
	game.played.connect(_play)
	_view.add_child(game)
	running = false


func clear() -> void:
	_pressed = false
	running = false
	if game:
		_view.remove_child(game)
		game.queue_free()
	game = null
	_sounds = {}
	for p in _players:
		p.stop()
		p.stream = null


func _process(dt: float) -> void:
	if game and running:
		game.step(minf(dt, 0.05)) # 잠깐 멈칫해도 게임이 건너뛰지 않게
		if game and game.autoplay:
			_hand.queue_redraw()


func to_game(at: Vector2) -> Vector2:
	return (at - _screen.position) * Game.SIZE / _screen.size.max(Vector2.ONE)


func _gui_input(ev: InputEvent) -> void:
	if game == null or not running:
		return
	if ev is InputEventMouseButton and ev.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if game.autoplay:
			if ev.pressed:
				touched.emit()
			return accept_event()
		if ev.pressed:
			grab_focus(true)
			_eraser = _flipped or ev.button_index == MOUSE_BUTTON_RIGHT # 오른쪽 단추는 지우개다
		if ev.pressed != _pressed:
			_pressed = ev.pressed
			game.pointer(&"down" if ev.pressed else &"up", to_game(ev.position), _press, _eraser)
		if not ev.pressed:
			_press = MOUSE_PRESS
			_eraser = false
		accept_event()
	elif ev is InputEventMouseMotion:
		# 압력을 모르는 펜과 마우스는 0을 보낸다
		_press = ev.pressure if ev.pressure > 0.0 else MOUSE_PRESS
		_flipped = ev.pen_inverted
		game.pointer(&"move" if _pressed else &"hover", to_game(ev.position), _press, _eraser or _flipped)
	elif ev is InputEventKey:
		var name: Variant = KEYS.get(ev.keycode)
		if name == null or (name == &"next" and ev.shift_pressed): # Shift+Tab으로는 게임 밖으로 나갈 수 있다
			return
		if ev.pressed and game.autoplay:
			touched.emit()
		elif not ev.echo or name in [&"left", &"right", &"up", &"down"]:
			game.key(name, ev.pressed)
		accept_event()


func _play(name: String, pitch: float) -> void:
	var stream: AudioStream = _sounds.get(name)
	if stream == null or not sound_on or not is_inside_tree():
		return
	var free: AudioStreamPlayer = null
	for p in _players:
		if not p.playing:
			free = p
	if free == null:
		if _players.size() >= 6:
			return
		free = AudioStreamPlayer.new()
		free.bus = &"SFX" if AudioServer.get_bus_index(&"SFX") >= 0 else &"Master"
		add_child(free)
		_players.append(free)
	free.stream = stream
	free.pitch_scale = pitch
	free.volume_db = -8.0
	free.play()


func _draw_hand() -> void:
	if game == null or not game.autoplay or game.ghost.x < 0:
		return
	var at: Vector2 = _screen.position + game.ghost * _screen.size / Game.SIZE
	var r := 15.0 if game.ghost_down else 20.0
	_hand.draw_circle(at, r, Color(0.09, 0.4, 0.85, 0.28 if game.ghost_down else 0.14), true, -1.0, true)
	_hand.draw_circle(at, r, Color(0.09, 0.4, 0.85, 0.9), false, 2.0, true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_FOCUS_EXIT and _pressed and game:
		_pressed = false
		game.pointer(&"up", to_game(get_local_mouse_position()), _press, false)


func _draw() -> void:
	if has_focus(true) and running: # 키보드로 들어왔을 때만 테두리를 보여 준다
		draw_rect(area().grow(1.0), get_theme_color("focus", Game.Builder.SEAT), false, 2.0)

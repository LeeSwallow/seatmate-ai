extends CanvasLayer
## 화면 위에 얹는 것: 하린의 말, 말 걸기, 집중 시계, 여는 버튼들, 장면 속 물건의 이름표. 글쇠가 없는 휴대폰에서도 모두 누를 수 있어야 한다.
## 아래에서 위로: root(늘 보이는 것) → over(화면을 덮는 판) → top(안내와 도움받을 곳. 판이 열려 있어도 보인다)

const Look := preload("look.gd")
const Icons := preload("res://modules/theme/icons.gd")
const Tokens := preload("res://modules/theme/tokens.gd")

signal asked(text: String)
signal open_wanted(name: String) # 할 일, 노트, 마켓, 게임, 설정
signal view_pressed
signal look_wanted(shot: String) # 물건의 이름표나 돌아가기를 눌렀다
signal focus_pressed
signal length_pressed

const DOCK := [["view", "eye", "시점"], ["tasks", "list", "할 일"], ["notes", "pen", "노트"], ["market", "bag", "마켓"], ["minigames", "game", "게임"], ["settings", "settings", "설정"]]
const EDGE := Vector2(70, 40) # 이름표가 화면 끝에서 지키는 여백

var compact := false # 휴대폰: 버튼은 크게, 말풍선은 얼굴을 가리지 않게 낮게
var root := Control.new()
var over := Control.new()
var top := Control.new()
var dock := {} # 이름 → 버튼
var spots := {} # 구도 → { button, at: 장면 속의 자리(Callable), from: 보이는 구도들 }
var camera: Camera3D
var session: Node
var line := Label.new()
var entry := LineEdit.new()
var _bubble := PanelContainer.new()
var _bar := HBoxContainer.new()
var _corner := HBoxContainer.new()
var _timer := PanelContainer.new()
var _time := Label.new()
var _state := Label.new()
var _length: Button
var _go: Button
var _home: Button # 자리로 돌아가기
var _shot := "seat"
var _inside := false # 태블릿을 보고 있다
var _note := Label.new()
var _help := PanelContainer.new()
var _note_left := 0.0


func _ready() -> void:
	layer = 2
	root.theme = Look.theme(22)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	for layer_: Control in [over, top]:
		layer_.set_anchors_preset(Control.PRESET_FULL_RECT)
		layer_.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(layer_)
	top.theme = root.theme
	_build_talk()
	_build_timer()
	_build_corner()
	_build_help()
	get_viewport().size_changed.connect(_place)
	_place()


func say(text: String) -> void:
	line.text = text
	_bubble.visible = text != ""
	_place.call_deferred() # 긴 말이면 말풍선이 위로 자란다


## 잠깐 보였다 사라지는 안내. 하린의 말이 아니라 앱의 말이다
func note(text: String, seconds := 5.0) -> void:
	_note.text = text
	_note.visible = text != ""
	_note_left = seconds


func thinking(on: bool) -> void:
	if on:
		say("…")
	elif line.text == "…":
		say("")


## 도움받을 곳. 저절로 닫히지 않는다
func show_help() -> void:
	_help.visible = true


func close_help() -> bool:
	var was := _help.visible
	_help.visible = false
	return was


## 구도가 바뀌었다. inside: 태블릿을 보고 있어서 말 거는 칸이 화면을 가린다
func show_shot(shot: String, inside: bool) -> void:
	_shot = shot
	_inside = inside
	if inside:
		entry.release_focus()
	_bar.visible = not inside
	_timer.visible = not inside
	_home.visible = shot != "seat"
	_place()


## 장면 속 물건에 이름표를 단다. 누르면 그 구도로 간다. from: 이름표가 보이는 구도
## always: 물건이 화면 밖에 있어도 오른쪽 끝에 남겨 둔다
func add_spot(shot: String, title: String, at: Callable, from: Array, always := false) -> void:
	var b := Button.new()
	b.text = title
	b.icon = Icons.get_icon(&"eye", 18)
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_font_override("font", Look.weight(600))
	b.add_theme_constant_override("h_separation", 6)
	b.add_theme_stylebox_override("normal", Look.box(Color(Look.INK, 0.78), 17, 9, 6))
	b.add_theme_stylebox_override("hover", Look.box(Look.INK, 17, 9, 10))
	b.add_theme_stylebox_override("pressed", Look.box(Color("e8eef9"), 17, 9))
	for state in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(state, Look.FILL)
	b.accessibility_name = title + " 보기"
	b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS # 카메라가 마우스를 따라 살짝 움직여서, 떼기를 기다리면 이름표가 밀려나 눌리지 않는다
	b.custom_minimum_size.y = 52 if compact else 40
	b.pressed.connect(func() -> void: look_wanted.emit(shot))
	root.add_child(b)
	root.move_child(b, 0)
	spots[shot] = { button = b, at = at, from = from, always = always }


## 화면에서 쓸 수 있는 자리. 휴대폰의 카메라 구멍과 올라온 자판을 뺀다
func room() -> Rect2:
	var all := root.size
	var scale := all.x / maxf(DisplayServer.window_get_size().x, 1.0)
	var safe := Rect2(Vector2.ZERO, all)
	if OS.has_feature("mobile"):
		var clear := DisplayServer.get_display_safe_area()
		safe = Rect2(Vector2(clear.position) * scale, Vector2(clear.size) * scale).intersection(safe)
	var keyboard := DisplayServer.virtual_keyboard_get_height() if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD) else 0
	safe.size.y = maxf(120.0, minf(safe.end.y, all.y - keyboard * scale) - safe.position.y)
	return safe


func _process(dt: float) -> void:
	if _note.visible:
		_note_left -= dt
		_note.visible = _note_left > 0.0
	if DisplayServer.has_feature(DisplayServer.FEATURE_VIRTUAL_KEYBOARD):
		_place()
	_place_spots()
	_show_time()


# ---------- 짜기 ----------
func _build_talk() -> void:
	_bubble.add_theme_stylebox_override("panel", Look.box(Color(Look.INK, 0.86), 26, 28, 14))
	_bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bubble.visible = false
	root.add_child(_bubble)
	line.add_theme_font_override("font", Look.SPEECH)
	line.add_theme_font_size_override("font_size", 24 if compact else 32)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.language = Tokens.KOREAN # 낱말 가운데에서 줄을 바꾸지 않는다
	line.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_bubble.add_child(line)
	_bar.add_theme_constant_override("separation", 10)
	root.add_child(_bar)
	entry.placeholder_text = "하린에게 말하기"
	entry.accessibility_name = "하린에게 말하기"
	entry.max_length = 500
	entry.keep_editing_on_text_submit = true
	entry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entry.add_theme_stylebox_override("normal", Look.box(Color(Look.INK, 0.9), 18, 16, 8))
	entry.text_submitted.connect(func(_t: String) -> void: _send())
	_bar.add_child(entry)
	_bar.add_child(_button(&"arrow-up", "보내기", _send))
	_note.add_theme_stylebox_override("normal", Look.box(Color(Look.TEXT, 0.85), 14, 12))
	_note.add_theme_color_override("font_color", Look.INK)
	_note.add_theme_font_size_override("font_size", 20)
	_note.visible = false
	top.add_child(_note)


func _build_corner() -> void:
	_corner.add_theme_constant_override("separation", 8)
	for one: Array in DOCK:
		var b := _button(StringName(one[1]), one[2], view_pressed.emit if one[0] == "view" else open_wanted.emit.bind(one[0]))
		b.text = one[2]
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		b.custom_minimum_size = Vector2(74, 68)
		b.add_theme_font_size_override("font_size", 16)
		b.add_theme_font_override("font", Look.weight(600))
		b.add_theme_constant_override("v_separation", 2)
		dock[one[0]] = b
		_corner.add_child(b)
	root.add_child(_corner)
	_home = _button(&"left", "자리로 돌아가기", look_wanted.emit.bind("seat"))
	_home.text = "돌아가기"
	_home.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT
	_home.visible = false
	root.add_child(_home)


# 왼쪽 위의 시계. 태블릿까지 가지 않아도 집중을 시작하고 멈춘다
func _build_timer() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	_state.add_theme_font_size_override("font_size", 16)
	_state.add_theme_color_override("font_color", Look.MUTED)
	_time.add_theme_font_size_override("font_size", 34)
	_time.add_theme_font_override("font", Look.weight(500))
	_length = Button.new()
	_length.tooltip_text = "집중할 시간 바꾸기"
	_length.custom_minimum_size = Vector2(76, 52)
	_length.add_theme_stylebox_override("normal", Look.box(Look.FIELD, 14, 12))
	_length.pressed.connect(length_pressed.emit)
	_go = Button.new()
	_go.custom_minimum_size = Vector2(118, 52)
	_go.add_theme_font_override("font", Look.weight(700))
	for state in ["normal", "hover", "pressed"]:
		_go.add_theme_stylebox_override(state, Look.box(Look.FILL if state == "normal" else Color("0f56ba"), 14, 12))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		_go.add_theme_color_override(state, Color.WHITE)
	_go.pressed.connect(focus_pressed.emit)
	for node: Control in [_state, _time, _length, _go]:
		node.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(node)
	_timer.add_theme_stylebox_override("panel", Look.box(Color(Look.INK, 0.92), 20, 10, 8))
	_timer.add_child(row)
	root.add_child(_timer)


func _show_time() -> void:
	if session == null:
		return
	_time.text = session.clock()
	_state.text = { idle = "", focus = "집중", rest = "휴식" }[session.mode]
	_state.visible = _state.text != ""
	_length.visible = session.mode == "idle"
	_time.visible = session.mode != "idle"
	_length.text = "%d분" % session.length
	_go.text = { idle = "집중 시작", focus = "멈춤", rest = "바로 집중" }[session.mode]
	_timer.size = _timer.get_combined_minimum_size()


# 물건을 따라다니는 이름표. 화면 밖으로 나가면 숨긴다
func _place_spots() -> void:
	if camera == null:
		return
	var area := room()
	for shot: String in spots:
		var spot: Dictionary = spots[shot]
		var b: Button = spot.button
		var at: Vector3 = spot.at.call()
		var seen := camera.unproject_position(at)
		var outside := camera.is_position_behind(at) or not area.has_point(seen)
		b.visible = _shot in spot.from and (spot.always or not outside)
		if not b.visible:
			continue
		if outside:
			seen = Vector2(area.end.x, area.get_center().y)
		b.size = b.get_combined_minimum_size()
		b.position = seen.clamp(area.position + EDGE, area.end - EDGE) - b.size / 2


func _build_help() -> void:
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 14)
	for one: Array in [["혼자 견디지 않아도 돼요", 28, 700], ["자살예방상담전화 109 (24시간)\n지금 위험하다면 119에 전화해 주세요.", 24, 500]]:
		var l := Label.new()
		l.text = one[0]
		l.add_theme_font_size_override("font_size", one[1])
		l.add_theme_font_override("font", Look.weight(one[2]))
		rows.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	if OS.has_feature("mobile"):
		var call := Button.new()
		call.text = "109에 전화하기"
		call.custom_minimum_size.y = 56
		call.pressed.connect(func() -> void: OS.shell_open("tel:109"))
		row.add_child(call)
	var close := Button.new()
	close.text = "닫기"
	close.custom_minimum_size = Vector2(110, 56)
	close.add_theme_stylebox_override("normal", Look.box(Color("e8eef9"), 14, 12))
	close.pressed.connect(close_help)
	row.add_child(close)
	rows.add_child(row)
	_help.add_theme_stylebox_override("panel", Look.box(Look.INK, 26, 32, 18))
	_help.add_child(rows)
	_help.visible = false
	top.add_child(_help)


func _button(icon: StringName, title: String, action: Callable) -> Button:
	var b := Button.new()
	b.icon = Icons.get_icon(icon, 26)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.tooltip_text = title
	b.accessibility_name = title
	b.custom_minimum_size = Vector2(60, 60)
	b.focus_mode = Control.FOCUS_ALL
	for state in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(state, Look.TEXT)
	b.pressed.connect(action)
	return b


func _send() -> void:
	var text := entry.text.strip_edges()
	entry.clear()
	if text != "":
		asked.emit(text)


## 창의 크기, 휴대폰의 카메라 구멍, 올라온 자판에 맞춰 놓는다
func _place() -> void:
	var gap := 18 if compact else 32
	var safe := room()
	var bottom := safe.end.y - gap
	var wide := minf(safe.size.x - gap * 2, 1040.0)
	var left := safe.get_center().x - wide / 2
	_put(_bar, Rect2(left, bottom - 60, wide, 60))
	line.custom_minimum_size.x = wide - 56
	var tall := maxf(76.0 if compact else 122.0, _bubble.get_combined_minimum_size().y)
	_put(_bubble, Rect2(left, bottom - 60 - 12 - tall, wide, tall))
	_corner.size = _corner.get_combined_minimum_size()
	_corner.position = Vector2(safe.end.x - gap - _corner.size.x, safe.position.y + gap)
	_timer.position = safe.position + Vector2(gap, gap)
	_home.size = _home.get_combined_minimum_size()
	_home.position = safe.position + Vector2(gap, gap + (0.0 if _inside else 84.0))
	_note.size = _note.get_combined_minimum_size()
	_note.position = Vector2(safe.get_center().x - _note.size.x / 2, safe.position.y + gap + 84.0)
	_help.size = _help.get_combined_minimum_size()
	_help.position = safe.get_center() - _help.size / 2


func _put(node: Control, at: Rect2) -> void:
	node.position = at.position
	node.size = at.size

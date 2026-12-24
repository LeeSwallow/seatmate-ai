extends SubViewport
## 태블릿 화면. 3D 표면에 그려지고, 비스듬히 놓여 있어도 마우스와 키보드가 그대로 통한다.
## 화면 면(tablet_screen)은 모서리가 둥근 판이고 UV가 0~1이라, 광선이 닿은 곳을 그대로 화면 좌표로 바꾼다.

const Look := preload("look.gd")
const Icons := preload("res://modules/theme/icons.gd")

const PIXELS := Vector2i(1280, 871) # 화면 면의 비율 0.244 × 0.166
const FACE := Vector2(0.244, 0.166)
const DAYS := ["일", "월", "화", "수", "목", "금", "토"]
const APPS := [["tasks", "list", "할 일"], ["notes", "pen", "노트"], ["market", "bag", "마켓"], ["minigames", "game", "게임"]]

signal submitted(text: String) # 할 일을 적었다
signal ticked(id: String, on: bool) # 할 일에 표시하거나 지웠다
signal focus_pressed # 집중을 시작하거나 멈추는 단추
signal length_picked(minutes: int)
signal wrote(text: String) # 일지를 고쳤다
signal app_wanted(name: String)

var surface: MeshInstance3D
var memo := TextEdit.new()
var entry := LineEdit.new()
var start := Button.new()
var tasks := VBoxContainer.new()
var lengths := HBoxContainer.new()
var _date: Label
var _clock: Label
var _timer: Label
var _focus_title: Label
var _empty: Label
var clicks := 0 # 시험에서 센다
var last_at := Vector2.ZERO
var _inside := false
var _to_face: Transform3D # 화면 면의 기준 좌표 → 태블릿 노드 좌표

func attach(face: MeshInstance3D, live: bool) -> void:
	surface = face
	size = PIXELS
	own_world_3d = true
	disable_3d = true
	msaa_2d = Viewport.MSAA_4X
	oversampling = false
	gui_embed_subwindows = true
	render_target_update_mode = SubViewport.UPDATE_ALWAYS if live else SubViewport.UPDATE_ONCE
	face.add_child(self)
	_find_plane(face)
	var m := ShaderMaterial.new()
	m.shader = preload("res://app/shaders/screen.gdshader")
	m.set_shader_parameter("page", get_texture())
	face.material_override = m
	_build()
	RenderingServer.frame_post_draw.connect(_place_ime)

## 입력기 창(한자 고르기)을 글자 옆에 띄운다. 엔진은 3D 표면에 놓인 입력 칸의 자리를 모른다(고도 이슈 103555)
func _place_ime() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_IME): # Android는 자판이 스스로 자리를 잡는다
		return
	var box := gui_get_focus_owner()
	var camera := get_parent().get_viewport().get_camera_3d() if get_parent() else null
	if camera == null or not (box is LineEdit or box is TextEdit):
		return
	var area := box.get_global_rect()
	var to_window := get_parent().get_window().get_final_transform()
	var low: Vector2 = to_window * camera.unproject_position(world_of(area.position))
	var high: Vector2 = to_window * camera.unproject_position(world_of(area.end))
	DisplayServer.window_set_ime_position(to_window * camera.unproject_position(world_of(_caret(box))))
	DisplayServer.window_set_ime_rect(Rect2i(low, high - low).abs())

func _caret(box: Control) -> Vector2:
	var area := box.get_global_rect()
	return area.position + (Vector2((box as TextEdit).get_caret_draw_pos()) if box is TextEdit else Vector2(20, area.size.y))

## 지금 적고 있는 줄의 자리(3D). 적고 있지 않으면 null
func typing_at() -> Variant:
	var box := gui_get_focus_owner()
	return world_of(_caret(box)) if box is LineEdit or box is TextEdit else null

## 기울어진 면의 가운데와 축을 꼭짓점과 UV에서 읽는다. 태블릿 각도를 블렌더에서 바꿔도 여기는 그대로다
func _find_plane(face: MeshInstance3D) -> void:
	var a := face.mesh.surface_get_arrays(0)
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var far := [0, 0, 0]
	for i in v.size():
		if uv[i].x + uv[i].y < uv[far[0]].x + uv[far[0]].y: far[0] = i
		if uv[i].x - uv[i].y > uv[far[1]].x - uv[far[1]].y: far[1] = i
		if uv[i].y - uv[i].x > uv[far[2]].y - uv[far[2]].x: far[2] = i
	# 세 점으로 (u, v) → 위치의 선형식을 푼다
	var d1 := uv[far[1]] - uv[far[0]]
	var d2 := uv[far[2]] - uv[far[0]]
	var e1 := v[far[1]] - v[far[0]]
	var e2 := v[far[2]] - v[far[0]]
	var det := d1.x * d2.y - d2.x * d1.y
	var du := (e1 * d2.y - e2 * d1.y) / det
	var dv := (e2 * d1.x - e1 * d2.x) / det
	_to_face = Transform3D(Basis(du, dv, du.cross(dv).normalized()), v[far[0]] - du * uv[far[0]].x - dv * uv[far[0]].y)

## 마우스가 화면 면 위에 있으면 화면 좌표, 아니면 null
func locate(camera: Camera3D, mouse: Vector2) -> Variant:
	var into := (surface.global_transform * _to_face).affine_inverse()
	var from := into * camera.project_ray_origin(mouse)
	var way := into.basis * camera.project_ray_normal(mouse)
	if absf(way.z) < 1e-6:
		return null
	var t := -from.z / way.z
	var hit := from + way * t
	if t < 0 or hit.x < 0 or hit.x > 1 or hit.y < 0 or hit.y > 1:
		return null
	return Vector2(hit.x, hit.y) * Vector2(size)

## 화면 위의 한 점이 세계의 어디인가. 시험에서 누를 자리를 찾을 때 쓴다
func world_of(pixel: Vector2) -> Vector3:
	var at := pixel / Vector2(size)
	return surface.global_transform * _to_face * Vector3(at.x, at.y, 0)

## 마우스와 글쇠를 넘긴다. 태블릿이 받았으면 true
func forward(event: InputEvent, camera: Camera3D) -> bool:
	if event is InputEventMouse:
		var at: Variant = locate(camera, event.position)
		if at == null:
			if _inside:
				_inside = false
				notify_mouse_exited()
			return false
		if not _inside:
			_inside = true
			notify_mouse_entered()
		last_at = at
		var copy := event.duplicate() as InputEventMouse
		copy.position = at
		copy.global_position = at
		push_input(copy, true)
		return true
	if event is InputEventKey and gui_get_focus_owner():
		push_input(event, true)
		return true
	return false

# ---------- 화면 내용 ----------
func _build() -> void:
	var root := Control.new()
	root.theme = Look.theme(22)
	root.size = PIXELS
	add_child(root)
	var paper := TextureRect.new()
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color("dff3f2"))
	g.gradient.set_color(1, Color("eadcfb"))
	g.gradient.add_point(0.5, Color("e3edfb"))
	g.fill_to = Vector2(1, 1)
	paper.texture = g
	paper.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(paper)
	var frame := MarginContainer.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		frame.add_theme_constant_override("margin_" + side, 26)
	root.add_child(frame)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 16)
	frame.add_child(rows)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 14)
	rows.add_child(bar)
	bar.add_child(_text("오늘", 30, 700))
	_date = _text("", 20, 400, Look.MUTED)
	_date.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(_date)
	_clock = _text("", 20, 500)
	bar.add_child(_clock)
	var columns := HBoxContainer.new()
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 16)
	rows.add_child(columns)

	var left := _card(columns, 1.1)
	left.add_child(_text("할 일", 24, 700))
	_empty = _text("아직 적은 일이 없어요.\n오늘 할 일을 하나 적어 보세요.", 20, 400, Look.MUTED)
	left.add_child(_empty)
	var roll := ScrollContainer.new()
	roll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	roll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(roll)
	roll.add_child(tasks)
	tasks.add_theme_constant_override("separation", 6)
	tasks.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	entry.placeholder_text = "할 일 추가"
	entry.custom_minimum_size.y = 58
	entry.keep_editing_on_text_submit = true # 이어서 적는다. 끄면 Android에서 자판을 닫으라는 말이 두 번 가서 어두운 막이 남는다
	entry.text_submitted.connect(func(text: String):
		if text.strip_edges():
			submitted.emit(text.strip_edges())
		entry.clear())
	left.add_child(entry)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 16)
	columns.add_child(right)
	var focus := _card(right, 1.0, false)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	focus.add_child(head)
	_focus_title = _text("집중", 24, 700)
	_focus_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(_focus_title)
	head.add_child(lengths)
	lengths.add_theme_constant_override("separation", 6)
	_timer = _text("25:00", 74, 300)
	focus.add_child(_timer)
	start.text = "집중 시작"
	start.custom_minimum_size.y = 62
	start.add_theme_font_override("font", Look.weight(700))
	for state in ["normal", "hover", "pressed"]:
		start.add_theme_stylebox_override(state, Look.box(Look.FILL if state == "normal" else Color("0f56ba"), 16, 12))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		start.add_theme_color_override(state, Color.WHITE)
	start.pressed.connect(func():
		clicks += 1
		focus_pressed.emit())
	focus.add_child(start)
	var diary := _card(right, 1.0)
	diary.size_flags_vertical = Control.SIZE_EXPAND_FILL
	diary.add_child(_text("일지", 24, 700))
	memo.placeholder_text = "오늘 어땠는지 적어 보세요."
	memo.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	memo.size_flags_vertical = Control.SIZE_EXPAND_FILL
	diary.add_child(memo)
	memo.text_changed.connect(func() -> void: wrote.emit(memo.text))

	var shelf := HBoxContainer.new()
	shelf.add_theme_constant_override("separation", 12)
	rows.add_child(shelf)
	for app: Array in APPS:
		var b := Button.new()
		b.text = app[2]
		b.icon = Icons.get_icon(StringName(app[1]), 28)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_constant_override("h_separation", 12)
		b.add_theme_font_override("font", Look.weight(600))
		for state in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
			b.add_theme_color_override(state, Look.FILL)
		b.custom_minimum_size.y = 66
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void: app_wanted.emit(app[0]))
		shelf.add_child(b)

## 화면에 닿은 자리인지. 옆에서 보면 얇으니 grow만큼 넉넉하게 본다
func covers(camera: Camera3D, mouse: Vector2, grow := 12.0) -> bool:
	var area := Rect2()
	for i in 4:
		var at := world_of(Vector2(i % 2, i / 2) * Vector2(size))
		if camera.is_position_behind(at):
			return false
		var seen := camera.unproject_position(at)
		area = Rect2(seen, Vector2.ZERO) if i == 0 else area.expand(seen)
	return area.grow(grow).has_point(mouse)

## list: [{ id, text, done }]
func show_tasks(list: Array) -> void:
	for old in tasks.get_children():
		tasks.remove_child(old)
		old.queue_free()
	for one: Dictionary in list:
		_add_task(one)
	_empty.visible = list.is_empty()

func show_time(unix: float) -> void:
	var now := Time.get_datetime_dict_from_unix_time(int(unix) + Time.get_time_zone_from_system().bias * 60)
	_date.text = "%d월 %d일 %s요일" % [now.month, now.day, DAYS[now.weekday]]
	_clock.text = "%s %d:%02d" % ["오전" if now.hour < 12 else "오후", (now.hour + 11) % 12 + 1, now.minute]

## session: session.gd와 같은 값을 가진 것
func show_session(session: Node) -> void:
	_timer.text = session.clock()
	_focus_title.text = "쉬는 시간" if session.mode == "rest" else "집중"
	start.text = { idle = "집중 시작", focus = "멈춤", rest = "바로 집중" }[session.mode]
	lengths.visible = session.mode == "idle"
	if lengths.get_child_count() == 0:
		for minutes: int in session.LENGTHS:
			var b := Button.new()
			b.text = "%d분" % minutes
			b.set_meta(&"minutes", minutes)
			b.toggle_mode = true
			b.add_theme_font_size_override("font_size", 18)
			b.add_theme_stylebox_override("pressed", Look.box(Color(Look.FILL, 0.16), 12, 9))
			for state in ["normal", "hover"]:
				b.add_theme_stylebox_override(state, Look.box(Look.FIELD if state == "normal" else Color(Look.FILL, 0.1), 12, 9))
			b.pressed.connect(func() -> void: length_picked.emit(minutes))
			lengths.add_child(b)
	for b: Button in lengths.get_children():
		b.set_pressed_no_signal(b.get_meta(&"minutes") == session.length)

func _add_task(one: Dictionary) -> void:
	var box := CheckBox.new()
	box.text = one.text
	box.button_pressed = one.done
	box.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if one.done:
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			box.add_theme_color_override(state, Look.MUTED)
	box.add_theme_constant_override("h_separation", 14)
	box.custom_minimum_size.y = 52
	for state in ["unchecked", "checked"]:
		box.add_theme_icon_override(state, _tick(state == "checked"))
	box.toggled.connect(func(on: bool) -> void:
		clicks += 1
		ticked.emit(one.id, on))
	tasks.add_child(box)

func _tick(on: bool) -> Texture2D:
	var svg := '<svg xmlns="http://www.w3.org/2000/svg" width="30" height="30"><rect x="2" y="2" width="26" height="26" rx="8" fill="%s" stroke="%s" stroke-width="2.4"/>%s</svg>' % ["#1667d9" if on else "#ffffff", "#1667d9" if on else "#485165", '<path d="M8.5 15.5l4.5 4.5 8.5-9.5" fill="none" stroke="#fff" stroke-width="3" stroke-linecap="round" stroke-linejoin="round"/>' if on else ""]
	var image := Image.new()
	image.load_svg_from_string(svg)
	return ImageTexture.create_from_image(image)

func _text(text: String, px: int, heavy: int, color := Look.TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_font_override("font", Look.weight(heavy))
	l.add_theme_color_override("font_color", color)
	return l

func _card(parent: Control, share: float, tall := true) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_stretch_ratio = share
	if tall:
		panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(panel)
	var inside := VBoxContainer.new()
	inside.add_theme_constant_override("separation", 10)
	panel.add_child(inside)
	return inside

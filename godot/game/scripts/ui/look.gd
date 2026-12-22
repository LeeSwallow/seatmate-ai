class_name Look
## 화면의 색과 모양. 웹 style.css의 변수를 옮겼다

const INK := Color("fcfdff")
const TEXT := Color("1b2130")
const MUTED := Color("485165")
const FILL := Color("1667d9")
const FIELD := Color(0.204, 0.267, 0.408, 0.08)
const SPEECH := preload("res://assets/fonts/GowunDodum-Regular.ttf")
const PLAIN := preload("res://assets/fonts/PretendardVariable.ttf")

static func box(color: Color, radius := 18, pad := 14, shadow := 0) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.corner_detail = 12
	s.anti_aliasing_size = 0.8
	if shadow:
		s.shadow_size = shadow
		s.shadow_color = Color(0.094, 0.125, 0.204, 0.12)
		s.shadow_offset = Vector2(0, 3)
	return s

static func weight(value: int) -> FontVariation:
	var f := FontVariation.new()
	f.base_font = PLAIN
	f.variation_opentype = { TextServerManager.get_primary_interface().name_to_tag("wght"): value }
	return f

static func theme(size := 20) -> Theme:
	var t := Theme.new()
	t.default_font = PLAIN
	t.default_font_size = size
	for type in ["Label", "Button", "CheckBox", "LineEdit", "TextEdit"]:
		t.set_color("font_color", type, TEXT)
	for state in ["font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(state, "Button", TEXT)
		t.set_color(state, "CheckBox", TEXT)
	var ring := box(Color.TRANSPARENT, 14, 0)
	ring.set_border_width_all(3)
	ring.border_color = FILL
	ring.set_expand_margin_all(3)
	for type in ["Button", "CheckBox", "LineEdit", "TextEdit"]:
		t.set_stylebox("focus", type, ring)
	for state in ["normal", "hover", "pressed"]:
		t.set_stylebox(state, "Button", box(INK if state == "normal" else Color("e8eef9"), 14, 12))
	t.set_stylebox("normal", "LineEdit", box(FIELD, 14, 14))
	t.set_stylebox("normal", "TextEdit", box(Color.TRANSPARENT, 14, 6))
	for type in ["LineEdit", "TextEdit"]:
		t.set_color("font_placeholder_color", type, MUTED)
		t.set_color("caret_color", type, FILL)
		t.set_color("selection_color", type, Color(FILL, 0.25))
	t.set_stylebox("panel", "PanelContainer", box(Color(INK, 0.92), 22, 18, 8))
	return t

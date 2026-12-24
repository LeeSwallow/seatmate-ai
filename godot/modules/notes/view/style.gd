extends RefCounted
## 색과 크기. 이름과 값은 theme 모듈과 같다. theme.changed 소식이 오면 그 색과 글꼴로 바꾼다. 종이는 어두운 화면에서도 희다.

const Icons := preload("icons.gd")

const LIGHT := {
	bg = "#e9edf4", surface = "#ffffff", inset = "#f3f5f9", text = "#1b2130", muted = "#485165", line = "#d5dbe6", outline = "#76819a",
	accent = "#1667d9", on_accent = "#ffffff", accent_soft = "#e0ebfc", accent_text = "#0a52b5", danger = "#b4263c", shadow = "#1b254018",
}
const TARGET := 44
const KOREAN := "ko-u-lw-phrase"

const SEAT := &"Seat" # theme 모듈이 색을 넣어 두는 자리

var colors := {}
var _font: Font


func _init(from: Theme = null) -> void:
	for k: String in LIGHT:
		colors[k] = from.get_color(k, SEAT) if from != null and from.has_color(k, SEAT) else Color(LIGHT[k])
	if from != null:
		_font = from.default_font


func box(color: Color, radius := 12, pad := Vector2(12, 8), border := Color.TRANSPARENT, shade := 0) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(radius)
	b.content_margin_left = pad.x
	b.content_margin_right = pad.x
	b.content_margin_top = pad.y
	b.content_margin_bottom = pad.y
	b.anti_aliasing_size = 0.6
	if border.a > 0.0:
		b.border_color = border
		b.set_border_width_all(1)
	if shade > 0:
		b.shadow_color = colors.shadow
		b.shadow_size = shade
		b.shadow_offset = Vector2(0, shade * 0.25)
	return b


func theme() -> Theme:
	var t := Theme.new()
	if _font == null:
		var font := SystemFont.new()
		font.font_names = ["Pretendard", "Pretendard Variable", "Malgun Gothic", "Apple SD Gothic Neo", "Noto Sans KR", "Noto Sans CJK KR", "sans-serif"]
		font.font_weight = 500
		font.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		_font = font
	t.default_font = _font
	t.default_font_size = 15
	t.set_color(&"font_color", &"Label", colors.text)
	t.set_stylebox(&"panel", &"PanelContainer", box(colors.surface, 0, Vector2.ZERO))
	for state: StringName in [&"font_color", &"font_hover_color", &"font_focus_color"]:
		t.set_color(state, &"Button", colors.text)
	for state: StringName in [&"font_pressed_color", &"font_hover_pressed_color"]:
		t.set_color(state, &"Button", colors.accent_text)
	t.set_color(&"font_disabled_color", &"Button", Color(colors.muted, 0.45))
	t.set_color(&"icon_disabled_color", &"Button", Color(1, 1, 1, 0.35))
	t.set_constant(&"h_separation", &"Button", 8)
	t.set_icon(&"clear", &"LineEdit", Icons.icon("close", colors.muted))
	t.set_stylebox(&"normal", &"Button", box(Color.TRANSPARENT, 10, Vector2(10, 6)))
	t.set_stylebox(&"disabled", &"Button", box(Color.TRANSPARENT, 10, Vector2(10, 6)))
	t.set_stylebox(&"hover", &"Button", box(colors.inset, 10, Vector2(10, 6)))
	t.set_stylebox(&"pressed", &"Button", box(colors.accent_soft, 10, Vector2(10, 6)))
	t.set_stylebox(&"hover_pressed", &"Button", box(colors.accent_soft, 10, Vector2(10, 6)))
	var ring := box(Color.TRANSPARENT, 11, Vector2(10, 6), colors.accent)
	ring.set_border_width_all(2)
	ring.draw_center = false
	t.set_stylebox(&"focus", &"Button", ring)
	# 그림만 있는 단추. 안쪽 여백을 줄여 좁은 창에서도 한 줄에 들어가게 한다
	t.set_type_variation(&"NoteIcon", &"Button")
	for state: StringName in [&"normal", &"disabled", &"hover", &"pressed", &"hover_pressed", &"focus"]:
		var tight := t.get_stylebox(state, &"Button").duplicate() as StyleBoxFlat
		tight.content_margin_left = 5
		tight.content_margin_right = 5
		t.set_stylebox(state, &"NoteIcon", tight)
	t.set_color(&"font_color", &"LineEdit", colors.text)
	t.set_color(&"font_placeholder_color", &"LineEdit", colors.muted)
	t.set_color(&"caret_color", &"LineEdit", colors.accent)
	t.set_color(&"selection_color", &"LineEdit", Color(colors.accent, 0.22))
	t.set_stylebox(&"normal", &"LineEdit", box(colors.inset, 10, Vector2(12, 8)))
	var active := box(colors.surface, 10, Vector2(12, 8), colors.accent)
	active.set_border_width_all(2)
	t.set_stylebox(&"focus", &"LineEdit", active)
	t.set_stylebox(&"read_only", &"LineEdit", box(colors.inset, 10, Vector2(12, 8)))
	var grip := box(Color(colors.outline, 0.45), 3, Vector2(3, 3))
	t.set_stylebox(&"grabber", &"VScrollBar", grip)
	t.set_stylebox(&"grabber_highlight", &"VScrollBar", box(Color(colors.outline, 0.7), 3, Vector2(3, 3)))
	t.set_stylebox(&"grabber_pressed", &"VScrollBar", box(colors.outline, 3, Vector2(3, 3)))
	t.set_stylebox(&"scroll", &"VScrollBar", box(Color.TRANSPARENT, 3, Vector2(3, 3)))
	t.set_stylebox(&"panel", &"TooltipPanel", box(colors.text, 8, Vector2(10, 6)))
	t.set_color(&"font_color", &"TooltipLabel", colors.surface)
	t.set_font_size(&"font_size", &"TooltipLabel", 13)
	return t

extends RefCounted
## 화면 조각과 기본 모양. 꾸밈 모듈의 Theme을 받으면 그것을 쓰고, 없으면 여기 것을 쓴다.
## 꾸밈 모듈이 망가졌을 때도 이 화면은 읽을 수 있어야 해서 따로 갖고 있다. 이름은 꾸밈 모듈과 같다.

const SEAT := &"Seat"
const KOREAN := "ko-u-lw-phrase"
const COLORS := {
	bg = "#e9edf4", surface = "#ffffff", inset = "#f3f5f9", text = "#1b2130", muted = "#485165", line = "#d5dbe6", outline = "#76819a",
	accent = "#1667d9", accent_soft = "#e0ebfc", accent_text = "#0a52b5", on_accent = "#ffffff",
	danger = "#b4263c", danger_soft = "#fbe4e7", good = "#13694c", good_soft = "#daf0e5", now = "#d1343f", scrim = "#18203466",
}

static var _plain: Theme


static func theme_of(diag: Node) -> Theme:
	if diag and diag.theme and diag.theme.has_color("accent", SEAT):
		return diag.theme
	if _plain == null:
		_plain = _make()
	return _plain


static func color(node: Control, name: StringName) -> Color:
	return node.get_theme_color(name, SEAT) if node.has_theme_color(name, SEAT) else Color.html(COLORS.get(name, "#1b2130"))


static func label(text: String, kind := &"Body", wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = kind
	l.language = KOREAN
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


static func button(text: String, kind: StringName, pressed: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = kind
	b.pressed.connect(pressed)
	return b


static func panel(kind: StringName) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = kind
	return p


static func column(gap := 8) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	return v


static func row(gap := 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	return h


static func _make() -> Theme:
	var t := Theme.new()
	var c := {}
	for name: String in COLORS:
		c[name] = Color.html(COLORS[name])
		t.set_color(name, SEAT, c[name])
	t.default_font_size = 17
	t.set_color("font_color", "Label", c.text)
	for kind: Array in [[&"Caption", 13, c.muted], [&"Small", 15, c.muted], [&"Body", 17, c.text], [&"Strong", 17, c.text], [&"Heading", 20, c.text], [&"Title", 28, c.text]]:
		t.set_type_variation(kind[0], "Label")
		t.set_font_size("font_size", kind[0], kind[1])
		t.set_color("font_color", kind[0], kind[2])
		t.set_constant("line_spacing", kind[0], 6)
	for kind: Array in [[&"SheetPanel", c.surface, 26, 24], [&"Inset", c.inset, 18, 14], [&"Card", c.surface, 18, 14], [&"ToastPanel", c.text, 16, 14]]:
		t.set_type_variation(kind[0], "PanelContainer")
		t.set_stylebox("panel", kind[0], _box(kind[1], kind[2], kind[3]))
	var clear := Color(c.surface, 0.0)
	for kind: Array in [
		[&"Primary", c.accent, c.on_accent], [&"Tonal", c.accent_soft, c.accent_text], [&"Quiet", c.inset, c.text], [&"Plain", clear, c.accent_text],
		[&"Row", clear, c.text], [&"Chip", c.surface, c.text], [&"OnToast", clear, c.surface],
	]:
		t.set_type_variation(kind[0], "Button")
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			var fill: Color = kind[1]
			if state == "hover":
				fill = Color(c.text, 0.06) if fill.a == 0.0 else fill.darkened(0.05)
			elif state in ["pressed", "hover_pressed"]:
				fill = c.accent_soft if kind[0] in [&"Chip", &"Row"] else fill.darkened(0.1)
			t.set_stylebox(state, kind[0], _box(fill, 12, 14, 9))
		var ring := _box(clear, 14, 14, 9)
		ring.draw_center = false
		ring.set_border_width_all(3)
		ring.border_color = c.accent
		t.set_stylebox("focus", kind[0], ring)
		for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			t.set_color(state, kind[0], kind[2])
		t.set_font_size("font_size", kind[0], 16)
	for kind: String in ["TextEdit", "LineEdit"]:
		var field := _box(c.inset, 12, 12)
		field.set_border_width_all(1)
		field.border_color = c.outline
		t.set_stylebox("normal", kind, field)
		t.set_stylebox("read_only", kind, _box(c.inset, 12, 12))
		t.set_color("font_color", kind, c.text)
		t.set_color("font_readonly_color", kind, c.text)
		t.set_color("font_placeholder_color", kind, c.muted)
		t.set_color("caret_color", kind, c.accent)
	t.set_color("background_color", "TextEdit", Color.TRANSPARENT)
	return t


static func _box(fill: Color, radius: int, side: int, top := -1) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.set_corner_radius_all(radius)
	b.set_content_margin_all(side)
	if top >= 0:
		b.content_margin_top = top
		b.content_margin_bottom = top
	return b

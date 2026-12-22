extends RefCounted
## 설정값으로 Theme 하나를 만든다. 화면은 Theme만 갈아 끼우면 색과 글자가 함께 바뀐다.

const Tokens := preload("tokens.gd")
const SEAT := &"Seat" # 우리 색과 값이 들어 있는 자리. get_theme_color("accent", "Seat")처럼 읽는다

static var _fonts: Dictionary = {}
static var _made: Dictionary = {}


## options: dark(어둡게), contrast(고대비), scale(글자 1.0~1.5), motion(움직임)
static func build(options: Dictionary = {}) -> Theme:
	var dark: bool = options.get("dark", false)
	var contrast: bool = options.get("contrast", false)
	var scale: float = clampf(options.get("scale", 1.0), 1.0, 1.5)
	var motion: bool = options.get("motion", true)
	var key := "%s %s %.2f %s" % [dark, contrast, scale, motion]
	if not _made.has(key):
		if _made.size() > 3:
			_made.clear() # 네 벌까지만 들고 있는다
		_made[key] = _make(dark, contrast, scale, motion)
	return _made[key]


static func release() -> void:
	_made.clear()
	_fonts.clear()


static func font(weight: int, tabular := false) -> Font:
	var key := "%d %s" % [weight, tabular]
	if not _fonts.has(key):
		var v := FontVariation.new()
		v.base_font = _file("PretendardVariable.ttf")
		v.variation_opentype = {_tag("wght"): weight}
		if tabular:
			v.opentype_features = {_tag("tnum"): 1}
		_fonts[key] = v
	return _fonts[key]


## 하린의 손글씨와 손으로 적은 메모. 없는 글자는 본문 글꼴로 넘어간다.
static func hand() -> Font:
	if not _fonts.has("hand"):
		var v := FontVariation.new()
		v.base_font = _file("NanumPenScript-Regular.ttf")
		v.fallbacks = [font(450)]
		_fonts["hand"] = v
	return _fonts["hand"]


static func _file(name: String) -> Font:
	var path := (Tokens as Script).resource_path.get_base_dir().path_join("fonts").path_join(name)
	var found: Font = load(path) if ResourceLoader.exists(path) else null
	if found == null:
		var raw := FontFile.new()
		if raw.load_dynamic_font(path) == OK:
			found = raw
	return found if found else ThemeDB.fallback_font


static func _tag(name: String) -> int:
	return TextServerManager.get_primary_interface().name_to_tag(name)


static func _make(dark: bool, contrast: bool, scale: float, motion: bool) -> Theme:
	var t := Theme.new()
	var c := {}
	var raw := Tokens.palette(dark, contrast)
	for name: String in raw:
		c[name] = Color.html(raw[name])
		t.set_color(name, SEAT, c[name])
	for name: StringName in Tokens.INKS:
		var pair: Array = Tokens.INKS[name][1 if dark else 0]
		var ink := Color.html(pair[1])
		if contrast:
			ink = ink.lightened(0.45) if dark else ink.darkened(0.45)
		t.set_color("%s_soft" % name, SEAT, Color.html(pair[0]) if not contrast else c.surface)
		t.set_color("%s_ink" % name, SEAT, ink)
	t.set_constant("scale", SEAT, roundi(scale * 100))
	t.set_constant("motion", SEAT, 1 if motion else 0)
	t.set_constant("target", SEAT, roundi(Tokens.TARGET * lerpf(1.0, scale, 0.6)))
	t.set_constant("dark", SEAT, 1 if dark else 0)
	t.set_constant("contrast", SEAT, 1 if contrast else 0)

	t.default_font = font(450)
	t.default_font_size = roundi(17 * scale)
	_labels(t, c, scale)
	_panels(t, c, contrast)
	_buttons(t, c, scale, contrast)
	_fields(t, c, contrast)
	_scroll(t, c)
	return t


static func size_of(name: StringName, scale: float) -> int:
	# 큰 글자는 덜 키운다. 150%에서 제목이 화면을 다 차지하지 않게 한다
	var base: float = Tokens.TYPE[name][0]
	var grow := scale if base <= 20.0 else lerpf(1.0, scale, 0.6)
	return roundi(base * grow)


static func _labels(t: Theme, c: Dictionary, scale: float) -> void:
	t.set_color("font_color", "Label", c.text)
	t.set_constant("line_spacing", "Label", 7)
	for name: StringName in Tokens.TYPE:
		var spec: Array = Tokens.TYPE[name]
		var kind := StringName(name)
		t.set_type_variation(kind, "Label")
		t.set_font_size("font_size", kind, size_of(name, scale))
		t.set_constant("line_spacing", kind, roundi(int(spec[2]) * scale))
		t.set_color("font_color", kind, c.text)
		if name == &"Note":
			t.set_font("font", kind, hand())
		else:
			t.set_font("font", kind, font(spec[1], name in [&"Number", &"BigNumber"]))
	t.set_color("font_color", "Caption", c.muted)
	t.set_color("font_color", "Small", c.muted)
	t.set_color("font_color", "Note", c.harin)
	t.set_color("default_color", "RichTextLabel", c.text)
	t.set_font("normal_font", "RichTextLabel", font(450))
	t.set_font("bold_font", "RichTextLabel", font(680))
	t.set_font_size("normal_font_size", "RichTextLabel", roundi(17 * scale))
	t.set_constant("line_separation", "RichTextLabel", roundi(7 * scale))


static func box(fill: Color, radius: int, pad := Vector4i.ZERO, border := 0, edge := Color.TRANSPARENT) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.set_corner_radius_all(radius)
	b.corner_detail = 8
	b.content_margin_left = pad.x
	b.content_margin_top = pad.y
	b.content_margin_right = pad.z
	b.content_margin_bottom = pad.w
	if border > 0:
		b.set_border_width_all(border)
		b.border_color = edge
	return b


static func _panels(t: Theme, c: Dictionary, contrast: bool) -> void:
	var r: Dictionary = Tokens.RADIUS
	var edge := 2 if contrast else 0
	var add := func(name: StringName, b: StyleBox) -> void:
		t.set_type_variation(name, "PanelContainer")
		t.set_stylebox("panel", name, b)
	t.set_stylebox("panel", "PanelContainer", StyleBoxEmpty.new())
	t.set_stylebox("panel", "Panel", box(c.surface, r.card))
	add.call(&"Screen", box(c.bg, 0))
	add.call(&"Card", box(c.surface, r.card, Vector4i(16, 14, 16, 14), edge, c.outline))
	add.call(&"Inset", box(c.inset, r.card, Vector4i(12, 12, 12, 12), edge, c.line))
	var lifted := box(c.raised, r.card, Vector4i(16, 14, 16, 14), edge, c.outline)
	lifted.shadow_color = Color(c.shadow, minf(1.0, c.shadow.a * 1.6))
	lifted.shadow_size = 18
	lifted.shadow_offset = Vector2(0, 6)
	add.call(&"Lifted", lifted)
	var sheet := box(c.surface, r.sheet, Vector4i(24, 20, 24, 20), edge, c.outline)
	sheet.shadow_color = c.shadow
	sheet.shadow_size = 24
	add.call(&"SheetPanel", sheet)
	var toast := box(c.text, 16, Vector4i(18, 6, 8, 6))
	toast.shadow_color = c.shadow
	toast.shadow_size = 14
	toast.shadow_offset = Vector2(0, 4)
	add.call(&"ToastPanel", toast)
	add.call(&"Track", box(c.track, 14, Vector4i(4, 4, 4, 4), edge, c.outline))
	add.call(&"Drop", _dashless(c, r.card))
	var line := StyleBoxLine.new()
	line.color = c.line
	line.thickness = 2 if contrast else 1
	t.set_stylebox("separator", "HSeparator", line)
	t.set_constant("separation", "HSeparator", 1)


# 비어 있는 칸. 받을 수 있다는 것이 보이게 테두리만 둔다
static func _dashless(c: Dictionary, radius: int) -> StyleBoxFlat:
	return box(Color(c.surface, 0.35), radius, Vector4i(16, 14, 16, 14), 2, c.line)


static func focus_ring(c: Dictionary, radius: int, gap := 3) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.draw_center = false
	b.set_border_width_all(3)
	b.border_color = c.focus
	b.set_corner_radius_all(radius + gap)
	b.set_expand_margin_all(gap)
	return b


static func _buttons(t: Theme, c: Dictionary, scale: float, contrast: bool) -> void:
	var clear := Color(c.surface, 0.0)
	var hover: Color = c.text
	var edge := 2 if contrast else 0
	# 이름: [바탕, 올렸을 때, 눌렀을 때, 글자, 굵기]
	var kinds := {
		&"Primary": [c.accent, c.accent.lerp(c.accent_down, 0.5), c.accent_down, c.on_accent, 640],
		&"Tonal": [c.accent_soft, c.accent_soft.lerp(c.accent, 0.12), c.accent_soft.lerp(c.accent, 0.24), c.accent_text, 620],
		&"Quiet": [c.inset, c.inset.lerp(hover, 0.06), c.inset.lerp(hover, 0.12), c.text, 560],
		&"Plain": [clear, Color(hover, 0.06), Color(hover, 0.12), c.accent_text, 600],
		&"Danger": [c.danger_soft, c.danger_soft.lerp(c.danger, 0.12), c.danger_soft.lerp(c.danger, 0.24), c.danger, 620],
	}
	var size := roundi(16 * scale)
	var pad_y := _pad(size, t.get_constant("target", SEAT))
	_button(t, &"Button", kinds[&"Quiet"], size, Vector2i(16, pad_y), 12, c, edge)
	for name: StringName in kinds:
		t.set_type_variation(name, "Button")
		_button(t, name, kinds[name], size, Vector2i(18, pad_y), 12, c, edge if name != &"Plain" else 0)
	# 그림만 있는 버튼
	t.set_type_variation(&"IconOnly", "Button")
	_button(t, &"IconOnly", [clear, Color(hover, 0.07), Color(hover, 0.14), c.muted, 500], size, Vector2i(10, 10), 14, c, 0)
	t.set_color("icon_normal_color", "IconOnly", c.muted)
	t.set_color("icon_pressed_color", "IconOnly", c.accent_text)
	t.set_color("icon_hover_pressed_color", "IconOnly", c.accent_text)
	# 고르는 칩. 켜지면 강조색이 된다
	var chip := roundi(15 * scale)
	t.set_type_variation(&"Chip", "Button")
	_button(t, &"Chip", [c.surface, c.surface.lerp(hover, 0.05), c.accent_soft, c.text, 520], chip, Vector2i(14, _pad(chip, 36)), 18, c, 0)
	for state in ["normal", "hover"]:
		(t.get_stylebox(state, "Chip") as StyleBoxFlat).set_border_width_all(1 if not contrast else 2)
		(t.get_stylebox(state, "Chip") as StyleBoxFlat).border_color = c.line if not contrast else c.outline
	for state in ["pressed", "hover_pressed"]:
		(t.get_stylebox(state, "Chip") as StyleBoxFlat).set_border_width_all(2)
		(t.get_stylebox(state, "Chip") as StyleBoxFlat).border_color = c.accent
	t.set_color("font_pressed_color", "Chip", c.accent_text)
	t.set_color("font_hover_pressed_color", "Chip", c.accent_text)
	# 나눠 고르기의 한 칸. 고른 칸의 흰 판은 segmented.gd가 그린다
	t.set_type_variation(&"Segment", "Button")
	_button(t, &"Segment", [clear, Color(hover, 0.05), clear, c.muted, 580], size, Vector2i(18, _pad(size, t.get_constant("target", SEAT) - 6)), 10, c, 0)
	t.set_color("font_pressed_color", "Segment", c.text)
	t.set_color("font_hover_pressed_color", "Segment", c.text)
	# 알림 안의 버튼은 바탕이 뒤집혀 있다
	t.set_type_variation(&"OnToast", "Button")
	var back: Color = c.surface
	_button(t, &"OnToast", [Color(back, 0.0), Color(back, 0.14), Color(back, 0.24), back, 660], size, Vector2i(14, pad_y), 12, c, 0)
	# 목록 한 줄이 통째로 눌리는 것
	t.set_type_variation(&"Row", "Button")
	_button(t, &"Row", [clear, Color(hover, 0.04), Color(hover, 0.08), c.text, 500], size, Vector2i(12, pad_y), 12, c, 0)
	# 직접 그리는 조각들이 쓰는 빈 버튼
	t.set_type_variation(&"Bare", "Button")
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(state, "Bare", StyleBoxEmpty.new())
	t.set_stylebox("focus", "Bare", focus_ring(c, 14, 0))


static func _pad(size: int, height: int) -> int:
	return maxi(4, ceili((height - size * 1.2) / 2.0))


static func _button(t: Theme, name: StringName, k: Array, size: int, pad: Vector2i, radius: int, c: Dictionary, edge: int) -> void:
	var m := Vector4i(pad.x, pad.y, pad.x, pad.y)
	var line: Color = c.outline
	t.set_stylebox("normal", name, box(k[0], radius, m, edge, line))
	t.set_stylebox("hover", name, box(k[1], radius, m, edge, line))
	t.set_stylebox("pressed", name, box(k[2], radius, m, edge, line))
	t.set_stylebox("hover_pressed", name, box(k[2], radius, m, edge, line))
	t.set_stylebox("disabled", name, box(Color(k[0], k[0].a * 0.5), radius, m, edge, c.line))
	t.set_stylebox("focus", name, focus_ring(c, radius))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color", "icon_hover_pressed_color"]:
		t.set_color(state, name, k[3])
	t.set_color("font_disabled_color", name, Color(k[3], 0.45))
	t.set_color("icon_disabled_color", name, Color(k[3], 0.4))
	t.set_font("font", name, font(k[4]))
	t.set_font_size("font_size", name, size)
	t.set_constant("h_separation", name, 8)
	t.set_constant("icon_max_width", name, 40)


static func _fields(t: Theme, c: Dictionary, contrast: bool) -> void:
	var size := roundi(17 * t.get_constant("scale", SEAT) / 100.0)
	var pad := _pad(size, t.get_constant("target", SEAT) + 2)
	for kind in ["LineEdit", "TextEdit"]:
		var normal := box(c.inset, 12, Vector4i(14, pad, 14, pad), 2 if contrast else 1, c.outline)
		t.set_stylebox("normal", kind, normal)
		t.set_stylebox("read_only", kind, box(c.inset, 12, Vector4i(14, pad, 14, pad)))
		t.set_stylebox("focus", kind, focus_ring(c, 12, 0))
		t.set_color("font_color", kind, c.text)
		t.set_color("font_placeholder_color", kind, c.muted)
		t.set_color("caret_color", kind, c.accent)
		t.set_color("selection_color", kind, Color(c.accent, 0.28))
		t.set_font_size("font_size", kind, size)
	t.set_color("background_color", "TextEdit", Color.TRANSPARENT)
	t.set_constant("caret_width", "LineEdit", 2)
	t.set_constant("caret_width", "TextEdit", 2)
	t.set_constant("line_spacing", "TextEdit", 6)
	# 제목처럼 보이다가 누르면 고칠 수 있는 칸
	t.set_type_variation(&"TitleField", "LineEdit")
	t.set_stylebox("normal", "TitleField", box(Color(c.inset, 0.0), 12, Vector4i(10, 8, 10, 8)))
	t.set_font("font", "TitleField", font(700))
	t.set_font_size("font_size", "TitleField", roundi(size * 1.3))


static func _scroll(t: Theme, c: Dictionary) -> void:
	for kind in ["VScrollBar", "HScrollBar"]:
		var pad := Vector4i(3, 3, 3, 3)
		t.set_stylebox("scroll", kind, box(Color.TRANSPARENT, 4, pad))
		t.set_stylebox("scroll_focus", kind, box(Color.TRANSPARENT, 4, pad))
		t.set_stylebox("grabber", kind, box(Color(c.outline, 0.45), 4, pad))
		t.set_stylebox("grabber_highlight", kind, box(Color(c.outline, 0.7), 4, pad))
		t.set_stylebox("grabber_pressed", kind, box(c.outline, 4, pad))
		for icon in ["increment", "decrement", "increment_highlight", "decrement_highlight", "increment_pressed", "decrement_pressed"]:
			t.set_icon(icon, kind, ImageTexture.new())
	t.set_stylebox("panel", "ScrollContainer", StyleBoxEmpty.new())
	t.set_stylebox("focus", "ScrollContainer", StyleBoxEmpty.new())
	t.set_stylebox("panel", "TooltipPanel", box(c.text, 8, Vector4i(10, 6, 10, 6)))
	t.set_color("font_color", "TooltipLabel", c.surface)
	t.set_font_size("font_size", "TooltipLabel", roundi(14 * t.get_constant("scale", SEAT) / 100.0))

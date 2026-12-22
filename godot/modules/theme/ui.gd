extends RefCounted
## 태블릿 화면을 짜는 조각 모음. 다른 모듈은 이 파일만 불러 쓴다.
##   const UI := preload("../theme/ui.gd")
##   box.add_child(UI.button("추가", &"Primary", _add))

const Tokens := preload("tokens.gd")
const Builder := preload("theme_builder.gd")
const Icons := preload("icons.gd")
const Segmented := preload("parts/segmented.gd")
const Check := preload("parts/check.gd")
const Switch := preload("parts/switch.gd")
const Stepper := preload("parts/stepper.gd")
const Pips := preload("parts/pips.gd")
const Meter := preload("parts/meter.gd")
const Sheet := preload("parts/sheet.gd")
const Toasts := preload("parts/toasts.gd")
const Scribble := preload("parts/scribble.gd")
const Flow := preload("parts/flow.gd")

const SEAT := Builder.SEAT


# ---------- 글 ----------
## kind: Caption, Small, Body, Strong, Heading, Title, Number, BigNumber, Note
static func label(text: String, kind := &"Body", wrap := false) -> Label:
	var l := Label.new()
	l.text = text
	l.theme_type_variation = kind
	l.language = Tokens.KOREAN
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l


## 한 줄로 두고 넘치면 말줄임표로 끝낸다
static func line(text: String, kind := &"Body") -> Label:
	var l := label(text, kind)
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.clip_text = true
	return l


static func tint(node: Control, name: StringName) -> void:
	follow(node, func() -> void: node.add_theme_color_override("font_color", node.get_theme_color(name, SEAT)))


## 테마가 바뀔 때마다 paint를 다시 부른다. 칠하는 동안 생긴 변화로 되불리지는 않는다
static func follow(node: Control, paint: Callable) -> void:
	var busy := [false]
	var run := func() -> void:
		if busy[0]:
			return
		busy[0] = true
		paint.call()
		busy[0] = false
	node.tree_entered.connect(run)
	node.theme_changed.connect(run)
	if node.is_inside_tree():
		run.call()


## 다른 사람이 만든 장면의 글에도 낱말 단위 줄바꿈을 켠다
static func use_korean(root: Node) -> void:
	for node: Node in root.find_children("*", "Control", true, false) + [root]:
		if "language" in node:
			node.set("language", Tokens.KOREAN)


# ---------- 누르는 것 ----------
## kind: Primary, Tonal, Quiet, Plain, Danger
static func button(text: String, kind := &"Quiet", action := Callable(), icon := &"") -> Button:
	var b := Button.new()
	b.text = text
	b.theme_type_variation = kind
	b.language = Tokens.KOREAN
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	if icon != &"":
		_dress(b, icon, 20)
	if action.is_valid():
		b.pressed.connect(action)
	return b


## 그림만 있는 버튼은 이름이 꼭 있어야 한다. 화면 낭독과 풍선 도움말에 쓴다
static func icon_button(icon: StringName, title: String, action := Callable(), size := 22) -> Button:
	var b := button("", &"IconOnly", action)
	_dress(b, icon, size)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(Tokens.TARGET, Tokens.TARGET)
	b.tooltip_text = title
	b.accessibility_name = title
	return b


# 그림도 글자 크기를 따라 커진다
static func _dress(b: Button, icon: StringName, size: int) -> void:
	b.icon = Icons.get_icon(icon, size)
	b.set_meta(&"icon", icon)
	var fit := func() -> void:
		var want := Icons.get_icon(b.get_meta(&"icon"), roundi(size * scale(b)))
		if b.icon != want:
			b.icon = want
	follow(b, fit)


static func set_icon(b: Button, icon: StringName) -> void:
	b.set_meta(&"icon", icon)
	b.theme_changed.emit()


static func chip(text: String, on := false, action := Callable(), icon := &"") -> Button:
	var b := button(text, &"Chip", action, icon)
	b.toggle_mode = true
	b.button_pressed = on
	return b


## 색이 있는 이름표. 누르지 않는다. ink: blue, green, plum, coral, ochre, slate
static func badge(text: String, ink := &"slate", kind := &"Caption") -> PanelContainer:
	var p := PanelContainer.new()
	var l := label(text, kind)
	p.add_child(l)
	var paint := func() -> void:
		var style := Builder.box(p.get_theme_color("%s_soft" % ink, SEAT), 8, Vector4i(8, 2, 8, 3))
		if p.get_theme_constant("contrast", SEAT):
			style.set_border_width_all(1)
			style.border_color = p.get_theme_color("%s_ink" % ink, SEAT)
		p.add_theme_stylebox_override("panel", style)
		l.add_theme_color_override("font_color", p.get_theme_color("%s_ink" % ink, SEAT))
	follow(p, paint)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


## 글 앞에 붙는 작은 그림
static func glyph(icon: StringName, color := &"muted", size := 16) -> TextureRect:
	var t := TextureRect.new()
	t.texture = Icons.get_icon(icon, size)
	t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var paint := func() -> void:
		t.self_modulate = t.get_theme_color(color, SEAT)
		var want := Icons.get_icon(icon, roundi(size * scale(t)))
		if t.texture != want:
			t.texture = want
	follow(t, paint)
	return t


# ---------- 적는 것 ----------
static func field(hint: String, text := "") -> LineEdit:
	var f := LineEdit.new()
	f.placeholder_text = hint
	f.text = text
	f.accessibility_name = hint
	f.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	f.context_menu_enabled = false # 태블릿 안에서 바탕화면 같은 메뉴가 뜨지 않게 한다. 글쇠는 그대로 듣는다
	f.keep_editing_on_text_submit = true # Enter로 하나 적고 바로 이어 적을 수 있게 한다
	return f


static func area(hint: String, text := "", lines := 3) -> TextEdit:
	var f := TextEdit.new()
	f.placeholder_text = hint
	f.text = text
	f.accessibility_name = hint
	f.language = Tokens.KOREAN
	f.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	f.context_menu_enabled = false
	f.scroll_fit_content_height = true
	f.custom_minimum_size.y = 26 * lines + 24
	f.gui_input.connect(func(ev: InputEvent) -> void:
		# Tab은 다음 칸으로 간다. 글 안에 넣지 않는다
		if ev is InputEventKey and ev.pressed and ev.keycode == KEY_TAB:
			f.accept_event()
			var next := f.find_prev_valid_focus() if ev.shift_pressed else f.find_next_valid_focus()
			if next:
				next.grab_focus())
	return f


# ---------- 놓기 ----------
static func column(gap := 12, children: Array = []) -> VBoxContainer:
	var b := VBoxContainer.new()
	b.add_theme_constant_override("separation", gap)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for c: Node in children:
		b.add_child(c)
	return b


static func row(gap := 8, children: Array = []) -> HBoxContainer:
	var b := HBoxContainer.new()
	b.add_theme_constant_override("separation", gap)
	for c: Node in children:
		b.add_child(c)
	return b


static func flow(gap := 8, children: Array = []) -> Container:
	var b := Flow.new()
	b.gap = gap
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for c: Node in children:
		b.add_child(c)
	return b


## kind: Card, Inset, Lifted, Drop
static func card(child: Control, kind := &"Card") -> PanelContainer:
	var p := PanelContainer.new()
	p.theme_type_variation = kind
	p.add_child(child)
	return p


static func pad(child: Control, left: int, top := -1, right := -1, bottom := -1) -> MarginContainer:
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", left)
	m.add_theme_constant_override("margin_top", top if top >= 0 else left)
	m.add_theme_constant_override("margin_right", right if right >= 0 else left)
	m.add_theme_constant_override("margin_bottom", bottom if bottom >= 0 else (top if top >= 0 else left))
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_child(child)
	return m


static func scroll(child: Control) -> ScrollContainer:
	var s := ScrollContainer.new()
	s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	s.size_flags_vertical = Control.SIZE_EXPAND_FILL
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.follow_focus = true
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_child(child)
	return s


static func space() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## 옆이나 아래에서 올라오는 판을 연다. host는 화면 전체를 덮는 Control이다
static func sheet(host: Control, title: String, content: Control, width := 460.0) -> Control:
	return Sheet.new().start(host, title, content, width)


## 설정에 쓰는 한 줄: 왼쪽에 이름과 설명, 오른쪽에 조작
static func setting(title: String, about: String, control: Control) -> Control:
	var words := column(0, [label(title, &"Strong", true)])
	if about != "":
		words.add_child(label(about, &"Small", true))
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return row(16, [words, control])


static func clear(box: Node) -> void:
	for c in box.get_children():
		box.remove_child(c)
		c.queue_free()


# ---------- 테마 값 읽기 ----------
static func color(node: Control, name: StringName) -> Color:
	return node.get_theme_color(name, SEAT)


static func scale(node: Control) -> float:
	return maxf(1.0, node.get_theme_constant("scale", SEAT) / 100.0)


## 움직임을 줄였으면 0이 된다
static func seconds(node: Control, length: float) -> float:
	return length if node.get_theme_constant("motion", SEAT) else 0.0

extends PanelContainer
## 할 일 한 장. 어느 화면에서나 같은 카드를 쓰고 모양만 셋이다: big(오늘의 세 가지), row(목록), board(보드).
## 글쇠: Space 완료, Enter 자세히, F 집중, T 오늘, B 시간표, I 중요, Delete 삭제, Ctrl+화살표 옮기기

const Platform := preload("../../platform/platform.gd")
const UI := preload("../../theme/ui.gd")
const Day := preload("../core/day.gd")
const Book := preload("../core/book.gd")
const Repeat := preload("../core/repeat.gd")
const DropList := preload("drop_list.gd")

var app: Control
var task: Dictionary
var style := "row"
var side := Callable() # Ctrl+좌우를 눌렀을 때. 보드에서 옆 칸으로 옮긴다
var _check: Button
var _tools: Control
var _hover := false


func _init(owner_app: Control, item: Dictionary, look := "row", tools: Array = []) -> void:
	app = owner_app
	task = item
	style = look
	theme_type_variation = &"Card"
	focus_mode = Control.FOCUS_ALL
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	set_meta(&"key", "card:%s" % task.id)
	accessibility_name = _spoken()
	accessibility_description = "스페이스 완료, 엔터 자세히"
	_build(tools)
	UI.follow(self, _dress)
	focus_entered.connect(queue_redraw)
	focus_exited.connect(queue_redraw)
	mouse_entered.connect(_point.bind(true))
	mouse_exited.connect(_point.bind(false))


func _build(tools: Array) -> void:
	_check = UI.Check.new("%s 완료" % task.text, task.done != null)
	_check.focus_mode = Control.FOCUS_ACCESSIBILITY
	_check.toggled.connect(func(_on: bool) -> void: app.toggle(task.id))
	var title := UI.label(task.text, &"Heading" if style == "big" else (&"Strong" if style == "board" else &"Body"), style != "row")
	if style == "row":
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		title.clip_text = true
	else:
		title.max_lines_visible = 2 if style == "big" else 3
		title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if task.done != null:
		UI.tint(title, &"muted")
	var words := UI.column(3 if style == "row" else 6, [title])
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var meta := facts(task, app.book, "part" if app.view == "project" else style)
	if not meta.is_empty():
		words.add_child(UI.flow(10 if style != "board" else 8, meta))
	var line := UI.row(4 if style == "board" else 6, [_check, words])
	_tools = UI.row(0)
	for b: Control in tools:
		b.focus_mode = Control.FOCUS_ACCESSIBILITY
		_tools.add_child(b)
	line.add_child(_tools)
	add_child(line)
	if style == "board":
		_check.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_ignore(words)


# 글을 눌러도 카드가 받게 한다
func _ignore(node: Control) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in node.get_children():
		if c is Control:
			_ignore(c)


func _dress() -> void:
	var pad: Vector4i = {big = Vector4i(8, 14, 12, 14), row = Vector4i(6, 5, 8, 5), board = Vector4i(4, 8, 12, 12)}[style]
	var base: StyleBoxFlat = get_theme_stylebox("panel", "Card").duplicate()
	base.content_margin_left = pad.x
	base.content_margin_top = pad.y
	base.content_margin_right = pad.z
	base.content_margin_bottom = pad.w
	base.set_corner_radius_all(18 if style == "big" else 14)
	if task.done != null:
		base.bg_color = Color(base.bg_color, 0.55)
	add_theme_stylebox_override("panel", base)
	custom_minimum_size.y = {big = 84, row = 54, board = 64}[style] * lerpf(1.0, UI.scale(self), 0.6)


func _spoken() -> String:
	var parts: Array[String] = [task.text]
	if task.due != "":
		parts.append(Day.name_of(task.due, app.book.today()))
	if task.at != "":
		parts.append(Day.clock_name(task.at))
	if task.important:
		parts.append("중요")
	if task.done != null:
		parts.append("완료")
	return ", ".join(parts)


## 이름 아래에 붙는 것들
static func facts(t: Dictionary, book: Book, look: String) -> Array:
	var out := []
	var today := book.today()
	if t.important and t.done == null:
		out.append(UI.glyph(&"flag", &"danger", 16))
	if t.done != null:
		var day := Day.day_of(t.done)
		out.append(UI.label("%s 완료" % (Day.clock_name(Day.clock_of(t.done)) if day == today else Day.name_of(day, today)), &"Caption"))
	elif t.due != "" or t.at != "":
		var when: Array[String] = []
		if t.due != "" and not (t.due == today and look == "big" and t.at != ""):
			when.append(Day.name_of(t.due, today))
		if t.at != "":
			when.append(Day.clock_name(t.at))
		var l := UI.label(" ".join(when), &"Caption")
		UI.tint(l, &"accent_text" if t.due == today else (&"ochre_ink" if t.due < today and t.due != "" else &"muted"))
		out.append(l)
	if not t.repeat.is_empty() and t.done == null:
		out.append(UI.row(3, [UI.glyph(&"repeat", &"muted", 14), UI.label(Repeat.describe(t.repeat), &"Caption")]))
	var p := book.project(t.project) if t.project != "" else {}
	if not p.is_empty() and look != "part":
		out.append(UI.badge(p.name, p.color))
	if not t.steps.is_empty():
		out.append(UI.row(3, [UI.glyph(&"steps", &"muted", 14), UI.label("%d/%d" % [t.steps.filter(func(s: Dictionary) -> bool: return s.done).size(), t.steps.size()], &"Caption")]))
	var spent := Book.spent(t)
	if t.est > 0 or spent > 0:
		if UI.Pips.fits(t.est, spent):
			out.append(UI.Pips.new(t.est, spent))
		else:
			out.append(UI.label("집중 %d/%d회" % [spent, t.est], &"Caption"))
	for tag: String in t.tags.slice(0, 3):
		out.append(UI.label("#" + tag, &"Caption"))
	if t.by == "harin":
		out.append(_harin())
	return out


static func _harin() -> Control:
	var p := PanelContainer.new()
	var l := UI.label("하린이 적음", &"Caption")
	p.add_child(l)
	UI.follow(p, func() -> void:
		p.add_theme_stylebox_override("panel", UI.Builder.box(UI.color(p, &"harin_soft"), 8, Vector4i(8, 2, 8, 3)))
		l.add_theme_color_override("font_color", UI.color(p, &"text") if p.get_theme_constant("contrast", UI.SEAT) and p.get_theme_constant("dark", UI.SEAT) == 0 else UI.color(p, &"harin")))
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return p


# ---------- 누르기 ----------
func _point(on: bool) -> void:
	_hover = on
	queue_redraw()


func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			grab_focus()
		elif not get_viewport().gui_is_dragging() and Rect2(Vector2.ZERO, size).has_point(ev.position):
			app.open_detail(task.id)
		accept_event()
		return
	if not (ev is InputEventKey and ev.pressed):
		return
	var used := true
	var command: bool = Platform.here().command_held(ev)
	if command and ev.keycode in [KEY_UP, KEY_DOWN]:
		_shift(-1 if ev.keycode == KEY_UP else 1)
	elif command and ev.keycode in [KEY_LEFT, KEY_RIGHT] and side.is_valid():
		side.call(task.id, -1 if ev.keycode == KEY_LEFT else 1)
	elif ev.ctrl_pressed or ev.alt_pressed or ev.meta_pressed:
		used = false
	else:
		match ev.keycode:
			KEY_SPACE:
				if not ev.echo:
					_check.button_pressed = not _check.button_pressed
			KEY_ENTER, KEY_KP_ENTER: app.open_detail(task.id)
			KEY_F: app.focus_on(task.id)
			KEY_T: app.pick(task.id, task.pick != app.book.today())
			KEY_B: app.schedule(task.id)
			KEY_I: app.run(app.book.edit(task.id, {important = not task.important}, "중요"))
			KEY_DELETE, KEY_BACKSPACE: app.remove(task.id)
			KEY_UP: used = _step(-1)
			KEY_DOWN: used = _step(1)
			_: used = false
	if used:
		accept_event()


func _zone() -> DropList:
	return get_parent() as DropList


func _step(by: int) -> bool:
	var zone := _zone()
	var list := zone.cards() if zone else []
	var to := list.find(self) + by
	if zone == null or to < 0 or to >= list.size():
		return false
	list[to].grab_focus()
	return true


# 글쇠로 자리 옮기기. 끌어서 놓는 것과 같은 길로 간다
func _shift(by: int) -> void:
	var zone := _zone()
	if zone == null or not zone.ordered or not zone.take.is_valid():
		return
	var list := zone.cards()
	var at := list.find(self)
	if by < 0 and at > 0:
		zone.take.call(task.id, list[at - 1].task.id)
	elif by > 0 and at < list.size() - 1:
		zone.take.call(task.id, list[at + 2].task.id if at + 2 < list.size() else "end")


# ---------- 끌기 ----------
func _get_drag_data(_at: Vector2) -> Variant:
	if task.done != null:
		return null
	var ghost := UI.card(UI.line(task.text, &"Strong"), &"Lifted")
	ghost.theme = _theme_of(self)
	ghost.custom_minimum_size = Vector2(minf(size.x, 320), 0)
	ghost.position = Vector2(-24, -24)
	var holder := Control.new()
	holder.add_child(ghost)
	set_drag_preview(holder)
	modulate.a = 0.4
	return {kind = "task", id = task.id}


static func _theme_of(node: Node) -> Theme:
	while node:
		if node is Control and node.theme:
			return node.theme
		node = node.get_parent()
	return null


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		modulate.a = 1.0


func _can_drop_data(at: Vector2, data: Variant) -> bool:
	var zone := _zone()
	return zone != null and zone.can_take(position + at, data)


func _drop_data(at: Vector2, data: Variant) -> void:
	_zone().drop(position + at, data)


func _draw() -> void:
	var radius := 18 if style == "big" else 14
	if _hover and not has_focus():
		var edge := UI.Builder.box(Color(UI.color(self, &"text"), 0.025), radius, Vector4i.ZERO, 1, UI.color(self, &"line"))
		draw_style_box(edge, Rect2(Vector2.ZERO, size))
	if has_focus(true):
		draw_style_box(UI.Builder.focus_ring({focus = UI.color(self, &"focus")}, radius, 0), Rect2(Vector2.ZERO, size))

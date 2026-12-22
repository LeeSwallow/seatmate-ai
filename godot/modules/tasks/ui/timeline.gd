extends Control
## 하루 시간표. 할 일을 끌어다 놓으면 예상 횟수만큼 자리를 잡는다. 15분 단위로 붙는다.
## 칸의 글쇠: 위아래 15분씩 옮기기, Shift+위아래 길이, F 집중, Enter 자세히, Delete 빼기

const UI := preload("../../theme/ui.gd")
const Day := preload("../core/day.gd")
const Views := preload("../core/views.gd")

const STEP := 15

var app: Control
var day := ""
var left := 64.0 # 시각을 적는 자리
var hour := 68.0 # 한 시간의 높이
var from := 8
var to := 24
var _guide := -1 # 끌어 온 일이 놓일 시각(분)
var _guide_length := 0


func _init(owner_app: Control, on_day: String) -> void:
	app = owner_app
	day = on_day
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_PASS
	resized.connect(_layout)


func _ready() -> void:
	hour = 68.0 * lerpf(1.0, UI.scale(self), 0.7)
	left = 14 + get_theme_font("font", "Number").get_string_size(Day.hour_name(22), HORIZONTAL_ALIGNMENT_LEFT, -1, get_theme_font_size("font_size", "Caption")).x
	from = app.book.settings.open
	to = app.book.settings.close
	var items := Views.timeline(app.book, day)
	for x: Dictionary in items: # 정한 하루보다 이르거나 늦은 칸도 보여 준다
		from = mini(from, floori(x.from / 60.0))
		to = maxi(to, ceili(x.to / 60.0))
	custom_minimum_size.y = (to - from) * hour + 20
	for x: Dictionary in items:
		add_child(Block.new(self, x))
	_layout()
	var beat := Timer.new()
	beat.wait_time = 20.0
	beat.autostart = true
	beat.timeout.connect(queue_redraw)
	add_child(beat)


func y_of(minutes: float) -> float:
	return (minutes / 60.0 - from) * hour + 10


func at_y(y: float) -> int:
	return clampi(roundi(((y - 10) / hour + from) * 60.0 / STEP) * STEP, from * 60, to * 60 - STEP)


func now_minutes() -> int:
	return Day.minutes(Day.clock_of(app.book.now())) if day == app.book.today() else -1


func _layout() -> void:
	for c in get_children():
		if c is Block:
			c.place()
	queue_redraw()


func _draw() -> void:
	var line := UI.color(self, &"line")
	var muted := UI.color(self, &"muted")
	var font := get_theme_font("font", "Number")
	var small := get_theme_font_size("font_size", "Caption")
	var now := now_minutes()
	for h in range(from, to + 1):
		var y := y_of(h * 60)
		draw_line(Vector2(left, y), Vector2(size.x, y), line, 1.0)
		if absi(h * 60 - now) >= 12: # 지금 시각의 글과 겹치지 않게 비운다
			draw_string(font, Vector2(0, y + small * 0.35), Day.hour_name(h), HORIZONTAL_ALIGNMENT_RIGHT, left - 12, small, muted)
	# 시각만 정해진 일은 줄 위에 점으로 표시한다
	for t: Dictionary in Views.marks(app.book, day):
		var y := y_of(Day.minutes(t.at))
		var ink := UI.color(self, &"accent_text")
		draw_circle(Vector2(left + 6, y), 4.5, ink, true, -1.0, true)
		var text := "%s %s" % [Day.clock_name(t.at), t.text]
		draw_string(get_theme_font("font", "Strong"), Vector2(left + 18, y - 6), text, HORIZONTAL_ALIGNMENT_LEFT, size.x - left - 24, small, ink)
	if _guide >= 0:
		var box := Rect2(left + 4, y_of(_guide), size.x - left - 4, _guide_length / 60.0 * hour)
		draw_style_box(UI.Builder.box(Color(UI.color(self, &"accent"), 0.14), 10, Vector4i.ZERO, 2, UI.color(self, &"accent")), box)
		draw_string(get_theme_font("font", "Strong"), box.position + Vector2(12, small + 6), "%s부터 %s" % [Day.clock_name(Day.clock(_guide)), Day.length_name(_guide_length)], HORIZONTAL_ALIGNMENT_LEFT, box.size.x - 20, small, UI.color(self, &"accent_text"))
	if now >= from * 60 and now <= to * 60:
		var y := y_of(now)
		var red := UI.color(self, &"now")
		draw_line(Vector2(left, y), Vector2(size.x - 3, y), red, 2.0, true)
		draw_circle(Vector2(left, y), 5.0, red, true, -1.0, true)
		draw_string(font, Vector2(0, y + small * 0.35), Day.clock_name(Day.clock(now)).substr(3), HORIZONTAL_ALIGNMENT_RIGHT, left - 12, small, red)


# ---------- 끌어 놓기 ----------
func can_put(at: Vector2, data: Variant) -> bool:
	if not (data is Dictionary and data.get("kind") in ["task", "block"]):
		return false
	var t: Dictionary = app.book.find(data.id)
	if t.is_empty():
		return false
	_guide_length = data.minutes if data.kind == "block" else maxi(1, t.est - app.book.spent(t)) * app.book.settings.focus
	_guide = at_y(at.y - data.get("grip", 0.0))
	queue_redraw()
	set_process(true)
	return true


# 끄는 동안에는 나갔다는 알림이 오지 않으므로 직접 본다
func _process(_delta: float) -> void:
	if _guide < 0 or not Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position()):
		_guide = -1
		set_process(false)
		queue_redraw()


func put(data: Dictionary) -> void:
	var start := _guide
	_guide = -1
	queue_redraw()
	app.run(app.book.put_block(data.id, day, start, _guide_length if data.kind == "block" else 0, data.get("block", "")) != "")


func _can_drop_data(at: Vector2, data: Variant) -> bool:
	return can_put(at, data)


func _drop_data(_at: Vector2, data: Variant) -> void:
	put(data)


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END or what == NOTIFICATION_MOUSE_EXIT:
		_guide = -1
		queue_redraw()


## 시간표의 한 칸
class Block extends Control:
	const GRIP := 12.0
	var line: Control
	var item: Dictionary
	var _hover := false
	var _pull := -1.0 # 길이를 끌어 바꾸는 중
	var _length := 0

	func _init(timeline: Control, x: Dictionary) -> void:
		line = timeline
		item = x
		_length = x.block.minutes
		focus_mode = Control.FOCUS_ALL
		clip_contents = false
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		set_meta(&"key", "block:%s" % x.block.id)
		accessibility_name = "%s, %s부터 %s" % [x.task.text, Day.clock_name(x.block.start), Day.length_name(_length)]
		focus_entered.connect(queue_redraw)
		focus_exited.connect(queue_redraw)
		mouse_entered.connect(func() -> void:
			_hover = true
			queue_redraw())
		mouse_exited.connect(func() -> void:
			_hover = false
			queue_redraw())

	func place() -> void:
		var wide: float = line.size.x - line.left - 4
		var gap := 4.0
		var one: float = (wide - gap * (item.lanes - 1)) / item.lanes
		position = Vector2(line.left + 4 + (one + gap) * item.lane, line.y_of(item.from) + 1)
		size = Vector2(one, maxf(24.0, _length / 60.0 * line.hour - 2))
		queue_redraw()

	func _draw() -> void:
		var t: Dictionary = item.task
		var p: Dictionary = line.app.book.project(t.project) if t.project != "" else {}
		var ink: String = p.color if not p.is_empty() else "slate"
		var soft := UI.color(self, StringName(ink + "_soft"))
		var text := UI.color(self, StringName(ink + "_ink"))
		var done: bool = t.done != null
		var strong := get_theme_constant("contrast", UI.SEAT) == 1
		var body := UI.Builder.box(Color(soft, 0.5) if done else soft, 10, Vector4i.ZERO, 2 if strong else 0, text)
		draw_style_box(body, Rect2(Vector2.ZERO, size))
		# 지금 집중하는 일이면 지난 만큼 채운다
		var now: int = line.now_minutes()
		if now > item.from and now < item.to and not done:
			var past: float = (now - item.from) / float(item.to - item.from) * size.y
			draw_style_box(UI.Builder.box(Color(text, 0.12), 10), Rect2(0, 0, size.x, past))
		var name_size := get_theme_font_size("font_size", "Caption") + 2
		var small := get_theme_font_size("font_size", "Caption")
		var font := get_theme_font("font", "Strong")
		var x := 12.0
		if done:
			draw_polyline(PackedVector2Array([Vector2(12, 14), Vector2(16, 18), Vector2(23, 9)]), text, 2.0, true)
			x = 30.0
		var one_line := size.y < name_size + small + 16
		var top := (size.y + name_size * 0.72) / 2.0 if one_line else name_size + 7.0
		draw_string(font, Vector2(x, top), t.text, HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 10, name_size, text)
		if not one_line:
			var times := "%s, %s" % [Day.span_name(item.from, _length), Day.length_name(_length)]
			draw_string(get_theme_font("font", "Caption"), Vector2(x, top + small + 6), times, HORIZONTAL_ALIGNMENT_LEFT, size.x - x - 10, small, text)
		if (_hover or _pull >= 0.0) and not done:
			draw_line(Vector2(size.x / 2 - 14, size.y - 5), Vector2(size.x / 2 + 14, size.y - 5), Color(text, 0.6), 3.0, true)
		if has_focus(true):
			draw_style_box(UI.Builder.focus_ring({focus = UI.color(self, &"focus")}, 10, 1), Rect2(Vector2.ZERO, size))

	func _get_cursor_shape(at: Vector2) -> Control.CursorShape:
		return Control.CURSOR_VSIZE if at.y > size.y - GRIP else Control.CURSOR_POINTING_HAND

	func _gui_input(ev: InputEvent) -> void:
		var app: Control = line.app
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed:
				grab_focus()
				if ev.position.y > size.y - GRIP and item.task.done == null:
					_pull = size.y - ev.position.y
			elif _pull >= 0.0:
				_pull = -1.0
				if _length != int(item.block.minutes):
					app.run(app.book.put_block(item.task.id, line.day, item.from, _length, item.block.id) != "")
			elif not get_viewport().gui_is_dragging():
				app.open_detail(item.task.id)
			accept_event()
		elif ev is InputEventMouseMotion and _pull >= 0.0:
			_length = maxi(STEP, line.at_y(position.y + ev.position.y + _pull) - item.from)
			place()
			accept_event()
		elif ev is InputEventKey and ev.pressed:
			var used := true
			var id: String = item.task.id
			match ev.keycode:
				KEY_UP, KEY_DOWN:
					var by := -STEP if ev.keycode == KEY_UP else STEP
					if item.task.done != null:
						used = false
					elif ev.shift_pressed:
						app.run(app.book.put_block(id, line.day, item.from, maxi(STEP, _length + by), item.block.id) != "")
					else:
						app.run(app.book.put_block(id, line.day, clampi(item.from + by, 0, 1440 - _length), _length, item.block.id) != "")
				KEY_F: app.focus_on(id, mini(_length, app.book.settings.focus))
				KEY_ENTER, KEY_KP_ENTER: app.open_detail(id)
				KEY_SPACE: app.toggle(id)
				KEY_DELETE, KEY_BACKSPACE: app.run(app.book.drop_block(id, item.block.id), "시간표에서 뺌: %s" % item.task.text)
				_: used = false
			if used and not (ev.ctrl_pressed or ev.alt_pressed):
				accept_event()

	func _get_drag_data(at: Vector2) -> Variant:
		if item.task.done != null or _pull >= 0.0:
			return null
		var ghost := Control.new()
		set_drag_preview(ghost)
		modulate.a = 0.35
		return {kind = "block", id = item.task.id, block = item.block.id, minutes = _length, grip = at.y}

	func _can_drop_data(at: Vector2, data: Variant) -> bool:
		return line.can_put(position + at, data)

	func _drop_data(_at: Vector2, data: Variant) -> void:
		line.put(data)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_DRAG_END:
			modulate.a = 1.0

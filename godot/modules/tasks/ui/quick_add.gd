extends HBoxContainer
## 빠르게 적기. 읽은 날짜와 시각을 칩으로 보여 주고, 잘못 읽은 칩은 ×로 떼면 글로 돌아간다.

const UI := preload("../../theme/ui.gd")
const Day := preload("../core/day.gd")
const Repeat := preload("../core/repeat.gd")
const When := preload("../core/korean_when.gd")

const TIP := "날짜와 시각, 매주 월요일, 뽀모 3, #태그, @프로젝트, !(중요)를 함께 적을 수 있습니다."

var app: Control
var field := UI.field("할 일 추가")
var _add: Button
var _pop: PanelContainer
var _chips := UI.flow(8)
var _tip := UI.label(TIP, &"Small", true)
var _skip: Array[String] = []
var _got: Dictionary = {}
var _off := {} # 뗀 기본값(오늘, 프로젝트)
var _made := "" # 이 칸에 와서 마지막으로 적은 일. Esc로 나가면 그 카드로 간다


func _init(owner_app: Control) -> void:
	app = owner_app
	add_theme_constant_override("separation", 10)
	field.placeholder_text = "할 일 추가   예: 내일 3시 세미나 발표 자료 #논문"
	field.set_meta(&"key", "add")
	field.max_length = 200
	_add = UI.button("추가", &"Primary", submit, &"plus")
	_add.focus_mode = Control.FOCUS_ACCESSIBILITY
	add_child(field)
	add_child(_add)
	_pop = UI.card(UI.column(8, [_chips, _tip]), &"Lifted")
	_pop.visible = false
	_pop.mouse_filter = Control.MOUSE_FILTER_STOP
	field.text_changed.connect(func(_t: String) -> void: read())
	field.text_submitted.connect(func(_t: String) -> void: submit())
	field.focus_entered.connect(func() -> void:
		_made = ""
		read())
	field.focus_exited.connect(func() -> void: _hide.call_deferred())
	field.gui_input.connect(_keys)


func _ready() -> void:
	app.add_child(_pop)
	app.resized.connect(_place)
	_pop.minimum_size_changed.connect(func() -> void: _place.call_deferred())


func _exit_tree() -> void:
	if is_instance_valid(_pop):
		_pop.queue_free()


# Esc를 누르면 적던 글을 지우고, 빈 칸에서 누르면 카드로 나간다
func _keys(ev: InputEvent) -> void:
	if not ev.is_action_pressed("ui_cancel"):
		return
	field.accept_event()
	if field.text == "" and not field.has_ime_text():
		app.leave_add(_made)
		return
	field.cancel_ime()
	field.clear()
	_skip.clear()
	read()


func read() -> void:
	if field.text == "":
		_skip.clear()
		_off.clear()
	_got = When.parse(field.text, app.book.now(), {skip = _skip, projects = app.project_names()})
	_draw_chips()
	_pop.visible = field.has_focus()
	_place.call_deferred()


func _hide() -> void:
	if is_instance_valid(_pop) and not field.has_focus():
		_pop.visible = false


func _place() -> void:
	if not is_instance_valid(_pop) or not _pop.visible:
		return
	var box := field.get_global_rect()
	_pop.size = Vector2(minf(box.size.x, 760), 0)
	_pop.global_position = Vector2(box.position.x, box.end.y + 8)


## 지금 보는 화면에 맞는 기본값. 오늘 화면에서 적으면 오늘, 프로젝트에서 적으면 그 프로젝트
func defaults() -> Dictionary:
	var out: Dictionary = app.add_defaults()
	for key: String in _off:
		out.erase(key)
	if _got.get("due", "") != "":
		out.erase("due")
	if _got.get("project", "") != "":
		out.erase("project")
		out.erase("part")
	return out


func _draw_chips() -> void:
	UI.clear(_chips)
	var today: String = app.book.today()
	var base := defaults()
	if base.get("due", "") != "":
		_chip(&"today", Day.name_of(base.due, today), func() -> void: _off.due = true)
	if base.get("project", "") != "":
		_chip(&"book", app.book.project(base.project).get("name", ""), func() -> void:
			_off.project = true
			_off.part = true)
	for m: Dictionary in _got.marks:
		var text := ""
		var icon := &""
		match m.kind:
			"due":
				text = Day.name_of(_got.due, today)
				icon = &"calendar"
			"at":
				text = Day.clock_name(_got.at)
				icon = &"clock"
				if _got.due != "" and not _got.marks.any(func(x: Dictionary) -> bool: return x.kind in ["due", "repeat"]):
					text = "%s %s" % [Day.name_of(_got.due, today), text]
				if not _got.block.is_empty():
					text += ", " + Day.length_name(_got.block.minutes)
			"repeat":
				text = "%s, %s부터" % [Repeat.describe(_got.repeat), Day.name_of(_got.due, today)]
				icon = &"repeat"
			"tag":
				text = m.raw
				icon = &"tag"
			"est":
				text = "집중 %d회" % _got.est
				icon = &"focus"
			"important":
				text = "중요"
				icon = &"flag"
			"project":
				text = _got.project
				icon = &"book"
		_chip(icon, text, func() -> void: _skip.append(m.raw))
	_chips.visible = _chips.get_child_count() > 0
	_tip.visible = field.text == ""


func _chip(icon: StringName, text: String, off: Callable) -> void:
	var b := UI.button(text, &"Tonal", func() -> void:
		off.call()
		read(), icon)
	b.focus_mode = Control.FOCUS_NONE # 누르면서도 적던 자리를 지킨다
	b.tooltip_text = "빼기"
	b.accessibility_name = "%s 빼기" % text
	b.add_child(_cross(b))
	_chips.add_child(b)


# 칩 오른쪽의 ×
func _cross(b: Button) -> Control:
	var x := UI.glyph(&"close", &"accent_text", 14)
	x.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	x.offset_left = -30
	x.offset_right = -12
	b.text += "     "
	return x


func submit() -> void:
	read()
	if field.text.strip_edges() == "":
		field.grab_focus()
		return
	var fields := defaults()
	for key: String in ["due", "at", "tags", "est", "important", "repeat", "block"]:
		if _got[key]:
			fields[key] = _got[key]
	if _got.project != "":
		fields.project = app.book.project_named(_got.project).get("id", "")
	var made: Dictionary = app.book.add(_got.text, fields)
	if app.added(made):
		_made = made.id
		field.clear()
		_skip.clear()
		_off.clear()
		read()
	field.grab_focus()

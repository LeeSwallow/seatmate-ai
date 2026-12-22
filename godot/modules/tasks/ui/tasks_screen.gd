extends Control
## 할 일 화면의 틀. 위에 제목과 화면 고르기, 빠른 추가를 두고 아래를 갈아 끼운다.
## 글쇠: N이나 / 추가, 1~4 화면, Ctrl+Z 되돌리기, Ctrl+Shift+Z 다시 하기, ? 글쇠 안내

const UI := preload("../../theme/ui.gd")
const Day := preload("../core/day.gd")
const Book := preload("../core/book.gd")
const When := preload("../core/korean_when.gd")
const Views := preload("../core/views.gd")
const QuickAdd := preload("quick_add.gd")
const Detail := preload("detail.gd")
const TodayView := preload("today_view.gd")
const ListView := preload("list_view.gd")
const BoardView := preload("board_view.gd")
const ProjectView := preload("project_view.gd")

const TABS := [["today", "오늘"], ["list", "할 일"], ["board", "보드"], ["project", "프로젝트"]]
const NARROW := 900.0
const WIDE := 1500.0

var module: Node
var book: Book
var view := "today"
var group := "next" # 할 일 화면에서 보는 묶음
var tag := ""
var project := ""
var all := false # 프로젝트에서 차례를 기다리는 일까지 보기
var narrow := false
var wide := false
var touch := false # 손가락으로 쓰는 중이면 글쇠 안내를 줄인다

var _back := PanelContainer.new()
var _title: Label
var _tabs: Control
var _undo: Button
var _holder: Control
var _toasts := UI.Toasts.new()
var _add: Control
var _sheet: Control
var _clock_line: Label
var _down := false # 마우스를 누르고 있는 동안에는 다시 그리지 않는다
var _waiting := false
var _day := ""


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	if theme == null and _own_theme() == null:
		theme = UI.Builder.build()
	touch = DisplayServer.is_touchscreen_available() and not OS.has_feature("pc")
	view = book.settings.view if TABS.any(func(t: Array) -> bool: return t[0] == book.settings.view) else "today"
	_back.theme_type_variation = &"Screen"
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_back)
	_fit()
	_frame()
	_toasts.z_index = 10
	add_child(_toasts)
	book.changed.connect(_on_changed)
	if module:
		module.focus_changed.connect(_show_focus)
	resized.connect(_on_resized)
	refresh()


func _exit_tree() -> void:
	if book.changed.is_connected(_on_changed):
		book.changed.disconnect(_on_changed)


func _own_theme() -> Theme:
	var node: Node = get_parent()
	while node:
		if node is Control and node.theme:
			return node.theme
		node = node.get_parent()
	return null


# 제목, 화면 고르기, 빠른 추가. 좁으면 한 줄을 더 쓴다
func _frame() -> void:
	UI.clear(_back)
	_title = UI.label("", &"Title")
	_clock_line = UI.label("", &"Small")
	_tabs = UI.Segmented.new(TABS.map(func(t: Array) -> String: return t[1]), _tab_index())
	_tabs.chosen.connect(func(i: int) -> void: show_view(TABS[i][0]))
	_undo = UI.icon_button(&"undo", "실행 취소 (Ctrl+Z)", undo)
	_undo.set_meta(&"key", "undo")
	var help := UI.icon_button(&"keyboard", "글쇠 안내 (?)", open_help)
	help.set_meta(&"key", "help")
	_add = QuickAdd.new(self)
	_holder = MarginContainer.new()
	_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var words := UI.row(14, [_title, _clock_line])
	_clock_line.size_flags_vertical = Control.SIZE_SHRINK_END
	var top := UI.column(12)
	if narrow:
		words.add_child(UI.space())
		words.add_child(_undo)
		words.add_child(help)
		_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(words)
		top.add_child(_tabs)
	else:
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top.add_child(UI.row(12, [words, _tabs, _undo, help]))
	top.add_child(_add)
	var edge := 16 if narrow else 28
	var page := UI.column(14, [UI.pad(top, 6, 0, 6, 0), _holder])
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_back.add_child(UI.pad(page, edge - 6, 20, edge - 6, 0))


func _on_resized() -> void:
	if _fit():
		_frame()
		refresh()


# 글자를 키우면 같은 폭에도 덜 들어간다. 배치가 바뀌었으면 참
func _fit() -> bool:
	var room := size.x / lerpf(1.0, UI.scale(self), 0.7)
	var was := [narrow, wide]
	narrow = room < NARROW
	wide = room >= WIDE
	return was != [narrow, wide]


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and _tabs and is_node_ready():
		_on_resized.call_deferred()


func _tab_index() -> int:
	return maxi(0, TABS.map(func(t: Array) -> String: return t[0]).find(view))


# ---------- 다시 그리기 ----------
func _on_changed(_kind: StringName, _ids: Array) -> void:
	if _waiting:
		return
	_waiting = true
	_settle.call_deferred()


# 누르고 있는 버튼을 지우지 않도록 손을 뗀 다음에 그린다
func _settle() -> void:
	while _down and is_inside_tree():
		await get_tree().process_frame
	_waiting = false
	if is_inside_tree():
		refresh()


## 화면을 다시 만들고, 보던 자리와 초점을 되돌려 놓는다
func refresh() -> void:
	_day = book.today()
	var kept := {}
	_scrolls(_holder, func(s: ScrollContainer) -> void: kept[s.get_meta(&"key", "")] = Vector2(s.scroll_horizontal, s.scroll_vertical))
	var focused := get_viewport().gui_get_focus_owner()
	var key := ""
	var order := []
	if focused and _holder.is_ancestor_of(focused):
		key = str(focused.get_meta(&"key", ""))
		order = _cards().map(func(c: Control) -> String: return c.task.id)
	UI.clear(_holder)
	var made: Control = {today = TodayView, list = ListView, board = BoardView, project = ProjectView}[view].new(self)
	_holder.add_child(made)
	_title.text = _heading()
	_show_focus()
	_undo.disabled = not book.can_undo()
	_undo.tooltip_text = "실행 취소: %s (Ctrl+Z)" % book.last_change().title if book.can_undo() else "실행 취소 (Ctrl+Z)"
	if _tabs.index != _tab_index():
		_tabs.select(_tab_index())
	if key != "":
		_focus_again(key, order)
	await get_tree().process_frame
	if not is_instance_valid(made) or not made.is_inside_tree():
		return
	_scrolls(made, func(s: ScrollContainer) -> void:
		var name: String = s.get_meta(&"key", "")
		if kept.has(name):
			s.scroll_horizontal = int(kept[name].x)
			s.scroll_vertical = int(kept[name].y)
		elif s.has_meta(&"start"):
			s.scroll_vertical = int(s.get_meta(&"start").call()))


func _scrolls(node: Node, each: Callable) -> void:
	for c in node.get_children():
		if c is ScrollContainer and c.has_meta(&"key"):
			each.call(c)
		_scrolls(c, each)


func _cards(node: Node = _holder) -> Array:
	var out := []
	for c in node.get_children():
		if "task" in c and "style" in c:
			out.append(c)
		else:
			out.append_array(_cards(c))
	return out


func _keyed(node: Node, key: String) -> Control:
	for c in node.get_children():
		if c is Control and str(c.get_meta(&"key", "")) == key and c.focus_mode != Control.FOCUS_NONE:
			return c
		var deep := _keyed(c, key)
		if deep:
			return deep
	return null


# 보던 카드가 사라졌으면 그 자리에 온 다음 카드로 간다
func _focus_again(key: String, order: Array) -> void:
	var same := _keyed(_holder, key)
	if same:
		same.grab_focus()
		return
	if not key.begins_with("card:"):
		return
	var at := order.find(key.substr(5))
	var now := _cards()
	for step in order.size():
		for i in [at + step, at - step]:
			if i >= 0 and i < order.size():
				for c: Control in now:
					if c.task.id == order[i]:
						c.grab_focus()
						return


func _heading() -> String:
	match view:
		"list": return "할 일"
		"board": return "보드"
		"project": return "프로젝트"
	var p := _day.split("-")
	return "%d월 %d일 %s요일" % [int(p[1]), int(p[2]), Day.WEEK[Day.weekday(_day)]]


func _show_focus() -> void:
	if module == null or module.focusing.is_empty():
		_clock_line.text = ""
		return
	var left := maxi(0, ceili((module.focusing.end - book.now()) / 60000.0))
	var t := book.find(module.focusing.task_id)
	_clock_line.text = "집중 중%s, %d분 남음" % [": " + t.text.substr(0, 14) if not t.is_empty() else "", left]


func _process(_delta: float) -> void:
	if Engine.get_process_frames() % 60 != 0:
		return
	if module and not module.focusing.is_empty():
		_show_focus()
	if _day != "" and book.today() != _day: # 자정을 넘기면 새 날로 그린다
		refresh()


# ---------- 화면 오가기 ----------
func show_view(name: String) -> void:
	view = name
	if book.settings.view != name:
		book.set_setting("view", name) # 저장하면 changed가 다시 그린다
	else:
		refresh()


func show_group(name: String) -> void:
	group = name
	refresh()


func show_tag(name: String) -> void:
	tag = name
	refresh()


## 프로젝트의 나머지 할 일을 펴고 접는 버튼. 기다리는 일이 없으면 없다
func rest_button() -> Control:
	var many := Views.queued(book).size()
	if many == 0:
		return null
	var b := UI.button("프로젝트의 첫 할 일만 보기" if all else "프로젝트의 나머지 할 일 %d개" % many, &"Plain", func() -> void:
		all = not all
		refresh(), &"book")
	b.set_meta(&"key", "rest")
	b.tooltip_text = "프로젝트마다 맨 앞의 할 일 하나만 올려 둡니다."
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	return b


func add_defaults() -> Dictionary:
	match view:
		"today": return {state = "next", due = book.today()}
		"board": return {state = "next"}
		"project":
			if book.project(project).is_empty():
				return {}
			return {state = "next", project = project}
	return {}


func project_names() -> Array:
	return book.projects.filter(func(p: Dictionary) -> bool: return p.closed == null).map(func(p: Dictionary) -> String: return p.name)


## 하린이 적어 두는 한마디. 문장은 data/harin_notes.json에 있다
func note(now: Dictionary, open_picks: int) -> String:
	var kind := ""
	var fill := {}
	var plan := 0
	var left := 24 * 60 - Day.minutes(Day.clock_of(book.now()))
	for x: Dictionary in Views.timeline(book, _day):
		if x.task.done == null:
			plan += x.block.minutes
	if now.picks.size() == Book.PICKS and open_picks == 0:
		kind = "done"
	elif plan > left:
		kind = "over"
		fill = {plan = Day.length_name(plan), left = Day.length_name(left)}
	elif now.picks.is_empty() and not (now.due.is_empty() and now.next.is_empty()):
		kind = "empty"
	elif now.due.any(func(t: Dictionary) -> bool: return t.due != "" and t.due < _day):
		kind = "past"
	return module.note(kind, _day, fill) if kind != "" and module else ""


# ---------- 하는 일 ----------
## 장부를 바꾼 결과를 알린다. 못 했으면 까닭을, 했으면 되돌리기를 보여 준다
func run(done: bool, news := "") -> bool:
	if not done:
		if book.why != "":
			_toasts.say(book.why)
	elif news != "":
		var entry := book.last_change()
		_toasts.say(news, "실행 취소", func() -> void:
			if not book.undo_entry(entry) and book.why != "":
				_toasts.say(book.why))
	return done


func say(text: String, action := "", work := Callable()) -> void:
	_toasts.say(text, action, work)


func toggle(id: String) -> void:
	var t := book.find(id)
	if t.is_empty():
		return
	if t.done != null:
		run(book.reopen(id))
		return
	# 확인 표시가 차는 것을 보여 준 다음에 옮긴다
	await get_tree().create_timer(UI.seconds(self, 0.22)).timeout
	if run(book.finish(id), "완료됨: %s" % t.text) and not t.repeat.is_empty():
		var next: Array = book.tasks.filter(func(x: Dictionary) -> bool: return x.get("series", "") == t.get("series", t.id) and x.done == null)
		if not next.is_empty():
			_toasts.say("다음은 %s입니다." % Day.name_of(next[-1].due, book.today()))


func pick(id: String, on: bool, before := "") -> void:
	run(book.pick(id, on, before))


## 세 가지에서 빼서 아래 목록으로 돌려보낸다
func unpick(id: String, before := "") -> void:
	var t := book.find(id)
	if t.pick == book.today():
		run(book.pick(id, false, before))
	elif before != "":
		run(book.move(id, {}, before))


func schedule(id: String) -> void:
	var t := book.find(id)
	var length: int = maxi(1, t.est - Book.spent(t)) * book.settings.focus
	var at := book.free_slot(book.today(), length)
	# 예상 횟수 없이 오늘 시각만 있으면 약속으로 보고 그 시각에 넣는다
	if t.due == book.today() and t.at != "" and t.est == 0 and t.done == null:
		at = Day.minutes(t.at)
	if at < 0:
		say("오늘은 %s 비는 시간이 없습니다." % Day.length_name(length))
		return
	run(book.put_block(id, book.today(), at, length) != "", "%s에 넣음: %s" % [Day.clock_name(Day.clock(at)), t.text])


func focus_on(id: String, minutes := 0) -> void:
	if module:
		module.focus_on(id, minutes)


func remove(id: String) -> void:
	var t := book.find(id)
	close_sheet()
	run(book.remove(id), "삭제됨: %s" % t.text)


func undo() -> void:
	var title := book.undo()
	_toasts.say("되돌림: %s" % title if title != "" else "되돌릴 것이 없습니다.", "다시 하기" if title != "" else "", redo if title != "" else Callable(), 4.0)


func redo() -> void:
	var title := book.redo()
	if title != "":
		_toasts.say("다시 함: %s" % title, "", Callable(), 3.0)


## 새로 적은 일. 지금 화면에 보이지 않는 곳으로 갔으면 어디로 갔는지 알린다
func added(t: Dictionary) -> bool:
	if t.is_empty():
		_toasts.say(book.why)
		return false
	var today := book.today()
	var shown: bool = view == "board" or (view == "today" and (t.due == "" or t.due <= Day.add(today, 2))) or (view == "list" and (t.state == "inbox" or (group == "next" and t.due <= today) or (group == "planned" and t.due > today))) or (view == "project" and t.project == project)
	if not shown:
		run(true, "추가됨: %s%s" % [t.text, " (%s)" % Day.name_of(t.due, today) if t.due != "" else ""])
	return true


## 프로젝트의 단계처럼 자리가 정해진 칸에 적은 한 줄
func add_line(text: String, place: Dictionary) -> void:
	if text.strip_edges() == "":
		return
	var got := When.parse(text, book.now())
	for key: String in ["due", "at", "tags", "est", "important", "repeat", "block"]:
		if got[key]:
			place[key] = got[key]
	run(not book.add(got.text, place).is_empty())


## 칸을 떠나거나 Enter를 누를 때, 바뀐 것이 있으면 저장한다
func on_leave(field: Control, save: Callable) -> void:
	var was: String = field.text
	var done := [false]
	var leave := func() -> void:
		if not done[0] and field.text != was and field.is_inside_tree() and not field.is_queued_for_deletion():
			done[0] = true
			save.call()
	# 초점이 새 자리로 옮겨 간 다음에 저장해야, 다시 그린 뒤에 그 자리로 돌아간다
	field.focus_exited.connect(func() -> void: leave.call_deferred())
	if field is LineEdit:
		field.text_submitted.connect(func(_t: String) -> void: leave.call())


# ---------- 판 ----------
func _open(title: String, content: Control, wide := 480.0) -> void:
	if is_instance_valid(_sheet):
		_sheet.close()
	_sheet = UI.sheet(self, title, content, wide)
	move_child(_toasts, -1)


func close_sheet() -> void:
	if is_instance_valid(_sheet):
		_sheet.close()
	_sheet = null


func open_detail(id: String) -> void:
	if not book.find(id).is_empty():
		_open("할 일", Detail.new(self, id))


func open_new_project() -> void:
	_open("새 프로젝트", ProjectView.templates(self, close_sheet))


func open_project_due(id: String) -> void:
	var field := UI.field("마감   예: 6월 12일, 3주 뒤")
	field.text_submitted.connect(func(text: String) -> void:
		var got := When.parse(text, book.now())
		if text.strip_edges() != "" and (got.due == "" or got.text != ""):
			return say("날짜로 읽지 못했습니다. '6월 12일'처럼 적습니다.")
		run(book.edit_project(id, {due = got.due}))
		close_sheet())
	_open("프로젝트 마감", UI.column(12, [field, UI.label("비우고 Enter를 누르면 마감을 뺍니다.", &"Small", true)]))


func open_limits() -> void:
	var limit := UI.Stepper.new("하는 중 한도", book.settings.wip, 1, 9, "개")
	limit.stepped.connect(func(n: int) -> void: book.set_setting("wip", n))
	var urgent := UI.Stepper.new("급한 일로 볼 날", book.settings.urgent, 0, 14, "일")
	urgent.stepped.connect(func(n: int) -> void: book.set_setting("urgent", n))
	_open("보드 설정", UI.column(20, [
		UI.setting("하는 중 한도", "이보다 많이 시작하려 하면 받지 않습니다.", limit),
		UI.setting("급한 일로 볼 날", "마감이 이만큼 안에 오면 급한 일로 봅니다.", urgent),
	]))


func open_help() -> void:
	var rows := UI.column(6)
	for pair: Array in [
		["N", "할 일 추가"], ["1  2  3  4", "오늘, 할 일, 보드, 프로젝트"], ["위  아래", "카드 옮겨 다니기"], ["Space", "완료"], ["Enter", "자세히"],
		["T", "오늘의 세 가지에 넣기, 빼기"], ["B", "오늘 빈 시간에 넣기"], ["F", "집중 시작"], ["I", "중요 표시"],
		["Ctrl + 위  아래", "순서 바꾸기"], ["Ctrl + 왼쪽  오른쪽", "보드에서 옆 칸으로"], ["Delete", "삭제"],
		["Ctrl + Z", "실행 취소"], ["Ctrl + Shift + Z", "다시 하기"], ["Esc", "닫기"],
	]:
		var key := UI.badge(pair[0], &"slate", &"Small")
		var holder := UI.row(0, [key])
		holder.custom_minimum_size = Vector2(180, 34)
		rows.add_child(UI.row(12, [holder, UI.label(pair[1], &"Body", true)]))
	_open("글쇠", rows)


# ---------- 글쇠 ----------
func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_down = ev.pressed


func _unhandled_key_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed) or not is_visible_in_tree():
		return
	var used := true
	if ev.ctrl_pressed and ev.keycode == KEY_Z:
		if ev.shift_pressed:
			redo()
		else:
			undo()
	elif ev.ctrl_pressed and ev.keycode == KEY_Y:
		redo()
	elif ev.ctrl_pressed or ev.alt_pressed or ev.meta_pressed or is_instance_valid(_sheet):
		used = false
	elif ev.unicode == 63: # ?
		open_help()
	else:
		match ev.keycode:
			KEY_N, KEY_SLASH: _add.field.grab_focus()
			KEY_1, KEY_2, KEY_3, KEY_4: show_view(TABS[ev.keycode - KEY_1][0])
			KEY_UP, KEY_DOWN:
				# 초점이 없을 때 처음 누르면 첫 카드로 간다
				var list := _cards()
				used = get_viewport().gui_get_focus_owner() == null and not list.is_empty()
				if used:
					list[0].grab_focus()
			_: used = false
	if used:
		get_viewport().set_input_as_handled()

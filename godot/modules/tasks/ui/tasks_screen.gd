extends Control
## 할 일 화면의 틀. 위에 제목과 화면 고르기, 빠른 추가를 두고 아래를 갈아 끼운다.
## 글쇠: N이나 / 추가, 1~4 화면, Ctrl+Z 되돌리기, Ctrl+Shift+Z 다시 하기, ? 글쇠 안내

signal _sorted # 미뤄 둔 자리 잡기가 한 겹 끝났다

const Platform := preload("../../platform/platform.gd")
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
const ToastLine := preload("toast_line.gd")

const TABS := [["today", "오늘"], ["list", "할 일"], ["board", "보드"], ["project", "프로젝트"]]
const NARROW := 900.0
const WIDE := 1500.0
const LAYERS := 16 # 다시 그린 판이 그리기 전에 자리를 다 잡도록 기다리는 번 수. 겹쳐 넣은 칸의 깊이보다 넉넉하게 둔다
const NAME := 24 # 알림에서 이름 뒤에 말이 더 붙을 때 이름을 자르는 길이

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
var _toasts := ToastLine.new(_toast_room)
var _add: Control
var _sheet: Control
var _clock_line: Label
var _down := false # 마우스를 누르고 있는 동안에는 다시 그리지 않는다
var _held: Array[int] = [] # 마우스를 누른 채 떠난 칸. 손을 뗄 때 저장한다
var _caret := {} # 다시 그리느라 없어진 칸의 글자 자리. 새로 만든 같은 칸이 이어받는다
var _waiting := false
var _day := ""
var _seen := "" # 마지막으로 초점이 있던 카드나 시간표 칸. 빠른 추가에서 나올 때 돌아간다
var _follow := "" # 방금 시간표에 넣거나 옮긴 칸. 시간표를 그릴 때 보이는 곳까지 따라간다


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	if theme == null and _own_theme() == null:
		theme = UI.Builder.build()
	touch = DisplayServer.is_touchscreen_available() and Platform.here().touch_first()
	view = book.settings.view if TABS.any(func(t: Array) -> bool: return t[0] == book.settings.view) else "today"
	_back.theme_type_variation = &"Screen"
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_back)
	_fit()
	_frame()
	_toasts.z_index = 10
	_toasts.placed.connect(_yield_title)
	add_child(_toasts)
	get_viewport().gui_focus_changed.connect(_note_focus)
	book.changed.connect(_on_changed)
	if module:
		module.focus_changed.connect(_show_focus)
	resized.connect(_on_resized)
	refresh()


func _exit_tree() -> void:
	if book.changed.is_connected(_on_changed):
		book.changed.disconnect(_on_changed)
	if get_viewport().gui_focus_changed.is_connected(_note_focus):
		get_viewport().gui_focus_changed.disconnect(_note_focus)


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
	_tabs.chosen.connect(func(i: int) -> void:
		if TABS[i][0] != view: # 화면이 먼저 바뀌어 탭이 따라온 것이면 다시 그리지 않는다
			show_view(TABS[i][0]))
	_undo = UI.icon_button(&"undo", Platform.here().key_text("실행 취소 (Ctrl+Z)"), undo)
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
	elif what == NOTIFICATION_APPLICATION_FOCUS_OUT and _down:
		# 누른 채 다른 창으로 가면 손 떼는 소식이 오지 않는다. 뗀 것으로 본다
		_down = false
		_let_go()


func _tab_index() -> int:
	return maxi(0, TABS.map(func(t: Array) -> String: return t[0]).find(view))


# ---------- 다시 그리기 ----------
func _on_changed(_kind: StringName, _ids: Array) -> void:
	_steady_sheet()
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


# 상세는 바뀔 때마다 칸을 새로 만들고, 새 칸은 자리를 잡기 전에 초점을 받는다.
# 그때 판이 초점을 따라가면 맨 위로 튀어 적던 칸이 가려진다. 자리를 잡을 때까지 따라가지 않게 한다
func _steady_sheet() -> void:
	var scroll := _sheet_scroll()
	if scroll == null or not scroll.follow_focus: # 이미 기다리는 중이다
		return
	var seen := _in_sight(scroll)
	scroll.follow_focus = false
	for i in 3: # 상세는 저장한 글로 한 번 더 그릴 수 있다
		await get_tree().process_frame
	if not is_instance_valid(scroll) or not scroll.is_inside_tree():
		return
	scroll.follow_focus = true
	# 단계가 늘어 아래로 밀린 칸은 보이게 하고, 처음부터 안 보이던 칸으로는 끌고 가지 않는다
	if seen and _in_sheet(scroll):
		scroll.ensure_control_visible(get_viewport().gui_get_focus_owner())


func _sheet_scroll() -> ScrollContainer:
	var node: Node = _sheet.body if is_instance_valid(_sheet) else null
	while node and node != _sheet:
		if node is ScrollContainer:
			return node
		node = node.get_parent()
	return null


func _in_sheet(scroll: ScrollContainer) -> bool:
	var focused := get_viewport().gui_get_focus_owner()
	return focused != null and scroll.is_ancestor_of(focused)


func _in_sight(scroll: ScrollContainer) -> bool:
	return _in_sheet(scroll) and scroll.get_global_rect().intersects(get_viewport().gui_get_focus_owner().get_global_rect())


## 화면을 다시 만들고, 보던 자리와 초점을 되돌려 놓는다
func refresh() -> void:
	_day = book.today()
	var kept := {}
	_scrolls(_holder, func(s: ScrollContainer) -> void:
		if s.has_meta(&"goal"): # 아직 옮겨 가는 중이다
			kept[s.get_meta(&"key")] = s.get_meta(&"goal")
		elif not s.has_meta(&"new"): # 자리를 잡기 전에 또 그리면 맨 위를 보던 자리로 잘못 안다
			kept[s.get_meta(&"key")] = Vector2(s.scroll_horizontal, s.scroll_vertical))
	var focused := get_viewport().gui_get_focus_owner()
	var key := ""
	var order := []
	if focused and _holder.is_ancestor_of(focused):
		key = str(focused.get_meta(&"key", ""))
		order = _cards().map(func(c: Control) -> String: return c.task.id)
	UI.clear(_holder)
	var made: Control = {today = TodayView, list = ListView, board = BoardView, project = ProjectView}[view].new(self)
	_holder.add_child(made)
	_scrolls(made, func(s: ScrollContainer) -> void:
		var name: String = s.get_meta(&"key")
		if kept.has(name):
			s.set_meta(&"goal", kept[name])
		else:
			s.set_meta(&"new", true))
	_title.text = _heading()
	_show_focus()
	_undo.disabled = not book.can_undo()
	var undo_key: String = Platform.here().key_text("(Ctrl+Z)")
	_undo.tooltip_text = "실행 취소: %s %s" % [book.last_change().title, undo_key] if book.can_undo() else "실행 취소 " + undo_key
	if _tabs.index != _tab_index():
		_tabs.select(_tab_index())
	if key != "":
		_focus_again(key, order)
	# 다음 프레임까지 기다리면 그사이 맨 위가 한 번 보여 목록과 시간표가 깜박인다.
	# 칸은 바깥부터 한 겹씩 미뤄서 자리를 잡으므로, 같은 프레임 안에서 그만큼 미룬 뒤에 옮긴다
	for i in LAYERS:
		_sorted.emit.call_deferred()
		await _sorted
		if not is_instance_valid(made) or not made.is_inside_tree(): # 그사이 또 다시 그렸다
			return
	if not _put_scrolls(made):
		return
	await get_tree().process_frame
	if not _put_scrolls(made): # 자리를 늦게 잡은 칸이 있으면 여기서 맞는다
		return
	_scrolls(made, func(s: ScrollContainer) -> void:
		s.remove_meta(&"goal")
		s.remove_meta(&"new"))
	_follow_block(made)


# 보던 자리나 처음 보일 자리로 옮긴다. 그사이 판이 또 바뀌었으면 거짓
func _put_scrolls(made: Control) -> bool:
	if not is_instance_valid(made) or not made.is_inside_tree():
		return false
	_scrolls(made, func(s: ScrollContainer) -> void:
		if s.has_meta(&"goal"):
			s.scroll_horizontal = int(s.get_meta(&"goal").x)
			s.scroll_vertical = int(s.get_meta(&"goal").y)
		elif s.has_meta(&"start"):
			s.scroll_vertical = int(s.get_meta(&"start").call()))
	return true


# 방금 시간표에 넣거나 옮긴 칸이 보이는 곳 밖에 있으면 다 보일 만큼만 따라간다.
# 다른 화면에서 넣었으면 오늘 화면을 열 때 따라간다
func _follow_block(made: Control) -> void:
	if _follow == "" or view != "today":
		return
	var block := _keyed(made, _follow)
	_follow = ""
	var scroll := block.get_parent() if block else null
	while scroll and not scroll is ScrollContainer:
		scroll = scroll.get_parent()
	if scroll == null:
		return
	var tall: float = scroll.size.y
	var top: float = block.global_position.y - scroll.get_child(0).global_position.y # 방금 되돌린 자리는 다음 배치 때 옮겨지므로 안쪽 판에서 잰다
	var gap := clampf((tall - block.size.y) / 2.0, 0.0, 40.0) # 앞뒤 시각도 함께 보이게 띄운다
	var to := clampf(scroll.scroll_vertical, top + block.size.y + gap - tall, top - gap) if block.size.y < tall else top
	to = clampf(roundf(to), 0.0, maxf(0.0, scroll.get_v_scroll_bar().max_value - tall))
	if int(to) == scroll.scroll_vertical:
		return
	var sec := UI.seconds(self, 0.25)
	if sec == 0.0:
		scroll.scroll_vertical = int(to)
		return
	scroll.set_meta(&"goal", Vector2(scroll.scroll_horizontal, to))
	var glide: Tween = scroll.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	glide.tween_property(scroll, "scroll_vertical", int(to), sec)
	glide.tween_callback(scroll.remove_meta.bind(&"goal"))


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


func _note_focus(node: Control) -> void:
	var key := str(node.get_meta(&"key", ""))
	if (key.begins_with("card:") or key.begins_with("block:")) and _holder.is_ancestor_of(node):
		_seen = key


## 빠른 추가로 간다
func start_add() -> void:
	_add.field.grab_focus()


## 빠른 추가에서 나온다. 방금 적은 카드, 적기 전에 보던 카드, 첫 카드 순서로 간다. 카드가 없으면 초점만 놓는다
func leave_add(made := "") -> void:
	var to: Control = _keyed(_holder, "card:%s" % made) if made != "" else null
	if to == null and _seen != "":
		to = _keyed(_holder, _seen)
	if to == null:
		to = _cards().pop_front()
	if to:
		to.grab_focus()
	else:
		_add.field.release_focus()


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


# 알림을 띄울 자리. 제목 줄에서 탭(좁으면 되돌리기 버튼) 왼쪽이고, 아래로는 적는 칸(좁으면 탭)에 닿지 않는다.
# 옆으로 판이 열려 있으면 판에도 닿지 않는다
func _toast_room() -> Dictionary:
	var here := get_global_transform().affine_inverse()
	var line := here * _title.get_global_rect()
	var stop := here * (_undo if narrow else _tabs).get_global_rect()
	var under := here * (_tabs if narrow else _add).get_global_rect()
	var right := minf(stop.position.x, _sheet_left())
	return {zone = Rect2(line.position.x, 4.0, right - 12.0 - line.position.x, under.position.y - 8.0), middle = stop.get_center().y}


# 옆에서 열린 판의 왼쪽 끝. 아래에서 올라오는 판은 폭이 화면만 하고 제목 줄에 닿지 않는다
func _sheet_left() -> float:
	var wide: float = _sheet._panel.size.x + 12.0 if is_instance_valid(_sheet) else 0.0
	return size.x - wide if wide < size.x * 0.8 else size.x


# 알림이 길어 제목까지 닿으면 그동안 제목을 비켜 준다. 글이 겹쳐 보이지 않는다
func _yield_title(box: Rect2) -> void:
	for words: Label in [_title, _clock_line]:
		words.self_modulate.a = 0.0 if box.has_area() and box.grow(8.0).intersects(words.get_global_rect()) else 1.0


static func _brief(text: String) -> String:
	return text if text.length() <= NAME else text.left(NAME - 1).strip_edges() + "…"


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
	var done := book.finish(id)
	var news := "완료됨: %s" % t.text
	if done and not t.repeat.is_empty(): # 알림은 하나만 뜨므로 다음 날짜도 함께 적는다
		var next: Array = book.tasks.filter(func(x: Dictionary) -> bool: return x.get("series", "") == t.get("series", t.id) and x.done == null)
		if not next.is_empty():
			news = "완료됨: %s, 다음은 %s" % [_brief(t.text), Day.name_of(next[-1].due, book.today())]
	run(done, news)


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
	put_block(id, book.today(), at, length, "", "%s에 넣음: %s" % [Day.clock_name(Day.clock(at)), t.text])


## 시간표에 넣거나 옮기고, 그 칸이 보이는 곳까지 따라간다
func put_block(id: String, day: String, start: int, length := 0, block := "", news := "") -> bool:
	var made := book.put_block(id, day, start, length, block)
	if made != "":
		_follow = "block:%s" % made
	return run(made != "", news)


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
		run(true, "추가됨: %s, %s" % [_brief(t.text), Day.name_of(t.due, today)] if t.due != "" else "추가됨: %s" % t.text)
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


## 칸을 떠나거나 Enter를 누를 때, 바뀐 것이 있으면 저장한다.
## 판이나 화면이 닫혀 칸이 없어질 때도 저장한다. 적다 만 글을 Enter 없이 잃지 않는다
func on_leave(field: Control, save: Callable) -> void:
	var state := {was = field.text} # 마지막으로 저장한 글. 같으면 다시 저장하지 않는다
	var keep := func() -> void:
		if field.text == state.was:
			return
		state.was = field.text
		save.call()
	field.set_meta(&"keep", keep)
	# 초점이 새 자리로 옮겨 간 다음에 저장해야, 다시 그린 뒤에 그 자리로 돌아간다
	field.focus_exited.connect(_keep_later.bind(field.get_instance_id()), CONNECT_DEFERRED)
	# 없어지는 칸은 미뤄 둔 저장 때 이미 없으므로, 빠지기 전에 바로 저장한다
	field.tree_exiting.connect(_keep_now.bind(field.get_instance_id()))
	# 다시 그려 새로 만든 칸이면 적던 글자 자리에서 이어 적는다
	field.focus_entered.connect(_put_caret.bind(field.get_instance_id()))
	if field is LineEdit:
		field.text_submitted.connect(func(_t: String) -> void: keep.call())


# 미뤄 둔 저장. 마우스를 누른 채 다른 버튼으로 옮겨 왔으면 뗄 때까지 미룬다.
# 누르고 떼는 사이에 판을 다시 그리면 누른 버튼이 없어져, 처음 누른 것이 사라진다
func _keep_later(id: int) -> void:
	if _down:
		if id not in _held:
			_held.append(id)
		return
	_keep_id(id)


# 그사이 칸이 없어졌으면 빠질 때 이미 저장했으므로 부르지 않는다
func _keep_id(id: int) -> void:
	var field := instance_from_id(id) as Control
	if field and field.has_meta(&"keep"):
		field.get_meta(&"keep").call()


# 손을 뗐다. 버튼이 눌리기 전에 적던 글부터 저장한다.
# 다시 그리기는 미뤄지므로 누른 버튼은 그대로 있고, 버튼은 고친 글을 본다
func _let_go() -> void:
	var ids := _held
	_held = []
	for id in ids:
		_keep_id(id)


# 칸이 화면에서 빠지기 직전. 적던 칸이면 다시 그린 판에서 같은 칸, 같은 글자 자리로 돌린다
func _keep_now(id: int) -> void:
	var field := instance_from_id(id) as Control
	if field == null or not field.has_meta(&"keep"):
		return
	_finish_word(field)
	var key := str(field.get_meta(&"key", "")) if field.has_focus() else ""
	var place: Control = _sheet if is_instance_valid(_sheet) and _sheet.is_ancestor_of(field) else _holder
	# 상세는 저장하기 전의 글로 한 번 그리고, 저장한 글로 곧 또 그린다.
	# 그사이 잠깐 있던 칸의 자리는 옛 글 길이에 잘려 있으므로, 처음 적던 칸의 자리를 지킨다
	if key != "" and (_caret.get("key") != key or _caret.get("place") != place.get_instance_id()):
		_caret = _caret_of(field)
		_caret.merge({key = key, place = place.get_instance_id()})
	field.get_meta(&"keep").call()
	if key != "" and not is_queued_for_deletion():
		_focus_key.call_deferred(place, key)


# 다시 그리다 초점을 잃었을 때만 돌린다. 그사이 다른 곳으로 옮겼으면 그대로 둔다
func _focus_key(place: Control, key: String) -> void:
	if is_instance_valid(place) and place.is_inside_tree() and not place.is_queued_for_deletion() and get_viewport().gui_get_focus_owner() == null:
		var again := _keyed(place, key)
		if again:
			again.grab_focus()
	_caret = {} # 다시 그리기가 끝났다. 나중에 이 칸에 들어올 때는 맨 앞에서 시작한다


# 한글은 마지막 글자가 아직 조합 중일 때가 많고, 그 글자는 text에 없다. 저장하기 전에 칸에 넣는다
static func _finish_word(field: Control) -> void:
	if field.has_ime_text():
		field.apply_ime()


# 글자 자리와 골라 둔 글
static func _caret_of(field: Control) -> Dictionary:
	var at := {}
	if field is TextEdit:
		at = {line = field.get_caret_line(), column = field.get_caret_column(), scroll = field.scroll_vertical}
		if field.has_selection():
			at.origin = Vector2i(field.get_selection_origin_column(), field.get_selection_origin_line())
	elif field is LineEdit:
		at = {column = field.caret_column}
		if field.has_selection():
			at.picked = Vector2i(field.get_selection_from_column(), field.get_selection_to_column())
	return at


# 초점을 받은 칸이 방금 없어진 칸을 새로 만든 것이면 글자 자리를 돌려놓는다.
# 초점을 누가 돌렸든(상세가 스스로, 또는 _focus_key가) 같은 자리에서 이어 적는다
func _put_caret(id: int) -> void:
	var field := instance_from_id(id) as Control
	if _caret.is_empty() or field == null or str(field.get_meta(&"key", "")) != _caret.key:
		return
	var place := instance_from_id(_caret.place) as Control
	if place == null or not place.is_ancestor_of(field):
		return
	if field is LineEdit:
		var end: int = field.text.length()
		if _caret.has("picked") and _caret.picked.x < end:
			field.select(_caret.picked.x, mini(_caret.picked.y, end))
		field.caret_column = mini(_caret.column, end)
	elif field is TextEdit:
		var at := _inside(field, Vector2i(_caret.column, _caret.line))
		field.set_caret_line(at.y)
		field.set_caret_column(at.x)
		if _caret.has("origin"):
			var from := _inside(field, _caret.origin)
			field.select(from.y, from.x, at.y, at.x)
		field.scroll_vertical = _caret.scroll


# 글이 그사이 짧아졌으면 글 안으로 당긴다. x는 칸, y는 줄
static func _inside(field: TextEdit, at: Vector2i) -> Vector2i:
	var line := clampi(at.y, 0, field.get_line_count() - 1)
	return Vector2i(mini(at.x, field.get_line(line).length()), line)


## 칸에 적다 만 글을 지금 장부에 넣는다. 모듈을 내리기 전에 부른다
func flush() -> void:
	for field in find_children("*", "Control", true, false):
		if field.has_meta(&"keep"):
			_finish_word(field)
			field.get_meta(&"keep").call()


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
		["Ctrl + Z", "실행 취소"], ["Ctrl + Shift + Z", "다시 하기"], ["Esc", "닫기, 적는 칸에서 카드로"],
	]:
		var key := UI.badge(Platform.here().key_text(pair[0]), &"slate", &"Small")
		var holder := UI.row(0, [key])
		holder.custom_minimum_size = Vector2(180, 34)
		rows.add_child(UI.row(12, [holder, UI.label(pair[1], &"Body", true)]))
	_open("글쇠", rows)


# ---------- 글쇠 ----------
func _input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_down = ev.pressed
		if not _down:
			_let_go()


func _unhandled_key_input(ev: InputEvent) -> void:
	if not (ev is InputEventKey and ev.pressed) or not is_visible_in_tree():
		return
	var used := true
	var command: bool = Platform.here().command_held(ev)
	if command and ev.keycode == KEY_Z:
		if ev.shift_pressed:
			redo()
		else:
			undo()
	elif command and ev.keycode == KEY_Y:
		redo()
	elif ev.ctrl_pressed or ev.alt_pressed or ev.meta_pressed or is_instance_valid(_sheet):
		used = false
	elif ev.unicode == 63: # ?
		open_help()
	else:
		match ev.keycode:
			KEY_N, KEY_SLASH: start_add()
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

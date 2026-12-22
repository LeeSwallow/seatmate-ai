extends VBoxContainer
## 보드 화면. 같은 카드를 진행(하는 중 한도)이나 중요도(급함은 마감에서 나온다)로 나눠 본다.

const UI := preload("../../theme/ui.gd")
const Day := preload("../core/day.gd")
const Views := preload("../core/views.gd")
const Card := preload("task_card.gd")
const DropList := preload("drop_list.gd")

const FLOW := [["next", "할 일"], ["doing", "하는 중"], ["waiting", "기다림"], ["done", "완료"]]
const CELLS := [
	["now", "먼저 하기", "중요하고 급함"],
	["plan", "시간 잡아 두기", "중요하지만 급하지 않음"],
	["quick", "짧게 끝내기", "급하지만 중요하지 않음"],
	["drop", "미루거나 지우기", "둘 다 아님"],
]

var app: Control


func _init(owner_app: Control) -> void:
	app = owner_app
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	var by_flow: bool = app.book.settings.split != "matrix"
	var tabs := UI.Segmented.new(["진행", "중요도"], 0 if by_flow else 1)
	tabs.chosen.connect(func(i: int) -> void: app.book.set_setting("split", ["flow", "matrix"][i]))
	var about := "하는 중을 %d개까지로 묶어 두면 시작한 일을 먼저 끝내게 됩니다." % app.book.settings.wip if by_flow else "마감이 %d일 안이면 급한 일로 봅니다. 중요한지는 카드에서 I를 누르거나 끌어서 정합니다." % app.book.settings.urgent
	var head := UI.row(16, [tabs, UI.label(about, &"Small", true)])
	var rest: Control = app.rest_button()
	if rest:
		rest.size_flags_horizontal = Control.SIZE_SHRINK_END
		head.add_child(rest)
	var page := UI.column(14, [head, _flow() if by_flow else _matrix()])
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var holder := UI.pad(page, 6, 0, 6, 20)
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(holder)


func _flow() -> Control:
	var board := Views.board(app.book, app.all)
	var row := UI.row(12)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var heads := []
	for spec: Array in FLOW:
		var key: String = spec[0]
		var tasks: Array = board[key]
		var head := UI.row(8, [UI.label(spec[1], &"Strong"), UI.space()])
		heads.append(head)
		if key == "doing":
			var full: bool = tasks.size() >= app.book.settings.wip
			var limit := UI.button("%d / %d" % [tasks.size(), app.book.settings.wip], &"Tonal" if full else &"Plain", app.open_limits)
			limit.tooltip_text = "한도 바꾸기"
			limit.accessibility_name = "하는 중 %d개, 한도 %d개. 한도 바꾸기" % [tasks.size(), app.book.settings.wip]
			limit.set_meta(&"key", "wip")
			head.add_child(limit)
			limit.resized.connect(func() -> void: # 칸 제목의 높이를 버튼에 맞춘다
				for h: Control in heads:
					h.custom_minimum_size.y = limit.size.y)
		else:
			head.add_child(UI.label(str(tasks.size()) if tasks.size() else "", &"Small"))
		var empty: String = {next = "", doing = "여기로 끌어 오면 시작합니다.", waiting = "답을 기다리는 일을 둡니다.", done = "이번 주에 끝낸 일이 보입니다."}[key]
		row.add_child(_column(key, head, tasks, empty, func(id: String, before: String) -> void: _to_state(id, key, before), key != "done"))
	if app.narrow:
		row.custom_minimum_size.x = 960
		var scroll := ScrollContainer.new()
		scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.set_meta(&"key", "board")
		scroll.add_child(row)
		return scroll
	return row


func _column(key: String, head: Control, tasks: Array, empty: String, take: Callable, ordered: bool) -> Control:
	var list := DropList.new(take, Callable(), 8)
	list.ordered = ordered
	for t: Dictionary in tasks:
		var card := Card.new(app, t, "board")
		card.side = _beside
		list.add_child(card)
	if tasks.is_empty() and empty != "":
		list.add_child(UI.label(empty, &"Small", true))
	var scroll := UI.scroll(UI.pad(list, 4, 4, 6, 24))
	scroll.set_meta(&"key", "column:%s" % key)
	var box := UI.column(4, [UI.pad(head, 6, 0, 2, 0), scroll])
	var panel := UI.card(box, &"Inset")
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size.x = 150
	return panel


func _to_state(id: String, key: String, before := "end") -> void:
	var t: Dictionary = app.book.find(id)
	if key == "done":
		if t.done == null:
			app.toggle(id)
	elif t.done != null:
		app.toggle(id)
	else:
		app.run(app.book.move(id, {state = key}, before))


# Ctrl+좌우
func _beside(id: String, by: int) -> void:
	var t: Dictionary = app.book.find(id)
	if app.book.settings.split != "matrix":
		var keys: Array = FLOW.map(func(s: Array) -> String: return s[0])
		var to: int = keys.find("done" if t.done != null else t.state) + by
		if to >= 0 and to < keys.size():
			_to_state(id, keys[to])
	else:
		var cell := _cell_of(t)
		_to_cell(id, {now = "plan", plan = "now", quick = "drop", drop = "quick"}[cell])


func _matrix() -> Control:
	var cells := Views.matrix(app.book, app.all)
	var grid := GridContainer.new()
	grid.columns = 1 if app.narrow else 2
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for spec: Array in CELLS:
		var key: String = spec[0]
		var head := UI.row(10, [UI.label(spec[1], &"Strong"), UI.label(spec[2], &"Small"), UI.space(), UI.label(str(cells[key].size()) if cells[key].size() else "", &"Small")])
		var panel := _column(key, head, cells[key], "", func(id: String, _before: String) -> void: _to_cell(id, key), false)
		panel.custom_minimum_size.y = 180
		grid.add_child(panel)
	return grid


func _cell_of(t: Dictionary) -> String:
	var urgent := Views.is_urgent(app.book, t)
	return ("now" if urgent else "plan") if t.important else ("quick" if urgent else "drop")


# 중요한지는 바로 바꾸고, 급한지는 마감을 바꿔야 바뀐다. 진짜 마감을 몰래 옮기지 않는다
func _to_cell(id: String, key: String) -> void:
	var t: Dictionary = app.book.find(id)
	var urgent := Views.is_urgent(app.book, t)
	var want := key in ["now", "quick"]
	var patch := {important = key in ["now", "plan"]}
	if want and not urgent:
		if t.due != "":
			return app.say("마감이 %s이라 급한 일이 아닙니다. 마감을 바꾸면 옮겨집니다." % Day.name_of(t.due, app.book.today()), "마감 바꾸기", app.open_detail.bind(id))
		patch.due = app.book.today()
	elif not want and urgent:
		return app.say("마감이 %s이라 급한 일입니다. 마감을 바꾸면 옮겨집니다." % Day.name_of(t.due, app.book.today()), "마감 바꾸기", app.open_detail.bind(id))
	app.run(app.book.edit(id, patch, "중요도"), "마감을 오늘로 정함: %s" % t.text if patch.has("due") else "")

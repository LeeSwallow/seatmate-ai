extends BoxContainer
## 오늘 화면. 왼쪽에서 세 가지를 고르고, 오른쪽 시간표에 자리를 잡는다.

const UI := preload("../../theme/ui.gd")
const Day := preload("../core/day.gd")
const Views := preload("../core/views.gd")
const Card := preload("task_card.gd")
const DropList := preload("drop_list.gd")
const Timeline := preload("timeline.gd")

var app: Control


func _init(owner_app: Control) -> void:
	app = owner_app
	vertical = app.narrow
	add_theme_constant_override("separation", 20)
	var now := Views.today(app.book, app.all)
	var left := UI.column(20)
	var bare: bool = now.picks.is_empty() and now.due.is_empty() and now.next.is_empty() # 고를 것이 하나도 없다
	left.add_child(_picks(now, bare))
	if not now.due.is_empty():
		left.add_child(_list("오늘 할 일", now.due, false))
	if not bare:
		left.add_child(_list("다음 할 일", now.next, true))
	if not now.done.is_empty():
		left.add_child(_list("오늘 완료", now.done, false))
	var scroll := UI.scroll(UI.pad(left, 6, 6, 10, 90))
	scroll.set_meta(&"key", "today")
	scroll.size_flags_stretch_ratio = 1.35
	add_child(scroll)
	add_child(_table())


func _picks(now: Dictionary, bare: bool) -> Control:
	var today: String = app.book.today()
	var left: Array = now.picks.filter(func(t: Dictionary) -> bool: return t.done == null)
	var head := UI.row(10, [UI.label("오늘의 세 가지", &"Heading"), UI.space()])
	var box := UI.column(10, [head])
	var list := DropList.new(func(id: String, before: String) -> void: app.pick(id, true, before), Callable(), 10)
	for t: Dictionary in now.picks:
		var tools := []
		if t.done == null:
			if not t.blocks.any(func(b: Dictionary) -> bool: return b.day == today):
				tools.append(UI.icon_button(&"calendar", "시간표에 넣기 (B)", app.schedule.bind(t.id)))
			tools.append(UI.button("집중", &"Tonal", app.focus_on.bind(t.id), &"focus"))
		list.add_child(Card.new(app, t, "big", tools))
	var free: int = app.book.PICKS - now.picks.size()
	if bare:
		list.add_child(_first())
	elif free > 0: # 남은 자리를 빈 상자로 늘어놓지 않고 한 칸에 적는다
		var slot := UI.card(UI.row(8, [UI.line("아래에서 끌어 놓습니다." if app.touch else "아래에서 끌어 놓거나 T를 누릅니다.", &"Small"), UI.label("빈자리 %d개" % free, &"Caption")]), &"Drop")
		slot.custom_minimum_size.y = 56
		slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		list.add_child(slot)
	box.add_child(list)
	var note: String = app.note(now, left.size())
	if note != "":
		box.add_child(UI.pad(UI.Scribble.new(note), 10, 2, 10, 4))
	return box


# 아직 아무것도 없을 때의 안내 하나. 눌러도 적는 칸으로 간다
func _first() -> Button:
	var b := UI.button("여기를 눌러 할 일을 더하세요" if app.touch else "N을 눌러 할 일을 더하세요", &"Quiet", app.start_add, &"plus")
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.set_meta(&"key", "first")
	UI.follow(b, func() -> void:
		b.custom_minimum_size.y = 64 * lerpf(1.0, UI.scale(b), 0.6)
		var rest := b.get_theme_stylebox("panel", "Drop")
		var over: StyleBoxFlat = rest.duplicate()
		over.bg_color = UI.color(b, &"surface")
		b.add_theme_stylebox_override("normal", rest)
		for state: String in ["hover", "pressed", "hover_pressed"]:
			b.add_theme_stylebox_override(state, over))
	return b


func _list(title: String, tasks: Array, movable: bool) -> Control:
	var box := UI.column(8, [UI.row(8, [UI.label(title, &"Strong"), UI.label(str(tasks.size()) if not tasks.is_empty() else "", &"Caption")])])
	# 여기로 끌어 오면 오늘의 세 가지에서 빠진다
	var list := DropList.new(func(id: String, before: String) -> void: app.unpick(id, before if movable else ""), Callable(), 6)
	list.ordered = movable
	for t: Dictionary in tasks:
		var tools := []
		if t.done == null:
			tools.append(UI.icon_button(&"arrow-up", "오늘의 세 가지에 넣기 (T)", app.pick.bind(t.id, true)))
		list.add_child(Card.new(app, t, "row", tools))
	if tasks.is_empty():
		list.add_child(UI.label("날짜 없는 할 일이 여기에 모입니다.", &"Small", true))
	box.add_child(list)
	if movable:
		var rest: Control = app.rest_button()
		if rest:
			box.add_child(rest)
	return box


func _table() -> Control:
	var today: String = app.book.today()
	var total := 0
	for x: Dictionary in Views.timeline(app.book, today):
		if x.task.done == null:
			total += x.block.minutes
	var head := UI.row(10, [UI.label("시간표", &"Heading"), UI.space()])
	if total > 0:
		head.add_child(UI.label("남은 계획 %s" % Day.length_name(total), &"Small"))
	var line := Timeline.new(app, today)
	var scroll := UI.scroll(UI.pad(line, 0, 0, 12, 16))
	scroll.set_meta(&"key", "timeline")
	scroll.set_meta(&"start", func() -> float: return maxf(0.0, line.y_of(maxi(line.from * 60, line.now_minutes() - 50)) - 8))
	var box := UI.column(10, [head, scroll])
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var card := UI.card(box)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var holder := UI.pad(card, 6 if app.narrow else 0, 6, 6, 24)
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return holder

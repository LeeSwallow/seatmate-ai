extends BoxContainer
## 할 일 화면. 떠오른 것은 정리함에 모아 두고, 맨 위 하나씩 언제 할지 정한다.

const UI := preload("../../theme/ui.gd")
const Day := preload("../core/day.gd")
const Views := preload("../core/views.gd")
const Card := preload("task_card.gd")
const DropList := preload("drop_list.gd")

const HINTS := {
	next = "정리함에서 '다음'으로 정한 할 일이 모입니다.",
	planned = "날짜가 내일부터인 할 일이 날짜순으로 보입니다.",
	waiting = "답장이나 결과를 기다리는 일을 둡니다.",
	later = "지금 하지 않기로 한 일을 둡니다. 오늘 화면에는 보이지 않습니다.",
	done = "완료한 할 일이 여기에 남습니다.",
}

var app: Control


func _init(owner_app: Control) -> void:
	app = owner_app
	vertical = app.narrow
	add_theme_constant_override("separation", 20)
	var groups := Views.groups(app.book, app.all or app.tag != "")
	add_child(_inbox(groups.inbox))
	add_child(_others(groups))


func _inbox(tasks: Array) -> Control:
	var list := DropList.new(func(id: String, before: String) -> void: app.run(app.book.move(id, {state = "inbox", due = "", at = "", pick = ""}, before)), Callable(), 8)
	for i in tasks.size():
		var card := Card.new(app, tasks[i], "row")
		list.add_child(card)
		if i == 0:
			list.add_child(_triage(tasks[0]))
	if tasks.is_empty():
		list.add_child(UI.label("비어 있습니다. 떠오르는 일을 위 칸에 적으면 여기에 모입니다.", &"Small", true))
	var scroll := UI.scroll(UI.pad(list, 6, 6, 8, 60))
	scroll.set_meta(&"key", "inbox")
	var head := UI.pad(UI.row(8, [UI.glyph(&"inbox", &"muted", 20), UI.label("정리함", &"Heading"), UI.label(str(tasks.size()) if tasks.size() else "", &"Small")]), 6, 0, 0, 0)
	var box := UI.column(8, [head, scroll])
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.size_flags_stretch_ratio = 0.8
	return box


# 맨 위 하나에만 묻는다. 한 번에 하나씩 정하면 목록이 짧아진다
func _triage(t: Dictionary) -> Control:
	var today: String = app.book.today()
	var id: String = t.id
	var set_to := func(patch: Dictionary, name: String) -> void: app.run(app.book.edit(id, patch, "정리"), "%s: %s" % [name, t.text])
	var row := UI.flow(8, [
		UI.button("오늘", &"Tonal", set_to.bind({state = "next", due = today}, "오늘로 정함"), &"today"),
		UI.button("다음", &"Quiet", set_to.bind({state = "next"}, "다음 할 일로 옮김")),
		UI.button("기다림", &"Quiet", set_to.bind({state = "waiting"}, "기다림으로 옮김")),
		UI.button("언젠가", &"Quiet", set_to.bind({state = "later"}, "언젠가로 옮김")),
		UI.button("날짜", &"Quiet", app.open_detail.bind(id), &"calendar"),
	])
	for i in row.get_child_count():
		row.get_child(i).set_meta(&"key", "triage:%d" % i)
	return UI.card(UI.column(8, [UI.label("언제 할 일인가요?", &"Small"), row]), &"Inset")


func _others(groups: Dictionary) -> Control:
	var at: String = app.group
	var tabs := UI.flow(8)
	for key: String in ["next", "planned", "waiting", "later", "done"]:
		var many: int = Views.filtered(groups[key], app.tag).size()
		var chip := UI.chip("%s %d" % [Views.GROUP_NAMES[key], many] if many else Views.GROUP_NAMES[key], key == at, func() -> void: app.show_group(key))
		chip.set_meta(&"key", "group:%s" % key)
		tabs.add_child(chip)
	var box := UI.column(10, [UI.pad(tabs, 6, 0, 0, 0)])
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var tags := Views.tags(app.book)
	if not tags.is_empty():
		var row := UI.flow(4, [UI.glyph(&"tag", &"muted", 16)])
		for tag: String in tags.slice(0, 8):
			var b := UI.button("#" + tag, &"Tonal" if tag == app.tag else &"Plain", func() -> void: app.show_tag("" if app.tag == tag else tag))
			b.set_meta(&"key", "tag:%s" % tag)
			row.add_child(b)
		box.add_child(UI.pad(row, 6, 0, 0, 0))
	var tasks := Views.filtered(groups[at], app.tag)
	var list := DropList.new(_take.bind(at), Callable(), 6)
	list.ordered = at in ["next", "waiting", "later"]
	var last := ""
	for t: Dictionary in tasks:
		var day := ""
		if at == "planned":
			day = Day.name_of(t.due, app.book.today())
		elif at == "done":
			day = Day.name_of(Day.day_of(t.done), app.book.today())
		if day != last:
			list.add_child(UI.pad(UI.label(day, &"Small"), 4, 8 if last != "" else 0, 0, 0))
			last = day
		var tools := []
		if t.done == null and t.pick != app.book.today():
			tools.append(UI.icon_button(&"today", "오늘의 세 가지에 넣기 (T)", app.pick.bind(t.id, true)))
		list.add_child(Card.new(app, t, "row", tools))
	if tasks.is_empty():
		list.add_child(UI.label(HINTS[at] if app.tag == "" else "#%s 할 일이 없습니다." % app.tag, &"Small", true))
	var page := UI.column(8, [list])
	var rest: Control = app.rest_button() if at == "next" and app.tag == "" else null
	if rest:
		list.size_flags_vertical = Control.SIZE_FILL
		page.add_child(rest)
	var scroll := UI.scroll(UI.pad(page, 6, 6, 8, 60))
	scroll.set_meta(&"key", "group:%s" % at)
	box.add_child(scroll)
	return box


func _take(id: String, before: String, at: String) -> void:
	var book: RefCounted = app.book
	var t: Dictionary = book.find(id)
	match at:
		"done": app.toggle(id)
		"planned":
			if t.due <= book.today():
				app.run(book.edit(id, {state = "next", due = Day.add(book.today(), 1)}, "날짜 변경"), "내일로 정함: %s" % t.text)
		"next":
			app.run(book.move(id, {state = "next" if t.state != "doing" else "doing", due = "" if t.due > book.today() else t.due}, before))
		_: app.run(book.move(id, {state = at, pick = ""}, before))

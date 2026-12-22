extends VBoxContainer
## 할 일 하나를 자세히 고치는 판. 칸을 떠나면 바로 저장하고, 모두 되돌릴 수 있다.

const UI := preload("../../theme/ui.gd")
const Day := preload("../core/day.gd")
const Book := preload("../core/book.gd")
const Repeat := preload("../core/repeat.gd")
const When := preload("../core/korean_when.gd")

const STATES := [["next", "할 일"], ["doing", "하는 중"], ["waiting", "기다림"], ["later", "언젠가"]]

var app: Control
var id := ""
var _keep := "" # 다시 그린 뒤 초점을 둘 자리


func _init(owner_app: Control, task_id: String) -> void:
	app = owner_app
	id = task_id
	add_theme_constant_override("separation", 18)
	draw_all()


func _enter_tree() -> void:
	app.book.changed.connect(_on_changed)


func _exit_tree() -> void:
	app.book.changed.disconnect(_on_changed)


func _on_changed(_kind: StringName, ids: Array) -> void:
	if id not in ids:
		return
	if app.book.find(id).is_empty():
		app.close_sheet()
		return
	var focused := get_viewport().gui_get_focus_owner()
	if focused and is_ancestor_of(focused):
		_keep = str(focused.get_meta(&"key", ""))
	draw_all.call_deferred()


func draw_all() -> void:
	var t: Dictionary = app.book.find(id)
	if t.is_empty():
		return
	UI.clear(self)
	var book: Book = app.book
	var today := book.today()

	var name := UI.field("할 일 이름", t.text)
	name.theme_type_variation = &"TitleField"
	name.set_meta(&"key", "name")
	app.on_leave(name, func() -> void: app.run(book.edit(id, {text = name.text})))
	add_child(UI.row(4, [_check(t), name]))

	add_child(_actions(t))
	add_child(_when(t, today))
	add_child(_group("상태", _states(t)))
	add_child(_steps(t))
	add_child(_effort(t))
	add_child(_place(t))

	var note := UI.area("메모", t.note, 3)
	note.set_meta(&"key", "note")
	app.on_leave(note, func() -> void: app.run(book.edit(id, {note = note.text})))
	add_child(_group("메모", note))
	var foot := UI.row(8, [UI.label("%s %s" % ["하린이" if t.by == "harin" else "내가", "%s에 적음" % Day.name_of(Day.day_of(t.created), today)] if t.created > 0 else "", &"Caption"), UI.space(), UI.button("삭제", &"Danger", app.remove.bind(id), &"trash")])
	add_child(foot)
	if _keep != "":
		var back := _named(self, _keep)
		if back:
			back.grab_focus()
		_keep = ""


func _named(node: Node, key: String) -> Control:
	for c in node.get_children():
		if c is Control and c.get_meta(&"key", "") == key:
			return c
		var deep := _named(c, key)
		if deep:
			return deep
	return null


func _group(title: String, control: Control, note := "") -> Control:
	var head := UI.row(8, [UI.label(title, &"Small")])
	if note != "":
		head.add_child(UI.space())
		head.add_child(UI.label(note, &"Caption"))
	return UI.column(8, [head, control])


func _check(t: Dictionary) -> Control:
	var c := UI.Check.new("완료", t.done != null)
	c.set_meta(&"key", "check")
	c.toggled.connect(func(_on: bool) -> void: app.toggle(id))
	return c


func _actions(t: Dictionary) -> Control:
	var today: String = app.book.today()
	var picked: bool = t.pick == today
	var pick := UI.chip("오늘의 세 가지", picked, func() -> void: app.pick(id, not picked), &"today")
	pick.set_meta(&"key", "pick")
	var flag := UI.chip("중요", t.important, func() -> void: app.run(app.book.edit(id, {important = not t.important}, "중요")), &"flag")
	flag.set_meta(&"key", "flag")
	var row := UI.flow(8, [pick, flag])
	if t.done == null:
		row.add_child(UI.button("집중 시작", &"Primary", func() -> void:
			app.close_sheet()
			app.focus_on(id), &"focus"))
	return row


# 날짜 고르개 대신 말로 적는다. '12월 24일 3시', '매주 월요일'도 된다
func _when(t: Dictionary, today: String) -> Control:
	var words: Array[String] = []
	if not t.repeat.is_empty():
		words.append(Repeat.describe(t.repeat))
	if t.due != "":
		words.append(Day.name_of(t.due, today))
	if t.at != "":
		words.append(Day.clock_name(t.at))
	var field := UI.field("날짜, 시각, 되풀이   예: 금요일 3시, 매주 월요일", "")
	field.set_meta(&"key", "when")
	var read := func(text: String) -> void:
		var got := When.parse(text, app.book.now())
		if text.strip_edges() == "":
			return
		if got.due == "" or got.text != "":
			app.say("날짜로 읽지 못했습니다. '내일 3시'나 '12월 24일'처럼 적습니다.")
			return
		var patch := {due = got.due, at = got.at if got.at != "" else t.at}
		if not got.repeat.is_empty():
			patch.repeat = got.repeat
		app.run(app.book.edit(id, patch, "날짜 변경"))
	field.text_submitted.connect(read)
	var chips := UI.flow(8)
	if words.is_empty():
		for pair: Array in [["오늘", today], ["내일", Day.add(today, 1)], ["이번 주말", Day.add(today, 5 - Day.weekday(today)) if Day.weekday(today) < 6 else today], ["다음 주 월요일", Day.add(today, 7 - Day.weekday(today))]]:
			var day: String = pair[1]
			chips.add_child(UI.button(pair[0], &"Quiet", func() -> void: app.run(app.book.edit(id, {due = day}, "날짜 변경"))))
	else:
		chips.add_child(UI.label(", ".join(words), &"Strong"))
		if t.at != "":
			chips.add_child(UI.button("시각 빼기", &"Plain", func() -> void: app.run(app.book.edit(id, {at = ""}, "날짜 변경"))))
		if not t.repeat.is_empty():
			chips.add_child(UI.button("한 번만", &"Plain", func() -> void: app.run(app.book.edit(id, {repeat = {}}, "되풀이 끄기"))))
		chips.add_child(UI.button("날짜 빼기", &"Plain", func() -> void: app.run(app.book.edit(id, {due = "", at = "", repeat = {}}, "날짜 변경"))))
	return _group("날짜", UI.column(8, [chips, field]))


func _states(t: Dictionary) -> Control:
	var names: Array = STATES.map(func(s: Array) -> String: return s[1])
	var at: int = STATES.map(func(s: Array) -> String: return s[0]).find(t.state)
	var tabs := UI.Segmented.new(names, maxi(0, at))
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if at < 0: # 정리함에 있으면 아직 고른 것이 없다
		tabs.modulate.a = 0.75
	tabs.chosen.connect(func(i: int) -> void:
		if not app.run(app.book.move(id, {state = STATES[i][0]})):
			draw_all.call_deferred())
	return tabs


func _steps(t: Dictionary) -> Control:
	var box := UI.column(2)
	for s: Dictionary in t.steps:
		var check := UI.Check.new("%s 완료" % s.text, s.done)
		check.set_meta(&"key", "step:%s" % s.id)
		check.toggled.connect(func(on: bool) -> void: app.run(app.book.edit_step(id, s.id, {done = on})))
		var name := UI.field("단계 이름", s.text)
		name.theme_type_variation = &"TitleField"
		name.add_theme_font_override("font", UI.Builder.font(450))
		name.set_meta(&"key", "step-name:%s" % s.id)
		UI.follow(name, func() -> void: name.add_theme_font_size_override("font_size", name.get_theme_font_size("font_size", "Body")))
		app.on_leave(name, func() -> void:
			if name.text.strip_edges() == "":
				app.run(app.book.drop_step(id, s.id))
			else:
				app.run(app.book.edit_step(id, s.id, {text = name.text})))
		var up := UI.icon_button(&"arrow-up", "위로", func() -> void: app.run(app.book.move_step(id, s.id, -1)), 18)
		up.set_meta(&"key", "step-up:%s" % s.id)
		var out := UI.icon_button(&"right", "할 일로 꺼내기", func() -> void: app.run(app.book.promote_step(id, s.id), "할 일로 꺼냄: %s" % s.text), 18)
		box.add_child(UI.row(0, [check, name, up, out, UI.icon_button(&"close", "단계 삭제", func() -> void: app.run(app.book.drop_step(id, s.id)), 18)]))
	var add := UI.field("단계 추가")
	add.set_meta(&"key", "step-add")
	add.text_submitted.connect(func(text: String) -> void: app.run(app.book.add_step(id, text)))
	box.add_child(UI.pad(add, 0, 4, 0, 0))
	var done: int = t.steps.filter(func(s: Dictionary) -> bool: return s.done).size()
	return _group("작은 단계", box, "%d/%d" % [done, t.steps.size()] if not t.steps.is_empty() else "")


func _effort(t: Dictionary) -> Control:
	var spent := Book.spent(t)
	var step := UI.Stepper.new("예상 집중", t.est, 0, 40, "회")
	step.stepped.connect(func(n: int) -> void: app.run(app.book.edit(id, {est = n}, "예상")))
	step.get_child(0).set_meta(&"key", "est-less")
	step.get_child(2).set_meta(&"key", "est-more")
	var minutes := 0
	for f: Dictionary in t.focus:
		minutes += f.minutes
	var words: String = "실제 %d회 (%s)" % [spent, Day.length_name(minutes)] if spent > 0 else "아직 집중한 기록이 없습니다."
	var row := UI.row(12, [step, UI.label(words, &"Small", true)])
	var box := UI.column(8, [row])
	var pace: float = app.book.pace()
	if t.est > 0 and pace >= 1.15 and t.done == null:
		box.add_child(UI.label("비슷한 일은 예상보다 %.1f배 걸렸습니다. %d회로 잡으면 맞을 때가 많습니다." % [pace, ceili(t.est * pace)], &"Small", true))
	var today: String = app.book.today()
	for b: Dictionary in t.blocks:
		if b.day >= today:
			box.add_child(UI.row(8, [UI.glyph(&"calendar", &"muted", 18), UI.label("%s %s, %s" % [Day.name_of(b.day, today), Day.clock_name(b.start), Day.length_name(b.minutes)], &"Body"), UI.space(), UI.icon_button(&"close", "시간표에서 빼기", func() -> void: app.run(app.book.drop_block(id, b.id)), 18)]))
	if t.done == null:
		var put := UI.button("오늘 빈 시간에 넣기", &"Quiet", app.schedule.bind(id), &"calendar")
		put.set_meta(&"key", "schedule")
		put.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		box.add_child(put)
	return _group("예상 집중", box)


func _place(t: Dictionary) -> Control:
	var chips := UI.flow(8)
	for p: Dictionary in app.book.projects:
		if p.closed != null and p.id != t.project:
			continue
		var on: bool = t.project == p.id
		var chip := UI.chip(p.name, on, func() -> void: app.run(app.book.edit(id, {project = "" if on else p.id, part = ""}, "프로젝트")), &"book")
		chip.set_meta(&"key", "p:%s" % p.id)
		chips.add_child(chip)
	var tags := UI.field("태그   예: 논문, 세미나", ", ".join(t.tags))
	tags.set_meta(&"key", "tags")
	app.on_leave(tags, func() -> void:
		var list := []
		for tag in tags.text.replace("#", " ").replace(",", " ").split(" ", false):
			if tag not in list:
				list.append(tag)
		app.run(app.book.edit(id, {tags = list}, "태그")))
	var box := UI.column(8)
	if chips.get_child_count() > 0:
		box.add_child(chips)
	box.add_child(tags)
	return _group("프로젝트와 태그", box)

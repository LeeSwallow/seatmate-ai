extends BoxContainer
## 프로젝트 화면. 큰 일을 단계로 나누고, 남은 예상 횟수를 지금까지의 속도와 견준다.

const UI := preload("../../theme/ui.gd")
const Day := preload("../core/day.gd")
const Book := preload("../core/book.gd")
const Views := preload("../core/views.gd")
const Card := preload("task_card.gd")
const DropList := preload("drop_list.gd")

var app: Control


func _init(owner_app: Control) -> void:
	app = owner_app
	vertical = app.narrow
	add_theme_constant_override("separation", 20)
	var live: Array = app.book.projects.filter(func(p: Dictionary) -> bool: return p.closed == null)
	if live.is_empty():
		add_child(_first())
		return
	var p: Dictionary = app.book.project(app.project)
	if p.is_empty() or p.closed != null:
		p = live[0]
		app.project = p.id
	add_child(_side(live, p.id))
	add_child(_page(p))


## 틀 고르기. 처음 쓸 때는 화면에 바로 보이고, 나중에는 판 안에서 보인다
static func templates(app_screen: Control, done := Callable()) -> Control:
	var name := UI.field("프로젝트 이름   예: 졸업논문")
	name.set_meta(&"key", "project-name")
	var grid := GridContainer.new()
	grid.columns = 1 if done.is_valid() or app_screen.narrow else 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := UI.column(10, [name, grid])
	var make := func(template: Dictionary) -> void:
		var title: String = name.text if name.text.strip_edges() != "" else template.get("name", "")
		var p: Dictionary = app_screen.book.add_project(title, template, {color = template.color} if template.has("color") else {})
		if p.is_empty():
			app_screen.say(app_screen.book.why)
			name.grab_focus()
			return
		app_screen.project = p.id
		if done.is_valid():
			done.call()
		app_screen.show_view("project")
	for t: Dictionary in app_screen.module.templates() + [{name = "빈 프로젝트", about = "단계를 직접 만들기"}]:
		var b := UI.button("", &"Quiet", make.bind(t if t.has("parts") else {}))
		b.accessibility_name = t.name
		var many := 0
		for part: Dictionary in t.get("parts", []):
			many += part.tasks.size()
		var words := UI.row(12, [UI.column(2, [UI.label(t.name, &"Strong"), UI.label(t.about, &"Small")]), UI.label("단계 %d개, 할 일 %d개" % [t.parts.size(), many] if t.has("parts") else "", &"Small")])
		words.get_child(0).alignment = BoxContainer.ALIGNMENT_CENTER
		words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		words.offset_left = 18
		words.offset_right = -18
		_through(words)
		b.add_child(words)
		b.custom_minimum_size.y = 72
		UI.follow(b, func() -> void: b.custom_minimum_size.y = 72 * UI.scale(b))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)
	name.text_submitted.connect(func(_t: String) -> void: make.call({}))
	return box


static func _through(node: Control) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in node.get_children():
		if c is Control:
			_through(c)


func _first() -> Control:
	var box := UI.column(14, [
		UI.label("큰 일은 단계로 나눠 두면 다음에 할 것이 보입니다", &"Heading", true),
		UI.label("틀을 고르면 단계와 할 일이 함께 들어갑니다. 넣은 뒤에 모두 고칠 수 있습니다.", &"Small", true),
		templates(app),
	])
	var holder := UI.scroll(UI.pad(box, 6, 6, 6, 60))
	holder.set_meta(&"key", "project-first")
	return holder


func _side(live: Array, at: String) -> Control:
	var list := UI.column(8)
	for p: Dictionary in live:
		var stats := Views.project_stats(app.book, p.id)
		var b := UI.button("", &"Tonal" if p.id == at else &"Quiet", func() -> void:
			app.project = p.id
			app.refresh())
		b.set_meta(&"key", "project:%s" % p.id)
		b.accessibility_name = "%s, %d개 가운데 %d개 완료" % [p.name, stats.total, stats.done]
		var line := UI.row(8, [UI.line(p.name, &"Strong"), UI.label("%d/%d" % [stats.done, stats.total] if stats.total else "", &"Number")])
		var words := UI.column(8, [line, UI.Meter.new(stats.done / float(maxi(1, stats.total)), StringName(p.color + "_ink"))])
		words.alignment = BoxContainer.ALIGNMENT_CENTER
		words.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		words.offset_left = 16
		words.offset_right = -16
		_through(words)
		b.add_child(words)
		UI.follow(b, func() -> void: b.custom_minimum_size.y = 72 * lerpf(1.0, UI.scale(b), 0.7))
		list.add_child(b)
	var more := UI.button("새 프로젝트", &"Plain", app.open_new_project, &"plus")
	more.set_meta(&"key", "project-new")
	more.alignment = HORIZONTAL_ALIGNMENT_LEFT
	list.add_child(more)
	if app.narrow:
		return UI.pad(list, 6, 0, 6, 0)
	var scroll := UI.scroll(UI.pad(list, 6, 6, 8, 60))
	scroll.set_meta(&"key", "projects")
	scroll.size_flags_stretch_ratio = 0.42
	return scroll


func _page(p: Dictionary) -> Control:
	var book: Book = app.book
	var today := book.today()
	var stats := Views.project_stats(book, p.id)
	var name := UI.field("프로젝트 이름", p.name)
	name.theme_type_variation = &"TitleField"
	name.set_meta(&"key", "p-name")
	app.on_leave(name, func() -> void: app.run(book.edit_project(p.id, {name = name.text})))
	var due := UI.button("%s까지" % Day.name_of(p.due, today) if p.due != "" else "마감 정하기", &"Quiet", app.open_project_due.bind(p.id), &"calendar")
	var more := UI.icon_button(&"trash", "프로젝트 삭제", func() -> void: app.run(book.remove_project(p.id), "삭제됨: %s (할 일은 남습니다)" % p.name))
	var page := UI.column(16, [UI.row(8, [name, due, more]), _forecast(p, stats, today)])
	var parts := []
	for part: Dictionary in p.parts:
		parts.append(_part(p, part))
	var loose := book.tasks.filter(func(t: Dictionary) -> bool: return t.project == p.id and not p.parts.any(func(x: Dictionary) -> bool: return x.id == t.part))
	if not loose.is_empty() or p.parts.is_empty():
		parts.append(_part(p, {id = "", name = "단계 없음" if not p.parts.is_empty() else "할 일"}))
	if app.wide and parts.size() > 1: # 넓으면 단계를 두 줄로 세운다. 왼쪽을 다 읽고 오른쪽으로 간다
		var half := ceili(parts.size() / 2.0)
		page.add_child(UI.row(24, [UI.column(16, parts.slice(0, half)), UI.column(16, parts.slice(half))]))
	else:
		for part: Control in parts:
			page.add_child(part)
	var add := UI.field("단계 추가   예: 선행연구")
	add.set_meta(&"key", "part-add")
	add.text_submitted.connect(func(text: String) -> void: app.run(book.add_part(p.id, text)))
	page.add_child(add)
	var scroll := UI.scroll(UI.pad(page, 6, 2, 12, 90))
	scroll.set_meta(&"key", "project-page")
	return scroll


## 남은 만큼과 지금 속도. 사람은 걸릴 시간을 늘 짧게 잡으니 실제 기록을 곁에 둔다
func _forecast(p: Dictionary, stats: Dictionary, today: String) -> Control:
	var book: Book = app.book
	if stats.total == 0:
		return UI.label("아래에 단계와 할 일을 적습니다.", &"Small", true)
	var parts: Array[String] = ["할 일 %d개 가운데 %d개 완료" % [stats.total, stats.done]]
	if stats.left > 0:
		parts.append("남은 예상 집중 %d회 (%s)" % [stats.left, Day.length_name(stats.left * book.settings.focus)])
	var words := UI.column(4, [UI.Meter.new(stats.done / float(stats.total), StringName(p.color + "_ink")), UI.label(", ".join(parts), &"Small", true)])
	words.add_theme_constant_override("separation", 10)
	var pace := book.pace()
	if pace >= 1.15 and stats.left > 0:
		words.add_child(UI.label("지금까지 예상보다 %.1f배 걸렸습니다. 그대로면 집중 %d회쯤 남았습니다." % [pace, ceili(stats.left * pace)], &"Small", true))
	if p.due != "" and stats.left > 0:
		var days := Day.between(today, p.due)
		if days >= 0:
			words.add_child(UI.label("마감까지 %s 하루에 집중 %d회면 됩니다." % ["오늘 하루," if days == 0 else "%d일," % (days + 1), ceili(stats.left * maxf(1.0, pace) / (days + 1))], &"Small", true))
	return UI.card(words)


func _part(p: Dictionary, part: Dictionary) -> Control:
	var book: Book = app.book
	var tasks := book.tasks.filter(func(t: Dictionary) -> bool: return t.project == p.id and (t.part == part.id or (part.id == "" and not p.parts.any(func(x: Dictionary) -> bool: return x.id == t.part))))
	var open := tasks.filter(func(t: Dictionary) -> bool: return t.done == null)
	var done := tasks.filter(func(t: Dictionary) -> bool: return t.done != null)
	var left := 0
	for t: Dictionary in open:
		left += maxi(0, t.est - Book.spent(t))
	var head := UI.row(10, [UI.label(part.name, &"Strong"), UI.label("%d/%d" % [done.size(), tasks.size()] if not tasks.is_empty() else "", &"Caption"), UI.space(), UI.label("집중 %d회 남음" % left if left > 0 else "", &"Caption")])
	var list := DropList.new(func(id: String, before: String) -> void: app.run(book.move(id, {project = p.id, part = part.id}, before)), Callable(), 6)
	for t: Dictionary in open + done:
		var tools := []
		if t.done == null and t.pick != book.today():
			tools.append(UI.icon_button(&"today", "오늘의 세 가지에 넣기 (T)", app.pick.bind(t.id, true)))
		list.add_child(Card.new(app, t, "row", tools))
	var add := UI.field("%s에 할 일 추가" % part.name if part.id != "" else "할 일 추가")
	add.set_meta(&"key", "part:%s" % part.id)
	add.text_submitted.connect(func(text: String) -> void: app.add_line(text, {project = p.id, part = part.id, state = "next"}))
	return UI.column(8, [head, list, add])

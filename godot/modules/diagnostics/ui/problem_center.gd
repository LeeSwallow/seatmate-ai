extends Control
## 앱 상태 화면. 무슨 일이 있었고, 무엇이 그대로 되고, 무엇을 하면 되는지 쉬운 말로 보여 준다.
##   var center := Center.new(); center.bind(diag); add_child(center); center.show_problem("")

signal closed

const Platform := preload("../../platform/platform.gd")
const Look := preload("look.gd")
const Mark := preload("mark.gd")
const Wording := preload("../core/wording.gd")
const Checkup := preload("../core/checkup.gd")

const MOST := Vector2(1180, 820)
const FILTERS := [[&"", "모두"], [&"new", "새 문제"], [&"back", "다시 나타남"], [&"known", "알고 있음"], [&"solved", "해결됨"]]
const SENTENCE := {
	&"fine": "모두 잘 돌아가고 있어요.",
	&"partly": "쉬고 있는 기능이 있어요. 나머지는 그대로 쓸 수 있어요.",
	&"care": "살펴볼 것이 있어요.",
	&"safe": "가볍게 열었어요. AI 대화와 목소리는 아래에서 하나씩 켤 수 있어요.",
}

var diag: Node

var _sheet: PanelContainer
var _sentence: Label
var _services: HBoxContainer
var _chips: HBoxContainer
var _list: VBoxContainer
var _detail: VBoxContainer
var _detail_scroll: ScrollContainer
var _body: HBoxContainer
var _extra: VBoxContainer # 보고서나 점검 결과를 볼 때 목록 대신 나온다
var _filter := &""
var _picked := ""
var _dirty := false
var _wait := 0.0
var _more := false
var _before: Control


func bind(to: Node) -> void:
	diag = to
	diag.changed.connect(func() -> void: _dirty = true)


func show_problem(id := "") -> void:
	if id != "":
		_filter = &""
		_picked = id
	show()
	_show_body()
	_draw_all()


func close() -> void:
	hide()
	if is_instance_valid(_before) and _before.is_inside_tree():
		_before.grab_focus()
	closed.emit()


func _ready() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	_before = get_viewport().gui_get_focus_owner()
	theme = Look.theme_of(diag)
	var scrim := ColorRect.new()
	scrim.set_anchors_preset(PRESET_FULL_RECT)
	scrim.color = Look.color(self, &"scrim")
	scrim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			close())
	add_child(scrim)
	_sheet = Look.panel(&"SheetPanel")
	add_child(_sheet)
	var all := Look.column(16)
	_sheet.add_child(all)
	all.add_child(_header())
	var strip := Look.panel(&"Inset")
	_services = Look.row(8)
	strip.add_child(_services)
	all.add_child(strip)
	_body = Look.row(24)
	_body.size_flags_vertical = SIZE_EXPAND_FILL
	all.add_child(_body)
	_body.add_child(_left())
	_detail_scroll = ScrollContainer.new()
	_detail_scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	_detail_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_body.add_child(_detail_scroll)
	_detail = Look.column(16)
	_detail.size_flags_horizontal = SIZE_EXPAND_FILL
	_detail_scroll.add_child(_detail)
	_extra = Look.column(12)
	_extra.size_flags_vertical = SIZE_EXPAND_FILL
	all.add_child(_extra)
	all.add_child(_footer())
	resized.connect(_place)
	_place()
	_show_body()
	_draw_all()


func _place() -> void:
	var room := size - Vector2(64, 48)
	_sheet.size = room.min(MOST * maxf(1.0, theme.default_font_size / 17.0))
	_sheet.position = ((size - _sheet.size) / 2.0).round()


func _process(delta: float) -> void:
	_wait -= delta
	if _dirty and _wait <= 0.0 and visible:
		_dirty = false
		_wait = 0.3
		if theme != Look.theme_of(diag):
			theme = Look.theme_of(diag)
			_place()
		_draw_all()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_cancel"):
		close()
		get_viewport().set_input_as_handled()


# ---------- 틀 ----------

func _header() -> Control:
	var row := Look.row(12)
	var texts := Look.column(4)
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	texts.add_child(Look.label("앱 상태", &"Title"))
	_sentence = Look.label("", &"Body", true)
	texts.add_child(_sentence)
	row.add_child(texts)
	for b: Button in [Look.button("지금 점검하기", &"Quiet", _run_checkup), Look.button("닫기", &"Quiet", close)]:
		b.size_flags_vertical = SIZE_SHRINK_BEGIN
		row.add_child(b)
	return row


func _left() -> Control:
	var side := Look.column(12)
	side.custom_minimum_size.x = 420
	_chips = Look.row(6)
	side.add_child(_chips)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	side.add_child(scroll)
	_list = Look.column(2)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_list)
	return side


func _footer() -> Control:
	var row := Look.row(12)
	var promise := Look.label("대화, 노트, 할 일, 기억의 내용은 기록하지 않아요.", &"Small", true)
	promise.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(promise)
	row.add_child(Look.button("보고서 만들기", &"Quiet", _show_report.bind(false)))
	return row


# ---------- 그리기 ----------

func _draw_all() -> void:
	if _sheet == null:
		return
	_sentence.text = SENTENCE[diag.overall()]
	_draw_services()
	_draw_chips()
	_draw_list()
	if not _typing():
		_draw_detail()


# 고친 방법을 적는 중에 화면을 다시 그리면 쓰던 글이 사라진다
func _typing() -> bool:
	var at := get_viewport().gui_get_focus_owner()
	return at is TextEdit and _detail.is_ancestor_of(at)


func _draw_services() -> void:
	_clear(_services)
	for id: String in diag.hosts:
		var watch: Object = diag.hosts[id].watch
		var kind: StringName = { &"ok": &"ok", &"off": &"off", &"starting": &"wait", &"waiting": &"wait", &"shaky": &"wait", &"gave_up": &"stop" }[watch.state]
		var state: String = Wording.SERVICE_STATE[watch.state]
		if diag.safe_mode and watch.state == &"off":
			state = "잠시 빼 두었어요"
		var again: bool = watch.state == &"gave_up" or watch.state == &"waiting" or (diag.safe_mode and watch.state == &"off")
		_cell(Wording.part(id), kind, state, _instead_text(id), _retry.bind(id) if again else Callable())
	var free: Dictionary = diag.machine.last
	_cell("그래픽 메모리", _amount(diag.health.gpu), "%s 남음" % Wording.size(free.gpu_free_mb) if free.has("gpu_free_mb") else "알 수 없음", "")
	_cell("저장 공간", _amount(diag.health.disk), "%s 남음" % Wording.size(free.disk_free_mb) if free.has("disk_free_mb") else "재는 중", "")
	var saves: Array = { &"ok": [&"ok", "안전해요"], &"lost": [&"stop", "되살리지 못했어요"] }.get(diag.health.saves, [&"off", "살피지 않음"])
	_cell("저장 파일", saves[0], saves[1], "")


func _instead_text(id: String) -> String:
	return { "scripted": "준비된 대사로 말해요", "silent": "글자로 보여 줘요" }.get(diag.instead.get(id, ""), "")


static func _amount(state: StringName) -> StringName:
	return { &"ok": &"ok", &"low": &"care", &"full": &"stop" }.get(state, &"off")


func _cell(title: String, kind: StringName, state: String, more: String, again := Callable()) -> void:
	var cell := Look.column(4)
	cell.size_flags_horizontal = SIZE_EXPAND_FILL
	cell.add_child(Look.label(title, &"Small"))
	var row := Look.row(8)
	row.add_child(Mark.make(kind))
	row.add_child(Look.label(state, &"Strong", true))
	cell.add_child(row)
	if more != "":
		cell.add_child(Look.label(more, &"Caption", true))
	if again.is_valid():
		var b := Look.button("다시 켜기", &"Tonal", again)
		b.size_flags_horizontal = SIZE_SHRINK_BEGIN
		cell.add_child(b)
	_services.add_child(cell)


func _retry(id: String) -> void:
	diag.retry(id)
	_draw_all()


func _draw_chips() -> void:
	var at := get_viewport().gui_get_focus_owner()
	var focused := at.get_index() if at and at.get_parent() == _chips else -1
	_clear(_chips)
	for f: Array in FILTERS:
		var count: int = diag.book.sorted(f[0]).size()
		if f[0] != &"" and count == 0 and _filter != f[0]:
			continue
		var chip := Look.button("%s %d" % [f[1], count], &"Chip", func() -> void:
			_filter = f[0]
			_draw_all())
		chip.toggle_mode = true
		chip.button_pressed = _filter == f[0]
		_chips.add_child(chip)
	if focused >= 0:
		_chips.get_child(mini(focused, _chips.get_child_count() - 1)).grab_focus()


func _draw_list() -> void:
	var at := get_viewport().gui_get_focus_owner()
	var focused: String = at.get_meta("problem", "") if at and at.get_parent() == _list else ""
	_clear(_list)
	var found: Array = diag.book.sorted(_filter)
	if not found.is_empty() and not found.any(func(p: Dictionary) -> bool: return p.id == _picked):
		_picked = found[0].id
	for p: Dictionary in found:
		var b := _problem_row(p)
		_list.add_child(b)
		if p.id == focused:
			b.grab_focus()
	if found.is_empty():
		_picked = ""


func _problem_row(p: Dictionary) -> Button:
	var words := Wording.of(p)
	var state: String = Wording.STATE[p.state]
	var b := Look.button("", &"Row", func() -> void:
		_picked = p.id
		_more = false
		_draw_all())
	b.toggle_mode = true
	b.button_pressed = p.id == _picked
	b.set_meta("problem", p.id)
	b.accessibility_name = "%s, %s" % [words.title, state]
	b.size_flags_horizontal = SIZE_EXPAND_FILL
	var row := Look.row(12)
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE)
	row.offset_left = 12
	row.offset_right = -12
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(Mark.make({ &"new": &"care", &"back": &"care", &"known": &"off", &"solved": &"ok" }[p.state], 22))
	var texts := Look.column(0)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	texts.mouse_filter = MOUSE_FILTER_IGNORE
	var title := Look.label(words.title, &"Body")
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.clip_text = true
	texts.add_child(title)
	texts.add_child(Look.label("%s, %s, %d번" % [state, Wording.ago(p.last_seen, diag.now_unix()), p.count], &"Caption"))
	row.add_child(texts)
	b.add_child(row)
	b.custom_minimum_size.y = maxf(60.0, texts.get_combined_minimum_size().y + 16.0)
	return b


func _draw_detail() -> void:
	_clear(_detail)
	var p: Dictionary = diag.book.problems.get(_picked, {})
	if p.is_empty():
		_detail.add_child(Look.label("문제가 없어요", &"Heading"))
		_detail.add_child(Look.label("무언가 잘못되면 여기에 모아 두고, 어떻게 하면 되는지 알려 드려요.", &"Body", true))
		return
	var words := Wording.of(p)
	var now: float = diag.now_unix()
	var head := Look.column(4)
	head.add_child(Look.label(words.title, &"Heading", true))
	var when := "%s. %s 처음 나타나 모두 %d번 있었어요." % [Wording.STATE[p.state], Wording.ago(p.first_seen, now), p.count]
	if p.recovered > 0:
		when += " %d번은 스스로 되돌렸어요." % p.recovered
	head.add_child(Look.label(when, &"Small", true))
	_detail.add_child(head)
	var fix: Dictionary = diag.book.earlier_fix(p.id)
	if not fix.is_empty() and p.state != &"solved":
		var lead: String = { "guide": "알려진 문제예요. 이렇게 하면 돼요", "hint": "이런 방법이 도움이 될 수 있어요" }.get(fix.by, "지난번에 이렇게 풀었어요" if fix.same else "비슷한 문제를 이렇게 풀었어요")
		var box := Look.panel(&"Inset")
		var inner := Look.column(4)
		inner.add_child(Look.label(lead, &"Strong", true))
		inner.add_child(Look.label(fix.note, &"Body", true))
		if fix.by == "me":
			inner.add_child(Look.label("%s에 적은 메모" % Wording.ago(fix.at, now), &"Caption"))
		box.add_child(inner)
		_detail.add_child(box)
	# 미리 적어 둔 문제라면 그쪽 설명이 더 정확하다
	var exact: bool = p.known_id != "" and p.fixes.any(func(f: Dictionary) -> bool: return f.by == "guide")
	_part("무슨 일이 있었나요", p.cause if exact else words.what)
	if p.cause and not exact:
		_part("이런 까닭일 수 있어요", p.cause)
	_part("그래도 되는 것", words.works)
	if not exact:
		_part("이렇게 해 보세요", words.do)
	if p.state == &"solved" and not p.fixes.is_empty():
		_part("이렇게 풀었어요", p.fixes.back().note)
	_detail.add_child(_actions(p))
	_detail.add_child(_technical(p))


func _part(title: String, text: String) -> void:
	var box := Look.column(2)
	box.add_child(Look.label(title, &"Small"))
	box.add_child(Look.label(text, &"Body", true))
	_detail.add_child(box)


func _actions(p: Dictionary) -> Control:
	var box := Look.column(10)
	var row := Look.row(8)
	box.add_child(row)
	if p.state == &"solved":
		row.add_child(Look.button("아직 안 풀렸어요", &"Quiet", func() -> void:
			diag.book.reopen(p.id)
			_draw_all()))
		return box
	var ask := Look.column(8)
	ask.visible = false
	var field := TextEdit.new()
	field.custom_minimum_size.y = 76
	field.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	field.placeholder_text = "어떻게 풀었나요? 적어 두면 다음에 다시 보여 드려요."
	ask.add_child(field)
	var done := Look.button("해결로 표시하기", &"Primary", func() -> void:
		diag.book.solve(p.id, field.text, diag.version, diag.now_unix())
		field.release_focus()
		_draw_all())
	done.size_flags_horizontal = SIZE_SHRINK_BEGIN
	ask.add_child(done)
	row.add_child(Look.button("해결했어요", &"Tonal", func() -> void:
		row.visible = false
		ask.visible = true
		field.grab_focus()))
	if p.state != &"known":
		row.add_child(Look.button("알고 있으니 그냥 둘게요", &"Quiet", func() -> void:
			diag.book.mark_known(p.id)
			_draw_all()))
	box.add_child(ask)
	return box


func _technical(p: Dictionary) -> Control:
	var box := Look.column(6)
	var toggle := Look.button("만든 사람이 볼 내용 %s" % ("접기" if _more else "보기"), &"Plain", func() -> void:
		_more = not _more
		_draw_detail())
	toggle.size_flags_horizontal = SIZE_SHRINK_BEGIN
	box.add_child(toggle)
	if _more:
		var lines := PackedStringArray(["%s   번호 %s   앱 %s" % [p.code, p.id, p.last_version]])
		if p.where:
			lines.append("%s, %d째 줄" % [p.where, int(p.sample.get("line", 0))])
		if p.text:
			lines.append(p.text)
		if p.sample.get("data"):
			lines.append(JSON.stringify(p.sample.data))
		var panel := Look.panel(&"Inset")
		var text := Look.label("\n".join(lines), &"Small", true)
		text.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		panel.add_child(text)
		box.add_child(panel)
	return box


# ---------- 보고서와 점검 ----------

func _show_body() -> void:
	_body.show()
	_extra.hide()


func _open_extra(title: String) -> void:
	_clear(_extra)
	_body.hide()
	_extra.show()
	var row := Look.row(12)
	var head := Look.label(title, &"Heading", true)
	row.add_child(head)
	row.add_child(Look.button("목록으로", &"Quiet", _show_body))
	_extra.add_child(row)


func _show_report(with_notes: bool) -> void:
	_open_extra("보내기 전에 읽어 보세요")
	_extra.add_child(Look.label("아래 글이 전부예요. 저절로 보내지지 않으니, 저장한 파일을 직접 전해 주세요.", &"Body", true))
	var view := TextEdit.new()
	view.text = diag.make_report(with_notes)
	view.editable = false
	view.size_flags_vertical = SIZE_EXPAND_FILL
	view.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	view.add_theme_font_size_override("font_size", 14)
	_extra.add_child(view)
	var row := Look.row(8)
	var told := Look.label("", &"Small", true)
	told.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(Look.button("파일로 저장", &"Primary", func() -> void:
		var path: String = diag.save_report(view.text)
		told.text = "%s에 저장했어요." % path.get_file() if path else "저장하지 못했어요. 글을 골라 복사해 주세요."
		if path:
			Platform.here().reveal(path)))
	row.add_child(Look.button("내가 적은 메모 %s" % ("빼기" if with_notes else "넣기"), &"Quiet", _show_report.bind(not with_notes)))
	row.add_child(told)
	_extra.add_child(row)


func _run_checkup() -> void:
	var check := Checkup.new()
	check.user_folder(diag.folder())
	check.machine(diag.machine.last)
	check.saves(str(diag.config.save_folder))
	for id: String in diag.hosts:
		var watch: Object = diag.hosts[id].watch
		var result := { &"ok": &"ok", &"gave_up": &"fail" }.get(watch.state, &"warn") as StringName
		check.add("service." + id, result, Wording.part(id), Wording.SERVICE_STATE[watch.state])
	check.modules((diag.get_script() as Script).resource_path.get_base_dir().get_base_dir())
	_open_extra("점검했어요. 고칠 것이 없어요." if check.failed() == 0 else "점검했어요. 고칠 것이 %d가지 있어요." % check.failed())
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var rows := Look.column(10)
	rows.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(rows)
	_extra.add_child(scroll)
	check.rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var order := { &"fail": 0, &"warn": 1, &"ok": 2 }
		return order[a.result] < order[b.result])
	for r in check.rows:
		var row := Look.row(12)
		row.add_child(Mark.make({ &"ok": &"ok", &"warn": &"off", &"fail": &"stop" }[r.result]))
		var title := Wording.part(r.title) if r.id.begins_with("module.") and Wording.Codes.data.parts.has(r.title) else r.title as String
		var name := Look.label(title, &"Body")
		name.custom_minimum_size.x = 200
		row.add_child(name)
		row.add_child(Look.label(r.text, &"Small", true))
		rows.add_child(row)
	# 앱이 스스로 알아챌 수 없는 문제는 여기에 적어 둔다
	var quiet: Array = diag.book.known.filter(func(k: Variant) -> bool: return k is Dictionary and k.get("match", {}).is_empty() and k.get("who") == "user")
	if not quiet.is_empty():
		rows.add_child(Look.label("앱이 스스로 알아챌 수 없는 문제", &"Heading", true))
	for k: Dictionary in quiet:
		var texts := Look.column(2)
		texts.add_child(Look.label(k.title, &"Strong", true))
		texts.add_child(Look.label("%s %s" % [k.cause, k.fix], &"Small", true))
		rows.add_child(texts)


static func _clear(node: Node) -> void:
	for child in node.get_children():
		node.remove_child(child)
		child.queue_free()

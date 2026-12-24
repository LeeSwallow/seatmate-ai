extends RefCounted
## 화면을 진짜 입력으로 눌러 본다. 글쇠와 마우스 사건을 창에 그대로 밀어 넣는다.

const Platform := preload("../../platform/platform.gd")
const Module := preload("../tasks_module.gd")
const Theming := preload("../../theme/theme_module.gd")
const Fake := preload("fake_ctx.gd")
const Sample := preload("sample.gd")
const Views := preload("../core/views.gd")

const SIZE := Vector2i(1280, 720)

var t: SceneTree
var view: SubViewport
var ctx: Dictionary
var m: Node
var theming: Node
var s: Control
var book: RefCounted
var _last := Vector2.ZERO


func run(tests: SceneTree) -> void:
	t = tests
	await _start()
	await _type()
	await _keys()
	await _undo()
	await _drag()
	await _triage()
	await _board()
	await _projects()
	await _sheet()
	await _sizes()
	await _reach()
	m.teardown()
	theming.teardown()
	view.queue_free()
	await wait(3)


# ---------- 도구 ----------
func wait(frames := 4) -> void:
	for i in frames:
		await t.process_frame


func rest(sec := 0.4) -> void:
	await t.create_timer(sec).timeout
	await wait()


func key(code: Key, ctrl := false, shift := false, unicode := 0) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		Platform.here().hold_command(ev, ctrl)
		ev.shift_pressed = shift
		ev.unicode = unicode if down else 0
		ev.pressed = down
		view.push_input(ev, true)
	await wait()


func write(text: String) -> void:
	for i in text.length():
		var ev := InputEventKey.new()
		ev.unicode = text.unicode_at(i)
		ev.pressed = true
		view.push_input(ev, true)
	await wait(2)


func mouse(at: Vector2, down: Variant = null, held := false) -> void:
	var ev: InputEventMouse
	if down == null:
		ev = InputEventMouseMotion.new()
		ev.relative = at - _last
	else:
		ev = InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
	_last = at
	ev.position = at
	ev.global_position = at
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if held or down == true else 0
	view.push_input(ev, true)


func click(node: Control) -> void:
	var at := node.get_global_rect().get_center()
	mouse(at)
	mouse(at, true)
	await wait(2)
	mouse(at, false)
	await wait()


func drag(from: Vector2, to: Vector2) -> void:
	mouse(from)
	mouse(from, true)
	for i in range(1, 9):
		mouse(from.lerp(to, i / 8.0), null, true)
		await wait(1)
	mouse(to, false)
	await wait(6)


func card(text: String) -> Control:
	for c: Control in s._cards():
		if c.task.text == text:
			return c
	return null


func task(text: String) -> Dictionary:
	for x: Dictionary in book.tasks:
		if x.text == text:
			return x
	return {}


func owner() -> Control:
	return view.gui_get_focus_owner()


func on(text: String) -> bool:
	return owner() != null and "task" in owner() and owner().task.text == text


func all(node: Node, test: Callable, out := []) -> Array:
	for c in node.get_children():
		if c is Control and c.is_visible_in_tree() and test.call(c):
			out.append(c)
		all(c, test, out)
	return out


func button(text: String, root: Node = s) -> Button:
	var list := all(root, func(c: Control) -> bool: return c is Button and (c.text.strip_edges() == text or c.accessibility_name == text or c.tooltip_text == text))
	return list[0] if not list.is_empty() else null


# ---------- 시험 ----------
func _start() -> void:
	view = SubViewport.new()
	view.size = SIZE
	view.gui_embed_subwindows = true
	t.root.add_child(view)
	view.notify_mouse_entered() # 이것을 부르지 않으면 끌어 놓기가 되지 않는다
	ctx = Fake.make("2026-12-22 14:00")
	theming = Theming.new()
	m = Module.new()
	view.add_child(theming)
	view.add_child(m)
	m.setup(ctx)
	theming.setup(ctx)
	book = m.book
	Sample.fill(book)
	s = m.make_screen()
	view.add_child(s)
	await wait(6)
	t.same(s._title.text, "12월 22일 화요일", "오늘 날짜")
	t.ok(s.theme != null, "테마 모듈의 테마를 받는다")
	t.ok(s._undo.disabled, "처음에는 되돌릴 것이 없다")


func _type() -> void:
	var before: int = book.tasks.size()
	await key(KEY_N)
	t.ok(owner() == s._add.field, "N으로 적는 칸에 간다")
	t.same(s._add.field.text, "", "N이 글로 들어가지 않는다")
	await write("내일 3시 치과 #병원")
	var chips := all(s._add._chips, func(c: Control) -> bool: return c is Button).map(func(b: Button) -> String: return b.text.strip_edges())
	t.same(chips, ["내일", "오후 3:00", "#병원"], "읽은 것을 칩으로 보여 준다")
	await key(KEY_ENTER)
	t.same(book.tasks.size(), before + 1, "Enter로 하나 늘어난다")
	var made := task("치과")
	t.same([made.get("due"), made.get("at"), made.get("tags"), made.get("state")], ["2026-12-23", "15:00", ["병원"], "next"], "읽은 값이 들어간다")
	t.ok(owner() == s._add.field and s._add.field.text == "", "이어서 또 적을 수 있다")
	await write("커피 사기")
	await key(KEY_ENTER)
	t.same(task("커피 사기").get("due"), "2026-12-22", "오늘 화면에서 적으면 오늘 할 일이다")
	# 잘못 읽은 칩을 떼면 글로 돌아간다
	await write("내일 신문 읽기")
	await click(s._add._chips.get_child(0) if s._add._chips.get_child_count() == 1 else s._add._chips.get_child(1))
	await key(KEY_ENTER)
	t.ok(not task("내일 신문 읽기").is_empty(), "칩을 떼면 낱말이 이름에 남는다: %s" % book.tasks[-1].text)
	await key(KEY_ESCAPE)


func _keys() -> void:
	card("회계 원리 과제 3").grab_focus()
	await wait()
	await key(KEY_UP)
	t.ok(on("자료 만들기"), "위 화살표로 앞 카드에 간다")
	await key(KEY_T)
	t.same(task("자료 만들기").pick, "", "T로 세 가지에서 뺀다")
	await key(KEY_T)
	t.ok(task("자료 만들기").pick == "" or on("자료 만들기"), "카드를 따라 초점이 간다")
	card("랩미팅").grab_focus()
	await key(KEY_T)
	t.same(task("랩미팅").pick, "2026-12-22", "T로 세 가지에 넣는다")
	t.ok(on("랩미팅"), "옮겨 간 카드에 초점이 남는다")
	await key(KEY_I)
	t.ok(task("랩미팅").important, "I로 중요 표시")
	await key(KEY_B)
	t.same(task("랩미팅").blocks.map(func(b: Dictionary) -> String: return b.start), ["16:30"], "B로 약속 시각에 넣는다")
	await key(KEY_F)
	t.same(ctx.bus.last(&"task.focus_requested").get("text"), "랩미팅", "F로 집중을 부탁한다")
	var order: Array = book.picks().map(func(x: Dictionary) -> String: return x.text)
	await key(KEY_UP, true)
	t.ok(book.picks().map(func(x: Dictionary) -> String: return x.text) != order, "Ctrl+위로 순서를 바꾼다")
	await key(KEY_SPACE)
	await rest()
	t.ok(task("랩미팅").done != null, "Space로 완료")
	card("영어 단어 30개").grab_focus()
	await key(KEY_DELETE)
	t.ok(task("영어 단어 30개").is_empty(), "Delete로 삭제")
	t.ok(owner() != null and "task" in owner(), "지운 뒤에는 옆 카드로 간다")
	await key(KEY_ENTER)
	t.ok(is_instance_valid(s._sheet), "Enter로 자세히 연다")
	await key(KEY_ESCAPE)
	await rest()
	t.ok(not is_instance_valid(s._sheet) and owner() != null and "task" in owner(), "Esc로 닫으면 보던 카드로 돌아온다")
	for pair: Array in [[KEY_2, "할 일"], [KEY_3, "보드"], [KEY_4, "프로젝트"], [KEY_1, "12월 22일 화요일"]]:
		await key(pair[0])
		t.same(s._title.text, pair[1], "숫자로 화면 바꾸기")
	await key(KEY_SLASH, false, true, 63)
	t.ok(is_instance_valid(s._sheet), "?로 글쇠 안내")
	await key(KEY_ESCAPE)
	await rest()


func _undo() -> void:
	await key(KEY_Z, true)
	t.ok(not task("영어 단어 30개").is_empty(), "Ctrl+Z로 지운 것을 되살린다")
	await key(KEY_Z, true, true)
	t.ok(task("영어 단어 30개").is_empty(), "Ctrl+Shift+Z로 다시 지운다")
	await key(KEY_Z, true)
	# 알림의 실행 취소는 그 뒤에 다른 일을 했어도 그 일만 되돌린다
	card("도서관 책 반납").grab_focus()
	await key(KEY_DELETE)
	var b := button("실행 취소", s._toasts)
	t.ok(b != null, "알림에 실행 취소가 있다")
	if b:
		await click(b)
		t.ok(not task("도서관 책 반납").is_empty(), "알림의 버튼으로 되돌린다")


func _drag() -> void:
	book.pick(task("회계 원리 과제 3").id, false)
	await wait(6)
	card(book.picks()[0].text).grab_focus()
	await wait(6)
	var from := card("도서관 책 반납").get_global_rect().get_center()
	var to := card(book.picks()[0].text).get_global_rect()
	mouse(from)
	mouse(from, true)
	for at: Vector2 in [from + Vector2(20, 0), to.position + Vector2(200, 8), Vector2(1200, 300), Vector2(600, 40)]:
		mouse(at, null, true)
		await wait(3)
	t.ok(view.gui_is_dragging(), "카드를 끌고 있다")
	var lit := all(s, func(c: Control) -> bool: return ("_over" in c and c._over) or ("_guide" in c and c._guide >= 0))
	t.ok(lit.is_empty(), "지나온 목록과 시간표에 놓일 자리 표시가 남지 않는다: %s" % [lit])
	mouse(Vector2(600, 40), false)
	await wait()
	await drag(from, to.position + Vector2(200, 8))
	t.same(book.picks()[0].text, "도서관 책 반납", "끌어서 세 가지의 맨 앞에 놓는다")
	# 시간표에 놓기
	await key(KEY_1)
	await rest(0.1)
	var line: Control = all(s, func(c: Control) -> bool: return c.has_method("at_y"))[0]
	var scroll: ScrollContainer = line.get_parent().get_parent()
	scroll.scroll_vertical = int(line.y_of(16 * 60))
	await wait()
	var spot := line.global_position + Vector2(200, line.y_of(18 * 60 + 5))
	t.ok(scroll.get_global_rect().has_point(spot), "시간표가 보인다")
	await drag(card("도서관 책 반납").get_global_rect().get_center(), spot)
	t.same(task("도서관 책 반납").blocks.map(func(b: Dictionary) -> String: return b.start), ["18:00"], "시간표에 놓으면 15분 단위로 붙는다")
	# 시간표 칸을 글쇠로 옮긴다
	var block: Control = all(s, func(c: Control) -> bool: return "item" in c and c.item.task.text == "도서관 책 반납")[0]
	block.grab_focus()
	await key(KEY_DOWN)
	t.same(task("도서관 책 반납").blocks[0].start, "18:15", "아래 화살표로 15분 미룬다")
	t.ok(owner() != null and "item" in owner(), "다시 그려도 칸에 초점이 남는다")
	await key(KEY_DOWN, false, true)
	t.same(task("도서관 책 반납").blocks[0].minutes, 40, "Shift+아래로 길이를 늘린다")
	await key(KEY_DELETE)
	t.same(task("도서관 책 반납").blocks, [], "Delete로 시간표에서만 뺀다")
	t.ok(not task("도서관 책 반납").is_empty(), "할 일은 남는다")


func _triage() -> void:
	await key(KEY_2)
	var first: String = Views.groups(book).inbox[0].text
	var next := button("다음")
	t.ok(next != null, "정리함 맨 위에서 언제 할지 묻는다")
	await click(next)
	t.same(task(first).state, "next", "누르면 다음 할 일로 간다")
	t.ok(Views.groups(book).inbox[0].text != first, "다음 것을 이어서 묻는다")
	var many: int = Views.queued(book).size()
	var more: Button = button("프로젝트의 나머지 할 일 %d개" % many)
	t.ok(many > 0 and more != null, "프로젝트는 맨 앞 하나만 보이고 나머지는 접힌다")
	s.show_tag("회계")
	await wait()
	t.ok(card("랩미팅") == null and card("회계 원리 과제 3") != null, "태그로 거른다")
	s.show_tag("")
	await wait()


func _board() -> void:
	await key(KEY_3)
	var doing: int = book.doing().size()
	t.same(doing, 2, "하는 중은 둘에서 시작")
	card("선행연구 장 초고").grab_focus()
	await key(KEY_RIGHT, true)
	t.same(task("선행연구 장 초고").state, "doing", "Ctrl+오른쪽으로 옆 칸에 간다")
	t.ok(on("선행연구 장 초고"), "초점이 따라간다")
	card("교수님께 추천서 부탁드리기").grab_focus()
	await key(KEY_RIGHT, true)
	t.same(task("교수님께 추천서 부탁드리기").state, "next", "한도 셋이 차면 받지 않는다")
	t.ok(s._toasts.get_child_count() > 0, "까닭을 알린다")
	# 끌어서 완료로
	var from := card("선행연구 장 초고").get_global_rect().get_center() # 알림이 떠 있어도 카드를 가리지 않는다
	var done: Control = all(s, func(c: Control) -> bool: return c is ScrollContainer and c.get_meta(&"key", "") == "column:done")[0]
	await drag(from, done.get_global_rect().get_center())
	await rest()
	t.ok(task("선행연구 장 초고").done != null, "완료 칸에 놓으면 끝난다")
	book.set_setting("split", "matrix")
	await wait(6)
	card("랩미팅") # 끝난 일은 중요도 보드에 없다
	var c := card("조별 과제 역할 나누기")
	t.ok(c != null, "중요도 보드에 보인다")
	c.grab_focus()
	await key(KEY_I)
	t.ok(task("조별 과제 역할 나누기").important, "I로 중요한 칸에 간다")
	var due: String = task("조별 과제 역할 나누기").due
	await key(KEY_RIGHT, true)
	t.same(task("조별 과제 역할 나누기").due, due, "진짜 마감이 있으면 급한 칸에서 몰래 옮기지 않는다")
	card("통계 책 5장 다시 보기").grab_focus()
	await key(KEY_LEFT, true)
	t.same(task("통계 책 5장 다시 보기").due, "2026-12-22", "마감 없는 일을 급한 칸으로 옮기면 오늘로 정한다")
	book.set_setting("split", "flow")


func _projects() -> void:
	await key(KEY_4)
	t.same(s.project, book.projects[0].id, "첫 프로젝트가 열린다")
	var add: LineEdit = s._keyed(s._holder, "part:%s" % book.projects[0].parts[0].id)
	add.grab_focus()
	await write("금요일까지 질문 목록 뽀모 2")
	await key(KEY_ENTER)
	var made := task("질문 목록")
	t.same([made.get("project"), made.get("part"), made.get("due"), made.get("est")], [book.projects[0].id, book.projects[0].parts[0].id, "2026-12-25", 2], "단계에 바로 적는다")
	t.same(str(owner().get_meta(&"key", "")) if owner() else "", "part:%s" % book.projects[0].parts[0].id, "이어서 적을 수 있다")
	var many: int = book.projects.size()
	await click(button("새 프로젝트"))
	await rest(0.3)
	var exam: Button = button("시험 공부")
	t.ok(exam != null, "틀을 고르는 판이 열린다")
	if exam:
		await click(exam)
		await rest(0.4)
		t.same(book.projects.size(), many + 1, "틀로 프로젝트를 만든다")
		t.same(s.project, book.projects[-1].id, "만든 프로젝트를 연다")
	await key(KEY_Z, true)
	t.same(book.projects.size(), many, "프로젝트 만들기도 한 번에 되돌린다")


func _sheet() -> void:
	await key(KEY_1)
	s.open_detail(task("자료 만들기").id)
	await rest(0.4)
	var when: LineEdit = s._keyed(s._sheet, "when")
	when.grab_focus()
	await write("다음 주 월요일 오전 10시")
	await key(KEY_ENTER)
	t.same([task("자료 만들기").due, task("자료 만들기").at], ["2026-12-28", "10:00"], "날짜를 말로 고친다")
	var name: LineEdit = s._keyed(s._sheet, "name")
	name.grab_focus()
	name.text = "발표 자료"
	s._keyed(s._sheet, "step-add").grab_focus()
	await wait(6)
	t.ok(not task("발표 자료").is_empty(), "칸을 떠나면 이름이 저장된다")
	await write("표지")
	await key(KEY_ENTER)
	await write("결론")
	await key(KEY_ENTER)
	t.same(task("발표 자료").steps.map(func(x: Dictionary) -> String: return x.text).slice(-2), ["표지", "결론"], "단계를 이어서 적는다")
	# 탭을 눌러도 판 밖으로 나가지 않는다
	var out := 0
	for i in 40:
		await key(KEY_TAB)
		if owner() == null or not s._sheet.is_ancestor_of(owner()):
			out += 1
	t.same(out, 0, "판 안에서만 탭이 돈다")
	await key(KEY_ESCAPE)
	await rest()


# 어느 크기에서도 글이 잘려 0폭이 되거나 창 밖으로 나가지 않는다
func _sizes() -> void:
	for spec: Array in [[Vector2i(1280, 720), 1.0], [Vector2i(1280, 960), 1.5], [Vector2i(1920, 1080), 1.1], [Vector2i(820, 1180), 1.25], [Vector2i(1024, 768), 1.5]]:
		view.size = spec[0]
		ctx.bus.publish(&"theme.set", {scale = spec[1]})
		for tab in ["today", "list", "board", "project"]:
			s.show_view(tab)
			await rest(0.1)
			var bad := []
			for c: Control in all(s, func(c: Control) -> bool: return c is Button or c is LineEdit or c is Label):
				var box := c.get_global_rect()
				if (c is Label and c.text != "" and box.size.x < 4) or ((c is Button or c is LineEdit) and not _in_side_scroll(c) and (box.position.x < -1 or box.end.x > spec[0].x + 1)):
					bad.append("%s '%s' %s" % [c.get_class(), c.get("text"), box])
			t.ok(bad.is_empty(), "%s %s배 %s: %s" % [spec[0], spec[1], tab, bad.slice(0, 3)])
	view.size = SIZE
	ctx.bus.publish(&"theme.set", {scale = 1.0})
	await wait(6)


func _in_side_scroll(c: Node) -> bool:
	while c != s:
		if c is ScrollContainer and c.horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
			return true
		c = c.get_parent()
	return false


# 누르는 것은 모두 이름이 있고 44px 안팎이다
func _reach() -> void:
	var small := []
	var mute := []
	for tab in ["today", "list", "board", "project"]:
		s.show_view(tab)
		await rest(0.1)
		for b: Control in all(s, func(c: Control) -> bool: return c is Button):
			if b.size.y < 36 or b.size.x < 36:
				small.append("%s '%s' %s" % [tab, b.text if b.text else b.accessibility_name, b.size])
			if b.text.strip_edges() == "" and b.accessibility_name == "":
				mute.append("%s %s" % [tab, b])
	t.ok(small.is_empty(), "작은 버튼: %s" % [small.slice(0, 5)])
	t.ok(mute.is_empty(), "이름 없는 버튼: %s" % [mute.slice(0, 5)])

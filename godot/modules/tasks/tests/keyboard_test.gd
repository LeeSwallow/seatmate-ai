extends RefCounted
## 글쇠만으로 처음부터 써 본다. 마우스는 끌어 놓기를 볼 때만 쓴다.
## 빈 화면의 안내, 빠른 추가에서 Esc로 나오기, 알림이 버튼을 가리지 않는지, 시간표가 새 칸을 따라가는지를 본다.

const Platform := preload("../../platform/platform.gd")
const Module := preload("../tasks_module.gd")
const Theming := preload("../../theme/theme_module.gd")
const Fake := preload("fake_ctx.gd")
const Sample := preload("sample.gd")
const Book := preload("../core/book.gd")

const SIZE := Vector2i(1280, 720)
const NOW := "2026-12-22 14:20"
const HINT := "N을 눌러 할 일을 더하세요"

var t: SceneTree
var view: SubViewport
var ctx: Dictionary
var m: Node
var theming: Node
var s: Control
var book: Book
var _last := Vector2.ZERO


func run(tests: SceneTree) -> void:
	t = tests
	await _empty()
	await _leave()
	await _follow()
	await _follow_from_elsewhere()
	await _keep_scroll()
	await _toasts()
	await _one_toast()


# ---------- 도구 ----------
func wait(frames := 4) -> void:
	for i in frames:
		await t.process_frame


func rest(sec := 0.4) -> void:
	await t.create_timer(sec).timeout
	await wait()


func key(code: Key, ctrl := false, shift := false) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		Platform.here().hold_command(ev, ctrl)
		ev.shift_pressed = shift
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


func add(text: String) -> void:
	await write(text)
	await key(KEY_ENTER)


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


func drag(from: Vector2, to: Vector2) -> void:
	mouse(from)
	mouse(from, true)
	for i in range(1, 9):
		mouse(from.lerp(to, i / 8.0), null, true)
		await wait(1)
	mouse(to, false)
	await wait(6)


func open(full := false) -> void:
	view = SubViewport.new()
	view.size = SIZE
	view.gui_embed_subwindows = true
	t.root.add_child(view)
	view.notify_mouse_entered() # 이것을 부르지 않으면 끌어 놓기가 되지 않는다
	ctx = Fake.make(NOW)
	theming = Theming.new()
	m = Module.new()
	view.add_child(theming)
	view.add_child(m)
	m.setup(ctx)
	theming.setup(ctx)
	book = m.book
	if full:
		Sample.fill(book)
	s = m.make_screen()
	view.add_child(s)
	await wait(6)


func shut() -> void:
	m.teardown()
	theming.teardown()
	view.queue_free()
	await wait(3)


func owner() -> Control:
	return view.gui_get_focus_owner()


func on(text: String) -> bool:
	return owner() != null and "task" in owner() and owner().task.text == text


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


func all(node: Node, test: Callable, out := []) -> Array:
	for c in node.get_children():
		if c is Control and c.is_visible_in_tree() and test.call(c):
			out.append(c)
		all(c, test, out)
	return out


func words(root: Node) -> Array:
	return all(root, func(c: Control) -> bool: return (c is Label or c is Button) and c.text != "").map(func(c: Control) -> String: return c.text)


func panel(name: String) -> ScrollContainer:
	return all(s, func(c: Control) -> bool: return c is ScrollContainer and c.get_meta(&"key", "") == name)[0]


func table() -> ScrollContainer:
	return panel("timeline")


func block(text: String) -> Control:
	var list := all(s, func(c: Control) -> bool: return "item" in c and c.item.task.text == text)
	return list[-1] if not list.is_empty() else null


## 스크롤에 잘린 것을 뺀, 실제로 보이는 자리
func seen(c: Control) -> Rect2:
	var box := c.get_global_rect()
	var up := c.get_parent()
	while up and up != view:
		if up is ScrollContainer:
			box = box.intersection(up.get_global_rect())
		up = up.get_parent()
	return box


func shown_whole(c: Control) -> bool:
	return c != null and seen(c).size.is_equal_approx(c.get_global_rect().size)


## 알림이 가린, 누를 수 있는 것들
func covered() -> Array:
	if s._toasts.get_child_count() == 0:
		return ["알림이 없다"]
	var box: Rect2 = s._toasts.get_child(0).get_global_rect()
	var out := []
	for c: Control in all(s, func(c: Control) -> bool: return c.focus_mode != Control.FOCUS_NONE or c is BaseButton):
		if not s._toasts.is_ancestor_of(c) and seen(c).has_area() and seen(c).intersects(box):
			out.append("%s '%s' %s 알림 %s" % [c.get_class(), c.accessibility_name, seen(c), box])
	return out


# ---------- 시험 ----------
# 처음 켜면 안내 하나만 보이고, 빈 상자나 다른 안내가 없다
func _empty() -> void:
	await open()
	var left: Control = s._keyed(s._holder, "first")
	t.ok(left != null and left.text == HINT, "처음에는 안내가 하나 보인다")
	var boxes := all(s._holder, func(c: Control) -> bool: return c is PanelContainer and c.theme_type_variation == &"Drop")
	t.same(boxes.size(), 0, "빈 상자가 없다")
	t.same(words(panel("today")), ["오늘의 세 가지", HINT], "안내는 하나뿐이다")
	left.grab_focus()
	await key(KEY_ENTER)
	t.ok(owner() == s._add.field, "안내를 눌러도 적는 칸에 간다")
	await key(KEY_ESCAPE)
	await key(KEY_N)
	t.ok(owner() == s._add.field, "안내대로 N을 누르면 적는 칸에 간다")
	await key(KEY_ESCAPE)
	t.ok(owner() == null, "카드가 하나도 없으면 Esc로 초점만 놓는다")
	t.ok(not s._add._pop.visible, "적는 칸의 도움말도 닫힌다")
	await key(KEY_2)
	t.same(s.view, "list", "나온 뒤에는 숫자가 글로 들어가지 않고 화면을 바꾼다")
	await key(KEY_1)
	await key(KEY_N)
	await add("보고서 초안 쓰기 뽀모 2")
	t.ok(s._keyed(s._holder, "first") == null, "하나 적으면 안내가 사라진다")
	boxes = all(s._holder, func(c: Control) -> bool: return c is PanelContainer and c.theme_type_variation == &"Drop")
	t.same(boxes.map(func(c: Control) -> Array: return words(c)), [["아래에서 끌어 놓거나 T를 누릅니다.", "빈자리 3개"]], "남은 자리는 글이 있는 한 칸으로 보인다")
	await key(KEY_ESCAPE)
	await key(KEY_T)
	t.same(book.picks().size(), 1, "T로 오늘의 세 가지에 넣는다")
	boxes = all(s._holder, func(c: Control) -> bool: return c is PanelContainer and c.theme_type_variation == &"Drop")
	t.same(boxes.map(func(c: Control) -> String: return words(c)[1]), ["빈자리 2개"], "고를 때마다 남은 자리가 준다")
	book.add("도서관 가기", {state = "next"})
	await wait(6)
	await drag(card("도서관 가기").get_global_rect().get_center(), all(s._holder, func(c: Control) -> bool: return c is PanelContainer and c.theme_type_variation == &"Drop")[0].get_global_rect().get_center())
	t.same(book.picks().map(func(x: Dictionary) -> String: return x.text), ["보고서 초안 쓰기", "도서관 가기"], "그 칸에 끌어 놓아도 들어간다")
	await shut()


# 빈 칸에서 Esc를 누르면 카드로 간다
func _leave() -> void:
	await open(true)
	await key(KEY_N)
	await key(KEY_ESCAPE)
	t.ok(owner() == s._cards()[0], "본 카드가 없으면 첫 카드로 간다")
	await key(KEY_DOWN)
	await key(KEY_DOWN)
	var was: String = owner().task.id
	await key(KEY_N)
	await write("내일")
	await key(KEY_ESCAPE)
	t.ok(owner() == s._add.field and s._add.field.text == "", "적던 글이 있으면 먼저 지운다")
	await key(KEY_ESCAPE)
	t.same(owner().task.id if owner() and "task" in owner() else "", was, "한 번 더 누르면 보던 카드로 돌아간다")
	t.ok(not s._add._pop.visible, "도움말이 닫힌다")
	await key(KEY_N)
	await add("우체국 가기")
	await add("프린터 잉크 사기")
	await key(KEY_ESCAPE)
	t.ok(on("프린터 잉크 사기"), "적고 나오면 방금 적은 카드로 간다")
	await key(KEY_B)
	t.same(task("프린터 잉크 사기").blocks.size(), 1, "그 자리에서 B로 시간표에 넣는다")
	await key(KEY_N)
	await add("다음 달 3일 여권 찾기")
	await key(KEY_ESCAPE)
	t.ok(card("여권 찾기") == null and on("프린터 잉크 사기"), "이 화면에 없는 날에 적었으면 보던 카드로 간다")
	for spec: Array in [[KEY_2, "list"], [KEY_3, "board"]]:
		await key(spec[0])
		await key(KEY_N)
		await key(KEY_ESCAPE)
		t.ok(owner() != null and "task" in owner(), "%s 화면에서도 카드로 나온다" % spec[1])
	await shut()


# B를 누르거나 끌어 놓으면 시간표가 새 칸까지 따라간다
func _follow() -> void:
	await open(true)
	book.add("늦은 공부", {due = "2026-12-22", est = 6, state = "next"})
	await wait(6)
	table().scroll_vertical = 0
	await wait()
	card("늦은 공부").grab_focus()
	await key(KEY_B)
	await rest()
	t.same(task("늦은 공부").blocks.map(func(b: Dictionary) -> String: return b.start), ["21:10"], "저녁에야 자리가 난다")
	t.ok(shown_whole(block("늦은 공부")), "B를 누르면 시간표가 새 칸을 보여 준다: %s" % table().scroll_vertical)
	t.ok(on("늦은 공부"), "초점은 카드에 남는다")
	# 이미 다 보이면 움직이지 않는다
	var at := table().scroll_vertical
	book.settings.close = 24
	await key(KEY_DOWN)
	await key(KEY_UP)
	t.same(table().scroll_vertical, at, "카드를 옮겨 다녀도 시간표는 그대로다")
	# 글쇠로 칸을 옮기면 화면 밖으로 나가지 않는다
	block("늦은 공부").grab_focus()
	await rest(0.1)
	for i in 30:
		await key(KEY_UP)
	await rest()
	t.same(task("늦은 공부").blocks[0].start, "13:40", "위 화살표 서른 번이면 일곱 시간 반 앞이다")
	t.ok(shown_whole(block("늦은 공부")) and owner() == block("늦은 공부"), "글쇠로 옮긴 칸을 따라간다")
	# 아래쪽 끝에 걸치게 끌어 놓기
	table().scroll_vertical = 0
	await wait()
	var spot := Vector2(table().get_global_rect().get_center().x, table().get_global_rect().end.y - 12)
	var from := card("통계 책 5장 다시 보기")
	panel("today").ensure_control_visible(from)
	await wait()
	await drag(from.get_global_rect().get_center(), spot)
	await rest()
	t.same(task("통계 책 5장 다시 보기").blocks.size(), 1, "시간표에 놓였다")
	t.ok(shown_whole(block("통계 책 5장 다시 보기")), "끝에 걸쳐 놓아도 칸이 다 보인다")
	await shut()


# 다른 화면에서 B를 눌렀으면 오늘 화면을 열 때 따라간다
func _follow_from_elsewhere() -> void:
	await open(true)
	book.add("늦은 공부", {due = "2026-12-22", est = 6, state = "next"})
	await key(KEY_2)
	card("늦은 공부").grab_focus()
	await key(KEY_B)
	await key(KEY_1)
	await rest()
	t.ok(shown_whole(block("늦은 공부")), "할 일 화면에서 넣은 칸도 오늘 화면을 열면 보인다")
	await shut()


# 화면을 옮겨 다녀도 시간표가 하루의 맨 앞(오전 8시)으로 돌아가지 않는다
func _keep_scroll() -> void:
	await open(true)
	var now := table().scroll_vertical
	t.ok(now > 0, "처음에는 지금 시각이 보인다")
	for code: Key in [KEY_2, KEY_3, KEY_4, KEY_1]:
		await key(code)
	t.same(table().scroll_vertical, now, "화면을 돌아 다시 와도 지금 시각이 보인다")
	table().scroll_vertical = 500
	await wait()
	s.refresh()
	s.refresh() # 자리를 잡기 전에 또 그린다
	await wait()
	t.same(table().scroll_vertical, 500, "잇달아 다시 그려도 보던 자리를 지킨다")
	# 다시 그린 첫 장부터 보던 자리여야 한다. 맨 위가 한 장이라도 보이면 깜박인다.
	# 프레임이 시작할 때의 자리가 바로 앞에 그린 장의 자리다
	panel("today").scroll_vertical = 120
	await wait()
	var was: Control = s._holder.get_child(0)
	book.edit(book.tasks[-1].id, {important = true})
	var drawn := []
	for i in 3:
		await t.process_frame
		drawn.append([-table().get_child(0).position.y, -panel("today").get_child(0).position.y])
	t.ok(not is_instance_valid(was), "그사이 화면을 다시 그렸다")
	t.same(drawn, [[500.0, 120.0], [500.0, 120.0], [500.0, 120.0]], "다시 그리는 동안에도 맨 위가 보이지 않는다")
	await shut()


# 어느 크기, 글자, 화면에서도 알림이 버튼, 카드, 적는 칸, 시간표의 칸을 가리지 않는다
func _toasts() -> void:
	await open(true)
	var long := "동아리 송년회 장소 후보 세 곳 찾아서 단체방에 올리고 투표 결과를 표로 정리해서 회장에게 다시 보내기"
	var texts := [
		["완료됨: 빨래", "실행 취소"],
		["마감이 12월 28일 (월)이라 급한 일이 아닙니다. 마감을 바꾸면 옮겨집니다.", "마감 바꾸기"],
		["하는 중은 3개까지입니다. 하나를 끝내거나 옮긴 뒤에 넣을 수 있습니다", ""],
		["완료됨: " + long, "실행 취소"],
	]
	for spec: Array in [[Vector2i(1280, 720), 1.0], [Vector2i(1280, 720), 1.5], [Vector2i(1280, 960), 1.5], [Vector2i(1920, 1080), 1.1], [Vector2i(820, 1180), 1.25], [Vector2i(1024, 768), 1.5]]:
		view.size = spec[0]
		ctx.bus.publish(&"theme.set", {scale = spec[1]})
		for tab in ["today", "list", "board", "project"]:
			s.show_view(tab)
			await rest(0.1)
			for text: Array in texts:
				s.say(text[0], text[1], func() -> void: pass)
				await wait(3)
				var name := "%s %s배 %s '%s'" % [spec[0], spec[1], tab, text[0].left(12)]
				var hit := covered()
				t.ok(hit.is_empty(), "%s: 알림이 가린 것 %s" % [name, hit.slice(0, 2)])
				var box: Rect2 = s._toasts.get_child(0).get_global_rect()
				t.ok(Rect2(Vector2.ZERO, spec[0]).encloses(box), "%s: 알림이 창 안에 있다 %s" % [name, box])
				var l: Label = s._toasts.get_child(0).get_child(0).get_child(0)
				t.ok(text[0].contains(long) or l.max_lines_visible < 0, "%s: 안내 글은 잘리지 않는다" % name)
				for title: Label in [s._title, s._clock_line]:
					t.ok(title.text == "" or title.self_modulate.a == 0.0 or not title.get_global_rect().intersects(box), "%s: 제목과 글이 겹치지 않는다" % name)
		s.show_view("today")
		await rest(0.1)
		s.open_detail(book.tasks[-1].id)
		await rest()
		s.say(texts[1][0], texts[1][1], func() -> void: pass)
		await wait(3)
		var over: Rect2 = s._toasts.get_child(0).get_global_rect()
		t.ok(not over.intersects(s._sheet._panel.get_global_rect()), "%s %s배: 상세 판을 가리지 않는다 %s" % [spec[0], spec[1], over])
		s.close_sheet()
		await rest(0.3)
	# 떠 있는 동안 화면을 바꿔 제목이 짧아지면 바로 보이고, 다시 길어지면 비켜 준다
	view.size = Vector2i(1280, 720)
	ctx.bus.publish(&"theme.set", {scale = 1.5})
	await rest(0.1)
	s._toasts.say("오후 3:15에 넣음: 통계 책 5장 다시 보기", "실행 취소", func() -> void: pass, 60.0)
	await wait()
	t.same(s._title.self_modulate.a, 0.0, "긴 날짜 제목은 알림에 자리를 내준다")
	s.show_view("board")
	await rest(0.1)
	t.same(s._title.self_modulate.a, 1.0, "짧은 제목은 알림과 함께 보인다")
	# 사라지면 제목이 돌아온다
	s.show_view("today")
	await rest(0.1)
	s._toasts.say("금방 사라질 말", "", Callable(), 0.1)
	await rest(0.3)
	t.same([s._toasts.get_child_count(), s._title.self_modulate.a], [0, 1.0], "알림이 가면 제목이 다시 보인다")
	await shut()


# 알림은 쌓이지 않고, 하나에 할 말을 다 적는다
func _one_toast() -> void:
	await open(true)
	for name: String in ["랩미팅", "도서관 책 반납", "영어 단어 30개"]:
		card(name).grab_focus()
		await key(KEY_SPACE)
		await rest()
		t.same(s._toasts.get_child_count(), 1, "알림은 늘 하나다")
	t.same(words(s._toasts)[0], "완료됨: 영어 단어 30개, 다음은 내일", "되풀이하는 일은 다음 날짜까지 한 알림에 적는다")
	t.same(words(s._toasts)[1], "실행 취소", "그 알림에서 되돌릴 수 있다")
	await key(KEY_Z, true)
	t.ok(task("영어 단어 30개").done == null, "Ctrl+Z로 되돌린다")
	t.same(s._toasts.get_child_count(), 1, "되돌린 알림이 앞의 것을 갈아 끼운다")
	await shut()

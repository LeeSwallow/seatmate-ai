extends RefCounted
## 상세에서 고친 글이 Enter 없이 닫혀도 남는지 본다.
## 모듈을 내릴 때, 화면만 닫을 때, 움직임을 끄고 Esc로 판을 닫을 때, 다른 일로 판을 다시 그릴 때.
## 다시 그린 뒤에도 적던 글자 자리와 보던 자리에서 이어 적고, 고친 뒤 처음 누른 버튼이 바로 듣는지도 본다.

const Platform := preload("../../platform/platform.gd")
const Module := preload("../tasks_module.gd")
const Theming := preload("../../theme/theme_module.gd")
const Fake := preload("fake_ctx.gd")

const SIZE := Vector2i(1280, 720)
const NOW := "2026-12-22 14:00"

var t: SceneTree
var view: SubViewport
var ctx: Dictionary
var m: Node
var theming: Node
var s: Control
var _seen := 0 # 여기까지 본 오류 수
var _last := Vector2.ZERO # 마지막 마우스 자리


func run(tests: SceneTree) -> void:
	t = tests
	await _module_teardown()
	await _screen_closed()
	await _esc_without_motion()
	await _redrawn()
	await _redrawn_note()
	await _redrawn_picked()
	await _redrawn_in_place()
	await _composing()
	await _click_after_typing()
	await _press_moves_away()
	await _nothing_typed()


# ---------- 도구 ----------
func wait(frames := 4) -> void:
	for i in frames:
		await t.process_frame


func rest(sec := 0.4) -> void:
	await t.create_timer(sec).timeout
	await wait()


func key(code: Key, ctrl := false) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		Platform.here().hold_command(ev, ctrl)
		ev.pressed = down
		view.push_input(ev, true)
	await wait()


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


## 사람처럼 누르고 몇 프레임 뒤에 뗀다. 그사이 미뤄 둔 일이 모두 돈다
func click(node: Control, held := 4) -> void:
	var at := node.get_global_rect().get_center()
	mouse(at)
	mouse(at, true)
	await wait(held)
	mouse(at, false)
	await wait()


func button(text: String) -> Button:
	for b: Button in s._sheet.find_children("*", "Button", true, false):
		if b.text == text:
			return b
	return null


## 상세의 이름 칸을 눌러 끝에 덧붙인다
func add_to_name(text: String) -> LineEdit:
	var name: LineEdit = field("name")
	await click(name, 1)
	await key(KEY_END)
	await write(text)
	return name


func write(text: String) -> void:
	for i in text.length():
		var ev := InputEventKey.new()
		ev.unicode = text.unicode_at(i)
		ev.pressed = true
		view.push_input(ev, true)
	await wait(2)


## store를 주면 그 저장소에서 다시 연다
func open(store: RefCounted = null) -> void:
	view = SubViewport.new()
	view.size = SIZE
	view.gui_embed_subwindows = true
	t.root.add_child(view)
	ctx = Fake.make(NOW)
	if store:
		ctx.store = store
	theming = Theming.new()
	m = Module.new()
	view.add_child(theming)
	view.add_child(m)
	m.setup(ctx)
	theming.setup(ctx)
	s = m.make_screen()
	view.add_child(s)
	await wait(6)


func close() -> void:
	m.teardown()
	theming.teardown()
	view.queue_free()
	await wait(4)


func detail(id: String) -> void:
	s.open_detail(id)
	await rest()


func field(key: String) -> Control:
	return s._keyed(s._sheet, key)


## 마지막으로 본 뒤에 난 오류. 'Lambda capture … was freed'나 Nil 접근이 여기에 잡힌다
func new_errors() -> Array:
	var all: Array = t._catch.errors
	var got := all.slice(_seen)
	_seen = all.size()
	return got


func saved(id: String, store: RefCounted) -> Dictionary:
	for x: Dictionary in store.read("tasks").get("tasks", []):
		if x.id == id:
			return x
	return {}


# ---------- 모듈을 내린다: 심사에서 고친 이름이 사라진 순서 그대로 ----------
func _module_teardown() -> void:
	await open()
	var id: String = m.book.add("보고서 초안 쓰기", {state = "next", due = "2026-12-22"}).id
	await wait()
	new_errors()
	await detail(id)
	var name: LineEdit = field("name")
	name.grab_focus()
	await key(KEY_END)
	await write(" 수정함")
	t.same(name.text, "보고서 초안 쓰기 수정함", "상세의 이름 칸에 적었다")
	t.same(m.book.find(id).text, "보고서 초안 쓰기", "칸을 떠나기 전에는 장부를 바꾸지 않는다")
	var store: RefCounted = ctx.store
	await close()
	var bad := new_errors()
	t.ok(bad.is_empty(), "Enter 없이 내려도 오류가 없다: %s" % [bad.slice(0, 3)])
	t.same(saved(id, store).get("text"), "보고서 초안 쓰기 수정함", "Enter 없이 내려도 고친 이름을 저장한다")
	await open(store)
	t.same(m.book.find(id).get("text"), "보고서 초안 쓰기 수정함", "같은 저장소로 다시 열면 고친 이름이 있다")
	await detail(id)
	t.same(field("name").text, "보고서 초안 쓰기 수정함", "다시 연 상세에도 고친 이름이 보인다")
	await close()
	t.ok(new_errors().is_empty(), "다시 열고 내려도 오류가 없다")


# ---------- 화면만 닫는다: 태블릿에서 할 일 앱을 닫는 것과 같다 ----------
func _screen_closed() -> void:
	await open()
	var id: String = m.book.add("세미나 논문 읽기", {state = "next"}).id
	await wait()
	var before: Dictionary = m.book.last_change()
	new_errors()
	await detail(id)
	var note: TextEdit = field("note")
	note.grab_focus()
	await write("3장까지")
	s.queue_free()
	await wait()
	t.ok(new_errors().is_empty(), "메모를 적다가 화면을 닫아도 오류가 없다")
	t.same(m.book.find(id).note, "3장까지", "화면을 닫아도 적던 메모가 남는다")
	var after: Dictionary = m.book.last_change()
	t.ok(after != before and after.ids == [id], "되돌리기에는 메모 고친 것 하나만 더해진다")
	m.save_now()
	t.same(saved(id, ctx.store).get("note"), "3장까지", "남은 메모를 저장한다")
	# 같은 장부로 화면을 다시 열면 그대로 보인다
	s = m.make_screen()
	view.add_child(s)
	await wait(6)
	await detail(id)
	t.same(field("note").text, "3장까지", "다시 연 화면의 메모")
	await close()
	t.ok(new_errors().is_empty(), "다시 열고 내려도 오류가 없다")


# ---------- 움직임을 끄면 판이 바로 없어진다 ----------
func _esc_without_motion() -> void:
	await open()
	ctx.bus.publish(&"theme.set", {motion = false})
	var id: String = m.book.add("발표 준비", {state = "next"}).id
	await wait(6)
	new_errors()
	await detail(id)
	var tags: LineEdit = field("tags")
	tags.grab_focus()
	await write("세미나, 발표")
	await key(KEY_ESCAPE)
	if is_instance_valid(s._sheet) and is_instance_valid(tags) and tags.has_focus():
		await key(KEY_ESCAPE) # 칸이 Esc를 먼저 받으면 한 번 더 누른다
	await wait()
	t.ok(not is_instance_valid(s._sheet) or s._sheet.is_queued_for_deletion(), "Esc로 판을 닫는다")
	t.ok(new_errors().is_empty(), "움직임 없이 닫아도 오류가 없다")
	t.same(m.book.find(id).tags, ["세미나", "발표"], "Esc로 닫아도 적던 태그가 남는다")
	await close()


# ---------- 하린이 같은 일을 바꿔 판을 다시 그린다 ----------
func _redrawn() -> void:
	await open()
	var id: String = m.book.add("실험 정리", {state = "next"}).id
	await wait()
	new_errors()
	await detail(id)
	var name: LineEdit = field("name")
	name.grab_focus()
	await key(KEY_END)
	await write(" 2장")
	ctx.bus.publish(&"task.request", {action = "move", id = id, due = "2026-12-24"})
	await wait(6)
	var got: Dictionary = m.book.find(id)
	t.same([got.text, got.due], ["실험 정리 2장", "2026-12-24"], "판을 다시 그려도 적던 이름과 옮긴 날짜가 함께 남는다")
	var focus := view.gui_get_focus_owner()
	t.ok(focus != null and focus == field("name") and focus.text == "실험 정리 2장", "다시 그린 판에서도 이름 칸에 초점이 있다")
	t.ok(focus != name, "이름 칸을 새로 만들었다")
	t.same(field("name").caret_column, "실험 정리 2장".length(), "다시 그린 이름 칸에서도 글자 자리는 적던 끝이다")
	await write("!")
	t.same(field("name").text, "실험 정리 2장!", "다시 그린 뒤에 친 글은 끝에 이어 붙는다")
	# 글 가운데에서 적다가 다시 그려도 그 자리에서 이어 적는다
	await key(KEY_HOME)
	await write("새 ")
	ctx.bus.publish(&"task.request", {action = "move", id = id, due = "2026-12-26"})
	await wait(6)
	t.same(field("name").caret_column, 2, "가운데에서 적던 자리도 지킨다")
	await write("글 ")
	t.same(field("name").text, "새 글 실험 정리 2장!", "가운데에서 이어 적는다")
	s.flush()
	t.same(m.book.find(id).text, "새 글 실험 정리 2장!", "이어 적은 글이 그대로 저장된다")
	t.ok(new_errors().is_empty(), "다시 그려도 오류가 없다")
	await close()


# ---------- 메모를 적는 사이에 그 일의 뽀모도로가 끝난다 ----------
func _redrawn_note() -> void:
	await open()
	var id: String = m.book.add("회계 원리 과제 3", {state = "next"}).id
	await wait()
	new_errors()
	ctx.bus.publish(&"focus.started", {task_id = id, minutes = 25})
	await detail(id)
	var note: TextEdit = field("note")
	note.grab_focus()
	await write("1번 풀이")
	await key(KEY_ENTER)
	await write("2번")
	ctx.bus.publish(&"focus.finished", {task_id = id, minutes = 25})
	await wait(6)
	var again: TextEdit = field("note")
	t.same(m.book.find(id).focus.size(), 1, "끝난 뽀모도로를 적는다")
	t.ok(again != note, "뽀모도로가 끝나 상세를 다시 그렸다")
	t.ok(again.has_focus(), "다시 그린 메모 칸에 초점이 있다")
	t.same([again.get_caret_line(), again.get_caret_column()], [1, 2], "메모의 글자 자리도 적던 둘째 줄 끝이다")
	await write(" 끝")
	t.same(again.text, "1번 풀이\n2번 끝", "다시 그린 뒤에 친 글은 적던 자리에 이어 붙는다")
	s.close_sheet()
	await rest()
	t.same(m.book.find(id).note, "1번 풀이\n2번 끝", "닫으면 이어 적은 메모가 그대로 남는다")
	t.ok(new_errors().is_empty(), "오류가 없다")
	await close()


# ---------- 글을 골라 둔 채 판을 다시 그린다 ----------
func _redrawn_picked() -> void:
	await open()
	var id: String = m.book.add("통계 책 5장", {state = "next", note = "표 3\n그림 2"}).id
	await wait()
	new_errors()
	await detail(id)
	# 메모를 고치고 이름을 끌어서 고르면, 손을 뗄 때 메모가 저장되며 판을 다시 그린다
	var note: TextEdit = field("note")
	note.grab_focus()
	await write("새 ")
	var scroll: ScrollContainer = s._sheet.find_children("*", "ScrollContainer", true, false)[0]
	scroll.scroll_vertical = 0 # 메모로 내려간 판을 이름이 보이게 올린다
	await wait()
	var name: LineEdit = field("name")
	var from := Vector2(name.get_global_rect().position.x + 14, name.get_global_rect().get_center().y)
	mouse(from)
	mouse(from, true)
	await wait(2)
	mouse(from + Vector2(60, 0), null, true)
	await wait(2)
	var picked := name.get_selected_text()
	mouse(from + Vector2(60, 0), false)
	await wait(6)
	t.same(m.book.find(id).note, "새 표 3\n그림 2", "이름을 고르고 손을 떼면 고친 메모를 저장한다")
	t.ok(field("name") != name, "저장하며 상세를 다시 그렸다")
	t.ok(picked != "" and field("name").get_selected_text() == picked, "끌어서 고른 이름 글이 그대로 골라져 있다")

	# 메모에서 두 줄에 걸쳐 골라 둔 것도 남고, 이어 적으면 고른 글을 바꾼다
	note = field("note")
	note.grab_focus()
	note.select(0, 2, 1, 2)
	ctx.bus.publish(&"task.request", {action = "move", id = id, due = "2026-12-24"})
	await wait(6)
	t.ok(field("note") != note, "날짜가 바뀌어 상세를 다시 그렸다")
	t.same(field("note").get_selected_text(), "표 3\n그림", "메모에서 골라 둔 글도 그대로다")
	await write("쪽지")
	s.flush()
	t.same(m.book.find(id).note, "새 쪽지 2", "고른 글을 친 글로 바꾼다")
	t.ok(new_errors().is_empty(), "오류가 없다")
	await close()


# ---------- 아래로 내려 메모를 적는 사이에 판을 다시 그린다 ----------
func _redrawn_in_place() -> void:
	await open()
	var id: String = m.book.add("발표 준비", {state = "next"}).id
	await rest()
	new_errors()
	await detail(id)
	var scroll: ScrollContainer = s._sheet.find_children("*", "ScrollContainer", true, false)[0]
	var note: TextEdit = field("note")
	note.grab_focus()
	await wait(4)
	await write("그림")
	var at := scroll.scroll_vertical
	t.ok(at > 0, "메모는 아래로 내려야 보인다")
	var jumps := []
	ctx.bus.publish(&"task.request", {action = "move", id = id, due = "2026-12-24"})
	for i in 8:
		await t.process_frame
		if scroll.scroll_vertical != at:
			jumps.append(scroll.scroll_vertical)
	t.ok(field("note") != note, "날짜가 바뀌어 상세를 다시 그렸다")
	t.same(jumps, [], "다시 그리는 동안 판이 위로 튀지 않는다")
	t.ok(scroll.get_global_rect().encloses(field("note").get_global_rect()), "적던 메모가 그대로 보인다")

	# 단계를 이어 적으면 칸이 아래로 밀려도 보인다
	var add: LineEdit = field("step-add")
	add.grab_focus()
	for i in 12:
		await write("단계 %d" % i)
		await key(KEY_ENTER)
		await wait(4)
	t.same(m.book.find(id).steps.size(), 12, "단계를 이어 적는다")
	t.ok(field("step-add").has_focus() and scroll.get_global_rect().encloses(field("step-add").get_global_rect()), "늘어난 단계에 밀려도 단계 추가 칸이 보인다")

	# 초점은 이름에 두고 아래를 보고 있으면, 다시 그려도 이름으로 끌려가지 않는다
	field("name").grab_focus()
	await wait(4)
	scroll.scroll_vertical = 100000
	await wait(4)
	at = scroll.scroll_vertical
	ctx.bus.publish(&"task.request", {action = "move", id = id, due = "2026-12-25"})
	await wait(8)
	t.same([m.book.find(id).due, scroll.scroll_vertical], ["2026-12-25", at], "초점을 두고 다른 곳을 보고 있으면 보던 자리에 둔다")
	t.ok(new_errors().is_empty(), "오류가 없다")
	await close()


# ---------- 마지막 글자를 아직 조합하는 사이에 판을 다시 그리거나 모듈을 내린다 ----------
# 시험에서는 한글 입력기를 켤 수 없어, 조합 중인 글자가 있는 칸을 흉내 낸다
func _compose(on: Control, letter: String) -> void:
	var fake := GDScript.new()
	fake.source_code = "extends %s\nvar letter := \"\"\n@warning_ignore(\"native_method_override\")\nfunc has_ime_text() -> bool:\n\treturn letter != \"\"\n@warning_ignore(\"native_method_override\")\nfunc apply_ime() -> void:\n\tinsert_text_at_caret(letter)\n\tletter = \"\"\n" % on.get_class()
	fake.reload()
	on.set_script(fake)
	on.letter = letter


func _composing() -> void:
	await open()
	var id: String = m.book.add("실험 정리", {state = "next"}).id
	await wait()
	new_errors()
	await detail(id)
	await add_to_name(" 3장까")
	_compose(field("name"), "지")
	ctx.bus.publish(&"task.request", {action = "move", id = id, due = "2026-12-24"})
	await wait(6)
	t.same(field("name").text, "실험 정리 3장까지", "다시 그려도 조합하던 글자까지 남는다")
	t.same(field("name").caret_column, "실험 정리 3장까지".length(), "글자 자리는 조합하던 글자 뒤다")

	var note: TextEdit = field("note")
	note.grab_focus()
	await write("표만 다")
	_compose(note, "시")
	var store: RefCounted = ctx.store
	await close()
	t.same(saved(id, store).get("note"), "표만 다시", "모듈을 내릴 때 조합하던 글자까지 저장한다")
	t.ok(new_errors().is_empty(), "오류가 없다")


# ---------- 이름을 고친 뒤 처음 누른 버튼이 바로 듣는다 ----------
func _click_after_typing() -> void:
	await open()
	var id: String = m.book.add("랩미팅", {state = "next"}).id
	await wait()
	new_errors()
	await detail(id)
	await add_to_name(" 자료")
	await click(field("flag"))
	t.ok(m.book.find(id).important, "고친 뒤 처음 누른 중요가 바로 켜진다")
	t.same(m.book.find(id).text, "랩미팅 자료", "중요를 누르면 고친 이름도 저장된다")
	t.ok(field("flag") != null and field("flag").button_pressed, "중요가 켜진 모습으로 다시 그린다")

	await add_to_name(" 준비")
	await click(button("집중 시작"))
	var asked: Dictionary = ctx.bus.last(&"task.focus_requested")
	t.same([asked.get("task_id"), asked.get("text")], [id, "랩미팅 자료 준비"], "처음 누른 집중 시작이 고친 이름으로 집중을 부탁한다")
	t.ok(not is_instance_valid(s._sheet), "집중 시작을 누르면 판을 닫는다")
	await rest()

	await detail(id)
	await add_to_name(" 끝")
	var gone := button("삭제")
	var scroll: ScrollContainer = s._sheet.find_children("*", "ScrollContainer", true, false)[0]
	scroll.ensure_control_visible(gone)
	await wait(4)
	await click(gone)
	t.ok(m.book.find(id).is_empty(), "고친 뒤 처음 누른 삭제로 지운다")
	await rest()
	await key(KEY_Z, true)
	t.same(m.book.find(id).get("text"), "랩미팅 자료 준비 끝", "되돌리면 고친 이름 그대로 돌아온다")
	t.ok(new_errors().is_empty(), "누르는 사이에 오류가 없다")
	await close()


# ---------- 누른 채 버튼 밖으로 나가거나, 누른 채 다른 창으로 간다 ----------
func _press_moves_away() -> void:
	await open()
	var id: String = m.book.add("영어 단어 30개", {state = "next"}).id
	await wait()
	new_errors()
	await detail(id)
	await add_to_name(" 복습")
	var flag: Control = field("flag")
	var at := flag.get_global_rect().get_center()
	mouse(at)
	mouse(at, true)
	await wait(4)
	t.same(m.book.find(id).text, "영어 단어 30개", "누르고 있는 동안에는 판을 다시 그리지 않는다")
	t.ok(is_instance_valid(flag) and flag.is_inside_tree(), "누르고 있는 버튼이 그대로 있다")
	var off := at + Vector2(0, -160)
	mouse(off, null, true)
	mouse(off, false)
	await wait()
	t.same(m.book.find(id).text, "영어 단어 30개 복습", "버튼 밖에서 떼도 고친 이름을 저장한다")
	t.ok(not m.book.find(id).important, "버튼 밖에서 떼면 중요는 그대로다")

	await add_to_name("!")
	flag = field("flag")
	at = flag.get_global_rect().get_center()
	mouse(at)
	mouse(at, true)
	await wait(4)
	s.notification(Node.NOTIFICATION_APPLICATION_FOCUS_OUT)
	await wait()
	t.same(m.book.find(id).text, "영어 단어 30개 복습!", "누른 채 다른 창으로 가도 고친 이름을 저장한다")
	mouse(at, false)
	await wait()
	t.ok(not s._down, "다시 돌아와 떼면 누른 것이 풀린다")
	t.ok(new_errors().is_empty(), "오류가 없다")
	await close()


# ---------- 아무것도 고치지 않았거나 Enter로 이미 저장했으면 더 바꾸지 않는다 ----------
func _nothing_typed() -> void:
	await open()
	var id: String = m.book.add("장보기", {state = "next"}).id
	await wait()
	new_errors()
	await detail(id)
	field("name").grab_focus()
	await wait()
	var before: Dictionary = m.book.last_change()
	s.flush()
	t.same(m.book.last_change(), before, "고친 것이 없으면 장부를 건드리지 않는다")
	var name: LineEdit = field("name")
	await key(KEY_END)
	await write(" 목록")
	await key(KEY_ENTER)
	await wait()
	t.same(m.book.find(id).text, "장보기 목록", "Enter로 저장한다")
	var book: RefCounted = m.book
	var entered: Dictionary = book.last_change()
	await close()
	t.same(book.last_change(), entered, "Enter로 저장한 것을 내릴 때 또 저장하지 않는다")
	t.ok(new_errors().is_empty(), "오류가 없다")

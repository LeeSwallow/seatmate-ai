extends "window_script.gd"
## 진짜 화면에 소식을 넣어 쓰기, 지우기, 옮기기, 글, 도형, 태블릿, 저장까지 이어서 확인한다. 창 없이도 돈다.
##   pwsh -File tests/dev.ps1 test   (run.gd 다음에 이것도 돈다)
##   pwsh -File tests/dev.ps1 run -s res://modules/notes/tests/ui.gd   (창을 띄우고 이것만)

const Platform := preload("../../platform/platform.gd")
const Stroke := preload("../core/stroke.gd")
const PageView := preload("../view/page_view.gd")
const TextLayout := preload("../core/text_layout.gd")
const Library := preload("../core/library.gd")

## 시험이 넘기는 시계. 저절로 가지 않으므로 컴퓨터가 느려도 결과가 같다.
class Ticks extends RefCounted:
	var at := 100000

	func ticks_msec() -> int:
		return at

	func skip(seconds: float) -> void:
		at += int(seconds * 1000.0)


var clock := Ticks.new()
var demo: Node
var screen: Control
var view: PageView
var failed := 0
var checks := 0
var through_tablet := false


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failed += 1
		print("  실패: ", what)


func near(a: float, b: float, by: float, what: String) -> void:
	check(absf(a - b) <= by, "%s (%.3f, 바라던 값 %.3f)" % [what, a, b])


## 종이의 한 점이 창의 어디인가. 태블릿 안이면 카메라로 본 자리를 준다.
## 창 밖이면 눌러도 아무 일이 없어 엉뚱한 획을 견주게 되므로 여기서 틀렸다고 센다. 아래쪽은 reach로 먼저 끌어온다.
func at(page: Vector2) -> Vector2:
	var p: Vector2 = view.get_global_transform_with_canvas() * view.from_page(page)
	if through_tablet:
		p = demo.tablet.seen_at(demo.camera, p)
	if not root.get_visible_rect().has_point(p):
		check(false, "종이의 %s은(는) 창 밖 %s이라 누를 수 없다" % [page, p])
	return p


## 종이의 이 높이가 위쪽에 오도록 넘긴다. view.fit()이 처음 자리로 되돌린다.
func reach(y: float) -> void:
	view.pan(Vector2(0, 60.0 - view.from_page(Vector2(0, y)).y))


func motion(p: Vector2, pressure := -1.0, tilt := Vector2.ZERO, flip := false, held := MOUSE_BUTTON_MASK_LEFT) -> void:
	var e := InputEventMouseMotion.new()
	e.position = p
	e.global_position = p
	e.button_mask = held
	e.pressure = pressure if pressure >= 0.0 else (1.0 if held != 0 else 0.0)
	e.tilt = tilt
	e.pen_inverted = flip
	root.push_input(e, true)


func button(p: Vector2, down: bool, index := MOUSE_BUTTON_LEFT, keys := {}) -> void:
	var e := InputEventMouseButton.new()
	e.position = p
	e.global_position = p
	e.button_index = index
	e.pressed = down
	for k: StringName in keys:
		e.set(k, keys[k])
	root.push_input(e, true)


## 바퀴 한 칸. 윈도우의 고돗은 누름과 뗌을 함께 보낸다. 뗌이 빠지면 고돗이 단추 하나를 계속 눌린 것으로 센다.
func wheel(p: Vector2, index: MouseButton, keys := {}) -> void:
	button(p, true, index, keys)
	button(p, false, index, keys)


func key(code: Key, ctrl := false, shift := false, unicode := 0) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		Platform.here().hold_command(e, ctrl)
		e.shift_pressed = shift
		e.pressed = down
		e.unicode = unicode
		root.push_input(e, true)


func type(text: String) -> void:
	for c in text:
		key(KEY_UNKNOWN, false, false, c.unicode_at(0))


## 누르고 있는 동안의 한 프레임. 진짜 프레임을 넘기지 않으므로 누름과 뗌 사이에 다른 소식(포커스를 잃으면 앱은 획을 끝낸다)이 끼어들 틈이 없다.
func held_frame() -> void:
	if view.is_processing() and view.can_process(): # 고돗도 이럴 때만 부른다
		view._process(0.0)
	view._last_frame -= 1 # 다음 점은 다음 프레임에 온 것으로 센다


## 마우스(pressure가 음수)나 펜으로 한 획. 펜은 고돗처럼 눌림 소식에 필압을 싣지 않는다.
func draw(way: Array, pen := false, tilt := Vector2.ZERO, flip := false, index := MOUSE_BUTTON_LEFT) -> void:
	motion(at(way[0]), 0.0, tilt, flip, 0)
	button(at(way[0]), true, index)
	for i in range(1, way.size()):
		var steps := 8
		for k in range(1, steps + 1):
			var p: Vector2 = Vector2(way[i - 1]).lerp(way[i], float(k) / steps)
			motion(at(p), 0.35 + 0.4 * sin(PI * (i - 1 + float(k) / steps) / (way.size() - 1)) if pen else -1.0, tilt, flip)
		held_frame()
	button(at(way[-1]), false, index)
	await process_frame


func last() -> Stroke:
	var s: Stroke = null
	for one: Stroke in view.doc.strokes.values():
		if s == null or one.id > s.id:
			s = one
	return s


func go() -> void:
	limit = 60.0
	root.size = Vector2i(1600, 900)
	if DisplayServer.get_name() == "headless": # 창이 없으면 고돗이 그리지 않아 이 소식이 오지 않는다. 기다리는 곳이 멈추지 않게 대신 알린다
		process_frame.connect(func() -> void: RenderingServer.frame_post_draw.emit())
	deafen()
	DirAccess.make_dir_recursive_absolute(OUT + "store-demo") # 처음 돌리면 아직 없다
	demo = fresh_demo()
	screen = demo.module.make_screen()
	view = screen.page_view
	view.clock = clock
	await wait(0.3)
	await fresh_page()
	await test_mouse()
	await test_pen()
	await test_erasers()
	await test_shapes()
	await test_lasso()
	await test_typing()
	await test_view()
	await test_touch()
	await test_pages()
	await test_bus()
	await test_tablet()
	await test_restyle()
	await test_quit_without_warning()
	print("화면 확인 %d, 실패 %d" % [checks, failed + _watcher.errors])
	demo.queue_free()
	if failed > 0:
		await process_frame
		quit(1)


## 창에 오는 진짜 마우스, 글쇠, 포커스 소식을 듣지 않는다. 시험하는 동안 옆에서 다른 창을 쓰거나 글을 치고 있어도 결과가 같다.
## 시험이 넣는 소식은 root.push_input으로 바로 가므로 그대로 들어간다. 닫기 단추는 듣는다.
func deafen() -> void:
	DisplayServer.window_set_input_event_callback(func(_e: InputEvent) -> void: pass)
	DisplayServer.window_set_window_event_callback(func(what: DisplayServer.WindowEvent) -> void:
		if what == DisplayServer.WINDOW_EVENT_CLOSE_REQUEST:
			quit(1))

func fresh_page() -> void:
	screen.open_page(demo.module.library.add_page(screen.book_id, {"template": "ruled"}))
	await wait(0.1)
	view.fit()


func test_mouse() -> void:
	await draw([Vector2(400, 500), Vector2(800, 520), Vector2(900, 700)])
	check(view.doc.strokes.size() == 1, "마우스로 획 하나")
	var s := last()
	check(s.pressure.is_empty(), "마우스 획에는 필압을 적지 않는다")
	near(s.points[0].x, 400, 2.0, "첫 점")
	near(s.points[-1].y, 700, 2.0, "끝 점")
	check(s.points.size() > 12, "점을 모두 받는다")
	check(not Input.use_accumulated_input == false, "쓰고 나면 소식 모으기를 되돌린다")
	key(KEY_Z, true)
	check(view.doc.strokes.is_empty(), "Ctrl+Z")
	key(KEY_Z, true, true)
	check(view.doc.strokes.size() == 1, "Ctrl+Shift+Z")


func test_pen() -> void:
	screen.pick_pen(1)
	await draw([Vector2(400, 900), Vector2(700, 900), Vector2(1000, 940)], true, Vector2(0.3, -0.2))
	var s := last()
	check(s.tool == Stroke.Tool.FOUNTAIN, "만년필")
	check(s.pressure.size() == s.points.size(), "점마다 필압")
	near(s.pressure[1], 0.35 + 0.4 * sin(PI / 16.0), 0.01, "필압의 값")
	check(s.pressure[0] > 0.3, "첫 점의 필압은 다음 움직임에서 채운다")
	near(s.tilt[2].x, 0.3, 0.01, "기울기")
	check(view.pen_seen, "펜을 알아본다")
	var wide := 0.0
	for r in s.radii:
		wide = maxf(wide, r)
	check(wide > s.radii[0] * 1.2, "세게 누른 곳이 굵다")


func test_erasers() -> void:
	screen.pick_pen(0)
	await draw([Vector2(400, 1100), Vector2(1200, 1100)])
	var whole := last()
	var before: int = view.doc.strokes.size()
	await draw([Vector2(800, 1050), Vector2(800, 1150)], true, Vector2.ZERO, true)
	check(view.doc.strokes.size() == before + 1 and not view.doc.strokes.has(whole.id), "펜 꼭지로 가운데를 지우면 둘로 나뉜다")
	key(KEY_Z, true)
	check(view.doc.strokes.size() == before and view.doc.strokes.has(whole.id), "지우개질 한 번을 한 번에 되돌린다")
	await draw([Vector2(800, 1050), Vector2(800, 1150)], false, Vector2.ZERO, false, MOUSE_BUTTON_RIGHT)
	check(view.doc.strokes.size() == before + 1, "오른쪽 단추도 지우개다")
	key(KEY_Z, true)
	key(KEY_E)
	view.eraser_whole = true
	await draw([Vector2(600, 1050), Vector2(600, 1150)])
	check(view.doc.strokes.size() == before - 1, "획 전체 지우개")
	view.eraser_whole = false
	key(KEY_1)
	check(view.mode == PageView.Mode.PEN, "숫자 1은 볼펜")


func test_shapes() -> void:
	clock.skip(1.0) # 펜을 놓은 지 오래되어 마우스로 본다
	reach(1050)
	var count: int = view.doc.strokes.size()
	var ring := func(center: Vector2) -> void:
		button(at(center - Vector2(200, 0)), true)
		for i in 41:
			var turn := TAU * i / 40.0
			motion(at(center - Vector2(cos(turn), sin(turn)) * Vector2(200, 190)))
	ring.call(Vector2(600, 1300))
	clock.skip(PageView.HOLD - 0.05)
	held_frame()
	check(view.live != null and view.live.stroke.fit.is_empty(), "잠깐 멈춘 것으로는 다듬지 않는다")
	motion(at(Vector2(400, 1300)) + Vector2(3, 0))
	clock.skip(0.1)
	held_frame()
	check(view.live != null and view.live.stroke.fit.get("kind", "") == "ellipse", "손끝이 조금 떨려도 멈춘 것이고, 떼기 전에 보여 준다")
	button(at(Vector2(400, 1300)), false)
	check(view.doc.strokes.size() == count + 1 and last().fit.get("kind", "") == "ellipse", "멈추고 있으면 동그라미로 다듬는다")
	check(last().points.size() > 20, "그린 점은 그대로 둔다")
	button(at(Vector2(400, 1600)), true)
	for i in 12:
		var e := InputEventMouseMotion.new()
		e.position = at(Vector2(400 + i * 40, 1600 + (i % 3) * 8))
		e.shift_pressed = true
		e.pressure = 1.0
		e.button_mask = MOUSE_BUTTON_MASK_LEFT
		root.push_input(e, true)
	button(at(Vector2(840, 1600)), false)
	check(view.doc.strokes.size() == count + 2 and last().fit.get("kind", "") == "line", "Shift는 자")
	await process_frame
	# 계속 움직이면 오래 그려도 다듬지 않는다
	ring.call(Vector2(1200, 1300))
	for i in 4:
		clock.skip(PageView.HOLD - 0.05)
		held_frame()
		motion(at(Vector2(1000, 1330 + i * 30)))
	button(at(Vector2(1000, 1420)), false)
	check(view.doc.strokes.size() == count + 3 and last().fit.is_empty(), "움직이는 동안에는 다듬지 않는다")
	key(KEY_Z, true)
	# 앱에서는 시계를 주지 않는다. 진짜 시간으로도 되는지 본다
	view.clock = null
	view._pen_at = -10000
	ring.call(Vector2(1200, 1300))
	OS.delay_msec(int(PageView.HOLD * 1000.0) + 50)
	held_frame()
	button(at(Vector2(1000, 1300)), false)
	check(view.doc.strokes.size() == count + 3 and last().fit.get("kind", "") == "ellipse", "진짜 시간으로도 다듬는다")
	view.clock = clock
	key(KEY_Z, true)
	check(view.doc.strokes.size() == count + 2, "다듬은 획도 한 번에 되돌린다")


func test_lasso() -> void:
	key(KEY_L)
	var s := last()
	var from := s.box.get_center()
	var room := s.box.grow(40)
	await draw([room.position, Vector2(room.end.x, room.position.y), room.end, Vector2(room.position.x, room.end.y), room.position + Vector2(0, 10)])
	check(view.selected.size() == 1, "둘러싸서 고른다")
	check(screen._pick_bar.visible, "고르면 도구가 뜬다")
	var count: int = view.doc.strokes.size()
	await draw([from, from + Vector2(100, 200)])
	near(last().box.get_center().y, from.y + 200, 3.0, "옮긴 자리")
	check(view.doc.strokes.size() == count, "옮겨도 수는 같다")
	check(last().points[0] == s.points[0], "옮겨도 원래 점은 그대로다")
	view.recolor_selection(Color("#b3261e"))
	check(last().color.is_equal_approx(Color("#b3261e")), "색 바꾸기")
	var corner: Vector2 = view.select_box.end
	var wide: float = view.select_box.size.x
	await draw([corner, view.select_box.position + view.select_box.size * 1.5])
	near(view.select_box.size.x / wide, 1.5, 0.08, "모서리를 끌어 키우기")
	key(KEY_D, true)
	check(view.doc.strokes.size() == count + 1, "Ctrl+D는 복제")
	key(KEY_DELETE)
	check(view.doc.strokes.size() == count and not view.has_selection(), "Delete는 삭제")


func test_typing() -> void:
	view.fit()
	key(KEY_T)
	button(at(Vector2(500, 700)), true)
	button(at(Vector2(500, 700)), false)
	await process_frame
	check(view.is_editing(), "누른 자리에서 글을 친다")
	type("중간고사 범위")
	await process_frame
	check(view.doc.blocks.size() == 1 and view.doc.blocks[0].text == "중간고사 범위", "친 글이 들어간다")
	type("e")
	check(view.mode == PageView.Mode.TEXT, "치는 동안에는 단축키가 듣지 않는다")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	root.push_input(esc, true)
	check(root.is_input_handled(), "글을 끝내는 Esc는 바깥 화면까지 가지 않는다")
	await process_frame
	check(not view.is_editing(), "Esc로 끝낸다")
	var b: Dictionary = view.doc.blocks[0]
	check(b.text == "중간고사 범위e", "Esc 바로 앞에 친 글자까지 남는다")
	near(fposmod(TextLayout.baseline(b, 0) - 240.0, 80.0), 80.0 * TextLayout.SIT, 0.5, "글이 줄 위에 앉는다")
	key(KEY_Z, true)
	check(view.doc.blocks.is_empty(), "이어서 친 글은 한 번에 되돌린다")
	key(KEY_Z, true, true)
	check(view.doc.blocks.size() == 1 and view.doc.blocks[0].text == "중간고사 범위e", "다시 하면 마지막 글자까지 돌아온다")
	await test_typing_ends()
	key(KEY_1)


## 고돗은 친 글을 프레임 끝에 미뤄 알린다. 치자마자 어떻게 끝내든 글을 잃거나 오류가 나면 안 된다.
func test_typing_ends() -> void:
	var tap := func(p: Vector2) -> void:
		button(at(p), true)
		button(at(p), false)
	var texts := func() -> Array:
		return view.doc.blocks.map(func(one: Dictionary) -> String: return one.text)
	tap.call(Vector2(500, 700))
	check(view.is_editing(), "있던 글을 다시 연다")
	var steps: int = view.doc._undo.size()
	key(KEY_ESCAPE)
	await process_frame
	check(view.doc._undo.size() == steps, "고치지 않고 끝내면 되돌릴 일이 늘지 않는다")
	tap.call(Vector2(500, 700))
	type("!")
	tap.call(Vector2(500, 1100))
	await process_frame
	check(view.is_editing() and texts.call() == ["중간고사 범위e!"], "치자마자 다른 자리를 눌러도 남는다")
	type("둘째 글")
	screen.set_mode(PageView.Mode.TEXT)
	await process_frame
	check(not view.is_editing() and texts.call() == ["중간고사 범위e!", "둘째 글"], "치자마자 도구를 눌러도 남는다")
	tap.call(Vector2(500, 1100))
	type("?")
	view.undo()
	await process_frame
	check(texts.call() == ["중간고사 범위e!", "둘째 글"], "치자마자 되돌리면 방금 친 것만 사라진다")
	var id: String = screen.page_id
	tap.call(Vector2(500, 1100))
	type("끝")
	screen.open_page(demo.module.library.add_page(screen.book_id, {"template": "ruled"}))
	await wait(0.2)
	screen.open_page(id)
	await wait(0.2)
	view.fit()
	check(texts.call() == ["중간고사 범위e!", "둘째 글끝"], "치자마자 다른 페이지로 넘겨도 저장된다")
	screen.set_mode(PageView.Mode.TEXT)
	tap.call(Vector2(500, 1100))
	key(KEY_A, true)
	key(KEY_BACKSPACE)
	key(KEY_ESCAPE)
	await process_frame
	check(texts.call() == ["중간고사 범위e!"], "모두 지우고 끝내면 글상자도 사라진다")


func test_view() -> void:
	var before: float = view.zoom
	var p := at(Vector2(900, 700))
	wheel(p, MOUSE_BUTTON_WHEEL_UP, {(&"meta_pressed" if OS.get_name() == "macOS" else &"ctrl_pressed"): true})
	check(view.zoom > before, "Ctrl+휠은 확대")
	near(at(Vector2(900, 700)).distance_to(p), 0.0, 1.5, "가리킨 자리는 그대로")
	var y: float = view.origin.y
	wheel(p, MOUSE_BUTTON_WHEEL_DOWN)
	check(view.origin.y < y, "휠은 옮기기")
	key(KEY_0, true)
	near(view.zoom, before, 0.001, "Ctrl+0은 너비 맞춤")


func finger(index: int, p: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = index
	e.position = p
	e.pressed = down
	root.push_input(e, true)


func drag(index: int, p: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = index
	e.position = p
	root.push_input(e, true)


func test_touch() -> void:
	var count: int = view.doc.strokes.size()
	clock.skip(PageView.PALM / 1000.0 + 0.05) # 펜을 뗀 직후에는 손바닥으로 본다
	var y: float = view.origin.y
	finger(0, Vector2(800, 600), true)
	drag(0, Vector2(800, 500))
	near(view.origin.y, y - 100, 1.5, "한 손가락은 옮기기")
	var before: float = view.zoom
	finger(1, Vector2(1000, 500), true)
	drag(1, Vector2(1200, 500))
	check(view.zoom > before * 1.5, "두 손가락은 확대")
	finger(0, Vector2.ZERO, false)
	finger(1, Vector2.ZERO, false)
	var fake := InputEventMouseButton.new()
	fake.device = InputEvent.DEVICE_ID_EMULATION
	fake.position = Vector2(800, 500)
	fake.button_index = MOUSE_BUTTON_LEFT
	fake.pressed = true
	root.push_input(fake, true)
	check(not view._down, "손가락이 만든 마우스는 버린다")
	fake = fake.duplicate()
	fake.pressed = false # 손가락을 떼면 이것도 온다
	root.push_input(fake, true)
	view.fit()
	view._pen_at = clock.at
	y = view.origin.y
	finger(0, Vector2(800, 600), true)
	drag(0, Vector2(800, 500))
	finger(0, Vector2(800, 500), false)
	near(view.origin.y, y, 0.01, "펜을 막 뗀 뒤의 손바닥은 모른 체한다")
	check(view.doc.strokes.size() == count, "손가락은 획을 만들지 않는다")


func test_pages() -> void:
	var lib: Library = demo.module.library
	var here: String = screen.page_id
	var strokes: int = view.doc.strokes.size()
	key(KEY_PAGEUP)
	await wait(0.2)
	check(screen.page_id != here, "PageUp은 앞 페이지")
	screen.open_page(here)
	await wait(0.2)
	check(view.doc.strokes.size() == strokes, "돌아오면 그대로 있다")
	check(lib.thumb(here) != null or DisplayServer.get_name() == "headless", "페이지를 떠날 때 작은 그림을 남긴다")
	var count: int = lib.book(screen.book_id).pages.size()
	screen.remove_page(here)
	check(lib.book(screen.book_id).pages.size() == count - 1 and screen.page_id != here, "삭제")
	screen._toast_action.call()
	check(lib.pages.has(here), "삭제 취소")
	screen.open_page(here)
	await wait(0.2)


func test_bus() -> void:
	var bus: RefCounted = demo.ctx.bus
	demo.module.library.edit_page(screen.page_id, {"title": "시험 범위"})
	reach(1800)
	await draw([Vector2(400, 2000), Vector2(500, 2000)])
	view.fit()
	check(bus.said(&"notes.writing").slice(-2) == [{"active": true}, {"active": false}], "쓰는 중 알림")
	demo.module.library.save_now()
	check(bus.said(&"note.saved")[-1] == {"id": screen.page_id, "title": "시험 범위"}, "note.saved")
	bus.publish(&"notes.open", {"date": "2026-12-24"})
	await wait(0.1)
	var made: String = screen.page_id
	bus.publish(&"calendar.day_opened", {"date": "2026-12-24"})
	check(bus.said(&"notes.linked")[-1].pages.map(func(p: Dictionary) -> String: return p.id) == [made], "그날에 이어진 노트")
	bus.publish(&"notes.open", {"date": "2026-12-24"})
	check(screen.page_id == made, "두 번 열어도 하나만 만든다")
	bus.publish(&"notes.open", {"task_id": "t2"})
	await wait(0.1)
	check(demo.module.library.pages[screen.page_id].title == "세미나 발표 자료 만들기", "할 일에서 연 노트")
	var gone: String = screen.page_id
	screen.remove_page(gone)
	check(bus.said(&"note.deleted")[-1].id == gone, "note.deleted")


func test_tablet() -> void:
	await fresh_page()
	demo.show_full(false)
	await wait(0.2)
	through_tablet = true
	screen.pick_pen(0)
	await draw([Vector2(400, 500), Vector2(900, 500), Vector2(1200, 800)], true, Vector2(0.1, 0.4))
	var s := last()
	check(view.doc.strokes.size() == 1 and s.pressure.size() == s.points.size(), "태블릿에 쓴 획에도 필압이 남는다")
	near(s.points[0].x, 400, 1.5, "기울어진 화면의 첫 점 x")
	near(s.points[-1].y, 800, 1.5, "기울어진 화면의 끝 점 y")
	near(s.tilt[3].y, 0.4, 0.01, "태블릿을 거친 기울기")
	key(KEY_T)
	button(at(Vector2(500, 900)), true)
	button(at(Vector2(500, 900)), false)
	await process_frame
	type("태블릿")
	await process_frame
	check(view.doc.blocks.size() == 1 and view.doc.blocks[0].text == "태블릿", "태블릿 안에서 글을 친다")
	key(KEY_ESCAPE)
	key(KEY_1)
	# 화면 밖으로 나가도 떼는 소식은 전해져야 한다
	button(at(Vector2(400, 1000)), true)
	motion(at(Vector2(600, 1000)))
	motion(Vector2(2, 2))
	button(Vector2(2, 2), false)
	check(not view._down, "화면 밖에서 떼도 획이 끝난다")
	through_tablet = false
	demo.show_full(true)
	await wait(0.2)
	check(view.doc.strokes.size() == 2, "전체 화면으로 옮겨도 그대로다")


func test_restyle() -> void:
	var look := Theme.new()
	look.set_color("accent", "Seat", Color.RED)
	look.set_color("surface", "Seat", Color("#1a202c"))
	view.zoom_at(Vector2(500, 500), 1.3)
	var zoom: float = view.zoom
	demo.ctx.bus.publish(&"theme.changed", {"theme": look})
	await wait(0.1)
	check(screen.style.colors.accent == Color.RED and screen.page_view == view and is_equal_approx(view.zoom, zoom), "색을 바꿔도 보던 자리가 그대로다")
	await draw([Vector2(400, 700), Vector2(500, 700)])
	check(view.doc.strokes.size() == 3, "색을 바꾼 뒤에도 쓴다")


## 저장할 틈 없이 꺼져도 마지막 획까지 남는다.
func test_quit_without_warning() -> void:
	var fake := load("res://modules/notes/tests/fake_ctx.gd") as Script
	var other := Library.new()
	var again: Dictionary = fake.call("make")
	other.setup(again.store, again.clock)
	check(other.open_now(screen.page_id).strokes.size() == view.doc.strokes.size(), "갑자기 꺼져도 마지막 획까지 남는다")
	await wait(0.8) # 글은 0.8초마다 남긴다(library.gd)
	again = fake.call("make")
	other = Library.new()
	other.setup(again.store, again.clock)
	other.open_now(screen.page_id)
	check(view.doc.blocks.size() == 1 and other.doc.blocks.size() == 1 and other.doc.blocks[0].text == "태블릿", "친 글도 남는다")

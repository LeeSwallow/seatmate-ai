extends SceneTree
## 화면을 진짜 입력(마우스, 펜, 키보드)으로 눌러 보고, 진짜 캐릭터로 미리보기를 띄워 본다.
## godot_console --headless --path modules/market/dev -s res://modules/market/tests/run_ui.gd
## 실패하면 1로 끝난다.

const Platform := preload("../../platform/platform.gd")
const Fake := preload("fake_ctx.gd")
const Demo := preload("../demo.gd")
const Doll := preload("../preview/doll.gd")
const ThemePreview := preload("../preview/theme_preview.gd")
const View := preload("../ui/market_view.gd")
const Validator := preload("../schema/validator.gd")
const VRM := "res://assets/character/character.vrm"
const MINE := "user://market_ui_test" # 사용자의 진짜 폴더를 건드리지 않게 따로 둔다

var passed := 0
var broken: Array[String] = []
var demo: Demo


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED # 본 앱의 프로젝트는 화면을 늘려 그린다. 시험은 창 크기 그대로 잰다
	for name: String in get_method_list().map(func(m: Dictionary) -> String: return m.name):
		if name.begins_with("test_"):
			await call(name)
			if demo:
				demo.market.teardown()
				demo.queue_free()
				demo = null
			await process_frame
			await process_frame
	print("\n통과 %d, 실패 %d" % [passed, broken.size()])
	for b in broken:
		print("  실패: ", b)
	quit(1 if broken else 0)


func ok(value: bool, what: String) -> void:
	if value:
		passed += 1
	else:
		broken.append(what)
		print("  실패: ", what)


# ── 도우미 ──
func _open(size := Vector2i(1280, 720), settings := {}, look := {}) -> Control:
	root.size = size
	demo = Demo.new()
	demo.ctx = Fake.make("2026-12-22 10:00")
	demo.ctx.settings = {"market": settings}
	demo.look.merge(look, true)
	demo.look.motion = false
	root.add_child(demo)
	for i in 4:
		await process_frame
	return demo.view


func _until(what: Callable, seconds := 25.0) -> bool:
	var end := Time.get_ticks_msec() + seconds * 1000
	while not what.call() and Time.get_ticks_msec() < end:
		await process_frame
	return what.call()


func _shown() -> bool:
	return await _until(func() -> bool: return demo.market.stage.state in ["shown", "failed"]) and demo.market.stage.state == "shown"


func _press(at: Vector2, down: bool, pen := false) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = down
	ev.position = at
	ev.global_position = at
	ev.device = 0 if not pen else -1
	root.push_input(ev)


func _click(c: Control) -> void:
	var at := c.get_global_rect().get_center()
	_press(at, true)
	_press(at, false)
	await process_frame
	await process_frame


func _key(code: Key, ctrl := false, shift := false) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		Platform.here().hold_command(ev, ctrl)
		ev.shift_pressed = shift
		root.push_input(ev)
	await process_frame
	await process_frame


func _card(id: String) -> Control:
	for c: Control in demo.view.cards:
		if c.entry.id == id:
			return c
	return null


# ── 누르기 ──
func test_one_click_opens_and_undo() -> void:
	var v := await _open()
	v.go("theme")
	await process_frame
	var c := _card("theme.moss")
	ok(c.action.text == "열기", "아직 안 연 항목에는 '열기'가 보인다")
	await _click(c.action)
	ok(demo.market.shelf.owns("theme.moss"), "한 번 누르면 바로 열린다")
	ok(c.action.text == "적용", "버튼이 바로 '적용'으로 바뀐다")
	var before := demo.theme
	await _click(c.action)
	ok(demo.market.shelf.used("theme") == ["theme.moss"] and demo.theme != before, "다시 누르면 쓴다")
	ok(_card("theme.moss").action.disabled, "쓰는 중이면 더 누를 것이 없다")
	var back: Button = null
	for b: Node in v.toasts.find_children("*", "Button", true, false):
		if b.text == "되돌리기":
			back = b
	ok(back != null, "알림에 되돌리기가 있다")
	if back:
		await _click(back)
		ok(demo.market.shelf.used("theme") == ["theme.blue"], "되돌리면 앞의 테마로 간다")


func test_keyboard_only() -> void:
	var v := await _open()
	ok(root.gui_get_focus_owner() == v._find, "처음 초점은 찾기에 있다")
	v._find.text = "ㅈㄴㅁㅇ"
	v._find.text_changed.emit(v._find.text)
	await process_frame
	await _key(KEY_ENTER)
	ok(root.gui_get_focus_owner() == v.cards[0].cover, "엔터를 누르면 첫 결과로 간다")
	await _key(KEY_ENTER)
	ok(v.detail != null and v.detail.entry.id == "theme.fir", "첫소리로 찾은 항목이 열린다")
	ok(root.gui_get_focus_owner() == v.detail.main_button, "자세히 보기의 초점은 큰 버튼에 있다")
	await _key(KEY_ENTER)
	ok(demo.market.shelf.owns("theme.fir"), "엔터로 연다")
	await _key(KEY_ESCAPE)
	await process_frame
	ok(v.detail == null and root.gui_get_focus_owner() == v.cards[0].cover, "Esc로 목록에 돌아오면 보던 카드에 초점이 있다")
	await _key(KEY_ESCAPE)
	ok(v.text == "" and v._find.text == "", "한 번 더 누르면 조건이 지워진다")
	var shut := [false]
	v.closed.connect(func() -> void: shut[0] = true)
	await _key(KEY_ESCAPE)
	ok(shut[0], "처음 화면에서 누르면 닫힌다")
	ok(demo.ctx.bus.sent.any(func(s: Array) -> bool: return s[0] == &"market.closed"), "닫힌 것을 알린다")


func test_every_button_has_a_name() -> void:
	var v := await _open()
	for place: String in ["", "outfit", "theme", "minigame"]:
		v.go(place)
		await process_frame
		var bare := []
		for b: Node in v.find_children("*", "BaseButton", true, false):
			if b.is_visible_in_tree() and str(b.get("text")) in ["", "<null>"] and b.accessibility_name == "" and b.tooltip_text == "":
				bare.append(b.get_path())
		ok(bare.is_empty(), "'%s' 화면의 버튼은 모두 이름이 있다 %s" % [place, bare])


func test_pen_scrolls_the_list() -> void:
	var v := await _open()
	await process_frame
	var at: Vector2 = v._scroll.get_global_rect().get_center()
	ok(v._scroll.scroll_vertical == 0, "처음에는 맨 위다")
	_press(at, true)
	for i in 12:
		var ev := InputEventMouseMotion.new()
		ev.position = at - Vector2(0, 14.0 * (i + 1))
		ev.global_position = ev.position
		ev.relative = Vector2(0, -14)
		ev.button_mask = MOUSE_BUTTON_MASK_LEFT
		ev.pressure = 0.4
		root.push_input(ev)
		await process_frame
	_press(at - Vector2(0, 168), false)
	await process_frame
	ok(v._scroll.scroll_vertical > 80, "펜으로 끌면 목록이 움직인다 (%d)" % v._scroll.scroll_vertical)
	ok(v.detail == null, "끌고 난 뒤에 카드가 열리지 않는다")


func test_layout_fits() -> void:
	for size: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720), Vector2i(1280, 871)]:
		for scale: float in [1.0, 1.25, 1.5]:
			var v := await _open(size)
			demo.look.scale = scale
			demo.repaint()
			for id: String in ["", "outfit.campus", "minigame.cans", "note_template.cornell"]:
				if id != "":
					if not demo.market.catalog.has(id):
						continue
					v.show_detail(id)
				for i in 4:
					await process_frame
				var out := []
				var whole := Rect2(Vector2.ZERO, Vector2(size)).grow(1)
				for b: Node in v.find_children("*", "Button", true, false):
					if b.is_visible_in_tree() and not _in_scroll(b) and not whole.encloses(b.get_global_rect()):
						out.append("%s %s" % [b.text if b.text else b.name, b.get_global_rect()])
				ok(out.is_empty(), "%s %d%% %s: 화면 밖으로 나간 버튼이 없다 %s" % [size, scale * 100, id, out])
			demo.market.teardown()
			demo.free()
			demo = null


# 글자를 크게 둔 채 처음 열어도 보이는 카드에는 그림이 뜬다.
# 카드 자리는 첫 배치가 몇 번 지나야 정해지므로, 그리자마자 자리를 재면 보이는 카드를 놓친다
func test_pictures_show_on_first_open() -> void:
	for size: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		for scale: float in [1.0, 1.25, 1.5]:
			await _open(size, {}, {"scale": scale})
			await _check_pictures("%s %d%%: 처음 열 때" % [size, scale * 100])
			_shut()


# 창을 위아래로만 늘려도(다시 짜지 않아도) 새로 보이는 카드에 그림이 뜬다
func test_pictures_follow_taller_window() -> void:
	var v := await _open(Vector2i(1280, 720))
	await _pictures()
	root.size = Vector2i(1280, 2000)
	await _check_pictures("창이 길어진 뒤")
	ok(v._scroll.size.y > 1500, "창이 길어지면 목록도 길어진다 (%d)" % v._scroll.size.y)
	root.size = Vector2i(1280, 720)


# 목록을 내린 채 창을 키우면 화면을 다시 짜고 보던 자리로 돌아간다. 그 자리의 카드에도 그림이 뜬다
func test_pictures_stay_when_window_grows_while_scrolled() -> void:
	for scale: float in [1.0, 1.5]:
		for y: int in [900, 1500, 99999]:
			var v := await _open(Vector2i(1280, 720), {}, {"scale": scale})
			await _pictures()
			v._scroll.scroll_vertical = y
			await _check_pictures("%d%% %d까지 내린 뒤" % [scale * 100, y])
			root.size = Vector2i(1920, 1080)
			await _check_pictures("%d%% %d까지 내린 채 창을 키운 뒤" % [scale * 100, y])
			ok(v._scroll.scroll_vertical > 500, "%d%% 창을 키워도 보던 자리에 있다 (%d)" % [scale * 100, v._scroll.scroll_vertical])
			root.size = Vector2i(1280, 720)
			await _check_pictures("%d%% %d까지 내린 채 창을 되돌린 뒤" % [scale * 100, y])
			_shut()


# 자세히 보는 동안 창을 키우면 돌아올 때 목록을 다시 짠다
func test_pictures_come_back_after_resizing_in_detail() -> void:
	for scale: float in [1.0, 1.5]:
		var v := await _open(Vector2i(1280, 720), {}, {"scale": scale})
		await _pictures()
		v._scroll.scroll_vertical = 1500
		await _pictures()
		v.show_detail("theme.fir")
		for i in 4:
			await process_frame
		root.size = Vector2i(1920, 1080)
		for i in 4:
			await process_frame
		await _key(KEY_ESCAPE)
		ok(v.detail == null, "%d%% Esc로 목록에 돌아온다" % (scale * 100))
		await _check_pictures("%d%% 자세히 보는 동안 창을 키우고 돌아온 뒤" % (scale * 100))
		ok(v._scroll.scroll_vertical > 500, "%d%% 돌아와도 보던 자리에 있다 (%d)" % [scale * 100, v._scroll.scroll_vertical])
		_shut()


# 키보드로 거꾸로 가면 맨 위에서 맨 아래 카드로 한 번에 건너뛴다
func test_pictures_follow_keyboard_focus() -> void:
	for scale: float in [1.0, 1.5]:
		var v := await _open(Vector2i(1280, 720), {}, {"scale": scale})
		await _pictures()
		var far := 0
		for i in 60:
			await _key(KEY_TAB, false, true)
			if v._scroll.scroll_vertical > 1000:
				far = v._scroll.scroll_vertical
				break
		ok(far > 1000, "%d%% Shift+Tab으로 맨 아래 카드까지 건너뛴다 (%d)" % [scale * 100, far])
		await _check_pictures("%d%% Shift+Tab으로 건너뛴 뒤" % (scale * 100))
		_shut()


# 여는 도중에 화면을 없애도 나중에 부르기로 한 일이 남지 않는다
func test_closing_while_opening_leaves_nothing() -> void:
	var v := await _open()
	v._wake_soon()
	v._wake_soon()
	var planned := func() -> int:
		return process_frame.get_connections().filter(func(c: Dictionary) -> bool: return c.callable.get_method() == &"_wake").size()
	ok(planned.call() == 1, "여러 번 불러도 다음 프레임에 한 번만 잰다")
	_shut()
	ok(planned.call() == 0, "화면이 없어지면 재기로 한 것도 없어진다")


# 부른 그림이 다 올 때까지 기다린다
func _pictures() -> void:
	for i in 6:
		await process_frame
	await _until(func() -> bool: return demo.market.loader.waiting() == 0, 10.0)
	for i in 2:
		await process_frame


func _check_pictures(when: String) -> void:
	await _pictures()
	var seen: Rect2 = demo.view._scroll.get_global_rect()
	var shown := 0
	var bare := []
	for c: Control in demo.view.cards:
		if not seen.intersects(c.cover.get_global_rect()) or demo.market.thumbs.path_of(c.entry) == "":
			continue
		shown += 1
		if c._art.texture == null:
			bare.append(c.entry.id)
	ok(shown > 0 and bare.is_empty(), "%s 보이는 카드 %d장에 모두 그림이 있다 %s" % [when, shown, bare])


func _shut() -> void:
	demo.market.teardown()
	demo.free()
	demo = null


func _in_scroll(n: Node) -> bool:
	while n:
		if n is ScrollContainer:
			return true
		n = n.get_parent()
	return false


# ── 문제 있는 항목 ──
func _put_mine(folder: String, item: Variant) -> void:
	DirAccess.make_dir_recursive_absolute(MINE.path_join(folder))
	var f := FileAccess.open(MINE.path_join(folder).path_join("item.json"), FileAccess.WRITE)
	f.store_string(item if item is String else JSON.stringify(item))


func _wipe(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for d in DirAccess.get_directories_at(path):
		_wipe(path.path_join(d))
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)


func _theme_item(more := {}) -> Dictionary:
	var out := {
		"schema": "seatmate.item/1", "id": "theme.judge", "kind": "theme", "version": "1.0.0", "name": "심사용 색", "summary": "시험", "released": "2026-12-22",
		"credits": [{"name": "시험", "role": "만듦"}], "license": {"name": "직접 만듦", "commercial": true, "modify": true, "redistribute": true},
		"payload": {"colors": {"accent": "#7a3b5d"}},
	}
	out.merge(more, true)
	return out


func _without(item: Dictionary, name: String) -> Dictionary:
	item.erase(name)
	return item


func _nav(place: String) -> Button:
	for b: Node in demo.view._nav_box.find_children("*", "Button", true, false):
		if b.has_meta(&"place") and b.get_meta(&"place") == place:
			return b
	return null


func _texts(under: Node) -> Array[String]:
	var out: Array[String] = []
	for n: Node in under.find_children("*", "Control", true, false):
		if (n is Label or n is Button) and n.text != "":
			out.append(n.text)
	return out


func _find_button(under: Node, text: String) -> Button:
	for b: Node in under.find_children("*", "Button", true, false):
		if b.text == text:
			return b
	return null


# 파일 이름, 주소, 칸 이름처럼 만드는 사람만 아는 글
func _dev_words(text: String) -> bool:
	var re := RegEx.create_from_string("[a-z_]{3,}|[A-Za-z]:[/\\\\]|://|/")
	return re.search(text) != null


func test_clean_start_has_no_broken_menu() -> void:
	_wipe(MINE)
	var v := await _open()
	demo.market._user_root = MINE
	demo.market.rescan()
	await process_frame
	ok(demo.market.catalog.problems.is_empty(), "함께 온 항목에 문제가 없다")
	ok(_nav("@broken") == null, "처음 켰을 때 메뉴에 '문제 있는 항목'이 없다")
	# 함께 온 항목이 깨져도 사용자가 고칠 수 없으니 화면에는 나오지 않는다
	demo.market.catalog.problems.append(Validator.check(_theme_item({"id": "theme.lost", "thumbnail": "none.png"}), "res://modules/market/items/theme/fir"))
	v._draw_nav()
	ok(demo.market.catalog.problems.size() == 1 and _nav("@broken") == null, "함께 온 항목의 문제는 메뉴에 세지 않는다")


func test_my_broken_items_in_plain_words() -> void:
	_wipe(MINE)
	_put_mine("theme/judge", _without(_theme_item(), "kind"))
	_put_mine("coat", _theme_item({"id": "outfit.coat", "kind": "outfit", "name": "겨울 코트", "thumbnail": "thumb.png", "payload": {"fits": ["*"], "scene": "coat.tscn"}}))
	_put_mine("torn", '{\n "schema": "seatmate.item/1",\n "id": "outfit.x"\n "kind": "outfit" }')
	_put_mine("twin", _theme_item({"id": "theme.fir", "name": "내 전나무"}))
	_put_mine("odd", _theme_item({"id": "theme.odd", "name": "", "requires": 3, "license": {"name": "", "commercial": 1}}))
	for scale: float in [1.0, 1.5]:
		var v := await _open(Vector2i(1280, 720), {}, {"scale": scale})
		demo.market._user_root = MINE
		demo.market.rescan()
		await process_frame
		var menu := _nav("@broken")
		ok(menu != null and menu.accessibility_description == "5개", "직접 넣은 것의 문제는 메뉴에 수와 함께 나온다")
		menu.grab_focus() # 글자가 크면 메뉴를 내려야 보인다
		await process_frame
		await _click(menu)
		ok(v.place == "@broken", "누르면 문제 있는 항목으로 간다")
		var said := _texts(v._page)
		var bad := said.filter(func(t: String) -> bool: return _dev_words(t.replace("‘judge’ 폴더", "").replace("‘coat’ 폴더", "").replace("‘torn’ 폴더", "").replace("‘twin’ 폴더", "").replace("‘odd’ 폴더", "")))
		ok(bad.is_empty(), "%d%% 파일 이름, 주소, 칸 이름이 화면에 없다 %s" % [scale * 100, bad])
		for words: String in ["심사용 색", "겨울 코트", "‘torn’ 폴더", "‘odd’ 폴더", View.TROUBLE.kind, View.TROUBLE.thumbnail, View.TROUBLE["payload.scene"], View.TROUBLE[""], View.TWIN, View.TROUBLE.name, View.TROUBLE.license, View.OTHER]:
			ok(words in said, "%d%% 이렇게 말한다: %s" % [scale * 100, words])
		ok(said.count("폴더 열기") == 5 and said.count("고칠 내용 복사") == 5, "폴더마다 할 수 있는 일이 있다")
		if not DisplayServer.has_feature(DisplayServer.FEATURE_CLIPBOARD): # 창을 띄워 돌릴 때 사용자의 클립보드를 덮어쓰지 않는다
			_find_button(v._page, "고칠 내용 복사").pressed.emit()
			ok(_texts(v.toasts).any(func(t: String) -> bool: return t.begins_with("복사했습니다")), "복사하면 알린다")
		var wide: Array = v._page.find_children("*", "Control", true, false).filter(func(c: Control) -> bool: return c.is_visible_in_tree() and c.get_global_rect().end.x > v.size.x + 1)
		ok(wide.is_empty(), "%d%% 화면 옆으로 나간 것이 없다 %s" % [scale * 100, wide])
		_shut()
	_wipe(MINE)


func test_fixing_a_broken_item_brings_it_back() -> void:
	_wipe(MINE)
	_put_mine("judge", _without(_theme_item(), "kind"))
	_put_mine("other", _without(_theme_item({"id": "theme.other"}), "credits"))
	var v := await _open()
	demo.market._user_root = MINE
	demo.market.rescan()
	await process_frame
	v.go("@broken")
	await process_frame
	_put_mine("judge", _theme_item())
	await _click(_find_button(v._page, "다시 찾기"))
	ok(v.place == "@broken" and demo.market.catalog.has("theme.judge"), "하나를 고치면 그것만 마켓에 나온다")
	ok("아직 고칠 항목이 1개 있습니다" in _texts(v.toasts), "남은 수를 알려 준다")
	ok(root.gui_get_focus_owner() == _find_button(v._page, "다시 찾기"), "초점은 '다시 찾기'에 남는다")
	_put_mine("other", _theme_item({"id": "theme.other"}))
	await _key(KEY_ENTER)
	ok(v.place == "" and _nav("@broken") == null and _nav("").button_pressed, "모두 고치면 메뉴에서 없어지고 둘러보기로 간다")
	ok("모두 읽었습니다. 이제 마켓에 나옵니다" in _texts(v.toasts), "모두 읽었다고 알린다")
	ok(root.gui_get_focus_owner() == v._find, "초점은 찾기로 간다")
	# 고칠 것을 보다가 찾는 말을 적으면 둘러보기에서 찾는다
	_put_mine("other", "{")
	demo.market.rescan()
	v.go("@broken")
	v._find.text = "심사용"
	v._find.text_changed.emit(v._find.text)
	await process_frame
	ok(v.place == "" and _card("theme.judge") != null, "문제 있는 항목에서 찾아도 결과가 나온다")
	_wipe(MINE)


# 말을 적어 둔 칸이 정말 있는 칸인지, 말에 만드는 사람만 아는 글이 없는지 본다
func test_trouble_words_match_the_schema() -> void:
	var known: Array = Validator.schema().properties.keys()
	for kind: String in Validator.schema()["$defs"]:
		for name: String in Validator.schema()["$defs"][kind].properties:
			known.append("payload." + name)
	for at: String in View.TROUBLE:
		ok(at == "" or at in known, "'%s'은 목록 파일에 있는 칸이다" % at)
		ok(not _dev_words(View.TROUBLE[at].replace("#a8323e", "")), "'%s'의 말이 쉽다: %s" % [at, View.TROUBLE[at]])
	await process_frame


# ── 진짜 미리보기 ──
func test_real_preview_changes_nothing() -> void:
	if not ResourceLoader.exists(VRM):
		print("  건너뜀: 캐릭터 모델이 없습니다")
		return
	var v := await _open()
	var m: Node = demo.market
	m.shelf.save()
	var ctx := demo.ctx
	ctx.store.files["theme"] = {"version": 1, "mode": "light", "scale": 1.25}
	var data: Dictionary = ctx.store.files.duplicate(true)
	var world := load(VRM) as PackedScene
	var actor := world.instantiate() # 본 앱의 하린
	root.add_child(actor)
	var was := _look_of(actor)
	var told: int = ctx.bus.sent.size()
	v.show_detail("outfit.campus")
	ok(await _shown(), "진짜 옷 미리보기가 뜬다 " + m.stage.message)
	var p: Control = m.stage.current
	ok(p.doll.wearing == "outfit.campus", "하린이 그 옷을 입고 있다")
	for c: Array in [["pose", "wave"], ["light", "night"], ["view", "face"], ["compare", true], ["compare", false]]:
		p.put(c[0], c[1])
		await process_frame
	ok(_look_of(actor) == was, "본 앱에 있는 하린의 옷과 재질은 그대로다")
	v.leave_detail()
	await process_frame
	ok(m.shelf.used("outfit") == ["outfit.cardigan"] and not m.shelf.owns("outfit.campus"), "미리보기만으로는 열거나 입지 않는다")
	var now: Dictionary = ctx.store.files.duplicate(true)
	for d: Dictionary in [data, now]: # '본 적 있음' 표시만 다르다
		d.market.erase("seen")
	ok(data == now, "저장된 것은 '본 적 있음' 말고 달라지지 않는다")
	ok(not ctx.bus.sent.slice(told).any(func(s: Array) -> bool: return s[0] in [&"market.use", &"market.unlocked"]), "밖으로 나간 소식은 미리보기를 켜고 끈 것뿐이다")
	m.stage.clear()
	ok(m.stage.held == 0, "비우면 아무것도 들고 있지 않다")
	actor.free()


func _look_of(actor: Node) -> Array:
	var out := []
	for n: MeshInstance3D in actor.find_children("*", "MeshInstance3D", true, false):
		for i in n.mesh.get_surface_count():
			var mat := n.get_active_material(i)
			out.append(mat.get_instance_id())
			if mat is ShaderMaterial:
				for name: String in ["_MainTex", "_ShadeTexture", "_Color"]:
					var x: Variant = mat.get_shader_parameter(name)
					out.append(x.get_instance_id() if x is Object else x)
	return out


func test_broken_outfit_falls_back() -> void:
	if not ResourceLoader.exists(VRM):
		return
	var v := await _open()
	var m: Node = demo.market
	var item: Dictionary = m.catalog.get_entry("outfit.campus").item.duplicate(true)
	item.id = "outfit.broken"
	item.payload.textures.Tops.albedo = "res://없는/그림.png"
	m.catalog.entries["outfit.broken"] = {"id": "outfit.broken", "kind": "outfit", "item": item, "folder": m.catalog.get_entry("outfit.campus").folder, "shipped": true, "warnings": []}
	v.show_detail("outfit.broken")
	await _until(func() -> bool: return m.stage.state in ["shown", "failed"])
	ok(m.stage.state == "failed" and m.stage.message != "" and v.detail.retry.visible, "읽지 못한 옷은 까닭과 '다시 시도'를 보인다")
	ok(m.stage.current == null, "반쯤 입은 모습을 보여 주지 않는다")
	# 뼈가 맞지 않는 옷을 입히면 처음 입던 옷으로 돌아간다
	var doll := Doll.new()
	root.add_child(doll)
	ok(doll.setup(load(VRM), false) == "", "캐릭터를 세운다")
	var plain := _look_of(doll)
	var wrong := doll.dress({"id": "outfit.odd", "folder": "res://", "item": {"payload": {"textures": {"NoSuchSlot": {"albedo": "res://icon.png"}}}}}, {})
	ok(wrong != "" and doll.wearing == "" and _look_of(doll) == plain, "맞지 않는 옷이면 기본 옷을 그대로 입는다")
	doll.free()


func test_all_items_have_a_live_preview() -> void:
	var v := await _open()
	var m: Node = demo.market
	for id: String in m.catalog.entries.keys():
		v.show_detail(id)
		await _shown()
		var why: String = "" if m.stage.state == "shown" else m.stage.message
		var allowed: bool = m.catalog.get_entry(id).kind == "voice" # 화면 없는 시험에서는 윈도우 음성을 쓸 수 없다
		ok(why == "" or allowed, "%s 미리보기가 뜬다 %s" % [id, why])
		ok(m.stage.held <= int(m.config.preview.total_mb * 1048576.0), "%s 뒤에도 크기 한도 안이다 (%.0fMB)" % [id, m.stage.held / 1048576.0])
	print("  미리보기 최대 %.0fMB, 그림 %.0fMB" % [m.stage.peak / 1048576.0, m.thumbs.held / 1048576.0])
	v.leave_detail()
	await process_frame


func test_leave_while_loading() -> void:
	var v := await _open()
	var m: Node = demo.market
	for i in 6: # 빠르게 넘겨 본다
		v.show_detail(["outfit.campus", "outfit.office", "character.harin"][i % 3])
		await process_frame
	v.leave_detail()
	ok(m.stage.current == null and m.stage.state == "empty", "떠나면 부르던 미리보기를 버린다")
	ok(await _until(func() -> bool: return m.loader.waiting() == 0), "부르던 파일도 모두 거둔다")
	ok(m.stage.kept() <= int(m.config.preview.keep), "남겨 두는 것은 %d개까지다" % int(m.config.preview.keep))


# ── 색 ──
func test_theme_contrast() -> void:
	await _open()
	for e: Dictionary in demo.market.catalog.query({"kind": "theme"}):
		for dark in [false, true]:
			var t := ThemePreview.make_theme(e.item, dark, 1.0)
			for p: Array in [["text", "bg"], ["text", "surface"], ["muted", "bg"], ["muted", "surface"], ["on_accent", "accent"], ["accent_text", "accent_soft"], ["accent_text", "surface"], ["harin", "surface"]]:
				var r := _contrast(t.get_color(p[0], "Seat"), t.get_color(p[1], "Seat"))
				ok(r >= 4.5, "%s %s: %s 위의 %s 대비 %.1f" % [e.item.name, "어둡게" if dark else "밝게", p[1], p[0], r])


static func _contrast(a: Color, b: Color) -> float:
	var x := a.srgb_to_linear().get_luminance() + 0.05
	var y := b.srgb_to_linear().get_luminance() + 0.05
	return maxf(x, y) / minf(x, y)

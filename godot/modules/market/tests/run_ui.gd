extends SceneTree
## 화면을 진짜 입력(마우스, 펜, 키보드)으로 눌러 보고, 진짜 캐릭터로 미리보기를 띄워 본다.
## godot_console --headless --path modules/market/dev -s res://modules/market/tests/run_ui.gd
## 실패하면 1로 끝난다.

const Fake := preload("fake_ctx.gd")
const Demo := preload("../demo.gd")
const Doll := preload("../preview/doll.gd")
const ThemePreview := preload("../preview/theme_preview.gd")
const VRM := "res://assets/character/character.vrm"

var passed := 0
var broken: Array[String] = []
var demo: Demo


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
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
func _open(size := Vector2i(1280, 720), settings := {}) -> Control:
	root.size = size
	demo = Demo.new()
	demo.ctx = Fake.make("2026-12-22 10:00")
	demo.ctx.settings = {"market": settings}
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


func _key(code: Key, ctrl := false) -> void:
	for down in [true, false]:
		var ev := InputEventKey.new()
		ev.keycode = code
		ev.physical_keycode = code
		ev.pressed = down
		ev.ctrl_pressed = ctrl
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


func _in_scroll(n: Node) -> bool:
	while n:
		if n is ScrollContainer:
			return true
		n = n.get_parent()
	return false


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

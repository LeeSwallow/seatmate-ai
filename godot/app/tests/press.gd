extends SceneTree
## 단추와 물건을 눌러 본다. 마우스 누름을 엔진에 그대로 넣으므로, 가려지거나 이어지지 않은 단추는 여기서 드러난다.
##   godot --headless --path godot -s res://app/tests/press.gd [-- part=look|pet|panels|focus phone]
##   사진도 찍으려면 창을 띄운다: --headless를 빼고 out=폴더. 진짜 마우스가 창 위에 있으면 시험이 틀릴 수 있다
const Ctx := preload("../scripts/core/ctx.gd")
const Reach := preload("../scripts/stage/reach.gd")
const Platform := preload("res://modules/platform/platform.gd")

var main: Node3D
var out := ""
var bad := 0
var count := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var part := ""
	var tall := 1080.0 / 1920.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.trim_prefix("out=")
		elif a.begins_with("part="):
			part = a.trim_prefix("part=")
		elif a == "phone":
			Platform.pretend(Platform.pick("Android"))
			tall = 1080.0 / 2340.0
	if DisplayServer.get_name() == "headless":
		Engine.time_scale = 3.0
		root.size = Vector2i(roundi(1080 / tall), 1080) # 창이 없으면 정사각형으로 시작한다
	main = load("res://app/main.tscn").instantiate()
	main.ctx = Ctx.make("user://press-%d" % Time.get_ticks_usec())
	root.add_child(main)
	await wait(1.5)
	for one: Array in [["look", _look], ["pet", _pet], ["panels", _panels], ["focus", _focus]]:
		if part in ["", one[0]]:
			await one[1].call()
	main.voice.stop()
	await wait(0.3) # 소리를 놓는 것은 소리 쪽 일꾼이 한다
	main.free()
	await process_frame
	print("눌러 보기 %d개 중 %d개 틀림" % [count, bad])
	quit(1 if bad else 0)


func ok(yes: bool, what: String) -> void:
	count += 1
	if not yes:
		bad += 1
		printerr("  틀림: ", what)


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func snap(name: String) -> void:
	if out == "":
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out.path_join(name + ".png"))


func move(at: Vector2, by := Vector2.ZERO, held := false) -> void:
	var e := InputEventMouseMotion.new()
	e.position = root.get_final_transform() * at
	e.global_position = e.position
	e.relative = root.get_final_transform().basis_xform(by)
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if held else 0
	Input.parse_input_event(e)
	await process_frame


func button(at: Vector2, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
	e.pressed = down
	e.position = root.get_final_transform() * at
	e.global_position = e.position
	Input.parse_input_event(e)
	await process_frame


func click(at: Vector2) -> void:
	await move(at)
	await button(at, true)
	await button(at, false)
	await process_frame


func tap(node: Control) -> void:
	await click(node.get_global_rect().get_center())


func key(code: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await process_frame


func bone(name: String, up := 0.0) -> Vector2:
	return Reach.spot(main.rig, main.harin.skeleton, name, up)


func _look() -> void:
	await wait(1.0)
	await snap("01_seat")
	for name: String in main.hud.dock:
		var b: Button = main.hud.dock[name]
		ok(b.is_visible_in_tree() and root.get_visible_rect().encloses(b.get_global_rect()), "버튼이 화면 안에 있다: " + b.text)
	for shot: String in ["hers", "window", "close", "monitor"]:
		var b: Button = main.hud.spots[shot].button
		ok(b.visible, "이름표가 보인다: %s (화면 %s, 자리 %s)" % [b.text, main.hud.room(), main.rig.unproject_position(main.hud.spots[shot].at.call())])
		await tap(b)
		ok(main.rig.shot == shot, "이름표를 누르면 들여다본다: %s → %s" % [b.text, main.rig.shot])
		await wait(1.6)
		await snap("02_" + shot)
		await tap(main.hud._home)
		ok(main.rig.shot == "seat", "돌아가기를 누르면 자리로 온다")
		await wait(1.4)
	# 이름표가 아니라 물건을 바로 누른다
	await click(main.rig.unproject_position(main.hers.world_of(Vector2(1100, 760))))
	ok(main.rig.shot == "hers", "하린의 태블릿을 바로 누른다")
	await key(KEY_ESCAPE)
	ok(main.rig.shot == "seat", "Esc로 돌아온다")
	await wait(1.4)
	await key(KEY_M)
	ok(main.rig.shot == "monitor", "M으로 내 태블릿을 본다")
	await wait(1.6)
	var t: SubViewport = main.mine
	var at := func(node: Control) -> Vector2: return main.rig.unproject_position(t.world_of(node.get_global_rect().get_center()))
	await click(at.call(t.entry))
	ok(t.entry.has_focus(), "태블릿의 할 일 칸에 초점이 간다")
	for letter in "내일 3시 세미나 준비":
		var e := InputEventKey.new()
		e.unicode = letter.unicode_at(0)
		e.pressed = true
		Input.parse_input_event(e)
		await process_frame
	await key(KEY_ENTER)
	ok(main.modules.tasks.book.tasks.size() == 1, "적은 일이 할 일 장부에 들어간다")
	main.modules.tasks.book.add("논문 서론 쓰기", { state = "next" })
	await wait(0.2)
	await click(at.call(t.tasks.get_child(0)))
	await wait(0.2)
	ok(main.modules.tasks.book.tasks.any(func(one: Dictionary) -> bool: return one.done != null), "표시하면 끝낸 일이 된다")
	await snap("03_tablet")
	await click(at.call(t.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "마켓")[0]))
	ok(main.panels.current == "market", "태블릿의 마켓 단추가 마켓을 연다")
	main.panels.close()
	main.look_from("seat")
	await wait(1.6)


func _pet() -> void:
	var clock := [0.0]
	main.petting.now = func() -> float: return clock[0]
	var said: Array = []
	main.petting.reacted.connect(func(w: String) -> void: said.append(w))
	var head := bone("Head", 0.1)
	await move(head)
	await wait(0.1)
	if DisplayServer.get_name() == "headless" and not main.petting.touch_only: # 창이 있으면 진짜 마우스의 자리를 읽는다
		ok(main.petting._hand.visible, "머리 위에서 손이 나타난다")
	main.petting.close = 1.0
	await button(head, true)
	ok(main.petting.petting() and main.harin.pet_press == 1.0, "머리를 누르면 손을 얹는다")
	var spot := head
	for turn in 12:
		for step in 6:
			var by := Vector2(14 if turn % 2 else -14, 0)
			spot += by
			await move(spot, by, true)
		clock[0] += 0.25
	await wait(0.4)
	await snap("04_petting")
	ok(said == ["headpat"], "문지르면 한 번 반응한다: %s" % [said])
	ok(main.harin._calm > 0.8 and main.harin._face.blink > 0.3 or main.harin.emotion != "neutral", "편안해진다(%.2f)" % main.harin._calm)
	await button(spot, false)
	ok(not main.petting.petting() and main.harin.pet_press == 0.0, "떼면 손을 거둔다")
	for i in 3:
		clock[0] += 3.0
		await click(bone("LeftEye", -0.05))
	ok(said == ["headpat", "cheek", "cheek", "cheekMad"], "볼을 거듭 찌르면 발끈한다: %s" % [said])
	clock[0] += 3.0
	await wait(1.0)
	var shoulder := bone("RightUpperArm")
	await click(shoulder)
	ok(said[-1] == "poke", "어깨를 두드린다: %s" % said[-1])
	await wait(0.4)
	ok(main.voice.playing and main.line.text != "", "손길에 소리와 글로 대답한다: " + main.line.text)
	clock[0] += 3.0
	main.petting.touch("refuse")
	clock[0] += 30.0
	ok(not main.petting.touch("headpat"), "싫다고 한 뒤에는 받지 않는다")
	clock[0] += 31.0
	ok(main.petting.touch("headpat"), "1분이 지나면 다시 받는다")
	main.speech.hush()


func _panels() -> void:
	for name: String in ["tasks", "notes", "market", "minigames"]:
		await tap(main.hud.dock[name])
		ok(main.panels.current == name and main.panels.view.is_visible_in_tree(), "버튼이 연다: " + name)
		await wait(1.2)
		await snap("05_" + name)
		if name == "market":
			main.modules.market.open("theme.moss")
			main.modules.market.use("theme.moss")
			await wait(0.4)
			await snap("06_market_moss")
			ok(main._over.theme.get_color("accent", "Seat").to_html(false) == "2c6b4f", "마켓에서 고른 테마가 화면에 입혀진다")
			main.modules.market.open("outfit.varsity-jacket")
			main.modules.market.use("outfit.varsity-jacket")
			await wait(1.5)
			ok(main.modules.wardrobe.wearing == "outfit.varsity-jacket", "마켓에서 고른 옷을 입는다: " + main.modules.wardrobe.wearing)
			main.panels.view.show_detail("outfit.cardigan")
			await wait(2.5)
			await snap("07_market_cardigan")
			await key(KEY_ESCAPE)
			ok(main.panels.current == "market", "Esc 한 번은 자세히 보기만 닫는다")
		await key(KEY_ESCAPE)
		await wait(0.2)
		ok(main.panels.current == "", "Esc로 닫힌다: " + name)
	await wait(0.6)
	await snap("08_jacket")
	main.ctx.bus.publish(&"minigame.start", { id = "cans", seed = 3, difficulty = 1 })
	await wait(0.8)
	ok(main.panels.current == "minigames" and not main.modules.minigames.run.is_empty(), "게임이 바로 열린다")
	await snap("09_game")
	main.panels.close()
	await tap(main.hud.dock.settings)
	await wait(0.6)
	ok(is_instance_valid(main._sheet), "설정이 열린다")
	main._sheet.close()
	await wait(0.4)


func _focus() -> void:
	await tap(main.hud._length)
	ok(main.session.length == 50, "시간 단추로 길이를 바꾼다: %d분" % main.session.length)
	await tap(main.hud._go)
	await create_timer(1.3, true, false, true).timeout # 시계는 빨리 감지 않는다
	ok(main.session.mode == "focus" and main.harin.activity.at(["working", "answering"]) and main.session.clock().begins_with("49:"), "집중을 시작하면 시계가 줄어든다: " + main.session.clock())
	await snap("10_focus")
	await tap(main.hud._go)
	ok(main.session.mode == "idle", "멈춘다")

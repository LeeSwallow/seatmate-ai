extends SceneTree
## 본 앱과 모듈이 이어졌는지 본다. 창 없이 돈다. 하나라도 틀리면 1로 끝난다.
##   godot --headless --path godot -s res://app/tests/host.gd   (사용자 폴더를 따로 준다. node scripts/godot.ts test host가 대신 한다)

const Ctx := preload("../scripts/core/ctx.gd")
const Speech := preload("../scripts/ui/speech.gd")
const Stroke := preload("../scripts/character/stroke.gd")
const Data := preload("../scripts/core/data.gd")
const Platform := preload("res://modules/platform/platform.gd")

var _bad := 0
var _count := 0
var main: Node3D


func ok(yes: bool, what: String) -> void:
	_count += 1
	if not yes:
		_bad += 1
		printerr("  틀림: ", what)


func _initialize() -> void:
	_run.call_deferred()


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout


func _run() -> void:
	_store()
	_bus()
	_strokes()
	main = load("res://app/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await _talk()
	await _voice()
	await _back()
	_quality()
	await _keeps()
	main.free()
	await _phone()
	print("본 앱 연결 시험 %d개 중 %d개 틀림" % [_count, _bad])
	quit(1 if _bad else 0)


func _store() -> void:
	var store := Ctx.Store.new("user://host-test")
	store.write("a", { version = 1, text = "한글" })
	ok(store.read("a").text == "한글" and store.read("없음") == {}, "쓰고 읽고, 없으면 빈 사전")
	ok(DirAccess.get_files_at("user://host-test") == PackedStringArray(["a.json"]), "쓰던 임시 파일을 남기지 않는다")
	for broken in ["{\"a\":", "[1,2]", ""]:
		FileAccess.open("user://host-test/b.json", FileAccess.WRITE).store_string(broken)
		ok(store.read("b") == {}, "망가진 파일은 빈 사전: " + broken)


func _bus() -> void:
	var bus := Ctx.Bus.new()
	var seen: Array = []
	var second := func(_d: Dictionary) -> void: seen.append(2)
	var first := func(_d: Dictionary) -> void:
		seen.append(1)
		bus.unsubscribe(&"x", second)
	bus.subscribe(&"x", first)
	bus.subscribe(&"x", second)
	bus.publish(&"x", {})
	bus.publish(&"x", {})
	bus.publish(&"모름", {})
	ok(seen == [1, 2, 1], "듣다가 그만 들어도 나머지가 빠지지 않는다")


# 대화는 글만 나온다
func _talk() -> void:
	ok(main.modules.keys() == Array(main.MODULES), "모듈이 모두 붙는다: %s" % [main.modules.keys()])
	main.hud.asked.emit("안녕")
	await wait(0.4)
	ok(main.line.text not in ["", "…"] and main.hud._bubble.visible, "말을 걸면 대답이 보인다")
	ok(not main.voice.playing and main.harin.fake_talk and main.harin.activity.at(["talking", "answering"]), "대화는 소리 없이 입만 움직인다")
	main.hud.asked.emit("죽고 싶어")
	await wait(0.4)
	ok(main.hud._help.visible and main.line.text.contains("109"), "위험한 말에는 109를 알려 준다")
	main.speech.hush()
	ok(not main.harin.fake_talk, "말을 그치면 입도 멈춘다")


# 정해진 문구만 소리가 나고, 끄면 나지 않는다
func _voice() -> void:
	main.cue("arrive")
	await wait(0.3)
	ok(main.voice.playing and main.voice.stream.resource_path.contains("/voice/clips/") and not main.harin.fake_talk, "앉으면 인사를 소리로 한다")
	main.ctx.bus.publish(&"settings.set", { voice = { on = false } })
	ok(not main.voice.playing, "목소리를 끄면 바로 그친다")
	main.speech.hush()
	main.cue("start")
	await wait(0.3)
	ok(not main.voice.playing and main.line.text != "" and main.harin.fake_talk, "꺼도 글은 나온다")
	main.ctx.bus.publish(&"settings.set", { voice = { on = true, volume = 0.5 } })
	ok(is_equal_approx(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("VoiceOut")), linear_to_db(0.5)), "크기가 바뀐다")
	ok(AudioServer.get_bus_volume_db(AudioServer.get_bus_index("Voice")) == 0.0, "입 모양을 재는 자리의 크기는 그대로다")
	main.speech.hush()
	main.mine.start.pressed.emit()
	await wait(0.3)
	ok(main.harin.activity.at(["working", "answering"]) and main.voice.playing, "집중을 시작하면 일하고 한마디 한다")
	main.mine.start.pressed.emit()
	for i in 20:
		main.speech.say({ text = "말 %d" % i })
	ok(main.speech._waiting.size() <= Speech.MOST, "밀린 말이 끝없이 쌓이지 않는다")
	main.speech.hush()


# Android의 뒤로 가기: 설정, 도움말, 시점 순서로 닫힌다
func _back() -> void:
	main.open_settings()
	main.look_from("monitor")
	ok(is_instance_valid(main._sheet) and main.hud._help.visible and not main.hud._bar.visible, "설정이 열리고, 태블릿을 볼 때는 말 거는 칸을 숨긴다")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	await wait(0.6)
	ok(not is_instance_valid(main._sheet) and main.hud._help.visible, "설정부터 닫힌다")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(not main.hud._help.visible and main.rig.shot == "monitor", "다음은 도움말")
	var rig: Camera3D = main.rig
	ok(rig.lift_for(0.8, 0.0) == 0.0 and rig.lift_for(0.1, 0.6) == 0.0 and is_equal_approx(rig.lift_for(0.8, 0.6), 0.58), "자판이 가린 줄만 올린다")
	await wait(1.5)
	main.mine.entry.grab_focus()
	var before: float = rig.unproject_position(main.mine.typing_at()).y / root.get_visible_rect().size.y
	rig.set_process(false)
	rig.v_offset = -0.3 * rig._tall()
	ok(absf(before - rig.unproject_position(main.mine.typing_at()).y / root.get_visible_rect().size.y - 0.3) < 0.03 and is_equal_approx(rig.lifted(), 0.3), "화면의 0.3만큼 올라간다")
	rig.set_process(true)
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(main.rig.shot == "seat" and main.hud._bar.visible, "다음은 자리로")
	main.open("market")
	main.panels.view.show_detail("theme.moss")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(main.panels.current == "market" and main.panels.view.detail == null, "마켓에서는 자세히 보기부터 물러난다")
	main.notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	ok(main.panels.current == "", "그다음에 마켓을 닫는다")


# 웹 tests/rub.test.ts와 tests/comfort.test.ts에서 옮겼다
func _strokes() -> void:
	var rub := func(moves: Array, steps := 10) -> int:
		var r := Stroke.Rub.new(24.0)
		for by: Vector2 in moves:
			for i in steps:
				r.move(by / steps)
		return r.strokes
	ok(rub.call([Vector2(300, 0)]) == 0, "한 방향으로만 끌면 쓰다듬은 것이 아니다")
	ok(rub.call([Vector2(60, 0), Vector2(-60, 0), Vector2(60, 0), Vector2(-60, 0)]) == 3, "방향을 바꿔 가며 문지르면 횟수를 센다")
	ok(rub.call([Vector2(0, 50), Vector2(0, -50), Vector2(0, 50)]) == 2, "위아래로 쓸어도 센다")
	ok(rub.call(range(40).map(func(i: int) -> Vector2: return Vector2(3 if i % 2 else -3, 0)), 1) == 0, "손이 떨리는 정도로는 세지 않는다")
	ok(rub.call([Vector2(30, 0), Vector2(-2, 0), Vector2(30, 0), Vector2(-60, 0)], 1) == 1, "쓸다가 조금 흔들려도 한 번이다")
	var after := func(close: float, times: int) -> float:
		var c := Stroke.Comfort.new()
		var v := 0.0
		for i in times:
			v = c.stroke(close, i * 0.25)
		return v
	ok(is_equal_approx(after.call(0.0, 40), Data.of("motion").PET.shy) and Stroke.melt(after.call(0.0, 40)) == 0.0, "처음 만난 사이에서는 조금만 편안해지고 눈을 감지 않는다")
	ok(is_equal_approx(after.call(1.0, 40), 1.0) and after.call(1.0, 2) > after.call(0.34, 2), "가까울수록 빨리, 끝까지 마음을 놓는다")
	var c := Stroke.Comfort.new()
	for i in 40:
		c.stroke(1.0, 0.0)
	ok(c.at(60.0) == 1.0, "손을 얹은 채 멈춰 있으면 줄지 않는다")
	c.leave(60.0)
	ok(c.at(61.0) < 1.0 and c.at(61.0) > 0.0 and c.at(70.0) == 0.0, "손을 떼면 천천히 가라앉는다")


class Later extends Ctx.Clock:
	var ahead := 0.0
	func now_unix() -> float:
		return super() + ahead


# 껐다 켜도 할 일, 집중, 옷, 테마, 일지가 이어진다
func _keeps() -> void:
	main.session.stop()
	main.ctx.bus.publish(&"task.request", { action = "add", text = "논문 서론 쓰기", by = "user" })
	var id: String = main.modules.tasks.book.tasks[-1].id
	main.modules.tasks.focus_on(id, 25)
	ok(main.session.mode == "focus" and main.session.task_id == id and main.session.minutes == 25, "할 일에서 바로 집중을 시작한다")
	ok(main._open_tasks() == ["논문 서론 쓰기"], "하린이 끝내지 않은 일을 안다")
	main.open("minigames")
	main.ctx.bus.publish(&"minigame.start", { id = "cans" })
	ok(main.modules.minigames.run.is_empty() and main.hud._note.visible, "집중하는 동안에는 게임을 열지 않고 까닭을 알린다")
	main.panels.close()
	main.modules.market.open("theme.moss")
	main.modules.market.use("theme.moss")
	main.modules.market.open("outfit.office")
	main.modules.market.use("outfit.office")
	main.mine.memo.text = "오늘은 서론을 썼다"
	main.mine.memo.text_changed.emit()
	for i in 100:
		if main.modules.wardrobe.wearing == "outfit.office":
			break
		await wait(0.05)
	ok(main.modules.wardrobe.wearing == "outfit.office", "마켓에서 고른 옷을 입는다")
	main.free()

	main = load("res://app/main.tscn").instantiate()
	var clock := Later.new()
	main.ctx.clock = clock
	root.add_child(main)
	await process_frame
	ok(main.session.mode == "focus" and main.session.left() > 24 * 60 and main.harin.activity.at(["working", "answering"]), "껐다 켜도 집중이 이어진다")
	ok(main._over.theme.get_color("accent", "Seat").to_html(false) == "2c6b4f", "고른 테마가 남는다")
	ok(main.mine.memo.text == "오늘은 서론을 썼다", "일지가 남는다")
	await wait(0.8)
	ok(main.modules.wardrobe.wearing == "outfit.office", "고른 옷이 남는다: " + main.modules.wardrobe.wearing)
	ok(main.mine.tasks.get_child_count() == 1 and main.mine.tasks.get_child(0).text == "논문 서론 쓰기", "할 일이 태블릿에 남는다")
	clock.ahead = 25 * 60.0
	await wait(0.3)
	ok(main.session.mode == "rest" and main.session.total == 25 and main.session.affection == 10, "시간이 다 되면 쉬는 시간이 되고 사이가 가까워진다")
	ok(int(main.modules.tasks.book.find(id).focus.size()) == 1, "집중한 시간이 그 할 일에 적힌다")
	clock.ahead += 5 * 60.0
	await wait(0.3)
	ok(main.session.mode == "idle", "쉬는 시간도 끝난다")
	main.speech.hush()
	await wait(0.2)


func _quality() -> void:
	main.ctx.bus.publish(&"settings.set", { view = { quality = "low" } })
	ok(main.get_viewport().msaa_3d == Viewport.MSAA_2X and not main.on.dof, "낮음은 무거운 효과를 끈다")
	main.ctx.bus.publish(&"settings.set", { view = { quality = "high" } })
	ok(main.get_viewport().msaa_3d == Viewport.MSAA_4X and main.on.dof and main.get_viewport().scaling_3d_scale == 1.0, "높음은 줄이지 않는다")
	ok(Ctx.Store.new().read("settings").view.quality == "high", "설정이 저장된다")


func _phone() -> void:
	Platform.pretend(Platform.pick("Android"))
	main = load("res://app/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	ok(main.hud.compact and main.voice.bus == &"Voice", "휴대폰에서는 버튼이 크고 말풍선이 낮다")
	main.free()
	Platform.pretend(null)

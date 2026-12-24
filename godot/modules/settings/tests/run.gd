extends SceneTree
## 설정 시험. 값을 지키는 것과, 화면에서 누른 것이 저장되는 것을 본다. 하나라도 틀리면 1로 끝난다.

const Module := preload("../settings_module.gd")
const View := preload("../ui/settings_view.gd")
const Claude := preload("../../chat/providers/claude.gd")
const Chat := preload("../../chat/chat_module.gd")
const Platform := preload("../../platform/platform.gd")
const Theme_ := preload("../../theme/theme_builder.gd")
const Fake := preload("../../theme/tests/fake_ctx.gd")

var _bad := 0
var _count := 0


func ok(yes: bool, what: String) -> void:
	_count += 1
	if not yes:
		_bad += 1
		printerr("  틀림: ", what)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_values()
	await _screen()
	print("설정 시험 %d개 중 %d개 틀림" % [_count, _bad])
	quit(1 if _bad else 0)


func _values() -> void:
	ok(Module.clean({}).chat.provider == "scripted" and Module.clean({}).voice.on, "처음에는 AI를 쓰지 않고 목소리는 켜져 있다")
	var odd := Module.clean({ version = 9, chat = { provider = "모름", local_url = 3, extra = 1 }, voice = { on = "네", volume = 7 }, view = 5, later = { a = 1 } })
	ok(odd.chat.provider == "scripted" and odd.chat.local_url == Module.DEFAULTS.chat.local_url and odd.voice.on and odd.voice.volume == 1.0 and odd.view.quality == "auto", "이상한 값은 기본값으로")
	ok(odd.later == { a = 1 } and odd.chat.extra == 1 and odd.version == 9, "모르는 값은 버리지 않는다")
	ok(Module.clean({ voice = { volume = NAN } }).voice.volume == 0.8, "숫자가 아닌 숫자")
	for name: String in Module.CHOICES["chat.provider"]:
		ok(Chat.PROVIDERS.has(name) and View.ABOUT.has(name), "고를 수 있는 것은 모두 있다: " + name)
	ok(Module.CHOICES["chat.claude_model"] == Array(Claude.MODELS) and View.MODELS.keys() == Array(Claude.MODELS), "모델 목록이 서로 같다")
	var ctx := Fake.make()
	var module := Module.new()
	module.setup(ctx)
	var seen: Dictionary = ctx.settings
	ctx.bus.publish(&"settings.set", { voice = { on = false }, 엉뚱 = 3, chat = 5 })
	ok(not seen.voice.on and seen.voice.volume == 0.8 and ctx.store.read("settings").voice.on == false, "준 칸만 바꾸고 저장하고 함께 본다")
	var count: int = ctx.bus.sent.size()
	ctx.bus.publish(&"settings.set", { voice = { on = false } })
	ok(ctx.bus.sent.size() == count + 1, "바뀐 것이 없으면 알리지 않는다")
	module.teardown()
	var again := Module.new()
	again.setup(ctx)
	ok(not again.values.voice.on, "다시 켜도 그대로다")
	again.teardown()
	module.free()
	again.free()


func _screen() -> void:
	var ctx := Fake.make()
	var module := Module.new()
	module.setup(ctx)
	var had := Platform.Secrets.recall(View.SECRET)
	ok(had == "", "시험은 빈 사용자 폴더에서 돈다")
	if had: # 진짜 열쇠를 지우지 않는다
		return
	var view := View.new()
	view.theme = Theme_.build({ dark = false, contrast = false, scale = 1.0, motion = false })
	root.add_child(view.start(ctx))
	await process_frame
	ok(not view._local.visible and not view._claude.visible, "AI를 끄면 묻는 칸도 없다")
	var parts := view.find_children("*", "PanelContainer", true, false)
	parts[0].select(2)
	ok(ctx.settings.chat.provider == "claude" and view._claude.visible and not view._local.visible, "Claude를 고르면 키를 묻는다")
	view._key.text = " 비밀-열쇠 "
	view._key.text_submitted.emit(view._key.text)
	ok(Platform.Secrets.recall(View.SECRET) == "비밀-열쇠" and view._key.text == "" and view._forget.visible, "키를 따로 저장하고 칸을 비운다")
	ok(not JSON.stringify([ctx.bus.sent, ctx.store.files, ctx.settings]).contains("비밀-열쇠"), "키가 설정과 소식에 섞이지 않는다")
	ok(Claude.new().missing() == &"", "대화 모듈이 같은 자리에서 키를 읽는다")
	view._try.pressed.emit()
	ok(ctx.bus.sent[-1][0] == &"chat.test" and view._try.disabled, "연결 확인을 누른다")
	ctx.bus.publish(&"chat.tested", { ok = true, text = "연결됐어요." })
	ok(not view._try.disabled and view._result.text == "연결됐어요.", "결과를 보여 준다")
	view._forget.pressed.emit()
	ok(Platform.Secrets.recall(View.SECRET) == "" and not view._forget.visible, "키를 지운다")
	parts[0].select(1)
	var url: LineEdit = view._local.find_children("*", "LineEdit", true, false)[0]
	url.text = "http://192.168.0.7:11434"
	url.focus_exited.emit()
	ok(ctx.settings.chat.local_url == "http://192.168.0.7:11434", "주소를 적고 나가면 저장된다")
	var turn: Button = view.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.accessibility_name == "목소리")[0]
	turn.button_pressed = false
	ok(not ctx.settings.voice.on and not view._volume.visible, "목소리를 끈다")
	view.queue_free()
	await process_frame
	ctx.bus.publish(&"chat.tested", { ok = true, text = "늦은 답" })
	module.teardown()
	module.free()

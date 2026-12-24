extends SceneTree
## 목소리 시험. 하나라도 틀리면 1로 끝난다.

const Module := preload("../voice_module.gd")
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
	_clips()
	_cues()
	print("목소리 시험 %d개 중 %d개 틀림" % [_count, _bad])
	quit(1 if _bad else 0)


# 적어 둔 문구마다 소리가 진짜로 있고 길이가 글과 어울린다
func _clips() -> void:
	var voiced := 0
	for p: Dictionary in Module.TABLE.data.phrases:
		var path := Module.clip_of(p)
		if path == "":
			ok(p.place == "office", "대학교 문구인데 소리가 없다: " + p.id)
			continue
		voiced += 1
		var sound := load(path) as AudioStream
		ok(sound != null, "읽히지 않는 소리: " + path)
		if sound:
			var words := 0
			for i in (p.text as String).length():
				words += 1 if (p.text as String).unicode_at(i) in range(0xAC00, 0xD7A4) else 0
			var each := sound.get_length() / words # 사람이 말하는 빠르기를 벗어나면 잘렸거나 헛소리를 한 것이다
			ok(each > 0.08 and each < 0.3, "%s 한 글자에 %.2f초" % [p.id, each])
	ok(voiced >= 40, "소리가 있는 문구 %d개" % voiced)


func _cues() -> void:
	var ctx := Fake.make("2026-12-23 08:00")
	ctx.settings = { voice = { on = true } }
	var module := Module.new()
	root.add_child(module)
	module.setup(ctx)
	var said := func() -> Dictionary: return ctx.bus.sent[-1][1]
	var before := ""
	for i in 30:
		ctx.bus.publish(&"voice.cue", { when = "arrive" })
		ok(said.call().clip != "" and said.call().text != before, "소리가 있고 같은 말을 이어 하지 않는다")
		ok(not said.call().text.contains("이 시간에"), "아침에 밤 인사를 하지 않는다")
		before = said.call().text
	ctx.bus.publish(&"settings.changed", { voice = { on = false } })
	ctx.bus.publish(&"voice.cue", { when = "start" })
	ok(said.call().clip == "" and said.call().text != "", "끄면 글만 나온다")
	var count: int = ctx.bus.sent.size()
	ctx.bus.publish(&"voice.cue", { when = "없는 때" })
	ctx.bus.publish(&"voice.cue", {})
	ok(ctx.bus.sent.size() == count + 2, "모르는 때에는 조용하다")
	ctx.clock.put("2026-12-23 23:00")
	ok(Module.time_of_day(ctx.clock.now_unix()) == "night", "밤")
	for level in [1, 4]:
		var one := module.pick("headpat", "campus", level, ctx.clock.now_unix())
		ok(one.level.has(float(level)), "사이에 맞는 말을 고른다")
	module.teardown()
	ctx.bus.publish(&"voice.cue", { when = "start" })
	ok(ctx.bus.sent[-1][0] == &"voice.cue", "끈 뒤에는 말하지 않는다")
	module.free()

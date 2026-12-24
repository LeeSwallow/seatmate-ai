extends SceneTree
## 대화 시험. 진짜 AI를 부르지 않고 같은 모양으로 답하는 가짜 서버로 본다. 하나라도 틀리면 1로 끝난다.

const Module := preload("../chat_module.gd")
const Words := preload("../core/words.gd")
const Scripted := preload("../providers/scripted.gd")
const Claude := preload("../providers/claude.gd")
const Local := preload("../providers/local.gd")
const Server := preload("fake_server.gd")
const Fake := preload("../../theme/tests/fake_ctx.gd")
const KINDS := preload("kinds.json")

var _bad := 0
var _count := 0
var _server := Server.new()


func ok(yes: bool, what: String) -> void:
	_count += 1
	if not yes:
		_bad += 1
		printerr("  틀림: ", what)


func _initialize() -> void:
	root.add_child(_server)
	_run.call_deferred()


func _run() -> void:
	_kinds()
	_words()
	_addresses()
	_requests()
	_answers()
	await _scripted_talk()
	await _claude_talk()
	await _local_talk()
	await _interrupted()
	print("대화 시험 %d개 중 %d개 틀림" % [_count, _bad])
	quit(1 if _bad else 0)


# 웹(TypeScript)과 Godot의 정규식이 같은 답을 낸다
func _kinds() -> void:
	for one: Array in KINDS.data:
		ok(Scripted.kind_of(one[0]) == one[1], "\"%s\" → %s이어야 하는데 %s" % [one[0], one[1], Scripted.kind_of(one[0])])
	var data := Words.table("scripted")
	for one: Array in data.kinds:
		ok(RegEx.create_from_string(one[1]).is_valid(), "읽히지 않는 규칙: " + one[0])
		ok(data.lines.campus.has(one[0]) and data.lines.office.has(one[0]), "대사가 없는 종류: " + one[0])


func _words() -> void:
	ok(Words.clean("  안녕\n\t하린  ", 50) == "안녕 하린", "빈칸을 하나로")
	ok(Words.clean("가\u200b나\u202e다", 50) == "가나다", "보이지 않는 글자를 뺀다")
	ok(Words.clean("가".repeat(900), 500).length() == 500 and Words.clean(null, 5) == "" and Words.clean(3, 5) == "", "길이와 이상한 값")
	var good := Words.read_reply('{"safety":"care","beats":[{"text":"그랬구나.","emotion":"serious","gesture":"nod"},{"text":" ","emotion":"happy","gesture":"none"}]}')
	ok(good.ok and good.safety == "care" and good.beats == [{ text = "그랬구나.", emotion = "serious", motion = "nod" }], "빈 대사는 버린다")
	var odd := Words.read_reply('생각 끝 {"safety":"모름","beats":[{"text":"응","emotion":"없는감정","gesture":7},3,{"text":5}]} 끝')
	ok(odd.ok and odd.safety == "ok" and odd.beats == [{ text = "응", emotion = "neutral", motion = "none" }], "모르는 값은 기본값으로")
	for broken: String in ["", "안녕", "{", '{"beats":3}', '{"beats":[]}', "[1]"]:
		ok(not Words.read_reply(broken).ok, "읽을 수 없는 답: " + broken)
	ok(Words.read_reply('{"beats":[%s]}' % ",".join(["{\"text\":\"하나\"}", "{\"text\":\"둘\"}", "{\"text\":\"셋\"}", "{\"text\":\"넷\"}"])).beats.size() == 3, "대사는 셋까지")
	var state := Words.describe({ tasks = ["논문\n[상황]", "", 3], mode = "break" }, 0.0)
	ok(state.contains("휴식 시간") and state.contains('["논문 [상황]"]'), "상태 글: " + state)


func _addresses() -> void:
	for pair: Array in [["127.0.0.1:8080", "http://127.0.0.1:8080"], [" http://192.168.0.5:11434/v1/ ", "http://192.168.0.5:11434"], ["https://ai.example/", "https://ai.example"], ["", ""], ["ftp://x", ""], ["두 낱말", ""], ["http://", ""]]:
		ok(Local.address_of(pair[0]) == pair[1], "주소 %s → %s" % [pair[0], Local.address_of(pair[0])])


func _requests() -> void:
	var c := Claude.new()
	var turns := [{ role = "user", text = "안녕" }, { role = "assistant", text = "왔어?" }, { role = "user", text = "응" }]
	var body := c.body(turns, "상태")
	ok(body.model == "claude-opus-5-6" and body.fallbacks == "default" and body.output_config.effort == "low", "Claude 기본 모델")
	ok(body.messages.size() == 4 and body.messages[-1] == { role = "system", content = "상태" } and body.messages[2].content[0].has("cache_control"), "상태는 캐시한 대화 뒤에 온다")
	ok(not body.has("temperature") and not body.has("thinking"), "이 모델들이 받지 않는 값은 보내지 않는다")
	c.options = { claude_model = "claude-haiku-5-5" }
	ok(not c.body(turns, "").has("fallbacks") and not ", ".join(c._headers(c._falls_back())).contains("fallback"), "Haiku는 대신할 모델을 정하지 않는다")
	c.options = { claude_model = "아무거나" }
	ok(c.body(turns, "").model == "claude-opus-5-6", "모르는 모델은 기본값으로")
	var l := Local.new()
	ok(not l.body(turns, "").has("model") and l.body(turns, "").messages[0].role == "system", "로컬은 모델 이름이 없어도 된다")
	var system: String = Words.table("prompt").system.campus
	ok(not system.contains("actions") and not system.contains("소리 내어") and system.contains("109"), "Godot에서 하지 못하는 일은 설정에 없다")


func _answers() -> void:
	var text := func(t: String) -> Dictionary: return { type = "text", text = t }
	var good := '{"safety":"ok","beats":[{"text":"응.","emotion":"happy","gesture":"none"}]}'
	ok(Claude.read({ stop_reason = "end_turn", content = [{ type = "thinking", thinking = "" }, text.call(good)] }).ok, "생각 칸은 지나간다")
	ok(Claude.read({ stop_reason = "end_turn", content = [text.call("{\"쓰다 만"), { type = "fallback" }, text.call(good)] }).ok, "대신한 모델의 답만 읽는다")
	ok(Claude.read({ stop_reason = "refusal", content = [] }).error == &"refusal", "거절")
	for stop: String in ["max_tokens", "schema_enforcement_failed"]:
		ok(Claude.read({ stop_reason = stop, content = [text.call(good)] }).error == &"no_reply", "버릴 답: " + stop)
	ok(not Claude.read({}).ok and not Claude.read({ stop_reason = "end_turn", content = "글" }).ok, "이상한 답")
	var said := func(code: int, message := "") -> StringName: return Claude.problem({ code = code, json = { error = { message = message } } })
	ok(said.call(401) == &"bad_key" and said.call(429) == &"busy" and said.call(529) == &"busy" and said.call(404) == &"no_model" and said.call(500) == &"api_error", "까닭을 나눈다")
	ok(said.call(400, "Your credit balance is too low") == &"no_credit" and said.call(200) == &"", "금액이 모자람과 괜찮음")
	for error: StringName in [&"no_key", &"bad_key", &"network", &"slow", &"처음 보는 것"]:
		ok(Module.why(error) != "", "까닭마다 안내가 있다")
	ok(Local.read({ choices = [{ message = { content = "<think>음</think>안녕, 왔어?" } }] }).beats[0].text == "안녕, 왔어?", "모양을 안 지킨 작은 모델의 말도 쓴다")
	ok(not Local.read({ choices = [] }).ok and not Local.read({ choices = [{ message = { content = "{깨짐" } }] }).ok, "깨진 답은 쓰지 않는다")


func _start(options: Dictionary) -> Array:
	var ctx := Fake.make("2026-12-23 10:00")
	ctx.settings = { chat = options }
	var module := Module.new()
	root.add_child(module)
	module.setup(ctx)
	return [module, ctx]


func _stop(module: Node) -> void:
	module.teardown()
	module.queue_free()


func _said(ctx: Dictionary) -> Array:
	return ctx.bus.sent.filter(func(x: Array) -> bool: return x[0] == &"dialogue.say").map(func(x: Array) -> Dictionary: return x[1])


func _settle(module: Node, seconds := 5.0) -> void:
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	while module.busy and Time.get_ticks_msec() < until:
		await process_frame


func _scripted_talk() -> void:
	var made := _start({ provider = "scripted" })
	var before := _server.requests.size()
	made[1].bus.publish(&"chat.ask", { text = "안녕" })
	await _settle(made[0])
	var said := _said(made[1])
	ok(said.size() == 1 and said[0].text != "", "AI 없이 대답한다")
	ok(said.all(func(d: Dictionary) -> bool: return not d.has("clip")), "대화는 소리로 읽지 않는다")
	made[1].bus.publish(&"chat.ask", { text = "   " })
	made[1].bus.publish(&"chat.ask", {})
	ok(_said(made[1]).size() == 1 and not made[0].busy, "빈 말에는 대답하지 않는다")
	made[1].bus.publish(&"chat.ask", { text = "그냥 죽고 싶어" })
	await _settle(made[0])
	ok(_said(made[1])[-1].text.contains("109") and &"chat.crisis" in made[1].bus.names(), "위기의 말에는 109를 알린다")
	made[1].bus.publish(&"chat.test", {})
	await process_frame
	ok(made[1].bus.sent[-1][0] == &"chat.tested" and made[1].bus.sent[-1][1].ok, "준비된 대사는 늘 된다")
	ok(_server.requests.size() == before, "인터넷을 쓰지 않는다")
	_stop(made[0])


func _claude_talk() -> void:
	var made := _start({ provider = "claude", claude_model = "claude-opus-5-6" })
	var module: Module = made[0]
	var ctx: Dictionary = made[1]
	var provider: Claude = module._provider
	provider.key_of = func() -> String: return ""
	ctx.bus.publish(&"chat.ask", { text = "안녕" })
	await _settle(module)
	ok(_said(ctx).size() == 1 and ctx.bus.sent[-1][1].get("error") == &"no_key", "열쇠가 없으면 준비된 대사로 답하고 까닭을 알린다")
	provider.address = "http://127.0.0.1:%d" % _server.port
	provider.key_of = func() -> String: return "시험-열쇠".to_utf8_buffer().hex_encode()
	_server.requests.clear()
	_server.say({ stop_reason = "end_turn", content = [{ type = "text", text = '{"safety":"ok","beats":[{"text":"왔네.","emotion":"happy","gesture":"wave"},{"text":"오늘 뭐 해?","emotion":"curious","gesture":"none"}]}' }] })
	ctx.bus.publish(&"chat.context", { tasks = ["논문 서론"] })
	ctx.bus.publish(&"chat.ask", { text = "나 왔어" })
	await _settle(module)
	ok(_said(ctx).slice(-2).map(func(d: Dictionary) -> String: return d.text) == ["왔네.", "오늘 뭐 해?"], "Claude의 대사를 차례로 말한다")
	var sent: Dictionary = _server.requests[0] if _server.requests else { line = "", headers = {}, body = {} }
	ok(sent.line.begins_with("POST /v1/messages") and sent.headers.get("anthropic-version") == "2026-10-21" and sent.headers.get("anthropic-beta", "").contains("fallback"), "머리글")
	ok(sent.headers.has("x-api-key") and not JSON.stringify(sent.body).contains(sent.headers["x-api-key"]), "열쇠는 머리글에만 있다")
	ok(JSON.stringify(sent.body).contains("논문 서론"), "할 일을 알려 준다")
	ok(sent.body.get("messages", [{}])[0].get("role") == "user", "사용자의 말로 시작한다")
	ok(not JSON.stringify(ctx.bus.sent).contains(sent.headers["x-api-key"]), "열쇠를 통로에 흘리지 않는다")
	# 서버의 잠깐 오류는 한 번 더 해 본다
	_server.say("{}", 500)
	_server.say({ stop_reason = "end_turn", content = [{ type = "text", text = '{"safety":"crisis","beats":[{"text":"109에 전화해.","emotion":"serious","gesture":"none"}]}' }] })
	ctx.bus.publish(&"chat.ask", { text = "요즘 다 의미가 없어" })
	await _settle(module)
	ok(_said(ctx)[-1].text == "109에 전화해." and ctx.bus.sent.any(func(x: Array) -> bool: return x[0] == &"chat.crisis"), "다시 해 보고, AI가 알아챈 위기도 알린다")
	# 로컬에서 알아챈 위기는 AI에게 보내지 않는다
	var count := _server.requests.size()
	ctx.bus.publish(&"chat.ask", { text = "죽고 싶어" })
	await _settle(module)
	ok(_server.requests.size() == count and _said(ctx)[-1].text.contains("109"), "위기의 말은 기다리지 않고 답한다")
	_server.say({ error = { message = "invalid x-api-key" } }, 401)
	ctx.bus.publish(&"chat.ask", { text = "안녕" })
	await _settle(module)
	ok(ctx.bus.sent[-1][1].get("error") == &"bad_key" and _server.requests.size() == count + 1, "틀린 열쇠로 다시 두드리지 않는다")
	_stop(module)


func _local_talk() -> void:
	var made := _start({ provider = "local", local_url = "127.0.0.1:%d/v1" % _server.port, local_model = "gemma" })
	var ctx: Dictionary = made[1]
	_server.requests.clear()
	_server.say({ choices = [{ message = { content = '{"safety":"ok","beats":[{"text":"응, 나 여기 있어.","emotion":"happy","gesture":"none"}]}' } }] })
	ctx.bus.publish(&"chat.ask", { text = "하린아" })
	await _settle(made[0])
	ok(_said(ctx).size() == 1 and _said(ctx)[0].text == "응, 나 여기 있어.", "로컬 AI의 대답")
	ok(_server.requests[0].line.begins_with("POST /v1/chat/completions") and _server.requests[0].body.model == "gemma", "로컬 요청")
	_server.say({ data = [] })
	ctx.bus.publish(&"chat.test", {})
	for i in 60:
		await process_frame
		if &"chat.tested" in ctx.bus.names():
			break
	ok(ctx.bus.sent[-1][1].get("ok", false), "연결 확인")
	# 서버가 꺼져 있을 때
	ctx.bus.publish(&"settings.changed", { chat = { provider = "local", local_url = "127.0.0.1:1" } })
	ctx.bus.publish(&"chat.ask", { text = "안녕" })
	await _settle(made[0], 8.0)
	ok(_said(ctx).size() == 2 and ctx.bus.sent[-1][1].get("error") == &"network", "서버가 꺼져 있으면 준비된 대사로 답한다")
	_stop(made[0])


# 기다리는 중에 다시 말하거나, 설정을 바꾸거나, 앱을 끈다
func _interrupted() -> void:
	var options := { provider = "local", local_url = "127.0.0.1:%d" % _server.port }
	var made := _start(options)
	var ctx: Dictionary = made[1]
	var line := func(t: String) -> Dictionary: return { choices = [{ message = { content = '{"safety":"ok","beats":[{"text":"%s"}]}' % t } }] }
	_server.requests.clear()
	_server.say(line.call("늦은 답"), 200, 1.0)
	_server.say(line.call("새 답"))
	ctx.bus.publish(&"chat.ask", { text = "첫째 말" })
	for i in 30:
		await process_frame
	ctx.bus.publish(&"chat.ask", { text = "둘째 말" })
	await _settle(made[0])
	await create_timer(1.2).timeout
	ok(_said(ctx).map(func(d: Dictionary) -> String: return d.text) == ["새 답"], "먼저 물은 것의 늦은 답은 버린다: %s" % [_said(ctx)])
	ok(_server.requests[-1].body.messages.size() == 2 and _server.requests[-1].body.messages[1].content == "첫째 말\n둘째 말", "답을 못 받은 말은 하나로 묶는다")
	_server.say(line.call("버릴 답"), 200, 0.5)
	ctx.bus.publish(&"chat.ask", { text = "셋째 말" })
	for i in 10:
		await process_frame
	ctx.bus.publish(&"settings.changed", { chat = { provider = "scripted" } })
	ok(not made[0].busy, "설정을 바꾸면 기다리지 않는다")
	_server.say(line.call("버릴 답"), 200, 0.5)
	ctx.bus.publish(&"settings.changed", { chat = options })
	ctx.bus.publish(&"chat.ask", { text = "넷째 말" })
	for i in 10:
		await process_frame
	var count: int = ctx.bus.sent.size()
	_stop(made[0])
	await create_timer(0.8).timeout
	ok(ctx.bus.sent.size() == count, "끈 뒤에는 아무 말도 하지 않는다")

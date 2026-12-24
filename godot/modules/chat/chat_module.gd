extends Node
## 사용자가 친 글에 하린이 글로 대답한다. 대답을 만드는 곳은 설정에서 고르고, 실패하면 준비된 대사가 대신한다.
##   bus.publish(&"chat.ask", { text })              말을 건다
##   bus.publish(&"chat.context", { tasks, mode })   지금 상태를 알려 둔다
##   bus.publish(&"chat.test", {})                    고른 곳에 연결되는지 본다 → chat.tested { ok, error, text }
## 대화는 소리로 읽지 않는다. 그래서 dialogue.say에 clip을 절대 넣지 않는다. 소리가 나는 문구는 voice 모듈의 것뿐이다.

const Words := preload("core/words.gd")
const Provider := preload("providers/provider.gd")
const Scripted := preload("providers/scripted.gd")
const PROVIDERS := {
	"scripted": Scripted,
	"local": preload("providers/local.gd"),
	"claude": preload("providers/claude.gd"),
}
const WHY := {
	&"no_key": "Claude API 키가 없어요. 설정에서 넣어 주세요.",
	&"bad_key": "API 키가 맞지 않아요. 설정에서 확인해 주세요.",
	&"no_credit": "API 사용 금액이 모자라요. Claude Console에서 확인해 주세요.",
	&"no_model": "고른 모델을 찾을 수 없어요.",
	&"no_url": "내 컴퓨터 AI의 주소가 없어요. 설정에서 넣어 주세요.",
	&"bad_url": "주소를 읽을 수 없어요. 설정에서 확인해 주세요.",
	&"busy": "지금은 요청이 많아요. 잠시 뒤에 다시 해 주세요.",
	&"slow": "대답이 너무 늦어서 기다리지 않았어요.",
	&"network": "연결할 수 없어요. 인터넷이나 AI 서버가 켜져 있는지 확인해 주세요.",
	&"refusal": "AI가 이 말에는 대답하지 않았어요.",
	&"no_reply": "AI의 대답을 읽을 수 없었어요.",
	&"api_error": "AI 서버에 문제가 있어요.",
}

var history: Array = [] # [{ role, text }]. 끄면 사라진다
var busy := false
var _ctx: Dictionary = {}
var _options := { provider = "scripted" }
var _context := {}
var _provider: Provider
var _spare := Scripted.new()
var _turn := 0


func setup(ctx: Dictionary) -> void:
	_ctx = ctx
	ctx.bus.subscribe(&"chat.ask", _on_ask)
	ctx.bus.subscribe(&"chat.context", _on_context)
	ctx.bus.subscribe(&"chat.test", _on_test)
	ctx.bus.subscribe(&"settings.changed", _on_settings)
	var given: Variant = ctx.get("settings", {}).get("chat")
	_choose(given if given is Dictionary else {})


func teardown() -> void:
	_turn += 1
	if _provider:
		_provider.cancel()
	if _ctx:
		_ctx.bus.unsubscribe(&"chat.ask", _on_ask)
		_ctx.bus.unsubscribe(&"chat.context", _on_context)
		_ctx.bus.unsubscribe(&"chat.test", _on_test)
		_ctx.bus.unsubscribe(&"settings.changed", _on_settings)
	_ctx = {}
	history.clear()


static func why(error: StringName) -> String:
	return WHY.get(error, WHY[&"api_error"])


func _on_settings(values: Dictionary) -> void:
	if values.get("chat") is Dictionary:
		_choose(values.chat)


func _choose(options: Dictionary) -> void:
	if _provider and options == _options:
		return
	if busy: # 바꾸기 전에 물은 말은 답을 기다리지 않는다
		_turn += 1
		_provider.cancel()
		_rest()
	_options = options.duplicate()
	_provider = PROVIDERS.get(options.get("provider"), Scripted).new()
	_provider.host = self


func _on_context(data: Dictionary) -> void:
	_context.merge(data, true)


func _on_ask(data: Dictionary) -> void:
	var limits: Dictionary = Words.table("prompt").limits
	var text := Words.clean(data.get("text"), int(limits.text))
	if text == "":
		return
	_turn += 1
	var turn := _turn
	if busy: # 대답을 기다리다 다시 말했다. 앞의 것은 그만두고 새 말에 답한다
		_provider.cancel()
	busy = true
	history.append({ role = "user", text = text })
	_ctx.bus.publish(&"chat.state", { state = &"thinking" })
	var answer := await _answer(text)
	if turn != _turn or _ctx.is_empty():
		return
	for beat: Dictionary in answer.beats:
		_ctx.bus.publish(&"dialogue.say", beat)
	history.append({ role = "assistant", text = " ".join(answer.beats.map(func(b: Dictionary) -> String: return b.text)) })
	_trim(int(limits.history))
	if answer.safety == "crisis":
		_ctx.bus.publish(&"chat.crisis", {})
	_rest(answer.get("error", &""))


func _rest(error := &"") -> void:
	busy = false
	_ctx.bus.publish(&"chat.state", { state = &"problem", error = error, text = why(error) } if error else { state = &"idle" })


func _answer(text: String) -> Dictionary:
	for one: Provider in [_provider, _spare]:
		one.options = _options.merged({ place = _context.get("place", "campus"), level = _context.get("level", 1) }, true)
	# 스스로를 해치고 싶다는 말에는 AI의 답을 기다리지도 맡기지도 않는다
	if Scripted.is_crisis(text) or _provider is Scripted:
		return await _spare.reply(history, "")
	var answer: Dictionary = await _provider.reply(_turns(), Words.describe(_context, _ctx.clock.now_unix()))
	if answer.ok:
		return answer
	var spare: Dictionary = await _spare.reply(history, "")
	spare.error = answer.error
	return spare


## API는 사용자의 말로 시작하고 번갈아 오는 대화를 바란다. 답을 못 받은 말이 이어지면 하나로 묶는다
func _turns() -> Array:
	var out: Array = []
	for one: Dictionary in history:
		if out and out[-1].role == one.role:
			out[-1].text += "\n" + one.text
		elif out or one.role == "user":
			out.append(one.duplicate())
	return out


func _trim(most: int) -> void:
	if history.size() > most: # 조금씩 자르면 그때마다 캐시가 깨진다. 넘치면 절반을 버린다
		history = history.slice(-most / 2)


func _on_test(_data: Dictionary) -> void:
	var tried: Provider = PROVIDERS.get(_options.get("provider"), Scripted).new()
	tried.host = self
	tried.options = _options.duplicate()
	var error: StringName = await tried.test()
	if _ctx:
		_ctx.bus.publish(&"chat.tested", { ok = error == &"", error = error, text = "연결됐어요." if error == &"" else why(error) })

extends "http_provider.gd"
## Claude API. GDScript에는 공식 SDK가 없어 HTTP로 직접 부른다. 웹 버전의 server/companion.ts와 같은 요청이다.
## 열쇠는 설정 파일이 아니라 Platform.Secrets에서 부를 때마다 읽고, 어디에도 적거나 알리지 않는다.

const Platform := preload("../../platform/platform.gd")

const ADDRESS := "https://api.anthropic.com"
const VERSION := "2026-10-21"
const FALLBACK := "server-side-fallback-2026-07-01"
const SECRET := "claude"
const MODELS: Array[String] = ["claude-opus-5-6", "claude-sonnet-5-6", "claude-haiku-5-5"]
const SECONDS := 15.0 # 이보다 늦은 대답은 대화가 끊긴 느낌을 준다. 준비된 대사가 낫다

var address := ADDRESS # 시험에서 바꾼다
var key_of := func() -> String: return Platform.Secrets.recall(SECRET)


func missing() -> StringName:
	return &"no_key" if key_of.call() == "" else &""


func _model() -> String:
	var name := str(options.get("claude_model", ""))
	return name if name in MODELS else MODELS[0]


func _headers(beta := false) -> PackedStringArray:
	var out := PackedStringArray(["x-api-key: " + str(key_of.call()), "anthropic-version: " + VERSION])
	if beta:
		out.append("anthropic-beta: " + FALLBACK)
	return out


## 지금까지의 대화와 설정은 다음에도 같으므로 캐시하고, 매번 바뀌는 상태는 그 뒤에 둔다
func body(turns: Array, state: String) -> Dictionary:
	var rules := Words.table("prompt")
	var messages: Array = []
	for i in turns.size():
		var last := i == turns.size() - 1
		messages.append({ role = turns[i].role, content = [{ type = "text", text = turns[i].text, cache_control = { type = "ephemeral" } }] if last else turns[i].text })
	messages.append({ role = "system", content = state })
	var out := {
		model = _model(), max_tokens = 4000,
		system = [{ type = "text", text = rules.system.get(options.get("place", "campus"), rules.system.campus), cache_control = { type = "ephemeral" } }],
		messages = messages,
		output_config = { effort = "low", format = { type = "json_schema", schema = rules.schema } },
	}
	if _falls_back():
		out.fallbacks = "default" # 안전 분류기가 거절하면 Anthropic이 고른 다른 모델이 이어서 답한다
	return out


## Haiku는 대신 답할 모델을 정할 수 없다
func _falls_back() -> bool:
	return not _model().contains("haiku")


func reply(turns: Array, state: String) -> Dictionary:
	if missing():
		return { ok = false, error = missing() }
	var got := await ask(HTTPClient.METHOD_POST, address + "/v1/messages", _headers(_falls_back()), body(turns, state), SECONDS)
	var wrong := problem(got)
	return { ok = false, error = wrong } if wrong else read(got.json)


static func read(answer: Dictionary) -> Dictionary:
	var stop: Variant = answer.get("stop_reason")
	if stop != "end_turn": # refusal, max_tokens, schema_enforcement_failed
		return { ok = false, error = &"refusal" if stop == "refusal" else &"no_reply" }
	var text := ""
	var parts: Variant = answer.get("content")
	for part: Variant in parts if parts is Array else []:
		if not part is Dictionary:
			continue
		if part.get("type") == "fallback":
			text = "" # 대신한 모델이 새로 쓴 것만 답이다
		elif part.get("type") == "text":
			text += str(part.get("text", ""))
	return Words.read_reply(text)


static func problem(got: Dictionary) -> StringName:
	if got.has("error"):
		return got.error
	var code: int = got.code
	var said := ""
	if got.json is Dictionary and got.json.get("error") is Dictionary:
		said = str(got.json.error.get("message", ""))
	if code == 402 or said.to_lower().contains("credit balance"):
		return &"no_credit"
	if code in [401, 403]:
		return &"bad_key"
	if code == 404:
		return &"no_model"
	if code in [429, 529]:
		return &"busy"
	return &"" if code == 200 and got.json is Dictionary else &"api_error"


## 모델 정보를 읽어 본다. 대답을 만들지 않으므로 돈이 들지 않는다
func test() -> StringName:
	if missing():
		return missing()
	return problem(await ask(HTTPClient.METHOD_GET, "%s/v1/models/%s" % [address, _model()], _headers(), null, SECONDS))

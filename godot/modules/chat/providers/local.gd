extends "http_provider.gd"
## 내 컴퓨터(또는 같은 공유기의 컴퓨터)에 켜 둔 AI. llama.cpp, Ollama, LM Studio처럼 /v1/chat/completions를 받는 서버면 된다.
## 어떤 그래픽 카드로 돌리는지는 서버가 정한다. 앱은 주소만 안다.

const SECONDS := 60.0 # 느린 컴퓨터에서는 첫 대답이 오래 걸린다


func missing() -> StringName:
	return &"no_url" if address_of(str(options.get("local_url", ""))) == "" else &""


## "127.0.0.1:8080", "http://…/v1/"처럼 적어도 알아듣는다. 쓸 수 없으면 ""
static func address_of(typed: String) -> String:
	var url := typed.strip_edges()
	if url == "" or url.contains(" "):
		return ""
	if not url.contains("://"):
		url = "http://" + url
	if not (url.begins_with("http://") or url.begins_with("https://")):
		return ""
	if url.get_slice("://", 1).trim_prefix("/") == "":
		return ""
	return url.trim_suffix("/").trim_suffix("/v1").trim_suffix("/")


func body(turns: Array, state: String) -> Dictionary:
	var rules := Words.table("prompt")
	var system: String = rules.system.get(options.get("place", "campus"), rules.system.campus)
	# 대화 중간의 시스템 메시지를 받지 않는 모델이 많아 맨 앞에 함께 넣는다. 생각만 하다 끝나지 않게 모양도 적어 준다
	var messages: Array = [{ role = "system", content = "%s\n\n%s\n\nJSON으로만 답합니다. 예: {\"safety\":\"ok\",\"beats\":[{\"text\":\"왔어?\",\"emotion\":\"happy\",\"gesture\":\"none\"}]}" % [system, state] }]
	for one: Dictionary in turns:
		messages.append({ role = one.role, content = one.text })
	var out := {
		messages = messages, stream = false, temperature = 0.8, max_tokens = 1000,
		response_format = { type = "json_schema", json_schema = { name = "reply", strict = true, schema = rules.schema } },
	}
	var model := str(options.get("local_model", "")).strip_edges()
	if model != "":
		out.model = model
	return out


func reply(turns: Array, state: String) -> Dictionary:
	if missing():
		return { ok = false, error = missing() }
	var got := await ask(HTTPClient.METHOD_POST, address_of(options.local_url) + "/v1/chat/completions", PackedStringArray(), body(turns, state), SECONDS)
	if got.has("error"):
		return { ok = false, error = got.error }
	if got.code != 200 or not got.json is Dictionary:
		return { ok = false, error = &"no_model" if got.code == 404 else &"api_error" }
	return read(got.json)


static func read(answer: Dictionary) -> Dictionary:
	var choices: Variant = answer.get("choices")
	if not choices is Array or choices.is_empty() or not choices[0] is Dictionary or not choices[0].get("message") is Dictionary:
		return { ok = false, error = &"no_reply" }
	var text := str(choices[0].message.get("content", ""))
	var out := Words.read_reply(text)
	if out.ok or text.contains("{"):
		return out
	# 정한 모양을 무시하고 말만 한 모델. 그 말을 그대로 쓴다
	var said := Words.clean(text.get_slice("</think>", 1) if text.contains("</think>") else text, 200)
	return { ok = true, safety = "ok", beats = [{ text = said, emotion = "neutral", motion = "none" }] } if said else out


func test() -> StringName:
	if missing():
		return missing()
	var got := await ask(HTTPClient.METHOD_GET, address_of(options.local_url) + "/v1/models", PackedStringArray(), null, 6.0)
	return got.error if got.has("error") else &"" if got.code == 200 else &"api_error"

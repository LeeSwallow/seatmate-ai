extends RefCounted
## 대화에 오가는 글과 대답의 모양을 지키는 곳. 사람이 친 글도 AI의 답도 믿지 않고 여기서 다시 확인한다.

const TABLES := { "prompt": preload("../data/prompt.json"), "scripted": preload("../data/scripted.json") }


## scripts/chat-data.ts가 만든 표. 함께 쓰므로 고치지 않는다
static func table(name: String) -> Dictionary:
	return TABLES[name].data


## 보이지 않는 글자를 빼고 길이를 자른다
static func clean(value: Variant, longest: int) -> String:
	if not value is String:
		return ""
	var out := ""
	for c: String in (value as String).left(longest * 4):
		var code := c.unicode_at(0)
		out += " " if code < 32 or code == 127 or code in [0x2028, 0x2029] else "" if code in [0x200B, 0x200E, 0x200F, 0xFEFF] or (code >= 0x202A and code <= 0x202E) else c
	while out.contains("  "):
		out = out.replace("  ", " ")
	return out.strip_edges().left(longest)


## AI가 돌려준 글 → { ok, safety, beats: [{ text, emotion, motion }] }
static func read_reply(text: String) -> Dictionary:
	var rules := table("prompt")
	var data: Variant = _json_in(text)
	if data == null:
		return { ok = false, error = &"no_reply" }
	var beats: Array = []
	var given: Variant = data.get("beats")
	for one: Variant in given if given is Array else []:
		if not one is Dictionary:
			continue
		var said := clean(one.get("text"), int(rules.limits.text))
		if said == "":
			continue
		beats.append({
			text = said,
			emotion = one.emotion if one.get("emotion") in rules.emotions else "neutral",
			motion = one.gesture if one.get("gesture") in rules.gestures else "none",
		})
	if beats.is_empty():
		return { ok = false, error = &"no_reply" }
	return { ok = true, safety = data.safety if data.get("safety") in ["ok", "care", "crisis"] else "ok", beats = beats.slice(0, int(rules.limits.beats)) }


## 작은 로컬 모델은 앞뒤에 다른 글을 붙이거나 생각을 적기도 한다. 가장 바깥의 { }만 읽는다
static func _json_in(text: String) -> Variant:
	var from := text.find("{", maxi(text.rfind("</think>"), 0))
	var to := text.rfind("}")
	if from < 0 or to <= from:
		return null
	var json := JSON.new()
	return json.data if json.parse(text.substr(from, to - from + 1)) == OK and json.data is Dictionary else null


## 지금 상태를 AI에게 알려 주는 글. 사용자가 적은 할 일은 자료일 뿐이라고 밝혀 JSON으로 넣는다
static func describe(context: Dictionary, unix: float) -> String:
	var bias: int = Time.get_time_zone_from_system().bias
	var t := Time.get_datetime_dict_from_unix_time(int(unix) + bias * 60)
	var tasks: Array = []
	for one: Variant in context.get("tasks", []):
		var named := clean(one, 80)
		if named != "" and tasks.size() < 12:
			tasks.append(named)
	return "\n".join([
		"현재 상태",
		"날짜: %04d-%02d-%02d" % [t.year, t.month, t.day],
		"시각: %s요일 %d시 %d분" % ["일월화수목금토"[t.weekday], t.hour, t.minute],
		"친밀도: %d단계" % clampi(int(context.get("level", 1)), 1, 4),
		"지금: %s" % { "focus": "집중하는 중", "break": "휴식 시간" }.get(context.get("mode", ""), "집중 시작 전"),
		"사용자가 적은 자료: %s" % JSON.stringify({ "남은_할_일": tasks }),
	])

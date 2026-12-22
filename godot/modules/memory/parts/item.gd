extends RefCounted
## 기억 하나의 꼴. 모든 곳이 이 함수로 만들고 고친다.
##
##   id, scope       번호와 넣어 둔 곳(shared 또는 캐릭터 이름)
##   kind            fact 사실, plan 날짜가 있는 일, event 있었던 일, promise 약속, summary 요약
##   topic           data/topics.json의 주제
##   attr            name, taste, home 같은 성질. 물음과 맞춰 볼 때 쓴다
##   text            80자 이내. 요약은 220자
##   said            사용자가 한 말을 그대로 옮긴 것인가
##   slot, value     같은 slot에는 지금 맞는 값이 하나만 있다. 바뀌면 새것이 옛것을 잇는다
##   about           누구 이야기인가: user, harin, 동생, 민수 …
##   source          {type, ref, turn}: chat, llm, task, focus, event, minigame, note, web, user
##   at, day, place  들은 때와 곳
##   when, clock     일이 있는 날과 시각
##   importance, confidence   0~1
##   from, until     맞는 동안. until이 비어 있으면 지금도 맞다
##   supersedes, replaced_by  앞의 것과 뒤의 것
##   seen, last_seen, uses, last_used   여러 번 들은 수, 꺼내 쓴 수
##   pinned 고정(흐려지지 않음), asked 하린이 이미 물어봤음, sensitive 민감함, explicit 사용자가 기억해 달라고 함
##   subject         일정의 이름('토익 시험'). 날짜가 바뀌었다는 말과 짝을 찾는다
##   outcome         이 일정이 어떻게 끝났는지 적은 기억의 번호
##   parts           요약이 무엇에서 나왔는지. 그중 하나를 지우면 요약도 다시 만든다
##   loose           날까지는 모르는 일정이면 week 또는 month. when은 그 첫날이다
##   last_why        마지막으로 꺼내 쓴 까닭

const When := preload("when.gd")

const TEXT := 80 # 웹 버전 LIMITS.memory와 같다
const SUMMARY := 220
const KINDS := ["fact", "plan", "event", "promise", "summary"]
const SHARED := "shared"
const DEFAULTS := {
	id = "", scope = SHARED, kind = "fact", topic = "daily", attr = "", text = "", said = false, slot = "", value = "", about = "user",
	source = {}, at = 0, day = "", place = "", when = "", clock = "", importance = 0.5, confidence = 0.8,
	from = "", until = "", supersedes = "", replaced_by = "", ended = "", seen = 1, last_seen = 0, uses = 0, last_used = 0,
	pinned = false, asked = false, sensitive = false, explicit = false, parts = [],
	subject = "", title = "", outcome = "", last_why = "", loose = "",
}
const INTS := ["at", "seen", "last_seen", "uses", "last_used"]


static func new_id() -> String:
	return Crypto.new().generate_random_bytes(5).hex_encode()


static func make(values: Dictionary) -> Dictionary:
	var out := DEFAULTS.duplicate(true)
	out.merge(values, true)
	if out.id == "":
		out.id = new_id()
	if out.day == "" and out.at > 0:
		out.day = When.day_of(out.at)
	if out.from == "":
		out.from = out.day
	if out.last_seen == 0:
		out.last_seen = out.at
	return clean(out)


## 저장한 것을 읽을 때. 틀린 값은 기본값으로, 모르는 값은 그대로 둔다. 쓸 수 없으면 빈 사전
static func clean(raw: Variant) -> Dictionary:
	if not (raw is Dictionary) or not (raw.get("id") is String) or raw.id == "" or not (raw.get("text") is String) or raw.text.strip_edges() == "":
		return {}
	var out: Dictionary = raw.duplicate(true)
	for key: String in DEFAULTS:
		var base: Variant = DEFAULTS[key]
		var value: Variant = out.get(key)
		if base is float:
			out[key] = snappedf(clampf(value, 0.0, 1.0), 0.001) if value is float or value is int else base
		elif key in INTS:
			out[key] = maxi(0, int(value)) if value is float or value is int else base
		elif typeof(value) != typeof(base):
			out[key] = base.duplicate(true) if base is Array or base is Dictionary else base
	if not (out.kind in KINDS):
		out.kind = "fact"
	for key: String in ["when", "from", "until", "day"]:
		if out[key] != "" and not When.is_day(out[key]):
			out[key] = ""
	out.text = tidy(out.text, SUMMARY if out.kind == "summary" else TEXT)
	return out


static func tidy(text: String, limit := TEXT) -> String:
	var one := " ".join(text.replace("\n", " ").replace("\t", " ").split(" ", false))
	# 저장한 글이 프롬프트에서 사건이나 지시처럼 보이지 않게 한다
	one = one.replace("[", "(").replace("]", ")").replace("<", "‹").replace(">", "›").replace("`", "'")
	return one.left(limit).strip_edges()


## 일정의 마지막 날. 날까지 모르면 그 주나 달의 끝
static func last_day(item: Dictionary) -> String:
	return When.span_end(item.when, item.loose) if item.when != "" else ""


## 지금 맞는 기억인가
static func live(item: Dictionary) -> bool:
	return item.replaced_by == "" and item.ended == ""


## 저장 파일의 예전 판을 지금 판으로 바꾼다. 판이 늘면 여기에 한 단계씩 더한다
static func upgrade(data: Dictionary, _from_version: int) -> Dictionary:
	return data

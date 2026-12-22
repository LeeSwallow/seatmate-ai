extends RefCounted
## 문제를 사람이 읽을 글로 바꾼다. 글은 모두 data/codes.json에 있다.

const Codes: JSON = preload("../data/codes.json")
const STATE := { &"new": "새 문제", &"back": "다시 나타남", &"known": "알고 있음", &"solved": "해결됨" }
const SERVICE_STATE := {
	&"off": "꺼 둠", &"starting": "켜는 중", &"ok": "잘 돼요", &"shaky": "대답이 늦어요", &"waiting": "곧 다시 켜요", &"gave_up": "멈춰 있어요",
}


## { title, what, works, do, notice }
static func of(p: Dictionary) -> Dictionary:
	var table: Dictionary = Codes.data.codes
	var words: Dictionary = table.get(p.get("code", ""), table["APP.PROBLEM"]).duplicate()
	var name := part(str(p.get("module", "app")))
	for key: String in words:
		words[key] = str(words[key]).replace("{part}", name)
	if p.get("title"):
		words.title = p.title
	return words


static func part(module: String) -> String:
	return Codes.data.parts.get(module, "앱")


static func ago(at: float, now: float) -> String:
	var gap := now - at
	if gap < 60.0:
		return "방금"
	if gap < 3600.0:
		return "%d분 전" % int(gap / 60.0)
	var bias: int = Time.get_time_zone_from_system().bias * 60
	var then := Time.get_datetime_dict_from_unix_time(int(at) + bias)
	var today := Time.get_datetime_dict_from_unix_time(int(now) + bias)
	if then.year == today.year and then.month == today.month and then.day == today.day:
		return "오늘 %02d:%02d" % [then.hour, then.minute]
	var text := "%d월 %d일" % [then.month, then.day]
	return text if then.year == today.year else "%d년 %s" % [then.year, text]


static func size(mb: float) -> String:
	return "%.0fGB" % (mb / 1024.0) if mb >= 10240.0 else "%.1fGB" % (mb / 1024.0) if mb >= 1024.0 else "%dMB" % int(mb)

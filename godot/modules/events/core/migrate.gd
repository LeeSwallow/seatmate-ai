extends RefCounted
## 예전에 저장한 것을 지금 모양으로 바꾼다. 모르는 값은 버리지 않고 그대로 둔다.
##   1판: 웹 버전의 기록(data/companion.json) 모양. seen이 목록이던 더 옛날 것도 받는다
##   2판: 지금

const Day := preload("day_kit.gd")
const VERSION := 2
const PLACES: Array[String] = ["office", "campus"]
## 웹 버전에만 있는 값. 이미 옮겼거나 다른 모듈이 맡는 것이라 남기지 않는다
const WEB_ONLY: Array[String] = ["affection", "sessions", "legacy", "memories", "journal", "history", "seen", "recent", "note", "promise", "record", "lastVisit", "parked", "minutes", "breakMinutes", "sound", "voice", "volume", "track", "theme", "notify", "session", "totalMinutes", "streak", "lastDay", "today", "bet", "goal"]


static func fresh_bond() -> Dictionary:
	return {affection = 0, seen = {}, recent = [], note = null, promise = null, record = {win = 0, lose = 0}, days = {}, lengths = [], legacy = {}, last_visit = 0.0}


static func fresh() -> Dictionary:
	return {version = VERSION, place = "campus", bonds = {campus = fresh_bond(), office = fresh_bond()}, tasks = {}, tasks_done_before = 0, games = {}, moments = {}, focus_at = {}, longest = 0}


static func is_web(data: Dictionary) -> bool:
	return not data.has("bonds") and (data.has("affection") or data.has("sessions") or data.has("seen") or data.has("totalMinutes"))


static func load_state(raw: Variant) -> Dictionary:
	if not raw is Dictionary or raw.is_empty():
		return fresh()
	var data: Dictionary = raw.duplicate(true)
	if is_web(data):
		data = _from_web(data)
	return _tidy(data)


## 일부가 깨졌어도 나머지는 살린다
static func _tidy(data: Dictionary) -> Dictionary:
	var out := fresh()
	for name: String in data:
		if not out.has(name) or typeof(out[name]) == typeof(data[name]) or (out[name] is int and data[name] is float):
			out[name] = data[name]
	out.version = maxi(VERSION, Day.whole(data.get("version"), VERSION)) # 더 새로운 판이 저장한 것이면 번호를 낮추지 않는다
	out.place = out.place if out.place in PLACES else "campus"
	for place in PLACES:
		out.bonds[place] = _tidy_bond(out.bonds.get(place))
	out.longest = Day.whole(out.longest)
	out.tasks_done_before = Day.whole(out.tasks_done_before)
	for name in ["tasks", "games"]:
		for id: String in out[name].keys():
			if not out[name][id] is Dictionary:
				out[name].erase(id)
	for id: String in out.tasks:
		if not out.tasks[id].get("text") is String:
			out.tasks[id].text = ""
	return out


static func _tidy_bond(raw: Variant) -> Dictionary:
	var out := fresh_bond()
	if not raw is Dictionary:
		return out
	for name: String in raw:
		if not out.has(name) or out[name] == null or typeof(out[name]) == typeof(raw[name]) or (out[name] is int and raw[name] is float) or (out[name] is float and raw[name] is int):
			out[name] = raw[name]
	out.affection = maxi(0, Day.whole(out.affection))
	for id: String in out.seen.keys():
		var e: Variant = out.seen[id]
		if e is String:
			out.seen[id] = {day = e, count = 1} # 날짜만 적던 때의 것
		elif not e is Dictionary:
			out.seen.erase(id)
	for day: String in out.days.keys():
		var v: Variant = out.days[day]
		if Day.is_day(day) and v is Array and v.size() == 2:
			out.days[day] = [Day.whole(v[0]), Day.whole(v[1])]
		else:
			out.days.erase(day)
	out.lengths = out.lengths.filter(func(m: Variant) -> bool: return m is int or m is float).map(func(m: Variant) -> int: return int(m))
	if not out.note is Dictionary or not out.note.get("text") is String or not out.note.get("promise") is String:
		out.note = null
	if not out.promise is String:
		out.promise = null
	for k in ["win", "lose"]:
		out.record[k] = Day.whole(out.record.get(k))
	return out


static func _from_web(web: Dictionary) -> Dictionary:
	var out := fresh()
	out.place = web.place if str(web.get("place")) in PLACES else "office" # 장소가 없던 때는 모두 회사였다
	var parked: Dictionary = web.parked if web.get("parked") is Dictionary else {}
	out.bonds[out.place] = _web_bond(web)
	for place in PLACES:
		if place != out.place and parked.get(place) is Dictionary:
			out.bonds[place] = _web_bond(parked[place])
	# 집중 기록은 한곳에 모여 있고 곳의 이름이 붙어 있다. 없으면 회사다
	for s: Variant in web.sessions if web.get("sessions") is Array else []:
		if not s is Dictionary or not Day.is_day(s.get("day")) or Day.whole(s.get("minutes")) <= 0:
			continue
		var b: Dictionary = out.bonds["campus" if s.get("place") == "campus" else "office"]
		var got: Array = b.days.get(s.day, [0, 0])
		b.days[s.day] = [got[0] + 1, got[1] + int(s.minutes)]
		b.lengths = (b.lengths + [int(s.minutes)]).slice(-12)
		out.longest = maxi(out.longest, int(s.minutes))
		var ended := Day.whole(s.get("ended"))
		if ended > 0:
			var hour: int = Day.now({clock = _At.new(ended)}).hour
			var when := Day.time_of_day(hour)
			out.focus_at[when] = int(out.focus_at.get(when, 0)) + 1
	var legacy: Dictionary = web.legacy if web.get("legacy") is Dictionary else {minutes = web.get("totalMinutes", 0), days = web.get("streak", 0), lastDay = web.get("lastDay")}
	if Day.whole(legacy.get("minutes")) > 0:
		out.bonds.office.legacy = {minutes = int(legacy.minutes), days = maxi(1, Day.whole(legacy.get("days"))), last_day = legacy.get("lastDay")}
	for t: Variant in web.tasks if web.get("tasks") is Array else []:
		if not t is Dictionary or not t.get("id") is String or not t.get("text") is String:
			continue
		var one := {text = t.text, created = _day_of(t.get("created")), done = _day_of(t.get("done"))}
		if Day.is_day(t.get("due")):
			one.due = t.due
		out.tasks[t.id] = one
	if web.get("moments") is Dictionary:
		for id: String in web.moments:
			out.moments[id] = Day.whole(web.moments[id])
	# 웹 버전이 모르던 값은 그대로 가져온다
	for name: String in web:
		if not out.has(name) and name not in WEB_ONLY:
			out[name] = web[name]
	return out


static func _web_bond(raw: Dictionary) -> Dictionary:
	var out := fresh_bond()
	out.affection = Day.whole(raw.get("affection"))
	var seen: Variant = raw.get("seen")
	if seen is Array: # 아주 예전에는 본 것의 이름만 적었다
		for id: Variant in seen:
			if id is String:
				out.seen[id] = {day = "", count = 1}
	elif seen is Dictionary:
		for id: String in seen:
			out.seen[id] = {day = seen[id] if Day.is_day(seen[id]) else "", count = 1}
	if raw.get("recent") is Array:
		out.recent = raw.recent
	if raw.get("record") is Dictionary:
		out.record = {win = Day.whole(raw.record.get("win")), lose = Day.whole(raw.record.get("lose"))}
	out.promise = raw.get("promise")
	if raw.get("note") is Dictionary:
		var n: Dictionary = raw.note.duplicate()
		if n.has("taskId"):
			n.task_id = n.taskId
			n.erase("taskId")
		out.note = n
	out.last_visit = Day.whole(raw.get("lastVisit")) / 1000.0
	return out


static func _day_of(ms: Variant) -> String:
	return Day.now({clock = _At.new(ms)}).day if Day.whole(ms) > 0 else ""


class _At:
	var ms := 0

	func _init(v: Variant) -> void:
		ms = int(v)

	func now_ms() -> int:
		return ms

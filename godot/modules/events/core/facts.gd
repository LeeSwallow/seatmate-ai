extends RefCounted
## 이벤트가 물어보는 사실들. 통로의 소식으로 모으고, 저장할 모양과 "지금 상황"을 만든다.
## 할 일과 집중 기록의 원본은 각 모듈이 가진다. 여기 있는 것은 조건을 보기 위한 요약이다.

const Day := preload("day_kit.gd")
const Rules := preload("rules.gd")
const Note := preload("folded_note.gd")
const Migrate := preload("migrate.gd")

const NEEDS: Array[int] = [0, 30, 80, 150] # 단계마다 필요한 호감도
const RECENT := 24 # 최근에 한 대사를 이만큼 기억해 되풀이하지 않는다
const BACK_SOON := 1800.0 # 이보다 빨리 돌아오면 새로 인사하지 않는다(초)

var state: Dictionary = Migrate.fresh()
var focusing := false
var countdowns: Array = [] # 달력이 알려 준다: [{id, title, kind, days}]
var weather := "clear"
var theme := "auto"
var memory := "" # 꺼낼 기억. AI 모듈이 알려 준다
var last_task := "" # 방금 집중한 할 일


func bond() -> Dictionary:
	return state.bonds[state.place]


static func level_of(affection: int) -> int:
	return NEEDS.filter(func(n: int) -> bool: return affection >= n).size()


## 회사에서는 말을 놓기 전까지 2단계에 머문다. 대학교는 처음부터 반말이라 이 과정이 없다
func level() -> int:
	var got := level_of(bond().affection)
	return got if state.place == "campus" or bond().seen.has("talk-casual") else mini(2, got)


# ---------- 할 일 ----------
## 날짜가 없거나 지난 일은 오늘 할 일이다
func today_tasks(day: String) -> Array:
	var out := []
	for id: String in state.tasks:
		var t: Dictionary = state.tasks[id]
		if t.get("done", "") == "" and str(t.get("due", "")) <= day:
			out.append({id = id, text = t.text, created = t.get("created", "")})
	return out


func leftover(day: String) -> Dictionary:
	var old := today_tasks(day).filter(func(t: Dictionary) -> bool: return t.created != "" and t.created < day)
	return old.back() if old else {}


## 할 일 모듈이 준 것을 요약한다. 글 이름은 text나 title 어느 쪽이든 받는다
func put_task(d: Dictionary, day: String) -> void:
	var id := str(d.get("id", ""))
	if id == "":
		return
	if d.get("deleted", false) or d.get("removed", false):
		state.tasks.erase(id)
		return
	var t: Dictionary = state.tasks.get(id, {text = "", created = day, done = ""})
	for name in ["text", "title"]:
		if d.get(name) is String:
			t.text = d[name]
	if d.has("due"):
		t.due = str(d.due) if d.due is String else ""
	if d.has("done"):
		var on: bool = d.done is String and d.done != "" or d.done is bool and d.done or d.done is float and d.done > 0 or d.done is int and d.done > 0
		t.done = (t.done if t.done != "" else day) if on else ""
	state.tasks[id] = t


# ---------- 집중 ----------
func add_focus(minutes: int, now: Dictionary) -> void:
	var b := bond()
	var got: Array = b.days.get(now.day, [0, 0])
	b.days[now.day] = [int(got[0]) + 1, int(got[1]) + minutes]
	b.lengths = (b.lengths + [minutes]).slice(-12)
	var when := Day.time_of_day(now.hour)
	state.focus_at[when] = int(state.focus_at.get(when, 0)) + 1
	state.longest = maxi(state.longest, minutes)


static func total_of(b: Dictionary) -> int:
	var sum := int(b.legacy.get("minutes", 0))
	for d: String in b.days:
		sum += int(b.days[d][1])
	return sum


static func days_of(b: Dictionary) -> int:
	return int(b.legacy.get("days", 0)) + b.days.keys().filter(func(d: String) -> bool: return d != b.legacy.get("last_day")).size()


## 오늘이나 어제까지 이어서 집중한 날수
func streak(day: String) -> int:
	var on := {}
	for place: String in state.bonds:
		on.merge(state.bonds[place].days)
	var n := 0
	var at := day if on.has(day) else Day.add(day, -1)
	while on.has(at):
		n += 1
		at = Day.add(at, -1)
	return n


# ---------- 상황 ----------
func context(now: Dictionary, extra: Dictionary = {}) -> Dictionary:
	var b := bond()
	var day: String = now.day
	var done := 0
	var done_today := 0
	for id: String in state.tasks:
		if state.tasks[id].get("done", "") != "":
			done += 1
			done_today += int(state.tasks[id].done == day)
	var all_days := {}
	var all_total := 0
	var old_days := 0
	for place: String in state.bonds:
		all_days.merge(state.bonds[place].days)
		all_total += total_of(state.bonds[place])
		old_days += int(state.bonds[place].legacy.get("days", 0))
	var note: Variant = b.note
	var c := {
		place = state.place, day = day, date = day.substr(5), hour = now.hour, weekday = now.weekday, time = Day.time_of_day(now.hour), season = Day.season(day),
		level = level(), casual = level_of(b.affection) > level(), affection = b.affection,
		total = total_of(b), days = days_of(b), today = int(b.days.get(day, [0, 0])[0]), streak = streak(day),
		all_total = all_total, all_days = all_days.size() + old_days, longest = state.longest, focus_at = state.focus_at,
		tasks_done = done + int(state.tasks_done_before), tasks_today = done_today, tasks_open = today_tasks(day).size(),
		offer = Note.topics(note, today_tasks(day)), result = note.get("result") if note is Dictionary else null, promise = b.promise,
		notes_opened = int(b.record.win) + int(b.record.lose), notes_won = int(b.record.win),
		kept_promise = b.seen.keys().any(func(id: String) -> bool: return id.begins_with("promise-")),
		leftover = not leftover(day).is_empty(), memory = memory != "", task = is_open(last_task),
		seen = b.seen, games = state.games, countdowns = countdowns, weather = weather, theme = theme, focusing = focusing, away = 0, minutes = 0,
	}
	c.merge(extra, true)
	return c


func is_open(id: String) -> bool:
	return id != "" and state.tasks.has(id) and state.tasks[id].get("done", "") == ""


func mark_seen(e: Dictionary, day: String, choice: int) -> void:
	var seen: Dictionary = bond().seen
	var entry: Dictionary = seen.get(e.id, {count = 0})
	entry.day = day
	entry.count = int(entry.get("count", 0)) + 1
	if choice >= 0:
		entry.choice = choice
	seen[e.id] = entry


## 같은 자리에서 최근에 한 말은 피해서 고른다. roll은 0~1
func pick_fresh(lines: Array, roll: float) -> Dictionary:
	var recent: Array = bond().recent
	var age := func(l: Dictionary) -> int: return recent.rfind(l.text)
	var pool := lines.filter(func(l: Dictionary) -> bool: return age.call(l) < 0)
	if pool.is_empty(): # 다 한 번씩 했다면 가장 오래전에 한 말 쪽에서 고른다
		pool = lines.duplicate()
		pool.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return age.call(a) < age.call(b))
		pool = pool.slice(0, maxi(1, floori(lines.size() / 2.0)))
	var got: Dictionary = pool[mini(int(roll * pool.size()), pool.size() - 1)]
	recent.erase(got.text)
	recent.append(got.text)
	bond().recent = recent.slice(-RECENT)
	return got


## 대사 속 {note} 같은 자리를 지금 값으로 채운다
func fill(text: String, day: String, extra: Dictionary = {}) -> String:
	if not "{" in text:
		return text
	var b := bond()
	var values := {
		note = b.note.get("text", "") if b.note is Dictionary else "", leftover = leftover(day).get("text", ""), memory = memory,
		task = state.tasks.get(last_task, {}).get("text", ""), countdown = "",
	}
	values.merge(extra, true)
	return text.format(values)

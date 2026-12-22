extends RefCounted
## 미니게임 기록. 가장 잘한 점수와 날마다 한 것을 남긴다. 연속 기록이나 순위는 두지 않는다.
##   1판: { version, games: {id: {plays, best, last, level}}, days: {날짜: {id: {outcome, score, line}}}, sound }

const Day := preload("day_kit.gd")
const VERSION := 1
const OUTCOMES: Array[String] = ["great", "good", "done"]
const KEEP_DAYS := 400 # 날마다의 기록은 한 해 남짓만 둔다. 게임마다의 기록은 지우지 않는다


static func fresh() -> Dictionary:
	return {version = VERSION, games = {}, days = {}, sound = true}


static func load_state(raw: Variant) -> Dictionary:
	var out := fresh()
	if not raw is Dictionary:
		return out
	for k: String in raw: # 모르는 값은 그대로 둔다
		if not out.has(k) or typeof(out[k]) == typeof(raw[k]):
			out[k] = raw[k].duplicate(true) if raw[k] is Dictionary or raw[k] is Array else raw[k]
	out.version = maxi(VERSION, Day.whole(raw.get("version"), VERSION))
	for id: String in out.games.keys():
		if not out.games[id] is Dictionary:
			out.games.erase(id)
			continue
		var g: Dictionary = out.games[id]
		g.plays = maxi(0, Day.whole(g.get("plays")))
		g.best = maxi(0, Day.whole(g.get("best")))
		g.level = clampi(Day.whole(g.get("level"), 1), 1, 3)
		g.last = g.last if str(g.get("last", "")) in OUTCOMES else ""
	for day: String in out.days.keys():
		if not Day.is_day(day) or not out.days[day] is Dictionary:
			out.days.erase(day)
	return out


static func of(state: Dictionary, id: String) -> Dictionary:
	if not state.games.has(id):
		state.games[id] = {plays = 0, best = 0, level = 1, last = ""}
	return state.games[id]


## 끝난 한 번을 더한다. 처음으로 가장 잘했으면 참
static func add(state: Dictionary, id: String, day: String, score: int, outcome: String, line: String, level: int) -> bool:
	var g := of(state, id)
	var first: bool = score > g.best and g.plays > 0
	g.plays += 1
	g.best = maxi(g.best, score)
	g.last = outcome
	g.level = level
	var today: Dictionary = state.days.get(day, {})
	if score >= Day.whole(today.get(id, {}).get("score"), -1):
		today[id] = {score = score, outcome = outcome, line = line}
	state.days[day] = today
	var limit := Day.add(day, -KEEP_DAYS)
	for d: String in state.days.keys():
		if d < limit:
			state.days.erase(d)
	return first

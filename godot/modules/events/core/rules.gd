extends RefCounted
## 이벤트가 언제 나올 수 있는지 정하는 규칙. 조건은 코드가 아니라 값으로 적는다. 그래야 검사할 수 있고 글처럼 읽힌다.
## 고르는 순서는 웹 버전(src/director.ts)과 같다: 쪽지 > 이야기 > 특별 > 평소, 같으면 priority, 그것도 같으면 먼저 적힌 것.

const Day := preload("day_kit.gd")

const RANK := {"note": 4, "story": 3, "special": 2, "ambient": 1}
const REPEAT := {"note": "always", "story": "once", "special": "daily", "ambient": "always"}
const REPEATS: Array[String] = ["once", "daily", "always"]

## 언제 부르는지. 본 앱은 events.trigger로 알리고, 다른 모듈의 소식은 events_module.gd가 바꿔 부른다
const TRIGGERS := {
	"arrive": "앱을 켬", "back": "30분 안에 다시 켬", "start": "집중 시작", "complete": "집중 완료", "quit": "집중을 그만둠",
	"breakEnd": "휴식 끝", "reveal": "접은 쪽지의 결과가 정해짐", "silence": "쉬는 중에 조용함", "headpat": "머리를 쓰다듬음", "poke": "어깨를 찌름",
	"cheek": "볼을 찌름", "cheekMad": "볼을 자꾸 찌름", "refuse": "싫다고 한 곳을 건드림", "focusTouch": "집중 중에 건드림",
	"taskCheck": "방금 집중한 일이 끝났는지 물음", "taskDone": "할 일을 끝냄", "minigame": "미니게임이 끝남", "dayOpened": "달력에서 오늘을 엶", "idle": "집중도 휴식도 아닌데 오래 조용함",
}
## 집중 중에도 되는 것. 시작할 때의 한마디와, 사용자가 먼저 건드렸을 때의 짧은 대답뿐이다
const DURING_FOCUS: Array[String] = ["start", "focusTouch"]

const TIMES: Array[String] = ["morning", "day", "sunset", "night"]
const SEASONS: Array[String] = ["spring", "summer", "autumn", "winter"]
const WEATHERS: Array[String] = ["clear", "cloudy", "rain", "snow"]
const THEMES: Array[String] = ["auto", "rain", "sunset", "snow"]
const COUNTDOWNS: Array[String] = ["exam", "deadline", "event"]
const OUTCOMES: Array[String] = ["great", "good", "done"]
const PROMISES: Array[String] = ["coffee", "lunch", "truth", "wish"]

## 조건 이름: [값의 꼴, 설명]. 값의 꼴은 checker.gd가 읽는다
const CONDITIONS := {
	"level": ["level", "이 단계 이상(1~4)"],
	"only_level": ["levels", "이 단계에서만. 여러 개면 [1, 2]"],
	"casual": ["bool", "말을 놓자고 물어볼 때(회사에서만)"],
	"time": ["times", "시간대: morning, day, sunset, night"],
	"hour": ["hours", "[몇 시부터, 몇 시 전까지]. [22, 4]처럼 자정을 넘겨도 된다"],
	"date": ["dates", "'12-24', '04-01~04-10', 또는 여러 개"],
	"weekday": ["weekdays", "요일. 0이 일요일"],
	"season": ["seasons", "계절: spring, summer, autumn, winter"],
	"weather": ["weathers", "창밖 날씨: clear, cloudy, rain, snow"],
	"theme": ["themes", "고른 배경: auto, rain, sunset, snow"],
	"away": ["count", "며칠 이상 만에 왔는지"],
	"total": ["count", "이곳에서 함께 집중한 분"],
	"days": ["count", "이곳에서 함께한 날수"],
	"streak": ["count", "이어서 집중한 날수. 이어졌을 때만 쓰고, 끊긴 것은 말하지 않는다"],
	"today": ["count", "오늘 집중을 마친 횟수"],
	"minutes": ["count", "방금 마친 집중의 길이"],
	"tasks_done": ["count", "지금까지 끝낸 할 일"],
	"tasks_today": ["count", "오늘 끝낸 할 일"],
	"tasks_open": ["count", "오늘 남은 할 일"],
	"task": ["bool", "방금 집중한 할 일이 아직 남았는지"],
	"offer": ["offer", "지금 적을 수 있는 쪽지: first, next"],
	"result": ["result", "펼칠 쪽지의 결과: won, lost"],
	"promise": ["promise", "하린이 지킬 약속: coffee, lunch, truth, wish"],
	"leftover": ["bool", "지난번에 남긴 일이 있는지"],
	"memory": ["bool", "꺼낼 기억이 있는지"],
	"seen": ["events", "이 이벤트를 본 적이 있는지"],
	"not_seen": ["events", "이 이벤트를 아직 안 봤는지"],
	"since": ["since", "{ \"event\": id, \"days\": n } 그 이벤트를 본 지 n일이 지났는지"],
	"choice": ["choice", "{ id: 번호 } 그 이벤트에서 고른 대답(0이 첫 번째)"],
	"game": ["game", "방금 끝난 미니게임: { \"id\", \"outcome\", \"min_score\" }"],
	"played": ["played", "지금까지 한 미니게임: { \"id\", \"times\" }"],
	"countdown": ["countdown", "달력에 적은 날: { \"kind\": exam|deadline|event, \"within\": 며칠 안 } 또는 \"passed\": 지난 지 며칠 안"],
	"focus_at": ["times", "이 시간대에 집중을 마친 적이 있는지"],
	"longest": ["count", "한 번에 가장 길게 집중한 분"],
	"all_total": ["count", "어디서든 집중한 분"],
	"all_days": ["count", "어디서든 함께한 날수"],
	"notes_opened": ["count", "펴 본 쪽지 수"],
	"notes_won": ["count", "하린이 틀린 쪽지 수"],
	"kept_promise": ["bool", "하린이 약속을 지킨 적이 있는지"],
	"planned": ["bool", "달력에서 날을 골라 넣었을 때만. 저절로는 나오지 않는다"],
	"chance": ["chance", "0~1. 날짜와 이벤트 이름으로 정해서 하루 안에는 답이 바뀌지 않는다"],
	"any": ["any", "이 중 하나만 맞으면 된다"],
	"not": ["not", "이 조건이 맞으면 나오지 않는다"],
}


static func _one_of(want: Variant, value: Variant) -> bool:
	return value in want if want is Array else want == value


static func _list(v: Variant) -> Array:
	return v if v is Array else [v]


## 조건을 모두 만족하는지. c는 facts.gd가 만든 지금 상황
static func met(when: Dictionary, c: Dictionary, id := "") -> bool:
	for name: String in when:
		if not _met_one(name, when[name], c, id):
			return false
	return true


static func _met_one(name: String, want: Variant, c: Dictionary, id: String) -> bool:
	match name:
		"level", "away", "total", "days", "streak", "today", "minutes", "tasks_done", "tasks_today", "tasks_open", "longest", "all_total", "all_days", "notes_opened", "notes_won":
			return c.get(name, 0) >= want
		"only_level":
			return _one_of(want, c.level)
		"casual", "leftover", "memory", "task", "kept_promise", "planned":
			return c.get(name, false) == want
		"time", "weekday", "season", "weather", "theme":
			return _one_of(want, c.get(name))
		"hour":
			var h: int = c.hour
			return h >= want[0] and h < want[1] if want[0] < want[1] else h >= want[0] or h < want[1]
		"date":
			return _list(want).any(func(d: String) -> bool: return in_dates(d, c.date))
		"offer":
			return want in c.offer
		"result", "promise":
			return c.get(name) == want
		"seen":
			return _list(want).all(func(e: String) -> bool: return c.seen.has(e))
		"not_seen":
			return not _list(want).any(func(e: String) -> bool: return c.seen.has(e))
		"since":
			var last := last_day(c.seen.get(want.event))
			return last != "" and Day.between(last, c.day) >= want.get("days", 1)
		"choice":
			for e: String in want:
				var got: Variant = c.seen.get(e)
				if not got is Dictionary or not _one_of(want[e], int(got.get("choice", -1))):
					return false
			return true
		"game":
			var g: Dictionary = c.get("game", {})
			return not g.is_empty() and (not want.has("id") or _one_of(want.id, g.get("id"))) and (not want.has("outcome") or _one_of(want.outcome, g.get("outcome"))) and g.get("score", 0) >= want.get("min_score", 0)
		"played":
			var times := 0
			for g: String in c.games:
				if not want.has("id") or _one_of(want.id, g):
					times += int(c.games[g].get("plays", 0))
			return times >= want.get("times", 1)
		"countdown":
			return not find_countdown(want, c.countdowns).is_empty()
		"focus_at":
			return _list(want).any(func(t: String) -> bool: return c.focus_at.get(t, 0) > 0)
		"chance":
			return luck(c.day + id) < want
		"any":
			return want.any(func(w: Dictionary) -> bool: return met(w, c, id))
		"not":
			return not met(want, c, id)
	return false # 모르는 조건은 맞지 않은 것으로 친다. 검사기가 따로 알린다


## "12-24" 또는 "12-20~01-05"
static func in_dates(want: String, date: String) -> bool:
	if not "~" in want:
		return want == date
	var a := want.get_slice("~", 0)
	var b := want.get_slice("~", 1)
	return date >= a and date <= b if a <= b else date >= a or date <= b


## 조건에 맞는 달력의 날. 없으면 빈 사전
static func find_countdown(want: Dictionary, list: Array) -> Dictionary:
	for item: Dictionary in list:
		if want.has("kind") and not _one_of(want.kind, item.kind):
			continue
		var days: int = item.days
		if (want.has("passed") and days < 0 and -days <= want.passed) or (not want.has("passed") and days >= want.get("at_least", 0) and days <= want.get("within", 0)):
			return item
	return {}


## 같은 글이면 늘 같은 0~1의 수. 엔진 판이 바뀌어도 달라지지 않게 직접 셈한다(FNV-1a)
static func luck(text: String) -> float:
	var h := 0x811c9dc5
	for b in text.to_utf8_buffer():
		h = ((h ^ b) * 0x01000193) & 0xffffffff
	h ^= h >> 15
	h = (h * 0x2c1b3c6d) & 0xffffffff
	h ^= h >> 12
	return h / 4294967296.0


## 본 기록은 { "day": 마지막으로 본 날, "count", "choice" }
static func last_day(entry: Variant) -> String:
	return str(entry.get("day", "")) if entry is Dictionary else ""


static func can_play(e: Dictionary, c: Dictionary) -> bool:
	if c.seen.has(e.id):
		var last := last_day(c.seen[e.id]) # 아주 예전 기록에는 날짜가 비어 있다
		var repeat: String = e.get("repeat", REPEAT[e.type])
		if repeat == "once" or (repeat == "daily" and last == c.day):
			return false
		if Day.is_day(last) and absi(Day.between(last, c.day)) < e.get("cooldown_days", 0): # 컴퓨터의 날짜를 뒤로 돌려도 막히지 않게
			return false
	return met(e.get("when", {}), c, e.id)


## 달력에 넣어 둔 이벤트는 날짜 조건과 상관없이 그날 가장 먼저 나온다. 순위가 같으면 앞의 것이 남는다
static func choose(events: Array, trigger: String, c: Dictionary) -> Dictionary:
	if c.get("focusing", false) and trigger not in DURING_FOCUS:
		return {}
	var best := {}
	var top := [-1, 0]
	for e: Dictionary in events:
		if trigger not in e.trigger or (c.get("focusing", false) and not is_short(e)):
			continue
		if e.has("place") and not _one_of(e.place, c.place):
			continue
		if not can_play(e, c):
			continue
		var score := [RANK[e.type], int(e.get("priority", 0))]
		if best.is_empty() or score[0] > top[0] or (score[0] == top[0] and score[1] > top[1]):
			best = e
			top = score
	return best


## 한마디로 끝나는 것
static func is_short(e: Dictionary) -> bool:
	return e.has("variants") and not e.has("choices")

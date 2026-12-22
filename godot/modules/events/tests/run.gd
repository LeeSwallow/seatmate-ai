extends SceneTree
## 이벤트 시험. 하나라도 틀리면 1로 끝난다.

const Day := preload("../core/day_kit.gd")
const Rules := preload("../core/rules.gd")
const Facts := preload("../core/facts.gd")
const Migrate := preload("../core/migrate.gd")
const Checker := preload("../core/checker.gd")
const Book := preload("../core/book.gd")
const Module := preload("../events_module.gd")
const Fake := preload("fake_ctx.gd")
const Catch := preload("catch.gd")

var _catch := Catch.new()
var _bad := 0
var _count := 0


func ok(yes: bool, what: String) -> void:
	_count += 1
	if not yes:
		_bad += 1
		printerr("  틀림: ", what)


func _initialize() -> void:
	OS.add_logger(_catch)
	_run.call_deferred()


func _run() -> void:
	_same_kit()
	_dates()
	_conditions()
	_countdowns()
	_repeats()
	_choosing()
	_web_parity()
	_web_texts()
	_checker()
	_all_data()
	_reachable()
	_migration()
	_flow()
	_focus_is_quiet()
	_notes_and_promises()
	_holding()
	_pins()
	_calendar_range()
	_minigames()
	_user_folder()
	_places()
	ok(_catch.errors.is_empty(), "실행 중 오류: %s" % [_catch.errors.slice(0, 5)])
	print("이벤트 시험 %d개 중 %d개 틀림" % [_count, _bad])
	quit(1 if _bad else 0)


# ---------- 도구 ----------
func ctx_of(day: String, more: Dictionary = {}) -> Dictionary:
	var c := Facts.new().context({day = day, hour = 14, minute = 0, weekday = Day.weekday(day), unix = 0.0})
	c.merge(more, true)
	return c


func event(id: String, more: Dictionary = {}) -> Dictionary:
	var e := {id = id, type = "special", trigger = ["complete"], variants = [{emotion = "happy", text = "응."}]}
	e.merge(more, true)
	return e


## 시각과 저장이 정해진 모듈 하나
func module(at: String, saved: Dictionary = {}) -> Array:
	var ctx := Fake.make(at)
	if saved:
		ctx.store.write("events", saved)
	var m := Module.new()
	m.settle = 0.0
	root.add_child(m)
	m.setup(ctx)
	return [m, ctx]


func drop(m: Node) -> void:
	m.teardown()
	m.free()


func said(ctx: Dictionary) -> Array:
	return sent(ctx, &"dialogue.say").map(func(x: Dictionary) -> String: return x.text)


func sent(ctx: Dictionary, name: StringName) -> Array:
	return ctx.bus.sent.filter(func(x: Array) -> bool: return x[0] == name).map(func(x: Array) -> Dictionary: return x[1])


func started(ctx: Dictionary) -> Array:
	return sent(ctx, &"event.started").map(func(x: Dictionary) -> String: return x.id)


## 이야기를 끝까지 넘긴다
func read_on(m: Node, pick := 0) -> void:
	for i in 40:
		if not m.is_busy():
			return
		if m._now.phase == "choices":
			m.choose(pick)
		else:
			m.advance()


# ---------- 날짜 ----------
func _same_kit() -> void:
	var mine := FileAccess.get_file_as_string("res://modules/events/core/day_kit.gd")
	for other in ["calendar", "minigames"]:
		var path := "res://modules/%s/core/day_kit.gd" % other
		if FileAccess.file_exists(path):
			ok(FileAccess.get_file_as_string(path) == mine, "day_kit.gd가 %s의 것과 같다" % other)


func _dates() -> void:
	ok(Day.ordinal("1970-01-01") == 0, "날수의 시작")
	ok(Day.weekday("2026-12-22") == 2, "2026년 12월 22일은 화요일")
	ok(Day.add("2026-12-31", 1) == "2027-01-01" and Day.add("2028-02-28", 1) == "2028-02-29" and Day.add("2027-02-28", 1) == "2027-03-01", "달과 해를 넘긴다")
	for y in range(1999, 2041, 3):
		for m in range(1, 13):
			var d := Day.key(y, m, Day.days_in(y, m))
			var t := Time.get_datetime_dict_from_unix_time(Day.ordinal(d) * 86400)
			ok(Day.from_ordinal(Day.ordinal(d)) == d and t.year == y and t.month == m and t.weekday == Day.weekday(d), "날짜 셈 %s" % d)
	ok(not Day.is_day("2026-02-30") and not Day.is_day("2026-2-3") and not Day.is_day(3) and Day.is_day("2028-02-29"), "날짜 모양")
	ok(Day.add_months("2026-12", 1) == "2027-01" and Day.add_months("2026-01", -1) == "2025-12", "달 셈")


# ---------- 조건 ----------
func _conditions() -> void:
	var c := ctx_of("2026-12-24", {level = 2, weekday = 4, hour = 23, time = "night", weather = "snow", streak = 3, days = 9, away = 2, tasks_done = 5, tasks_today = 3, tasks_open = 0,
		seen = {a = {day = "2026-12-20", count = 1, choice = 1}}, games = {cans = {plays = 2, best = 30}}, game = {id = "cans", outcome = "great", score = 80}, focus_at = {night = 1}, minutes = 50})
	for good: Dictionary in [
		{}, {level = 2}, {only_level = [1, 2]}, {date = "12-24"}, {date = "12-20~01-05"}, {date = ["01-01", "12-24"]}, {weekday = 4}, {weekday = [0, 4]},
		{season = "winter"}, {time = ["night", "morning"]}, {hour = [22, 4]}, {weather = "snow"}, {streak = 3}, {away = 2}, {tasks_done = 5}, {tasks_today = 3},
		{seen = "a"}, {not_seen = "b"}, {since = {event = "a", days = 4}}, {choice = {a = 1}}, {choice = {a = [0, 1]}},
		{game = {id = "cans"}}, {game = {outcome = ["great", "good"], min_score = 80}}, {played = {id = "cans", times = 2}}, {played = {times = 2}},
		{focus_at = "night"}, {any = [{level = 4}, {weather = "snow"}]}, {"not": {weather = "rain"}}, {chance = 1.0}, {minutes = 50, level = 1},
	]:
		ok(Rules.met(good, c, "x"), "맞아야 하는 조건 %s" % [good])
	for no: Dictionary in [
		{level = 3}, {only_level = 1}, {date = "12-25"}, {date = "01-01~12-23"}, {weekday = [0, 6]}, {season = "summer"}, {time = "day"}, {hour = [4, 22]}, {weather = "rain"},
		{streak = 4}, {away = 3}, {tasks_open = 1}, {seen = ["a", "b"]}, {not_seen = "a"}, {since = {event = "a", days = 5}}, {since = {event = "none", days = 0}}, {choice = {a = 0}}, {choice = {b = 0}},
		{game = {id = "doodle"}}, {game = {min_score = 81}}, {played = {id = "doodle"}}, {any = [{level = 4}, {weather = "rain"}]}, {"not": {weather = "snow"}}, {chance = 0.0}, {planned = true}, {"없는조건": 1}, {level = 2, weather = "rain"},
	]:
		ok(not Rules.met(no, c, "x"), "맞지 않아야 하는 조건 %s" % [no])
	ok(not Rules.met({game = {id = "cans"}}, ctx_of("2026-12-24"), "x"), "방금 한 게임이 없으면 맞지 않는다")
	# 확률은 하루 안에서 흔들리지 않고, 여러 날을 보면 고르게 나온다
	var hits := 0
	for i in 2000:
		var day := Day.add("2026-01-01", i)
		var a := Rules.met({chance = 0.3}, ctx_of(day), "x")
		hits += int(a)
		if i < 50:
			ok(a == Rules.met({chance = 0.3}, ctx_of(day), "x"), "같은 날의 확률은 같다")
	ok(absf(hits / 2000.0 - 0.3) < 0.04, "확률 0.3이 %.3f" % (hits / 2000.0))


func _countdowns() -> void:
	var list := [{id = "1", title = "중간고사", kind = "exam", days = 1}, {id = "2", title = "보고서", kind = "deadline", days = 0}, {id = "3", title = "토익", kind = "exam", days = -2}]
	var c := ctx_of("2026-12-22", {countdowns = list})
	ok(Rules.find_countdown({kind = "exam", within = 1}, list).title == "중간고사", "내일 시험")
	ok(Rules.find_countdown({kind = "exam", passed = 2}, list).title == "토익", "지난 시험")
	ok(Rules.met({countdown = {kind = "deadline", within = 0}}, c) and not Rules.met({countdown = {kind = "deadline", within = 3, at_least = 1}}, c), "오늘 마감과 다가오는 마감을 가른다")
	ok(not Rules.met({countdown = {kind = "event", within = 9}}, c) and not Rules.met({countdown = {kind = "exam", passed = 1}}, c), "없는 날")


func _repeats() -> void:
	var c := ctx_of("2026-12-22")
	for x: Array in [
		["story", {}, "2026-12-01", false], ["special", {}, "2026-12-22", false], ["special", {}, "2026-12-21", true], ["ambient", {}, "2026-12-22", true], ["note", {}, "2026-12-22", true],
		["special", {cooldown_days = 3}, "2026-12-20", false], ["special", {cooldown_days = 3}, "2026-12-19", true], ["story", {repeat = "daily"}, "2026-12-21", true], ["special", {repeat = "once"}, "2026-01-01", false],
		["story", {}, "", false], ["special", {}, "", true], ["special", {cooldown_days = 300}, "2025-12-22", true],
	]:
		var e := event("e", {type = x[0]})
		e.merge(x[1], true)
		c.seen = {e = {day = x[2], count = 1}}
		ok(Rules.can_play(e, c) == x[3], "되풀이 %s %s, 마지막 %s" % [x[0], x[1], x[2]])
	c.seen = {}
	ok(Rules.can_play(event("e", {type = "story"}), c), "처음 보는 이야기")


func _choosing() -> void:
	var c := ctx_of("2026-12-22")
	var a := event("a", {type = "ambient", priority = 50})
	var s := event("s")
	var s2 := event("s2", {priority = 2})
	var s3 := event("s3", {priority = 2})
	var story := event("story", {type = "story", priority = -5})
	ok(Rules.choose([a, s, s2, s3], "complete", c).id == "s2", "priority가 높은 것, 같으면 먼저 적힌 것")
	ok(Rules.choose([a, s2, story], "complete", c).id == "story", "이야기가 특별보다 먼저")
	ok(Rules.choose([a], "arrive", c).is_empty(), "부른 이름이 다르면 나오지 않는다")
	ok(Rules.choose([event("o", {place = "office"})], "complete", c).is_empty(), "다른 장소의 것은 나오지 않는다")
	c.focusing = true
	ok(Rules.choose([a, s, story], "complete", c).is_empty(), "집중 중에는 고르지 않는다")
	var short := event("short", {trigger = ["start", "focusTouch"]})
	var long := event("long", {type = "story", trigger = ["start"], beats = [{text = "."}]})
	long.erase("variants")
	ok(Rules.choose([long, short], "start", c).id == "short", "집중을 시작할 때는 한마디만 된다")


# ---------- 웹 버전과 같은지 ----------
func _web_events(place: String) -> Array:
	var b := Book.new()
	b.open(place)
	return b.events.filter(func(e: Dictionary) -> bool: return "_web_" in e.file)


func _fixture(name: String) -> Variant:
	return Checker.whole(JSON.parse_string(FileAccess.get_file_as_string("res://modules/events/tests/fixtures/" + name)))


func _web_parity() -> void:
	var cases: Array = _fixture("web_parity.json")
	var books := {campus = _web_events("campus"), office = _web_events("office")}
	ok(books.campus.size() == 59 and books.office.size() == 84, "웹에서 옮긴 이벤트 수 %d, %d" % [books.campus.size(), books.office.size()])
	var wrong := []
	for x: Dictionary in cases:
		var c := ctx_of(x.context.day)
		c.merge(x.context, true)
		c.place = x.place
		c.seen = {}
		for id: String in x.context.seen:
			c.seen[id] = {day = x.context.seen[id], count = 1}
		var got: Variant = Rules.choose(books[x.place], x.trigger, c).get("id", "")
		if got != x.want:
			wrong.append("%s %s: %s 대신 %s %s" % [x.place, x.trigger, x.want, got, x.context])
	ok(wrong.is_empty() and cases.size() == 500, "웹 버전과 고른 것이 같다(%d개 가운데 %d개 다름) %s" % [cases.size(), wrong.size(), wrong.slice(0, 5)])


func _web_texts() -> void:
	var want: Dictionary = _fixture("web_texts.json")
	for place: String in want:
		var mine := {}
		for e: Dictionary in _web_events(place):
			mine[e.id] = (e.get("beats", []) + e.get("variants", [])).map(func(l: Dictionary) -> String: return l.text) + e.get("choices", []).map(func(c: Dictionary) -> String: return c.reply)
		for id: String in want[place]:
			ok(mine.get(id) == want[place][id], "원문 그대로 %s/%s" % [place, id])


# ---------- 검사기 ----------
func _checker() -> void:
	var good := {id = "ok", type = "special", trigger = "arrive", variants = ["안녕, 왔어?"]}
	var c := Checker.new()
	ok(c.read_text(JSON.stringify(good), "a.json").size() == 1 and c.issues.is_empty(), "짧게 적은 이벤트도 읽는다")
	# [더할 값, 메시지에 들어 있어야 할 말]
	for x: Array in [
		[{id = "큰일"}, "영어 소문자"], [{id = null}, "'id'가 없습니다"], [{type = "storry"}, "story"], [{trigger = "arive"}, "arrive"], [{trigger = []}, "언제 나올지"],
		[{when = {wether = "rain"}}, "weather"], [{when = {weather = "rainy"}}, "rain"], [{when = {date = "13-01"}}, "date"], [{when = {level = 9}}, "1에서 4"], [{when = {chance = 3}}, "0"],
		[{when = {countdown = {kind = "test"}}}, "exam"], [{when = {any = {level = 1}}}, "any"], [{when = {hour = [3]}}, "hour"], [{when = {weekday = 8}}, "0에서 6"],
		[{variants = ["ㅋ".repeat(91)]}, "91자"], [{variants = [{emotion = "hapy", text = "응"}]}, "happy"], [{variants = []}, "하나 이상"], [{beats = [{emotion = "happy", text = "응"}]}, "가운데 하나만"],
		[{choices = [{text = "응", emotion = "happy", reply = "그래"}]}, "두 개"], [{variants = ["{task} 다 했어?"]}, "'task'이 있어야"], [{variants = ["{name} 안녕"]}, "채울 수 없는"],
		[{place = "campus", variants = ["안녕하세요."]}, "반말"], [{variants = ["왜 이제 왔어."]}, "탓하거나"], [{effects = [{type = "stamp"}]}, "'kind'이 필요"], [{effects = [{type = "gift"}]}, "minigame"],
		[{repeat = "weekly"}, "daily"], [{cooldown_days = -1}, "cooldown_days"], [{speed = 3}, "speed"], [{variants = [{emotion = "happy", motion = "wave"}]}, "seconds"],
		[{calendar = {stamp = "star"}}, "이름이 필요"], [{ai = "chat"}, "arrive"],
	]:
		var e := good.duplicate(true)
		e.merge(x[0], true)
		if x[0].has("id") and x[0].id == null:
			e.erase("id")
		var k := Checker.new()
		k.read_text(JSON.stringify(e), "b.json")
		var text := "\n".join(k.issues.map(Checker.say))
		ok(x[1] in text and "b.json" in text, "%s 때 '%s'를 알려 준다. 나온 말: %s" % [x[0], x[1], text])
	var broken := Checker.new()
	ok(broken.read_text("{\n \"id\": \"a\"\n \"type\": 1 }", "c.json").is_empty() and "3번째 줄" in broken.issues[0].where, "깨진 JSON은 줄을 알려 준다: %s" % [broken.issues])
	# 함께 볼 때만 알 수 있는 것
	var t := Checker.new()
	var list := t.read_text(JSON.stringify({events = [good, good.merged({id = "later"}, true), good.merged({id = "ref", when = {seen = "nobody"}}, true)]}), "d.json")
	t.together(list)
	var text := "\n".join(t.issues.map(Checker.say))
	ok("nobody" in text, "없는 이벤트를 가리키면 알려 준다: %s" % text)


func _all_data() -> void:
	for place in ["campus", "office"]:
		var b := Book.new()
		b.open(place)
		var errors := b.issues.filter(func(i: Dictionary) -> bool: return i.level == "error")
		ok(errors.is_empty(), "%s의 이벤트가 모두 검사를 통과한다: %s" % [place, errors.map(Checker.say)])
		for t in ["start", "complete", "quit", "headpat", "poke", "cheek", "focusTouch", "silence", "arrive", "back"]: # 무엇을 해도 할 말이 하나는 있다
			var c := ctx_of("2026-10-07", {place = place, level = 1, seen = {"first-hello": {day = "2026-01-01"}, "first-finish": {day = "2026-01-01"}}, focusing = t in ["start", "focusTouch"]})
			ok(not Rules.choose(b.events, t, c).is_empty(), "%s에서 %s 때 할 말이 있다" % [place, t])


## 새로 쓴 이벤트가 정말 나올 수 있는지, 조건을 맞춰 하나씩 불러 본다
func _reachable() -> void:
	var b := Book.new()
	b.open("campus")
	var old := {}
	for e: Dictionary in b.events: # 예전 이야기는 이미 보았다고 친다
		if "_web_" in e.file or e.type == "story":
			old[e.id] = {day = "2026-06-01", count = 1, choice = 0}
	var base := {level = 4, days = 20, streak = 4, today = 1}
	var at := func(kind: String, days: int) -> Dictionary: return {countdowns = [{id = "1", title = "그날", kind = kind, days = days}]}
	# 이름: [부를 이름, 날짜(비우면 여러 날을 본다), 더할 상황]
	var want := {
		"exam-eve": ["arrive", "2026-10-13", at.call("exam", 1)], "exam-day": ["arrive", "2026-10-14", at.call("exam", 0)], "exam-after": ["complete", "2026-10-15", at.call("exam", -1)],
		"deadline-near": ["arrive", "2026-10-13", at.call("deadline", 2)], "deadline-done": ["arrive", "2026-10-13", at.call("deadline", -1)],
		"umbrella": ["complete", "2026-10-13", {weather = "rain"}], "rain-sound": ["silence", "2026-10-13", {weather = "rain"}], "first-snow": ["arrive", "2026-12-10", {weather = "snow"}],
		"cold-room": ["silence", "2026-12-10", {time = "morning"}], "hot-day": ["silence", "2026-07-20", {time = "day"}], "new-leaf": ["complete", "2026-04-20", {}], "red-bean-again": ["complete", "2026-10-13", {}],
		"dongji": ["arrive", "2026-12-22", {}], "exam-season": ["arrive", "2027-01-25", {}], "valentine": ["arrive", "2027-02-14", {}], "tanabata": ["arrive", "2027-07-07", {}], "monday-morning": ["arrive", "2026-10-12", {time = "morning"}],
		"all-cleared": ["taskDone", "2026-10-13", {tasks_today = 2}], "three-done": ["taskDone", "2026-10-13", {tasks_today = 3, tasks_open = 1}], "task-done": ["taskDone", "2026-10-13", {}], "three-in-row": ["complete", "2026-10-13", {}],
		"game-doodle": ["minigame", "2026-10-13", {game = {id = "doodle", outcome = "good"}}], "game-great": ["minigame", "2026-10-13", {game = {id = "cans", outcome = "great"}}],
		"game-cans": ["minigame", "2026-10-13", {game = {id = "cans", outcome = "done"}}], "game-refs": ["minigame", "2026-10-13", {game = {id = "refs", outcome = "done"}}],
		"game-sill": ["minigame", "2026-10-13", {game = {id = "sill", outcome = "good"}}], "game-any": ["minigame", "2026-10-13", {game = {id = "mine", outcome = "done"}}],
		"doze-off": ["silence", "", {time = "day"}], "desk-nap": ["silence", "2026-10-13", {time = "night"}], "big-stretch": ["breakEnd", "2026-10-13", {today = 2, offer = []}], "caught-yawn": ["silence", "", {time = "morning"}],
		"task-check": ["taskCheck", "2026-10-13", {task = true}],
	}
	for e: Dictionary in b.events:
		if "_web_" in e.file or e.get("pinnable", false):
			continue
		if not want.has(e.id):
			ok(false, "시험에 없는 새 이벤트 %s. want에 더해 주세요" % e.id)
			continue
		var got := ""
		for i in 1 if want[e.id][1] != "" else 60:
			var day: String = want[e.id][1] if want[e.id][1] != "" else Day.add("2026-10-01", i)
			var c := ctx_of(day)
			c.merge(base, true)
			c.merge(want[e.id][2], true)
			c.seen = old.duplicate()
			c.seen.erase(e.id)
			got = Rules.choose(b.events, want[e.id][0], c).get("id", "")
			if got == e.id:
				break
		ok(got == e.id, "조건이 맞으면 '%s'가 나온다. 나온 것: %s" % [e.id, got])


# ---------- 저장 ----------
func _migration() -> void:
	var web := {
		place = "campus", affection = 47, sessions = [
			{day = "2026-12-20", minutes = 25, ended = 1.0, place = "campus"}, {day = "2026-12-20", minutes = 50, place = "campus"}, {day = "2026-12-21", minutes = 25}, {day = "엉터리", minutes = 25}, {day = "2026-12-21", minutes = -3},
		],
		legacy = {minutes = 300, days = 4, lastDay = "2026-12-21"}, seen = {"first-hello": "2026-12-20"}, recent = ["안녕"], record = {win = 2, lose = 1}, promise = "coffee", lastVisit = 1.7e12,
		note = {topic = "first", pick = "miss", day = "2026-12-21", at = 1.0, promise = "coffee", text = "과제부터 끝낼 것 같다", taskId = "t1"},
		parked = {office = {affection = 90, seen = {"talk-casual": "2026-11-02"}, recent = [], record = {win = 0, lose = 0}, note = null, promise = null, lastVisit = 0}},
		tasks = [{id = "t1", text = "과제", created = 1.7e12, due = "2026-12-23"}, {id = "t2", text = "메일", created = 1.7e12, done = 1.7e12}, {broken = true}],
		moments = {hello = 1.7e12}, voice = true, somethingNew = {kept = [1, 2]},
	}
	var s := Migrate.load_state(JSON.parse_string(JSON.stringify(web)))
	ok(s.version == 2 and s.place == "campus" and s.bonds.campus.affection == 47 and s.bonds.office.affection == 90, "호감도는 장소마다 따로 옮긴다")
	ok(s.bonds.campus.days == {"2026-12-20": [2, 75]} and s.bonds.office.days == {"2026-12-21": [1, 25]}, "집중은 날마다 모으고 틀린 것은 버린다: %s" % [s.bonds])
	ok(Facts.total_of(s.bonds.office) == 325 and Facts.days_of(s.bonds.office) == 4, "예전에 더해 둔 분과 날")
	ok(s.bonds.campus.seen["first-hello"].day == "2026-12-20" and s.bonds.office.seen.has("talk-casual"), "본 이야기")
	ok(s.bonds.campus.note.task_id == "t1" and s.bonds.campus.promise == "coffee" and s.bonds.campus.record == {win = 2, lose = 1}, "쪽지와 약속")
	ok(s.tasks.size() == 2 and s.tasks.t1.due == "2026-12-23" and s.tasks.t2.done != "" and s.longest == 50, "할 일")
	ok(s.somethingNew == {kept = [1.0, 2.0]} and not s.has("voice") and s.moments.hello == 1700000000000, "모르는 값은 남긴다")
	var old := Migrate.load_state({affection = 12, seen = ["first-hello", 3], totalMinutes = 80, streak = 3, lastDay = "2025-01-02"})
	ok(old.place == "office" and old.bonds.office.seen["first-hello"].count == 1 and Facts.total_of(old.bonds.office) == 80, "목록으로 적던 때의 것: %s" % [old.bonds.office])
	ok(not Rules.can_play(event("first-hello", {type = "story"}), ctx_of("2026-12-22", {seen = old.bonds.office.seen})), "날짜가 없어도 본 이야기는 다시 나오지 않는다")
	ok(Checker.whole(Migrate.load_state(JSON.parse_string(JSON.stringify(s)))) == Checker.whole(s), "저장하고 다시 읽어도 같다")
	var hurt: Dictionary = s.duplicate(true)
	hurt.bonds.campus.seen = "?"
	hurt.bonds.campus.days["2026-12-22"] = "?"
	hurt.tasks.t1 = 7
	hurt.version = 9
	hurt.bonds.campus.next_feature = 1
	var saved := Migrate.load_state(hurt)
	ok(saved.bonds.campus.affection == 47 and saved.bonds.campus.seen == {} and saved.bonds.campus.days.size() == 1 and saved.tasks.size() == 1, "깨진 부분만 버린다")
	ok(saved.version == 9 and saved.bonds.campus.next_feature == 1, "더 새로운 판의 값을 지우지 않는다")
	for junk: Variant in [null, [], "x", {}, {bonds = 3}]:
		ok(Migrate.load_state(junk).bonds.campus.affection == 0, "읽을 수 없으면 새로 시작한다: %s" % [junk])


# ---------- 흐름 ----------
func _flow() -> void:
	var got := module("2026-12-22 14:00")
	var m: Module = got[0]
	var ctx: Dictionary = got[1]
	var bus: RefCounted = ctx.bus
	ok(bus.names()[0] == &"events.ready" and &"events.catalog" in bus.names(), "준비를 알린다")
	bus.publish(&"events.trigger", {name = "arrive"})
	ok(m.is_busy() and started(ctx) == ["first-hello"], "처음 켜면 첫 만남")
	var before := said(ctx)
	bus.publish(&"events.trigger", {name = "poke"})
	ok(said(ctx) == before, "이야기 중에 다른 이야기가 끼어들지 않는다")
	for i in 4:
		bus.publish(&"events.advance", {})
	ok(sent(ctx, &"events.choices").size() == 1 and sent(ctx, &"events.choices")[0].items.size() == 2, "대사가 끝나면 선택지")
	bus.publish(&"events.advance", {})
	ok(m.is_busy() and m._now.phase == "choices", "고르기 전에는 넘어가지 않는다")
	bus.publish(&"events.choose", {index = 7})
	ok(m._now.phase == "choices", "없는 번호는 무시한다")
	bus.publish(&"events.choose", {index = 1})
	ok(m._now.phase == "reply" and m.facts.bond().affection > 0, "고르면 대답하고 호감도가 오른다")
	bus.publish(&"events.advance", {})
	ok(not m.is_busy() and sent(ctx, &"event.finished")[0] == {id = "first-hello", result = {outcome = "done", choice = 1}}, "끝을 알린다: %s" % [sent(ctx, &"event.finished")])
	ok(sent(ctx, &"events.moment").any(func(x: Dictionary) -> bool: return x.id == "hello"), "순간을 모은다")
	drop(m)
	var saved: Dictionary = ctx.store.read("events")
	ok(saved.version == 2 and saved.bonds.campus.seen["first-hello"].choice == 1, "고른 것까지 저장한다")
	ok(bus.heard.values().all(func(l: Array) -> bool: return l.is_empty()), "내리면 아무것도 듣지 않는다")
	# 다시 켜도 이어진다
	var again := module("2026-12-22 14:10", saved)
	bus = again[1].bus
	bus.publish(&"events.trigger", {name = "arrive"})
	ok("first-hello" not in started(again[1]), "금방 돌아오면 다시 첫인사를 하지 않는다")
	read_on(again[0])
	var points: int = again[0].facts.bond().affection
	bus.publish(&"events.play", {id = "first-hello", preview = true})
	read_on(again[0])
	ok(again[0].facts.bond().affection == points and again[0].facts.bond().seen["first-hello"].count == 1, "미리보기는 아무것도 남기지 않는다")
	bus.publish(&"events.play", {id = "plant-professor"})
	bus.publish(&"events.skip", {})
	ok(again[0].facts.bond().seen.has("plant-professor") and again[0].facts.bond().affection == points, "건너뛰어도 손해가 없다")
	drop(again[0])


func _met_before() -> Dictionary:
	var s := Migrate.fresh()
	for id in ["first-hello", "first-finish", "note-intro"]:
		s.bonds.campus.seen[id] = {day = "2026-12-01", count = 1, choice = 0}
	s.bonds.campus.last_visit = 1.0
	return s


func _focus_is_quiet() -> void:
	var got := module("2026-10-13 14:00", _met_before())
	var m: Module = got[0]
	var ctx: Dictionary = got[1]
	var bus: RefCounted = ctx.bus
	bus.publish(&"events.play", {id = "plant-professor"})
	m.advance()
	bus.publish(&"focus.started", {minutes = 25, task_id = ""})
	ok(not m.facts.bond().seen.has("plant-professor"), "집중을 시작해서 끊긴 이야기는 본 것으로 치지 않는다")
	ok(sent(ctx, &"event.finished")[0].result.outcome == "interrupted" and not m.is_busy(), "이야기를 바로 멈춘다")
	bus.sent.clear()
	for name in ["arrive", "complete", "silence", "idle", "breakEnd", "taskDone", "minigame", "dayOpened", "headpat", "reveal", "taskCheck"]:
		bus.publish(&"events.trigger", {name = name})
	bus.publish(&"task.completed", {id = "a", text = "과제"})
	bus.publish(&"events.play", {id = "plant-professor"})
	bus.publish(&"calendar.day_opened", {date = "2026-10-13"})
	ok(said(ctx).is_empty() and started(ctx).is_empty(), "집중 중에는 무엇이 와도 조용하다: %s" % [said(ctx)])
	bus.publish(&"events.trigger", {name = "focusTouch"})
	ok(said(ctx).size() == 1 and sent(ctx, &"events.choices").is_empty(), "먼저 건드리면 한마디만 한다")
	bus.sent.clear()
	bus.publish(&"focus.quit", {})
	ok(said(ctx).size() == 1 and m.facts.bond().affection == 0, "그만두어도 벌이 없다")
	bus.publish(&"focus.started", {minutes = 25})
	bus.publish(&"focus.finished", {minutes = 25, task_id = ""})
	ok(m.facts.bond().affection == 10 and m.facts.bond().days["2026-10-13"] == [1, 25], "마치면 분의 0.4만큼 오른다")
	read_on(m)
	bus.publish(&"focus.started", {minutes = 50})
	bus.publish(&"focus.finished", {minutes = 10, finished = false})
	ok(m.facts.bond().days["2026-10-13"] == [1, 25], "끝까지 하지 않은 것은 더하지 않는다")
	drop(m)


func _notes_and_promises() -> void:
	var saved := _met_before()
	saved.tasks = {t = {text = "보고서", created = "2026-10-13", done = ""}}
	saved.bonds.campus.note = {topic = "next", pick = "miss", day = "2026-10-13", at = 1.0, promise = "coffee", text = "이번엔 25분 할 것 같다", minutes = 25}
	saved.bonds.campus.days = {"2026-10-12": [1, 25]}
	var got := module("2026-10-13 14:00", saved)
	var m: Module = got[0]
	var ctx: Dictionary = got[1]
	ctx.bus.publish(&"focus.started", {minutes = 50, task_id = "t"})
	ctx.bus.publish(&"focus.finished", {minutes = 50, task_id = "t"})
	for i in 6:
		read_on(m)
	var order := started(ctx)
	ok("task-check" in order and "reveal-won-3" in order and order.find("task-check") < order.find("reveal-won-3"), "끝나면 할 일을 묻고 쪽지를 편다: %s" % [order])
	ok(sent(ctx, &"events.command").any(func(x: Dictionary) -> bool: return x.command == "todo_done" and x.id == "t"), "다 끝냈다고 하면 체크를 부탁한다")
	ok(m.facts.bond().promise == "coffee" and m.facts.bond().record.win == 1 and m.facts.bond().note == null, "하린이 틀리면 약속이 생긴다")
	ok(said(ctx).any(func(t: String) -> bool: return "이번엔 25분 할 것 같다" in t), "쪽지에 적은 글을 읽는다")
	ok(said(ctx).any(func(t: String) -> bool: return "\"보고서\"" in t), "할 일 이름을 채워 묻는다")
	ctx.clock.put("2026-10-14 14:00")
	ctx.bus.publish(&"events.trigger", {name = "arrive"})
	ok(started(ctx).back() == "promise-coffee", "다음에 만나면 약속을 지킨다: %s" % [started(ctx).back()])
	read_on(m)
	ok(m.facts.bond().promise == null, "지킨 약속은 지운다")
	drop(m)


func _holding() -> void:
	var got := module("2026-10-13 14:00", _met_before())
	var m: Module = got[0]
	var ctx: Dictionary = got[1]
	ctx.bus.publish(&"events.hold", {on = true})
	ctx.bus.publish(&"focus.started", {minutes = 25})
	ctx.bus.sent.clear()
	ctx.bus.publish(&"focus.finished", {minutes = 25})
	ok(said(ctx).is_empty(), "글을 적는 동안에는 미룬다: %s" % [said(ctx)])
	ctx.bus.publish(&"events.hold", {on = false})
	ok(said(ctx).size() > 0, "다 적으면 미룬 이야기가 나온다")
	drop(m)


func _pins() -> void:
	var got := module("2026-10-13 14:00", _met_before())
	var m: Module = got[0]
	var ctx: Dictionary = got[1]
	ok(sent(ctx, &"events.catalog")[0].items.any(func(x: Dictionary) -> bool: return x.id == "plan-lunch" and x.title == "같이 점심"), "달력에 넣을 수 있는 것을 알려 준다")
	ctx.bus.publish(&"calendar.slots", {slots = {"2026-10-13": {event = "plan-lunch"}, "2026-10-14": {event = "없는-것"}}})
	ctx.bus.publish(&"events.trigger", {name = "arrive"})
	ok(started(ctx) == ["plan-lunch"], "달력에 넣은 것이 먼저 나온다: %s" % [started(ctx)])
	read_on(m)
	ctx.bus.sent.clear()
	ctx.bus.publish(&"focus.started", {minutes = 25})
	ctx.bus.publish(&"focus.finished", {minutes = 25})
	read_on(m)
	ok("plan-lunch" not in started(ctx) and started(ctx).size() > 0, "같은 날 두 번 나오지 않는다")
	ctx.clock.put("2026-10-14 14:00")
	ctx.bus.sent.clear()
	ctx.bus.publish(&"events.trigger", {name = "arrive"})
	ok(started(ctx).size() == 1 and started(ctx)[0] != "plan-lunch", "없는 이벤트를 적어 두어도 멈추지 않는다")
	drop(m)
	var b := Book.new()
	b.open("campus")
	var planned := b.events.filter(func(e: Dictionary) -> bool: return e.get("pinnable", false))
	ok(planned.size() >= 4 and planned.all(func(e: Dictionary) -> bool: return e.when.get("planned") == true and not Rules.met(e.when, ctx_of("2026-10-13"), e.id)), "달력에 넣지 않으면 저절로 나오지 않는다")


func _calendar_range() -> void:
	var saved := _met_before()
	saved.bonds.campus.seen["plant-professor"] = {day = "2026-12-03", count = 1}
	var got := module("2026-12-22 14:00", saved)
	got[1].bus.publish(&"calendar.range_opened", {from = "2026-11-29", to = "2027-01-09"})
	var items: Array = sent(got[1], &"events.dated")[0].items
	ok(items.any(func(x: Dictionary) -> bool: return x.date == "2026-12-22" and x.title == "동지"), "그날의 이벤트를 알려 준다: %s" % [items])
	ok(items.any(func(x: Dictionary) -> bool: return x.date == "2026-12-03" and x.kind == "seen"), "본 이야기도 알려 준다")
	ok(items.all(func(x: Dictionary) -> bool: return x.date >= "2026-11-29" and x.date <= "2027-01-09"), "펼친 기간만")
	var twice := {}
	for x: Dictionary in items:
		ok(not twice.has(x.date + x.title), "한 날에 같은 이름은 한 번만 %s %s" % [x.date, x.title])
		twice[x.date + x.title] = true
	drop(got[0])


func _minigames() -> void:
	var got := module("2026-10-13 14:00", _met_before())
	var m: Module = got[0]
	var ctx: Dictionary = got[1]
	ctx.bus.publish(&"minigames.opened", {id = "cans"})
	ctx.bus.publish(&"events.trigger", {name = "silence"})
	ok(said(ctx).is_empty(), "미니게임을 하는 동안 끼어들지 않는다")
	ctx.bus.publish(&"minigame.finished", {id = "cans", score = 90, outcome = "great"})
	ctx.bus.publish(&"minigames.closed", {id = "cans"})
	ok(started(ctx).back() == "game-great" and m.facts.state.games.cans.plays == 1, "결과를 보고 말한다")
	ctx.bus.sent.clear()
	ctx.bus.publish(&"minigame.finished", {id = "cans", score = 0, outcome = "skipped"})
	ok(said(ctx).is_empty() and m.facts.state.games.cans.plays == 1, "하다가 닫으면 아무 말도 하지 않는다")
	drop(m)


## 사용자가 자기 폴더에 넣은 이벤트가 저절로 읽히고, 같은 id면 덮는다
func _user_folder() -> void:
	DirAccess.make_dir_recursive_absolute("user://events")
	var path := "user://events/zz_test_only.json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify({place = "campus", events = [
		{id = "my-own", type = "special", trigger = "arrive", priority = 99, variants = ["내가 적은 말이야."]},
		{id = "task-done", type = "ambient", trigger = "taskDone", variants = ["바꾼 말이야."]},
		{id = "broken-one", type = "special", trigger = "arrive"},
	]}))
	f.close()
	var got := module("2026-10-13 14:00", _met_before())
	got[1].bus.publish(&"events.trigger", {name = "arrive"})
	ok(said(got[1]) == ["내가 적은 말이야."], "넣은 이벤트가 나온다: %s" % [said(got[1])])
	ok(got[0].book.find("task-done").variants[0].text == "바꾼 말이야.", "같은 id면 바꾼다")
	ok(got[0].book.find("broken-one").is_empty() and sent(got[1], &"events.issues").size() == 1, "틀린 것만 빼고 알려 준다")
	drop(got[0])
	DirAccess.remove_absolute(path)


func _places() -> void:
	var saved := Migrate.fresh()
	saved.place = "office"
	saved.bonds.office.affection = 100
	for id in ["first-hello", "first-finish", "note-intro"]:
		saved.bonds.office.seen[id] = {day = "2026-10-01", count = 1}
	saved.bonds.office.last_visit = 1.0
	var got := module("2026-10-13 14:00", saved)
	ok(got[0].facts.level() == 2, "회사에서는 말을 놓기 전까지 2단계")
	got[1].bus.publish(&"events.facts", {place = "campus", weather = "snow", tasks = [{id = "x", text = "빌린 책 반납", due = "2026-10-13"}]})
	ok(got[0].facts.state.place == "campus" and got[0].facts.level() == 1 and got[0].book.events[0].place == "campus", "장소를 바꾸면 그곳의 이야기를 읽는다")
	ok(got[0].facts.today_tasks("2026-10-13").size() == 1 and got[0].facts.weather == "snow", "할 일과 날씨를 받는다")
	drop(got[0])

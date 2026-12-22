extends Node
## 이벤트 모듈. 통로의 소식을 듣고 지금 나올 이벤트를 골라 한 줄씩 내보낸다.
## 화면은 그리지 않는다. 대사는 dialogue.say로, 선택지는 events.choices로 나가고, 화면은 events.advance와 events.choose로 답한다.
## 집중 중에는 아무 이야기도 시작하지 않고, 이야기 중에 집중을 시작하면 그 자리에서 멈춘다(본 것으로 치지 않는다).

const Day := preload("core/day_kit.gd")
const Rules := preload("core/rules.gd")
const Facts := preload("core/facts.gd")
const Book := preload("core/book.gd")
const Note := preload("core/folded_note.gd")
const Migrate := preload("core/migrate.gd")

const ID := "events"
const SETTLE := 1.4 # 이야기 하나가 끝나고 다음 이야기까지(초)
const READ := 0.07 # 한 글자를 읽는 시간(초). 한마디로 끝난 이야기 뒤에 이만큼 더 쉰다
const PINNED: Array[String] = ["arrive", "complete", "breakEnd", "dayOpened"] # 달력에 넣어 둔 이벤트가 나올 수 있는 때

const WAITS: Array[String] = ["arrive", "complete", "breakEnd", "reveal", "taskCheck", "minigame"] # 미뤄 두었다가 나중에라도 보여 줄 때

var facts := Facts.new()
var book := Book.new()
var settle := SETTLE
var pins: Dictionary = {} # { 날짜: 이벤트 id }. 달력이 알려 준다
var ctx: Dictionary = {}
var _moments: Array = []
var _now: Dictionary = {} # 지금 하는 이야기. 비어 있으면 조용한 때다
var _next: Array = [] # 이어서 볼 것: [부를 이름, 더할 상황]
var _turn := 0 # 이야기가 바뀔 때마다 하나씩 는다. 늦게 돌아온 타이머를 가려낸다
var _game_open := false
var _hold := false # 사용자가 글을 적는 중이거나 화면이 바빠 미뤄 달라고 한 때
var _hears := {}


func setup(given: Dictionary) -> void:
	ctx = given
	facts.state = Migrate.load_state(Day.read(ctx, ID))
	facts.focusing = false
	_moments = _read_moments()
	book.open(facts.state.place)
	_hears = {
		&"focus.started": _on_focus_started, &"focus.finished": _on_focus_finished, &"focus.quit": _on_focus_quit, &"focus.stopped": _on_focus_quit,
		&"task.created": _on_task, &"task.changed": _on_task, &"task.completed": _on_task_completed,
		&"minigame.finished": _on_minigame, &"minigames.opened": func(_d: Dictionary) -> void: _game_open = true, &"minigames.closed": func(_d: Dictionary) -> void: _game_open = false,
		&"calendar.day_opened": _on_day_opened, &"calendar.countdowns": func(d: Dictionary) -> void: facts.countdowns = d.get("items", []),
		&"calendar.slots": _on_slots, &"calendar.range_opened": _on_range,
		&"events.trigger": _on_trigger, &"events.facts": _on_facts,
		&"events.advance": func(_d: Dictionary) -> void: advance(), &"events.choose": func(d: Dictionary) -> void: choose(int(d.get("index", 0))),
		&"events.hold": _on_hold, &"events.skip": func(_d: Dictionary) -> void: skip(), &"events.play": _on_play,
	}
	Day.listen(ctx, _hears)
	_tell_ready()


func teardown() -> void:
	stop()
	save()
	Day.unlisten(ctx, _hears)
	_hears = {}
	book.events = []
	ctx = {}


func _tell_ready() -> void:
	_send(&"events.ready", {place = facts.state.place, events = book.events.size(), issues = book.issues.size()})
	if book.issues:
		_send(&"events.issues", {items = book.issues})
	_send(&"events.catalog", {items = book.events.filter(func(e: Dictionary) -> bool: return e.get("pinnable", false)).map(func(e: Dictionary) -> Dictionary: return {id = e.id, title = title_of(e)})})
	_send(&"events.facts_wanted", {})


func _send(name: StringName, data: Dictionary) -> void:
	Day.publish(ctx, name, data)


func save() -> void:
	if ctx.is_empty():
		return
	facts.bond().last_visit = Day.now(ctx).unix
	Day.write(ctx, ID, facts.state)


static func title_of(e: Dictionary) -> String:
	return e.calendar.title if e.get("calendar") is Dictionary else e.id


# ---------- 고르기 ----------
func is_busy() -> bool:
	return not _now.is_empty() or _game_open


## 지금 순간에 맞는 이벤트를 골라 시작한다. 없거나 지금은 안 되면 거짓
func run(trigger: String, extra: Dictionary = {}) -> bool:
	if ctx.is_empty() or is_busy():
		return false
	if _hold and trigger in WAITS:
		_next.append([trigger, extra])
		return false
	var c := facts.context(Day.now(ctx), extra)
	var e := {}
	if trigger in PINNED and not facts.focusing and pins.has(c.day):
		var pinned := book.find(pins[c.day])
		if not pinned.is_empty() and Rules.last_day(c.seen.get(pinned.id)) != c.day:
			e = pinned
	if e.is_empty():
		e = Rules.choose(book.events, trigger, c)
	return not e.is_empty() and play(e, c)


func play(e: Dictionary, c: Dictionary, preview := false) -> bool:
	_turn += 1
	var holes := {countdown = Rules.find_countdown(e.get("when", {}).get("countdown", {"within": 9999}), c.countdowns).get("title", "")}
	var lines: Array = e.get("beats", [])
	if e.has("variants"):
		lines = [facts.pick_fresh(e.variants, Rules.luck("%s %s %d" % [c.day, e.id, facts.bond().seen.get(e.id, {}).get("count", 0)]) if not preview else 0.0)]
	lines = lines.map(func(l: Dictionary) -> Dictionary:
		var filled := l.duplicate()
		if l.has("text"):
			filled.text = facts.fill(l.text, c.day, holes)
		return filled)
	_now = {event = e, lines = lines, at = -1, phase = "lines", choice = -1, day = c.day, value = c.minutes, preview = preview}
	_send(&"event.started", {id = e.id, type = e.type, title = title_of(e), long = lines.size() > 1 or e.has("choices")})
	_step()
	return true


# ---------- 이어 가기 ----------
## 다음 줄로. 화면이 글을 다 보여 주고 사용자가 넘겼을 때 부른다
func advance() -> void:
	if not _now.is_empty() and _now.phase != "choices":
		_step()


func _step() -> void:
	if _now.phase == "reply":
		_finish("done")
		return
	_now.at += 1
	var lines: Array = _now.lines
	if _now.at >= lines.size():
		if _now.event.has("choices"):
			_now.phase = "choices"
			_send(&"events.choices", {id = _now.event.id, items = _now.event.choices.map(func(c: Dictionary) -> String: return c.text)})
		else:
			_finish("done")
		return
	var only: bool = lines.size() == 1 and not _now.event.has("choices")
	_say(lines[_now.at], {index = _now.at, count = lines.size(), waits = not only})
	if only:
		_finish("done") # 한마디는 넘기기를 기다리지 않는다


func _say(l: Dictionary, more: Dictionary) -> void:
	if l.has("shot"):
		_send(&"events.shot", {shot = l.shot, cut = l.get("cut", "move")})
	if l.has("look"):
		_send(&"character.look", {target = l.look})
	if l.has("expression"):
		_send(&"character.express", {expression = l.expression, weight = 1.0, fade = 0.3, hold = l.get("seconds", 4.0)})
	if not l.has("text"): # 말 없이 몸짓만
		if l.has("motion"):
			_send(&"character.play", {motion = l.motion, priority = 2, fade = 0.4})
		_after(l.seconds, func() -> void: advance())
		return
	var out := {text = l.text, emotion = l.emotion, motion = l.get("motion", "none"), who = l.get("who", "harin"), before = l.get("before", 0.0), after = l.get("after", 0.0), event_id = _now.event.id}
	if _now.event.has("ai"):
		out.ai = _now.event.ai # AI가 켜져 있으면 이 사건으로 새 대사를 만들고, 못 만들면 text를 쓴다
		out.value = _now.value
	out.merge(more)
	_send(&"dialogue.say", out)


func choose(index: int) -> void:
	if _now.is_empty() or _now.phase != "choices" or index < 0 or index >= _now.event.choices.size():
		return
	var c: Dictionary = _now.event.choices[index]
	_now.choice = index
	_now.phase = "reply"
	if not _now.preview:
		if c.get("affection", 0) > 0:
			add_affection(c.affection)
		_apply(c.get("effects", []))
	var line := c.duplicate()
	line.text = c.reply
	_say(line, {index = _now.lines.size(), count = _now.lines.size() + 1, waits = true, chosen = c.text})


## 건너뛰기. 다시 나오지는 않고 아무 손해도 없다
func skip() -> void:
	if not _now.is_empty():
		_finish("skipped")


## 끼어든 일 때문에 멈춘다. 본 것으로 치지 않아 다음에 처음부터 다시 나온다
func stop() -> void:
	_next.clear()
	if not _now.is_empty():
		_finish("interrupted")


func _finish(outcome: String) -> void:
	var was := _now
	_now = {}
	_turn += 1
	var e: Dictionary = was.event
	if outcome != "interrupted" and not was.preview:
		facts.mark_seen(e, was.day, was.choice)
		var when: Dictionary = e.get("when", {})
		if when.has("promise"):
			facts.bond().promise = null
		if when.has("memory"):
			facts.memory = ""
			_send(&"events.memory_asked", {})
		if when.has("result"):
			_settle_note()
		if outcome == "done":
			_apply(e.get("effects", []))
	if was.lines.any(func(l: Dictionary) -> bool: return l.has("shot")):
		_send(&"events.shot", {shot = "seat", cut = "move"})
	_send(&"event.finished", {id = e.id, result = {outcome = outcome, choice = was.choice}})
	if was.preview:
		return
	_look_back()
	save()
	if outcome == "interrupted":
		return
	var rest := settle
	if settle > 0.0 and was.lines.size() == 1:
		rest += READ * String(was.lines[0].get("text", "")).length()
	_after(rest, _follow)


func _follow() -> void:
	while _next and not _hold and not is_busy() and not facts.focusing:
		var step: Array = _next.pop_front()
		if run(step[0], step[1]):
			return


func _after(seconds: float, action: Callable) -> void:
	if seconds <= 0.0 or not is_inside_tree():
		action.call()
		return
	var turn := _turn
	get_tree().create_timer(seconds).timeout.connect(func() -> void:
		if turn == _turn and not ctx.is_empty():
			action.call())


# ---------- 효과 ----------
func add_affection(n: int) -> void:
	var b := facts.bond()
	var was := facts.level()
	b.affection = int(b.affection) + n
	_send(&"events.affection", {value = n, total = b.affection, level = facts.level(), level_up = facts.level() > was, place = facts.state.place})


func _apply(effects: Array) -> void:
	var now := Day.now(ctx)
	for x: Dictionary in effects:
		match x.type:
			"affection": add_affection(int(x.value))
			"note":
				var b := facts.bond()
				b.note = Note.write(x.topic, x.pick, now.day, now.unix, facts.level(), facts.today_tasks(now.day), b.lengths)
				if b.note.is_empty():
					b.note = null
				else:
					_send(&"events.note", {state = "folded", topic = x.topic})
			"command":
				var out: Dictionary = x.duplicate()
				out.erase("type")
				if x.command == "todo_done" and not out.has("id"):
					out.id = facts.last_task
				_send(&"events.command", out)
			"stamp": _send(&"calendar.stamp", {date = now.day, kind = x.kind, by = "harin"})
			"minigame": _send(&"minigame.start", {id = x.get("id", "")})
			"publish": _send(StringName(x.name), x.get("data", {}))


func _settle_note() -> void:
	var b := facts.bond()
	var note: Variant = b.note
	b.note = null
	if not note is Dictionary or not note.has("result"):
		return
	b.record["win" if note.result == "won" else "lose"] += 1
	if note.result == "won" and b.promise == null:
		b.promise = note.promise
		_send(&"events.promise", {id = note.promise, title = Note.promise_name(note.promise, facts.state.place)})
	_send(&"events.note", {state = "opened", result = note.result})


func _read_moments() -> Array:
	var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(Book.home().path_join("moments.json")))
	return Book.Checker.whole(got.moments) if got is Dictionary and got.get("moments") is Array else []


## 새로 모은 순간. 한 번 모으면 사라지지 않고, 호감도와 상관없다
func _look_back() -> void:
	var c := facts.context(Day.now(ctx))
	for m: Dictionary in _moments:
		if not facts.state.moments.has(m.id) and Rules.met(m.when, c, m.id):
			facts.state.moments[m.id] = int(Day.now(ctx).unix * 1000)
			_send(&"events.moment", {id = m.id, name = m.name, how = m.how, icon = m.icon})


# ---------- 들은 소식 ----------
func _on_trigger(d: Dictionary) -> void:
	var name := str(d.get("trigger", d.get("name", "")))
	var extra := {}
	if name == "arrive":
		_new_day()
		var now := Day.now(ctx)
		var gap: float = now.unix - facts.bond().last_visit if facts.bond().last_visit > 0 else INF
		if gap < Facts.BACK_SOON and facts.bond().seen.has("first-hello"):
			name = "back"
		elif gap != INF:
			extra.away = floori(gap / 86400.0)
		_next = [["reveal", {}]] if name == "back" else []
	elif name == "breakEnd" and facts.context(Day.now(ctx)).result != null:
		name = "reveal"
	run(name, extra)
	save()


func _on_hold(d: Dictionary) -> void:
	_hold = d.get("on", false)
	if not _hold:
		_follow()


func _new_day() -> void:
	if Note.is_stale(facts.bond().note, Day.today(ctx)):
		facts.bond().note = null


func _on_focus_started(_d: Dictionary) -> void:
	stop()
	facts.focusing = true
	run("start")


func _on_focus_finished(d: Dictionary) -> void:
	if d.get("finished", d.get("completed", true)) == false: # 끝까지 하지 않은 것
		_on_focus_quit(d)
		return
	stop()
	facts.focusing = false
	var minutes := int(d.get("minutes", 0))
	_new_day()
	facts.add_focus(minutes, Day.now(ctx))
	Note.judge(facts.bond().note, "", minutes)
	add_affection(roundi(minutes * 0.4))
	facts.last_task = str(d.get("task_id", "")) if d.get("task_id") else ""
	_look_back()
	_next = [["taskCheck", {}], ["reveal", {}]]
	if not run("complete", {minutes = minutes}):
		_follow()
	save()


## 그만둬도 벌은 없다. 쪽지도 접힌 채로 남는다
func _on_focus_quit(_d: Dictionary) -> void:
	stop()
	facts.focusing = false
	run("quit")


func _on_task(d: Dictionary) -> void:
	facts.put_task(d, Day.today(ctx))
	Day.write(ctx, ID, facts.state)


func _on_task_completed(d: Dictionary) -> void:
	var all := d.duplicate()
	all.done = true
	facts.put_task(all, Day.today(ctx))
	Note.judge(facts.bond().note, str(d.get("id", "")))
	_look_back()
	if not facts.focusing:
		if facts.context(Day.now(ctx)).result != null and not is_busy():
			run("reveal")
		else:
			run("taskDone")
	save()


func _on_minigame(d: Dictionary) -> void:
	_game_open = false
	var id := str(d.get("id", ""))
	if id == "" or str(d.get("outcome")) not in Rules.OUTCOMES: # 하다가 닫은 것은 아무 말도 하지 않는다
		return
	var g: Dictionary = facts.state.games.get(id, {plays = 0, best = 0})
	g.plays = int(g.get("plays", 0)) + 1
	g.best = maxi(int(g.get("best", 0)), int(d.get("score", 0)))
	g.outcome = d.outcome
	g.day = Day.today(ctx)
	facts.state.games[id] = g
	run("minigame", {game = {id = id, outcome = d.outcome, score = int(d.get("score", 0))}})
	save()


func _on_day_opened(d: Dictionary) -> void:
	if d.get("date") == Day.today(ctx):
		run("dayOpened")


func _on_slots(d: Dictionary) -> void:
	pins = {}
	var slots: Dictionary = d.get("slots", {})
	for day: String in slots:
		if slots[day] is Dictionary and slots[day].get("event") is String:
			pins[day] = slots[day].event


## 달력이 펼친 기간에 있는 날들. 이미 본 이야기도 그날에 함께 알려 준다
func _on_range(d: Dictionary) -> void:
	var c := facts.context(Day.now(ctx))
	var items := []
	var named := {}
	for e: Dictionary in book.events:
		if not e.get("calendar") is Dictionary or not e.get("when", {}).has("date"):
			continue
		if c.level < e.when.get("level", 1) or (e.when.has("only_level") and not c.level in (e.when.only_level if e.when.only_level is Array else [e.when.only_level])):
			continue
		for want: String in e.when.date if e.when.date is Array else [e.when.date]:
			for year in range(int(d.from.substr(0, 4)) - 1, int(d.to.substr(0, 4)) + 1):
				var start := "%d-%s" % [year, want.get_slice("~", 0)]
				if Day.is_day(start) and start >= d.from and start <= d.to and not named.has(start + e.calendar.title):
					named[start + e.calendar.title] = true
					items.append({date = start, id = e.id, title = e.calendar.title, stamp = e.calendar.get("stamp", "star"), kind = "dated"})
	for id: String in facts.bond().seen:
		var e := book.find(id)
		var day := Rules.last_day(facts.bond().seen[id])
		if e.get("type") == "story" and day != "" and day >= d.from and day <= d.to and not named.has(day + "이야기"):
			named[day + "이야기"] = true
			items.append({date = day, id = id, title = title_of(e) if e.has("calendar") else "하린과 이야기함", stamp = "heart", kind = "seen"})
	_send(&"events.dated", {from = d.from, to = d.to, items = items})


## 본 앱이 알려 주는 것: place, weather, theme, affection, memory, tasks(목록)
func _on_facts(d: Dictionary) -> void:
	if d.get("weather") is String:
		facts.weather = d.weather
	if d.get("theme") is String:
		facts.theme = d.theme
		if not d.has("weather") and d.theme in ["rain", "snow"]:
			facts.weather = d.theme
	if d.get("memory") is String:
		facts.memory = d.memory
	for t: Variant in d.tasks if d.get("tasks") is Array else []:
		if t is Dictionary:
			facts.put_task(t, Day.today(ctx))
	if str(d.get("place")) in Migrate.PLACES and d.place != facts.state.place:
		stop()
		facts.state.place = d.place
		book.open(d.place)
		_tell_ready()
	if d.get("affection") is int or d.get("affection") is float: # 본 앱이 원본이면 그 수를 그대로 쓴다
		facts.bond().affection = int(d.affection)
	Day.write(ctx, ID, facts.state)


## 하나를 골라 바로 본다. preview면 기록하지 않는다. 집중 중에는 이것도 되지 않는다
func _on_play(d: Dictionary) -> void:
	var e := book.find(str(d.get("id", "")))
	if e.is_empty() or facts.focusing:
		return
	stop()
	play(e, facts.context(Day.now(ctx)), d.get("preview", false))

extends Node
## 미니게임 모듈의 진입점. 목록과 기록을 가지고, 게임을 열고 닫는 일을 정한다. 그리는 일은 ui/가 한다.
##   minigame.start { id, seed, difficulty }   모두 비워도 된다. id가 없으면 오늘의 게임, seed가 없으면 오늘의 문제
##   minigame.finished { id, score, outcome, seed, difficulty, date, line, detail, again }
##     outcome: great, good, done. 도중에 닫으면 skipped이고 아무 기록도 남기지 않는다

const Day := preload("core/day_kit.gd")
const Registry := preload("core/registry.gd")
const Records := preload("core/records.gd")
const Plan := preload("core/day_plan.gd")
const Seed := preload("core/seed_kit.gd")
const ID := "minigames"

signal opened # 화면이 게임을 보여 줄 때
signal changed # 기록이 바뀌었을 때

var registry := Registry.new()
var state: Dictionary = Records.fresh()
var run: Dictionary = {} # 지금 연 게임 {id, seed, difficulty, date, daily}. 비어 있으면 없다
var result: Dictionary = {} # 방금 끝난 결과. 결과 화면을 닫을 때 알린다
var focusing := false
var theme: Theme
var ctx: Dictionary = {}
var _hears := {}
var _screens: Array[WeakRef] = []


func setup(given: Dictionary) -> void:
	ctx = given
	registry.scan()
	state = Records.load_state(Day.read(ctx, ID))
	var free := func(_d: Dictionary) -> void: focusing = false
	_hears = {
		&"minigame.start": _on_start, &"calendar.range_opened": _on_range, &"theme.changed": _on_theme,
		&"focus.started": _on_focus, &"focus.finished": free, &"focus.quit": free, &"focus.stopped": free,
	}
	Day.listen(ctx, _hears)
	if registry.issues:
		Day.publish(ctx, &"minigames.issues", {items = registry.issues})


func teardown() -> void:
	close()
	Day.unlisten(ctx, _hears)
	_hears = {}
	for ref in _screens:
		if ref.get_ref():
			ref.get_ref().queue_free()
	_screens.clear()
	registry.games = {}
	ctx = {}


## 게임 목록과 노는 화면이 함께 든 판을 만든다. 큰 화면에도, 방 안 태블릿의 SubViewport에도 넣을 수 있다
func make_screen() -> Control:
	var s: Control = load((get_script() as Script).resource_path.get_base_dir().path_join("ui/games_screen.gd")).new()
	s.module = self
	if theme:
		s.theme = theme
	_screens.append(weakref(s))
	return s


func _on_theme(d: Dictionary) -> void:
	theme = d.get("theme")
	for ref in _screens:
		if ref.get_ref():
			ref.get_ref().theme = theme


# ---------- 오늘의 게임 ----------
func today() -> String:
	return Day.today(ctx)


func daily_for(day: String) -> String:
	return Plan.game_for(day, registry.ids(true))


func done_on(day: String, id := "") -> Dictionary:
	var on: Dictionary = state.days.get(day, {})
	return on.get(id if id != "" else daily_for(day), {})


func _on_range(d: Dictionary) -> void:
	var days := {}
	var now := today()
	var at: String = d.from
	while at <= d.to:
		var id := daily_for(at)
		if id != "":
			var m: Dictionary = registry.games[id]
			days[at] = {id = id, name = m.name, about = m.about, minutes = m.minutes, icon = m.folder.path_join(m.icon), done = not done_on(at, id).is_empty(), line = done_on(at, id).get("line", ""), today = at == now}
		at = Day.add(at, 1)
	Day.publish(ctx, &"minigames.daily", {from = d.from, to = d.to, days = days})


# ---------- 열고 닫기 ----------
func _on_start(d: Dictionary) -> void:
	open(str(d.get("id", "")) if d.get("id") else "", d.get("seed"), Day.whole(d.get("difficulty")), str(d.get("date", "")))


## 열 수 없으면 까닭을 알리고 거짓을 돌려준다
func open(id := "", seed_value: Variant = null, difficulty := 0, date := "") -> bool:
	if ctx.is_empty():
		return false
	if focusing: # 집중 시간에는 놀이가 끼어들지 않는다
		return _refuse(id, "focus", "집중하는 동안에는 열지 않습니다. 쉬는 시간에 열어 주세요.")
	var day := date if Day.is_day(date) else today()
	if id == "":
		id = daily_for(day)
	if not registry.games.has(id):
		return _refuse(id, "missing", "그 게임을 찾지 못했습니다.")
	if run:
		close()
	var daily := seed_value == null
	run = {
		id = id, date = day, daily = daily,
		seed = Seed.daily(day, id) if daily else Day.whole(seed_value),
		difficulty = clampi(difficulty, 1, 3) if difficulty > 0 else Records.of(state, id).level,
	}
	Day.publish(ctx, &"minigames.opened", {id = id, name = registry.games[id].name})
	opened.emit()
	return true


func _refuse(id: String, why: String, text: String) -> bool:
	Day.publish(ctx, &"minigames.refused", {id = id, why = why, text = text})
	return false


## 게임이 끝났다. 바로 저장하고, 알리는 것은 결과 화면을 닫을 때 한다
func finish(got: Dictionary) -> void:
	if run.is_empty():
		return
	var id: String = run.id
	var was := Records.of(state, id)
	var next := Plan.next_level(run.difficulty, got.outcome, was.last)
	var best := Records.add(state, id, today(), got.score, got.outcome, got.line, next)
	result = {id = id, score = got.score, outcome = got.outcome, line = got.line, detail = got.detail, seed = run.seed, difficulty = run.difficulty, date = today(), best = best, again = false}
	Day.write(ctx, ID, state)
	changed.emit()


## 다른 문제로 한 번 더
func again() -> void:
	var id: String = run.id
	var date: String = run.date
	var level: int = run.difficulty
	if result:
		result.again = true
		_tell()
	open(id, Seed.hash_of("%s/%s/%d" % [date, id, Records.of(state, id).plays]), level, date)


func close() -> void:
	if run.is_empty():
		return
	var id: String = run.id
	run = {}
	if result:
		_tell()
	else:
		Day.publish(ctx, &"minigame.finished", {id = id, score = 0, outcome = "skipped"})
	Day.publish(ctx, &"minigames.closed", {id = id})
	opened.emit()


func _tell() -> void:
	var d := result
	result = {}
	Day.publish(ctx, &"minigame.finished", d)


func say(line: Dictionary) -> void:
	Day.publish(ctx, &"minigames.said", line)
	Day.publish(ctx, &"character.express", {expression = line.emotion, weight = 1.0, fade = 0.2, hold = 2.5})


func set_sound(on: bool) -> void:
	state.sound = on
	Day.write(ctx, ID, state)


func _on_focus(_d: Dictionary) -> void:
	focusing = true
	close()

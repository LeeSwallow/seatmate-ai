extends RefCounted
## 할 일 장부. 모든 화면이 이 자료 하나를 다르게 보여 줄 뿐이다.
##
## 할 일 하나: id, text, note, by(user|harin), created, done(밀리초 또는 null)
##   state     inbox 정리 전 | next 할 일 | doing 하는 중 | waiting 기다림 | later 언젠가
##   due, at   날짜와 시각. 없으면 ""
##   important 중요한 일
##   pick      '오늘의 세 가지'로 고른 날. 다음 날이면 저절로 풀린다
##   blocks    시간표에 넣은 것 [{id, day, start, minutes}]
##   est       예상 집중 횟수, focus 실제로 집중한 기록 [{at, minutes}]
##   tags, project, part(프로젝트의 단계), steps [{id, text, done}], repeat(repeat.gd)
## 모르는 값은 그대로 둔다.

signal changed(kind: StringName, ids: Array)

const Day := preload("day.gd")
const Repeat := preload("repeat.gd")

const VERSION := 1
const STATES := ["inbox", "next", "doing", "waiting", "later"]
const TEXT := 120
const PICKS := 3
const UNDO := 60
const COLORS := ["blue", "green", "plum", "coral", "ochre", "slate"]
const DEFAULTS := {wip = 3, focus = 25, urgent = 2, open = 8, close = 24, view = "today", split = "flow"}

var clock: Variant = null
var tasks: Array = []
var projects: Array = []
var settings: Dictionary = DEFAULTS.duplicate()
var extra: Dictionary = {} # 이 판이 모르는 값
var why := "" # 마지막에 하지 못한 까닭. 화면이 알림으로 보여 준다

var _past: Array = []
var _future: Array = []
var _next_id := 0


# ---------- 읽고 쓰기 ----------
func load_from(saved: Variant) -> void:
	var data := migrate(saved if saved is Dictionary else {})
	tasks = data.tasks
	projects = data.projects
	settings = DEFAULTS.duplicate()
	settings.merge(data.settings, true)
	extra = data
	for key in ["version", "tasks", "projects", "settings"]:
		extra.erase(key)
	_past.clear()
	_future.clear()
	changed.emit(&"loaded", [])


func to_data() -> Dictionary:
	var out := extra.duplicate(true)
	out.merge({version = VERSION, tasks = tasks.duplicate(true), projects = projects.duplicate(true), settings = settings.duplicate(true)}, true)
	return out


## 예전 판과 깨진 값을 지금 모양으로 고친다. 읽을 수 없는 값만 떼고 일은 남긴다
static func migrate(saved: Dictionary) -> Dictionary:
	var out := saved.duplicate(true)
	var list: Array = out.tasks if out.get("tasks") is Array else []
	out.version = VERSION
	out.tasks = list.map(clean_task).filter(func(t: Dictionary) -> bool: return not t.is_empty())
	list = out.projects if out.get("projects") is Array else []
	out.projects = list.map(clean_project).filter(func(p: Dictionary) -> bool: return not p.is_empty())
	var kept: Dictionary = out.settings if out.get("settings") is Dictionary else {}
	for key: String in DEFAULTS:
		if kept.has(key):
			if DEFAULTS[key] is int and (kept[key] is float or kept[key] is int):
				kept[key] = int(kept[key])
			elif typeof(kept[key]) != typeof(DEFAULTS[key]):
				kept.erase(key)
	out.settings = kept
	return out


static func clean_task(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not raw.get("id") is String or not raw.get("text") is String or raw.id == "" or raw.text.strip_edges() == "":
		return {}
	var t: Dictionary = raw.duplicate(true)
	t.text = tidy(t.text)
	t.note = raw.note if raw.get("note") is String else ""
	t.by = "harin" if raw.get("by") == "harin" else "user"
	t.created = _int(raw.get("created"))
	t.done = _int(raw.get("done")) if _int(raw.get("done")) > 0 else null
	t.state = raw.state if raw.get("state") in STATES else "next"
	t.due = raw.due if Day.is_day(raw.get("due")) else ""
	t.at = raw.at if Day.is_clock(raw.get("at")) else ""
	t.important = raw.get("important") == true
	t.pick = raw.pick if Day.is_day(raw.get("pick")) else ""
	t.est = clampi(_int(raw.get("est")), 0, 40)
	t.project = raw.project if raw.get("project") is String else ""
	t.part = raw.part if raw.get("part") is String else ""
	t.repeat = Repeat.clean(raw.get("repeat"))
	t.tags = _list(raw.get("tags"), func(x: Variant) -> Variant: return x if x is String and x != "" else null)
	t.blocks = _list(raw.get("blocks"), func(b: Variant) -> Variant:
		if b is Dictionary and Day.is_day(b.get("day")) and Day.is_clock(b.get("start")) and _int(b.get("minutes")) > 0:
			b.minutes = _int(b.minutes)
			b.id = str(b.get("id", b.day + b.start))
			return b
		return null)
	t.focus = _list(raw.get("focus"), func(f: Variant) -> Variant:
		if f is Dictionary and _int(f.get("minutes")) > 0:
			f.minutes = _int(f.minutes)
			f.at = _int(f.get("at"))
			return f
		return null)
	t.steps = _list(raw.get("steps"), func(s: Variant) -> Variant:
		if s is Dictionary and s.get("text") is String and s.text != "":
			s.id = str(s.get("id", s.text))
			s.done = s.get("done") == true
			return s
		return null)
	return t


static func clean_project(raw: Variant) -> Dictionary:
	if not raw is Dictionary or not raw.get("id") is String or not raw.get("name") is String or raw.name.strip_edges() == "":
		return {}
	var p: Dictionary = raw.duplicate(true)
	p.name = tidy(p.name)
	p.color = raw.color if raw.get("color") in COLORS else "blue"
	p.goal = raw.goal if raw.get("goal") is String else ""
	p.due = raw.due if Day.is_day(raw.get("due")) else ""
	p.created = _int(raw.get("created"))
	p.closed = _int(raw.get("closed")) if _int(raw.get("closed")) > 0 else null
	p.parts = _list(raw.get("parts"), func(x: Variant) -> Variant:
		if x is Dictionary and x.get("name") is String and x.name != "":
			x.id = str(x.get("id", x.name))
			return x
		return null)
	return p


static func _int(v: Variant) -> int:
	return int(v) if (v is float and is_finite(v)) or v is int else 0


static func _list(v: Variant, read: Callable) -> Array:
	var out := []
	for x: Variant in v if v is Array else []:
		var got: Variant = read.call(x)
		if got != null:
			out.append(got)
	return out


static func tidy(text: String) -> String:
	return " ".join(text.replace("\n", " ").replace("\t", " ").split(" ", false)).substr(0, TEXT)


# ---------- 찾기 ----------
func today() -> String:
	return Day.day_of(now())


func now() -> int:
	return Day.now_ms(clock)


func find(id: String) -> Dictionary:
	for t: Dictionary in tasks:
		if t.id == id:
			return t
	return {}


func project(id: String) -> Dictionary:
	for p: Dictionary in projects:
		if p.id == id:
			return p
	return {}


func project_named(name: String) -> Dictionary:
	for p: Dictionary in projects:
		if p.name == name and p.closed == null:
			return p
	return {}


static func spent(task: Dictionary) -> int:
	return task.focus.size()


# ---------- 바꾸기와 되돌리기 ----------
# 바꾸기 전후를 할 일 하나씩 적어 둔다. 집중 기록은 되돌리지 않는다
func _change(title: String, work: Callable) -> bool:
	why = ""
	var before := _snap()
	if work.call() == false:
		_restore_raw(before)
		return false
	var entry := _diff(title, before)
	if entry.ids.is_empty() and not entry.moved:
		return false
	_past.append(entry)
	if _past.size() > UNDO:
		_past.pop_front()
	_future.clear()
	changed.emit(&"edited", entry.ids)
	return true


func _snap() -> Dictionary:
	return {tasks = tasks.duplicate(true), projects = projects.duplicate(true)}


func _restore_raw(snap: Dictionary) -> void:
	tasks = snap.tasks
	projects = snap.projects


func _diff(title: String, before: Dictionary) -> Dictionary:
	var entry := {title = title, before = {}, after = {}, p_before = {}, p_after = {}, ids = [], moved = false, order = [], order_after = []}
	entry.ids = _compare(before.tasks, tasks, entry.before, entry.after)
	_compare(before.projects, projects, entry.p_before, entry.p_after)
	for id: String in entry.p_before.keys() + entry.p_after.keys():
		if id not in entry.ids:
			entry.ids.append(id)
	entry.order = before.tasks.map(func(t: Dictionary) -> String: return t.id)
	entry.order_after = tasks.map(func(t: Dictionary) -> String: return t.id)
	entry.moved = entry.order != entry.order_after
	return entry


static func _compare(old: Array, new: Array, before: Dictionary, after: Dictionary) -> Array:
	var ids := []
	var was := {}
	for x: Dictionary in old:
		was[x.id] = x
	for x: Dictionary in new:
		if was.get(x.id) != x:
			before[x.id] = was.get(x.id) # 없던 것이면 null
			after[x.id] = x.duplicate(true)
			ids.append(x.id)
		was.erase(x.id)
	for id: String in was:
		before[id] = was[id]
		after[id] = null
		ids.append(id)
	return ids


func can_undo() -> bool:
	return not _past.is_empty()


func can_redo() -> bool:
	return not _future.is_empty()


## 되돌린 일의 이름을 준다. 되돌릴 것이 없으면 ""
func undo() -> String:
	if _past.is_empty():
		return ""
	var entry: Dictionary = _past.pop_back()
	_put(entry.before, entry.p_before, entry.order)
	_future.append(entry)
	changed.emit(&"undone", entry.ids)
	return entry.title


func redo() -> String:
	if _future.is_empty():
		return ""
	var entry: Dictionary = _future.pop_back()
	_put(entry.after, entry.p_after, entry.order_after)
	_past.append(entry)
	changed.emit(&"redone", entry.ids)
	return entry.title


func last_change() -> Dictionary:
	return _past.back() if not _past.is_empty() else {}


## 알림의 '실행 취소'. 그 뒤에 다른 일을 더 했어도 같은 할 일을 건드리지 않았으면 그것만 되돌린다
func undo_entry(entry: Dictionary) -> bool:
	if entry.is_empty() or entry not in _past:
		return false
	if _past.back() == entry:
		return undo() != ""
	for later: Dictionary in _past.slice(_past.find(entry) + 1):
		for id: String in entry.ids:
			if id in later.ids:
				why = "그 뒤에 내용이 바뀌어 되돌릴 수 없습니다"
				return false
	_past.erase(entry)
	_put(entry.before, entry.p_before, tasks.map(func(t: Dictionary) -> String: return t.id))
	changed.emit(&"undone", entry.ids)
	return true


func _put(items: Dictionary, plans: Dictionary, order: Array) -> void:
	tasks = _swap(tasks, items)
	projects = _swap(projects, plans)
	var rank := {}
	for i in order.size():
		rank[order[i]] = i
	# 기록에 없는 것(그사이 하린이 적은 일)은 뒤에 붙인다
	var known := tasks.filter(func(t: Dictionary) -> bool: return rank.has(t.id))
	known.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return rank[a.id] < rank[b.id])
	tasks = known + tasks.filter(func(t: Dictionary) -> bool: return not rank.has(t.id))


static func _swap(list: Array, items: Dictionary) -> Array:
	var out := []
	var left := items.duplicate()
	for x: Dictionary in list:
		if not items.has(x.id):
			out.append(x)
			continue
		left.erase(x.id)
		if items[x.id] != null:
			var back: Dictionary = items[x.id].duplicate(true)
			if x.has("focus"):
				back.focus = x.focus # 이미 한 집중은 남는다
			out.append(back)
	for id: String in left:
		if left[id] != null:
			out.append(left[id].duplicate(true))
	return out


func new_id() -> String:
	_next_id += 1
	return "%08x%03x" % [randi(), _next_id % 4096]


# ---------- 할 일 ----------
## fields에는 parse()가 준 값이나 할 일의 값을 넣는다. 만든 일을 주고, 못 만들면 빈 사전과 why
func add(text: String, fields: Dictionary = {}, by := "user") -> Dictionary:
	var made := _make(text, fields, by)
	if made.is_empty():
		return {}
	_change("추가", func() -> Variant:
		tasks.append(made)
		return true)
	return made


func _make(text: String, fields: Dictionary, by: String) -> Dictionary:
	why = ""
	var name := tidy(text)
	if name == "":
		why = "할 일 이름이 없습니다"
		return {}
	for t: Dictionary in tasks:
		if t.done == null and t.text == name and t.due == fields.get("due", "") and t.project == fields.get("project", ""):
			why = "이미 있는 할 일입니다"
			return {}
	var raw := fields.duplicate(true)
	raw.erase("marks")
	var block: Dictionary = raw.get("block", {})
	raw.erase("block")
	raw.merge({id = new_id(), text = name, by = by, created = now(), done = null}, true)
	if not raw.has("state"):
		raw.state = "next" if fields.get("due", "") != "" or fields.get("project", "") != "" else "inbox"
	var made := clean_task(raw)
	if not block.is_empty() and Day.is_day(block.get("day")):
		made.blocks.append({id = new_id(), day = block.day, start = block.start, minutes = int(block.minutes)})
	return made


func edit(id: String, patch: Dictionary, title := "수정") -> bool:
	return _change(title, func() -> Variant:
		var i := _index(id)
		if i < 0:
			return false
		var next: Dictionary = tasks[i].duplicate(true)
		next.merge(patch.duplicate(true), true)
		if patch.has("repeat") and not next.repeat.is_empty():
			if next.due == "":
				next.due = Repeat.first(next.repeat, today())
			next.repeat.from = next.due
		elif patch.has("due") and not next.repeat.is_empty() and next.due != "":
			next.repeat.from = next.due
		next = clean_task(next)
		if next.is_empty():
			return false
		tasks[i] = next
		return true)


func _index(id: String) -> int:
	for i in tasks.size():
		if tasks[i].id == id:
			return i
	return -1


## 끝내기. 되풀이하는 일이면 다음 것을 하나 만든다
func finish(id: String) -> bool:
	return _change("완료", func() -> Variant:
		var i := _index(id)
		if i < 0 or tasks[i].done != null:
			return false
		var t: Dictionary = tasks[i]
		t.done = now()
		if not t.repeat.is_empty():
			var follow := _follow(t)
			if not follow.is_empty():
				tasks.insert(i + 1, follow)
		return true)


func _follow(t: Dictionary) -> Dictionary:
	var day := today()
	var due: String = t.due if t.due != "" else day
	var next := Repeat.next(t.repeat, maxi_day(due, day), due)
	if next == "":
		return {}
	var copy: Dictionary = t.duplicate(true)
	copy.merge({id = new_id(), created = now(), done = null, due = next, pick = "", blocks = [], focus = [], state = "next" if t.state != "later" else "later"}, true)
	copy.series = t.get("series", t.id)
	for s: Dictionary in copy.steps:
		s.done = false
	return copy


static func maxi_day(a: String, b: String) -> String:
	return a if a > b else b


func reopen(id: String) -> bool:
	return _change("완료 취소", func() -> Variant:
		var i := _index(id)
		if i < 0 or tasks[i].done == null:
			return false
		tasks[i].done = null
		if tasks[i].state == "doing":
			tasks[i].state = "next"
		return true)


func remove(id: String) -> bool:
	return _change("삭제", func() -> Variant:
		var i := _index(id)
		if i < 0:
			return false
		tasks.remove_at(i)
		return true)


func clear_done(before: String) -> int:
	var gone := tasks.filter(func(t: Dictionary) -> bool: return t.done != null and Day.day_of(t.done) < before).size()
	if gone:
		_change("완료한 일 지우기", func() -> Variant:
			tasks = tasks.filter(func(t: Dictionary) -> bool: return t.done == null or Day.day_of(t.done) >= before)
			return true)
	return gone


## 자리 옮기기. before 앞에 놓고, ""이면 그대로, "end"면 맨 뒤로 보낸다. patch로 상태도 함께 바꾼다
func move(id: String, patch: Dictionary, before := "") -> bool:
	return _change("옮기기", func() -> Variant:
		var i := _index(id)
		if i < 0:
			return false
		if patch.get("state") == "doing" and tasks[i].state != "doing" and doing().size() >= settings.wip:
			why = "하는 중은 %d개까지입니다. 하나를 끝내거나 옮긴 뒤에 넣을 수 있습니다" % settings.wip
			return false
		tasks[i].merge(patch.duplicate(true), true)
		tasks[i] = clean_task(tasks[i])
		if before != "" and before != id:
			var t: Dictionary = tasks[i]
			tasks.remove_at(i)
			var to := _index(before)
			tasks.insert(to if to >= 0 else tasks.size(), t)
		return true)


func doing() -> Array:
	return tasks.filter(func(t: Dictionary) -> bool: return t.done == null and t.state == "doing")


# ---------- 오늘의 세 가지 ----------
func picks(day := "") -> Array:
	var want := day if day != "" else today()
	return tasks.filter(func(t: Dictionary) -> bool: return t.pick == want)


func pick(id: String, on: bool, before := "") -> bool:
	return _change("오늘의 세 가지", func() -> Variant:
		var i := _index(id)
		if i < 0:
			return false
		var t: Dictionary = tasks[i]
		if on and t.pick != today():
			if picks().size() >= PICKS:
				why = "오늘은 세 가지까지입니다. 하나를 빼면 넣을 수 있습니다"
				return false
			t.pick = today()
			if t.state in ["inbox", "later", "waiting"]:
				t.state = "next"
		elif not on:
			t.pick = ""
		if before != "" and before != id:
			tasks.remove_at(i)
			var to := _index(before)
			tasks.insert(to if to >= 0 else tasks.size(), t)
		return true)


# ---------- 시간표 ----------
## 한 칸을 넣거나 고친다. block_id가 ""이면 새로 넣는다
func put_block(id: String, day: String, start: int, length := 0, block_id := "") -> String:
	var made := block_id if block_id != "" else new_id()
	var from: int = clampi(start, 0, 24 * 60 - 15)
	if block_id == "" and find(id).get("done") != null:
		why = "완료한 할 일은 시간표에 넣을 수 없습니다."
		return ""
	var fine := _change("시간표", func() -> Variant:
		var i := _index(id)
		if i < 0:
			return false
		var t: Dictionary = tasks[i]
		for b: Dictionary in t.blocks:
			if b.id == block_id:
				b.day = day
				b.start = Day.clock(from)
				if length > 0:
					b.minutes = mini(length, 24 * 60 - from)
				return true
		var want: int = length if length > 0 else maxi(1, t.est - spent(t)) * settings.focus
		t.blocks.append({id = made, day = day, start = Day.clock(from), minutes = clampi(want, 15, 24 * 60 - from)})
		if t.state in ["inbox", "later"]:
			t.state = "next"
		return true)
	return made if fine else ""


func drop_block(id: String, block_id: String) -> bool:
	return _change("시간표에서 빼기", func() -> Variant:
		var i := _index(id)
		if i < 0:
			return false
		var size: int = tasks[i].blocks.size()
		tasks[i].blocks = tasks[i].blocks.filter(func(b: Dictionary) -> bool: return b.id != block_id)
		return tasks[i].blocks.size() < size)


## 그날 비어 있는 첫 자리(분). 오늘이면 지금부터 찾는다. 자리가 없으면 -1
func free_slot(day: String, length: int) -> int:
	var at: int = settings.open * 60
	if day == today():
		at = maxi(at, ceili(Day.minutes(Day.clock_of(now())) / 15.0) * 15)
	var busy := []
	for t: Dictionary in tasks:
		for b: Dictionary in t.blocks:
			if b.day == day and t.done == null:
				busy.append([Day.minutes(b.start), Day.minutes(b.start) + b.minutes])
	busy.sort()
	for span: Array in busy:
		if at + length <= span[0]:
			break
		at = maxi(at, span[1])
	return at if at + length <= settings.close * 60 else -1


# ---------- 집중 ----------
## 끝낸 집중을 적는다. 되돌리기에는 들어가지 않는다
func log_focus(id: String, length: int) -> bool:
	var t := find(id)
	if t.is_empty() or length <= 0:
		return false
	t.focus.append({at = now(), minutes = length})
	changed.emit(&"focused", [id])
	return true


## 예상보다 얼마나 걸렸는지. 끝낸 일이 셋 이상 모여야 말한다. 모자라면 0
func pace() -> float:
	var rates := []
	var done := tasks.filter(func(t: Dictionary) -> bool: return t.done != null and t.est > 0 and spent(t) > 0)
	done.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.done > b.done)
	for t: Dictionary in done.slice(0, 20):
		rates.append(float(spent(t)) / t.est)
	if rates.size() < 3:
		return 0.0
	rates.sort()
	var mid := floori(rates.size() / 2.0)
	return rates[mid] if rates.size() % 2 else (rates[mid - 1] + rates[mid]) / 2.0


# ---------- 작은 단계 ----------
func add_step(id: String, text: String) -> bool:
	var name := tidy(text)
	return name != "" and _change("단계 추가", func() -> Variant:
		var i := _index(id)
		if i < 0:
			return false
		tasks[i].steps.append({id = new_id(), text = name, done = false})
		return true)


func edit_step(id: String, step_id: String, patch: Dictionary) -> bool:
	return _change("단계 수정", func() -> Variant:
		var i := _index(id)
		if i < 0:
			return false
		for s: Dictionary in tasks[i].steps:
			if s.id == step_id:
				s.merge(patch, true)
				return s.text.strip_edges() != ""
		return false)


func move_step(id: String, step_id: String, by: int) -> bool:
	return _change("단계 옮기기", func() -> Variant:
		var i := _index(id)
		if i < 0:
			return false
		var steps: Array = tasks[i].steps
		for k in steps.size():
			if steps[k].id == step_id:
				var to := clampi(k + by, 0, steps.size() - 1)
				var s: Dictionary = steps.pop_at(k)
				steps.insert(to, s)
				return to != k
		return false)


func drop_step(id: String, step_id: String) -> bool:
	return _change("단계 삭제", func() -> Variant:
		var i := _index(id)
		if i < 0:
			return false
		var size: int = tasks[i].steps.size()
		tasks[i].steps = tasks[i].steps.filter(func(s: Dictionary) -> bool: return s.id != step_id)
		return tasks[i].steps.size() < size)


## 단계가 생각보다 크면 할 일로 꺼낸다. 프로젝트와 태그를 물려받는다
func promote_step(id: String, step_id: String) -> bool:
	return _change("할 일로 꺼내기", func() -> Variant:
		var i := _index(id)
		if i < 0:
			return false
		var t: Dictionary = tasks[i]
		for s: Dictionary in t.steps:
			if s.id == step_id:
				var made := _make(s.text, {project = t.project, part = t.part, tags = t.tags, state = "next"}, "user")
				if made.is_empty():
					return false
				t.steps.erase(s)
				tasks.insert(i + 1, made)
				return true
		return false)


# ---------- 프로젝트 ----------
## template은 data/templates.json의 한 항목. 단계마다 할 일이 함께 들어간다
func add_project(name: String, template: Dictionary = {}, fields: Dictionary = {}) -> Dictionary:
	var title := tidy(name)
	var id := new_id()
	_change("프로젝트 추가", func() -> Variant:
		if title == "":
			why = "프로젝트 이름이 없습니다"
			return false
		if not project_named(title).is_empty():
			why = "이미 있는 프로젝트입니다"
			return false
		var raw := {id = id, name = title, color = COLORS[projects.size() % COLORS.size()], goal = "", due = "", parts = [], created = now()}
		raw.merge(fields, true)
		for part: Dictionary in template.get("parts", []):
			var part_id := new_id()
			raw.parts.append({id = part_id, name = part.name})
			for item: Variant in part.get("tasks", []):
				var spec: Dictionary = item if item is Dictionary else {text = item}
				var steps: Array = spec.get("steps", []).map(func(s: String) -> Dictionary: return {id = new_id(), text = s, done = false})
				var made := _make(spec.text, {project = id, part = part_id, est = spec.get("est", 0), steps = steps, state = "next"}, "user")
				if not made.is_empty():
					tasks.append(made)
		projects.append(clean_project(raw))
		return true)
	return project(id)


func edit_project(id: String, patch: Dictionary) -> bool:
	return _change("프로젝트 수정", func() -> Variant:
		for i in projects.size():
			if projects[i].id == id:
				var next: Dictionary = projects[i].duplicate(true)
				next.merge(patch.duplicate(true), true)
				next = clean_project(next)
				if next.is_empty():
					return false
				projects[i] = next
				return true
		return false)


func add_part(id: String, name: String) -> bool:
	var title := tidy(name)
	return title != "" and _change("단계 추가", func() -> Variant:
		var p := project(id)
		if p.is_empty():
			return false
		p.parts.append({id = new_id(), name = title})
		return true)


## 프로젝트를 지우면 안의 할 일은 남기고 이름표만 뗀다
func remove_project(id: String) -> bool:
	return _change("프로젝트 삭제", func() -> Variant:
		var p := project(id)
		if p.is_empty():
			return false
		projects.erase(p)
		for t: Dictionary in tasks:
			if t.project == id:
				t.project = ""
				t.part = ""
		return true)


## 여러 줄을 한꺼번에 넣는다(웹 버전 가져오기). 한 번에 되돌릴 수 있다
func add_many(list: Array, title := "가져오기") -> int:
	var size := tasks.size()
	_change(title, func() -> Variant:
		for raw: Variant in list:
			var t := clean_task(raw)
			if not t.is_empty() and _index(t.id) < 0:
				tasks.append(t)
		return tasks.size() > size)
	return tasks.size() - size


func set_setting(key: String, value: Variant) -> void:
	if settings.get(key) != value:
		settings[key] = value
		changed.emit(&"settings", [])

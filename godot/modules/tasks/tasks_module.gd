extends Node
## 할 일 모듈의 진입점. 장부를 읽고 저장하며, 다른 모듈과는 bus로만 이야기한다.
##
## 듣는 소식 task.request
##   {action = "add", text = "내일 3시 치과", by = "harin"}   말로 적은 것을 그대로 읽는다
##   {action = "move", id, due, at}   {action = "done", id}   {action = "list", due}
##   {action = "say", text}   대화창의 말. 또렷한 부탁이면 위 가운데 하나로 바꾼다

const Day := preload("core/day.gd")
const Book := preload("core/book.gd")
const Views := preload("core/views.gd")
const When := preload("core/korean_when.gd")
const Commands := preload("core/chat_commands.gd")
const Web := preload("core/web_import.gd")
const ID := "tasks"

signal focus_changed

var book := Book.new()
## 지금 집중 중이면 {task_id, minutes, end}
var focusing: Dictionary = {}
var theme: Theme
## 하린이 적는 말의 높임. 본 앱이 사이가 가까워지면 끈다
var polite := true

var _files: Dictionary = {}
var _ctx: Dictionary = {}
var _dirty := false
var _wait := 0.0
var _told: Dictionary = {} # 시작을 알린 시간표 칸
var _screens: Array[WeakRef] = []
var _known: Dictionary = {} # 알림을 가르려고 기억하는 상태. id → 끝냈는지


func setup(ctx: Dictionary) -> void:
	_ctx = ctx
	book.clock = ctx.get("clock")
	book.load_from(ctx.store.read(ID) if ctx.get("store") else {})
	_remember()
	book.changed.connect(_on_changed)
	if ctx.get("bus"):
		for pair: Array in _ears():
			ctx.bus.subscribe(pair[0], pair[1])


func teardown() -> void:
	# 화면의 칸에 Enter 없이 적어 둔 글부터 장부에 넣어야 함께 저장된다
	for ref in _screens:
		var s: Object = ref.get_ref()
		if s and s.has_method("flush"):
			s.flush()
	save_now()
	if _ctx.get("bus") and _ctx.bus.has_method("unsubscribe"):
		for pair: Array in _ears():
			_ctx.bus.unsubscribe(pair[0], pair[1])
	if book.changed.is_connected(_on_changed):
		book.changed.disconnect(_on_changed)
	for ref in _screens:
		if ref.get_ref():
			ref.get_ref().queue_free()
	_screens.clear()
	_ctx = {}


func _ears() -> Array:
	return [[&"task.request", _on_request], [&"focus.started", _on_focus_started], [&"focus.finished", _on_focus_finished], [&"focus.stopped", _on_focus_stopped], [&"theme.changed", _on_theme]]


## 할 일 화면을 하나 만든다. 큰 화면에도, 방 안 태블릿의 SubViewport에도 넣을 수 있다
func make_screen() -> Control:
	var s: Control = load((get_script() as Script).resource_path.get_base_dir().path_join("ui/tasks_screen.gd")).new()
	s.module = self
	s.book = book
	if theme:
		s.theme = theme
	_screens.append(weakref(s))
	return s


# ---------- 알림과 저장 ----------
func say(name: StringName, data: Dictionary) -> void:
	if _ctx.get("bus"):
		_ctx.bus.publish(name, data)


func _on_changed(kind: StringName, ids: Array) -> void:
	_dirty = true
	if kind == &"loaded":
		return
	for id: String in ids:
		var t := book.find(id)
		if t.is_empty():
			if _known.has(id):
				say(&"task.changed", {id = id, removed = true})
			continue
		var news := {id = id, text = t.text, by = t.by, due = t.due, at = t.at, project = t.project, done = t.done != null}
		if not _known.has(id):
			say(&"task.created", news)
		elif news.done and not _known[id]:
			say(&"task.completed", news)
		else:
			say(&"task.changed", news)
	_remember()


func _remember() -> void:
	_known.clear()
	for t: Dictionary in book.tasks:
		_known[t.id] = t.done != null


func save_now() -> void:
	if _dirty and _ctx.get("store"):
		_ctx.store.write(ID, book.to_data())
		_dirty = false


func _process(delta: float) -> void:
	_wait += delta
	if _wait < 1.0:
		return
	_wait = 0.0
	save_now()
	tick()


## 시간표의 칸이 시작되는 때를 알린다. 하린이 "이제 할 시간"이라고 말할 수 있게 한다
func tick() -> void:
	if _ctx.is_empty():
		return
	var day := book.today()
	var at := Day.minutes(Day.clock_of(book.now()))
	for x: Dictionary in Views.timeline(book, day):
		var key := "%s %s %s" % [x.block.id, day, x.block.start]
		# 켜 두지 않은 동안 지나간 칸은 5분까지만 늦게 알린다
		if x.task.done == null and at >= x.from and at < x.from + 5 and not _told.has(key):
			_told[key] = true
			say(&"task.block_started", {task_id = x.task.id, text = x.task.text, minutes = x.block.minutes, by = x.task.by})


# ---------- 부탁 ----------
func _on_request(data: Dictionary) -> void:
	var ask := data
	if ask.get("action") == "say":
		ask = Commands.parse(ask.get("text", ""), book.tasks, book.now())
		if ask.is_empty():
			return say(&"task.refused", {why = "", said = data.get("text", "")})
		ask.action = ask.type
		ask.by = data.get("by", "user")
		ask.parsed = ask.action == "add"
	match ask.get("action"):
		"add":
			var got := ask if ask.get("parsed") else When.parse(ask.get("text", ""), book.now(), {projects = project_names()})
			var fields := got.duplicate(true)
			for key in ["text", "action", "type", "parsed", "by", "marks"]:
				fields.erase(key)
			if fields.get("project", "") != "":
				fields.project = book.project_named(fields.project).get("id", "")
			if not fields.has("state"):
				fields.state = "next" # 하린이 적은 일은 정리함을 거치지 않는다
			if book.add(got.text, fields, ask.get("by", "user")).is_empty():
				say(&"task.refused", {why = book.why})
		"move":
			var t := book.find(ask.get("id", ""))
			if t.is_empty() or not Day.is_day(ask.get("due")):
				return say(&"task.refused", {why = "옮길 할 일을 찾지 못했습니다"})
			book.edit(t.id, {due = ask.due, at = ask.get("at", t.at)}, "날짜 변경")
		"done":
			if not book.finish(ask.get("id", "")):
				say(&"task.refused", {why = "끝낼 할 일을 찾지 못했습니다"})
		"list":
			var day: String = ask.get("due", "")
			var now := Views.today(book)
			var list: Array = now.picks.filter(func(t: Dictionary) -> bool: return t.done == null) + now.due + now.next
			if day != "" and day != book.today():
				list = Views.open_tasks(book).filter(func(t: Dictionary) -> bool: return t.due == day)
			say(&"task.listed", {due = day, count = list.size(), tasks = list.map(func(t: Dictionary) -> Dictionary: return {id = t.id, text = t.text, due = t.due, at = t.at})})


## data/ 안의 JSON. 처음 쓸 때 한 번만 읽는다
func _data(name: String) -> Dictionary:
	if not _files.has(name):
		var path := (get_script() as Script).resource_path.get_base_dir().path_join("data").path_join(name)
		var read: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
		_files[name] = read if read is Dictionary else {}
	return _files[name]


func templates() -> Array:
	return _data("templates.json").get("templates", [])


func note(kind: String, day: String, fill: Dictionary = {}) -> String:
	var list: Array = _data("harin_notes.json").get(kind, [])
	if list.is_empty():
		return ""
	return str(list[absi(Day.between("2026-01-01", day)) % list.size()].get("polite" if polite else "casual", "")).format(fill)


func project_names() -> Array:
	return book.projects.filter(func(p: Dictionary) -> bool: return p.closed == null).map(func(p: Dictionary) -> String: return p.name)


# ---------- 집중 ----------
## 뽀모도로를 시작해 달라고 부탁한다. 시계는 본 앱이 돌린다. minutes가 0이면 정해 둔 길이
func focus_on(id: String, minutes := 0) -> void:
	if not book.find(id).is_empty():
		say(&"task.focus_requested", {task_id = id, text = book.find(id).text, minutes = minutes if minutes > 0 else book.settings.focus})


func _on_focus_started(data: Dictionary) -> void:
	var length := int(data.get("minutes", 25))
	focusing = {task_id = str(data.get("task_id", "")), minutes = length, end = book.now() + length * Day.MINUTE}
	focus_changed.emit()


func _on_focus_finished(data: Dictionary) -> void:
	focusing = {}
	if data.get("task_id"):
		book.log_focus(str(data.task_id), int(data.get("minutes", 0)))
	focus_changed.emit()


func _on_focus_stopped(_data: Dictionary) -> void:
	focusing = {}
	focus_changed.emit()


func _on_theme(data: Dictionary) -> void:
	theme = data.get("theme")
	for ref in _screens:
		var s: Control = ref.get_ref()
		if s:
			s.theme = theme
			if s.is_inside_tree():
				s.refresh() # 글자 크기가 바뀌면 시간표의 높이도 다시 잡는다


func import_web(path: String) -> Dictionary:
	var got := Web.read(path, book.today())
	got.added = book.add_many(got.tasks, "웹에서 가져오기") if got.ok else 0
	return got

extends Node
## 노트 모듈의 입구. 규약은 docs/MODULE-CONTRACT.md, 자세한 설명은 docs/modules/notes.md.
##
## 화면: make_screen()이 준 Control을 전체 화면이나 태블릿의 SubViewport에 붙인다. 하나를 옮겨 가며 쓴다.
## 듣는 소식
##   notes.open {page} | {date} | {task_id, title}   그 페이지, 그날이나 할 일에 이어진 페이지를 편다. 없으면 만든다
##   calendar.day_opened {date}                       그날에 이어진 페이지를 notes.linked로 알린다
##   task.created, task.changed, task.completed, task.listed
##   theme.changed {theme}
## 내는 소식
##   note.saved {id, title}, note.deleted {id}        제목은 직접 붙인 것만. 본문은 어디에도 내보내지 않는다
##   notes.linked {kind, key, pages: [{id, title}]}
##   notes.link_opened {kind, id | date}              화면에서 할 일이나 날짜 표시를 눌렀다
##   notes.writing {active}, notes.full_wanted {}, notes.close_wanted {}

const Library := preload("core/library.gd")
const NotebookView := preload("view/notebook_view.gd")

var library := Library.new()
var screen: NotebookView

var _ctx := {}
var _look: Theme
var _tasks := {}
var _ears: Array[Array] = []


func setup(ctx: Dictionary) -> void:
	_ctx = ctx
	library.setup(ctx.store, ctx.get("clock"))
	library.saved.connect(func(id: String, title: String) -> void: _say(&"note.saved", {"id": id, "title": title}))
	library.deleted.connect(func(id: String) -> void: _say(&"note.deleted", {"id": id}))
	_ears = [
		[&"notes.open", _on_open], [&"calendar.day_opened", _on_day], [&"theme.changed", _on_theme],
		[&"task.created", _on_task], [&"task.changed", _on_task], [&"task.completed", _on_task], [&"task.listed", _on_tasks],
	]
	for e in _ears:
		ctx.bus.subscribe(e[0], e[1])


func teardown() -> void:
	if screen != null and is_instance_valid(screen):
		screen.close_page()
		screen.free()
	screen = null
	NotebookView.release()
	library.close()
	_stop_listening()


func _stop_listening() -> void:
	if _ctx.get("bus") and _ctx.bus.has_method("unsubscribe"):
		for e in _ears:
			_ctx.bus.unsubscribe(e[0], e[1])
	_ears = []
	_ctx = {}


## 노트 화면을 준다. 두 번 불러도 같은 화면이다. 펼친 페이지는 언제나 하나뿐이다.
func make_screen() -> Control:
	if screen != null and is_instance_valid(screen):
		return screen
	screen = NotebookView.new()
	screen.tasks = _tasks
	screen.setup(library, _look)
	screen.writing.connect(func(on: bool) -> void: _say(&"notes.writing", {"active": on}))
	screen.full_wanted.connect(func() -> void: _say(&"notes.full_wanted", {}))
	screen.close_wanted.connect(func() -> void: _say(&"notes.close_wanted", {}))
	screen.link_opened.connect(func(l: Dictionary) -> void: _say(&"notes.link_opened", l.duplicate()))
	screen.tasks_wanted.connect(func() -> void: _say(&"task.request", {"action": "list"}))
	screen.open_last()
	return screen


func _process(delta: float) -> void:
	library.poll(delta)


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_CRASH] and library.store != null:
		library.save_now()
	elif what == NOTIFICATION_PREDELETE:
		_let_go_on_exit()


## teardown() 없이 모듈이 지워질 때(본 앱이 teardown을 부르지 않고 꺼질 때).
## 창 닫기 요청(NOTIFICATION_WM_CLOSE_REQUEST)에서는 하지 않는다. 본 앱이 끄기를 물리면 화면이 사라진 채 남기 때문이다.
## 어디에도 붙지 않은 화면은 아무도 지우지 않으므로 여기서 지운다. 그 화면의 그림 조각을 놓지 않고 꺼지면 고돗이 끝날 때 죽는다.
## 붙어 있는 화면은 부모와 함께 지워진다. 읽거나 저장하던 일은 끝까지 기다린다. 지워지는 중이므로 소식은 내지 않는다.
func _let_go_on_exit() -> void:
	if screen != null and is_instance_valid(screen) and screen.get_parent() == null:
		screen.free()
	screen = null
	_stop_listening()
	if library.store != null:
		library.close()


func _say(name: StringName, data: Dictionary) -> void:
	if _ctx.get("bus"):
		_ctx.bus.publish(name, data)


# ---------- 듣기 ----------

func _on_open(d: Dictionary) -> void:
	var page := String(d.get("page", ""))
	if d.has("date"):
		page = _page_for({"kind": "day", "date": String(d.date)})
	elif d.has("task_id"):
		page = _page_for({"kind": "task", "id": String(d.task_id), "title": String(d.get("title", _tasks.get(d.task_id, "")))})
	make_screen().open_page(page)


## 이어진 페이지를 찾고, 없으면 첫 노트에 하나 만든다.
func _page_for(target: Dictionary) -> String:
	var found := library.linked(target.kind, target.get("id", target.get("date", "")))
	if not found.is_empty():
		return found[-1]
	make_screen()
	var open := library.books.filter(func(b: Dictionary) -> bool: return not b.private)
	var book: Dictionary = open[0] if not open.is_empty() else library.add_book("노트")
	return library.add_page(book.id, {"title": target.get("title", ""), "links": [target]})


func _on_day(d: Dictionary) -> void:
	var date := String(d.get("date", ""))
	var list := library.linked("day", date).map(func(id: String) -> Dictionary: return {"id": id, "title": library.public_title(id)})
	_say(&"notes.linked", {"kind": "day", "key": date, "pages": list})


func _on_task(d: Dictionary) -> void:
	var id := String(d.get("id", ""))
	if id == "":
		return
	if d.get("removed", false) or d.get("done", false):
		_tasks.erase(id) # 고를 목록에서만 뺀다. 이미 이어 둔 것은 이름을 갖고 있다
	else:
		_tasks[id] = String(d.get("text", d.get("title", _tasks.get(id, "할 일"))))
	if screen != null and is_instance_valid(screen):
		screen._refresh_links()


func _on_tasks(d: Dictionary) -> void:
	for t: Dictionary in d.get("tasks", []):
		_tasks[String(t.id)] = String(t.get("text", "할 일"))


func _on_theme(d: Dictionary) -> void:
	_look = d.get("theme")
	if screen != null and is_instance_valid(screen):
		screen.restyle(_look)

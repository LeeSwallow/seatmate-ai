extends Node
## 기억 모듈의 문. 통로(ctx.bus)의 소식을 service에 넘기고, 결과를 다시 통로에 알린다.
##
## 듣는 것
##   memory.heard   {text, turn, scope?, place?, safety?, proposals?, before?}   사용자가 한 말. 하린의 대답이 나온 뒤에 보낸다
##   memory.ask     {text, before?, scope?, place?, task?, person?, stage?, exclude?, budget?, token?, reply?}   프롬프트에 넣을 기억
##   memory.set     {paused?, topics?, embed?}    memory.scope {scope, place?}    memory.asked {id}
##   memory.forget  {ids} | {all: true, scope?}   memory.edit {id, text?, pinned?}
##   task.*, focus.finished, event.finished, minigame.finished, note.saved, note.deleted
## 알리는 것
##   memory.block   {token, block, items, tokens}     memory.added {ids, count}     memory.forgotten {ids, turns}
##   memory.forget_asked {ids, about}   memory.unsure {ids}   memory.skipped {level, kind}   memory.settings {paused, topics}
##   memory.trouble {code, count}   오류 모듈이 받는다. 기억의 내용은 넣지 않는다

const Service := preload("parts/service.gd")
const EmbedHttp := preload("parts/embed_http.gd")
const Korean := preload("parts/korean.gd")
const Clause := preload("parts/clause.gd")
const Capture := preload("parts/capture.gd")
const Retrieve := preload("parts/retrieve.gd")
const Screen := preload("ui/memory_screen.gd")

const NOTICES: Array[StringName] = [&"task.created", &"task.changed", &"task.completed", &"task.deleted", &"focus.finished", &"event.finished", &"minigame.finished", &"note.saved", &"note.deleted"]

var service: Service
## 지금 이야기하는 상대와 곳
var scope := "harin"
var place := ""
var _ctx: Dictionary = {}
var _wait := 0.0
var _subscribed: Array = []


func setup(ctx: Dictionary) -> void:
	_ctx = ctx
	service = Service.new()
	service.open(_now)
	service.store.trouble.connect(func(code: String, count: int) -> void: _say(&"memory.trouble", {code = code, count = count}))
	service.added.connect(func(ids: Array) -> void: _say(&"memory.added", {ids = ids, count = ids.size()}))
	service.forgotten.connect(func(ids: Array, turns: Array) -> void: _say(&"memory.forgotten", {ids = ids, turns = turns}))
	service.forget_asked.connect(func(ids: Array, about: String) -> void: _say(&"memory.forget_asked", {ids = ids, about = about}))
	service.unsure.connect(func(ids: Array) -> void: _say(&"memory.unsure", {ids = ids}))
	service.skipped.connect(func(level: String, kind: String) -> void: _say(&"memory.skipped", {level = level, kind = kind}))
	service.settings_changed.connect(_say_settings)
	service.start(ctx.store)
	scope = str(_setting("memory_scope", scope))
	place = str(_setting("place", place))
	_listen(&"memory.heard", _on_heard)
	_listen(&"memory.ask", _on_ask)
	_listen(&"memory.set", _on_set)
	_listen(&"memory.scope", _on_scope)
	_listen(&"memory.forget", _on_forget)
	_listen(&"memory.edit", _on_edit)
	_listen(&"memory.asked", func(d: Dictionary) -> void: service.mark_asked(str(d.get("id", ""))))
	for name in NOTICES:
		_listen(name, _on_notice.bind(String(name)))
	service.roll_if_needed()
	if service.store.settings.embed:
		_start_embedder()
	_say(&"memory.ready", {scopes = service.store.scopes().duplicate(), paused = service.store.settings.paused})


func teardown() -> void:
	var bus: Variant = _ctx.get("bus")
	if bus and bus.has_method("unsubscribe"):
		for pair: Array in _subscribed:
			bus.unsubscribe(pair[0], pair[1])
	_subscribed = []
	if service:
		service.close()
	service = null
	_ctx = {}
	Korean.release()
	Clause.release()
	Capture.release()
	Retrieve.release()


## 기억 화면을 만든다. 부르는 쪽이 원하는 곳에 붙인다
func make_screen() -> Control:
	var screen := Screen.new()
	screen.start(service, scope)
	return screen


## 낱말로만 찾아 바로 돌려준다
func recall(ask: Dictionary) -> Dictionary:
	return service.recall_now(_filled(ask))


func _process(delta: float) -> void:
	_wait += delta
	if _wait >= 20.0 and service:
		_wait = 0.0
		service.roll_if_needed()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and service and service.store:
		service.store.flush()


func _on_heard(data: Dictionary) -> void:
	service.roll_if_needed()
	service.hear(_filled(data))


func _on_ask(data: Dictionary) -> void:
	var got: Dictionary = await service.recall(_filled(data))
	got.token = data.get("token", "")
	if data.get("reply") is Callable and data.reply.is_valid():
		data.reply.call(got)
	_say(&"memory.block", got)


func _on_notice(data: Dictionary, name: String) -> void:
	service.roll_if_needed()
	service.notice(name, data)


func _on_set(data: Dictionary) -> void:
	if data.get("paused") is bool:
		service.pause(data.paused)
	if data.get("topics") is Dictionary:
		for id: Variant in data.topics:
			service.set_topic(str(id), bool(data.topics[id]))
	if data.get("embed") is bool:
		service.store.set_settings({embed = data.embed})
		if data.embed:
			_start_embedder()
		else:
			service.embedder = null


func _on_scope(data: Dictionary) -> void:
	scope = str(data.get("scope", scope))
	place = str(data.get("place", place))


func _on_forget(data: Dictionary) -> void:
	if data.get("all", false):
		service.forget_all(str(data.get("scope", "")))
	elif data.get("ids") is Array:
		service.forget(data.ids)


func _on_edit(data: Dictionary) -> void:
	var id := str(data.get("id", ""))
	if data.get("text") is String:
		service.edit(id, data.text)
	if data.get("pinned") is bool:
		service.pin(id, data.pinned)


func _start_embedder() -> void:
	var made := EmbedHttp.new()
	if await made.check() and service:
		service.embedder = made


func _filled(data: Dictionary) -> Dictionary:
	var out := data.duplicate()
	if str(out.get("scope", "")) == "":
		out.scope = scope
	if str(out.get("place", "")) == "":
		out.place = place
	return out


func _listen(name: StringName, target: Callable) -> void:
	if _ctx.get("bus"):
		_ctx.bus.subscribe(name, target)
		_subscribed.append([name, target])


func _say(name: StringName, data: Dictionary) -> void:
	if _ctx.get("bus"):
		_ctx.bus.publish(name, data)


func _say_settings() -> void:
	_say(&"memory.settings", {paused = service.store.settings.paused, topics = service.store.settings.topics.duplicate()})


func _setting(name: String, fallback: Variant) -> Variant:
	var settings: Variant = _ctx.get("settings")
	if settings is Dictionary:
		return settings.get(name, fallback)
	if settings is Object and settings.has_method("get_value"):
		var got: Variant = settings.get_value(name, fallback)
		return fallback if got == null else got
	return fallback


## ctx.clock의 꼴이 정해져 있지 않아 흔한 이름을 차례로 본다
func _now() -> float:
	var clock: Variant = _ctx.get("clock")
	if clock is Object:
		for name: String in ["now_unix", "unix", "now"]:
			if clock.has_method(name):
				var got: Variant = clock.call(name)
				if got is float or got is int:
					return float(got)
				if got is Dictionary:
					return Time.get_unix_time_from_datetime_dict(got) - Time.get_time_zone_from_system().bias * 60.0
	return Time.get_unix_time_from_system()

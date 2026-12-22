extends Node
## 오류와 문제 관리. 기록하고, 묶고, 스스로 되돌리고, 사람에게 쉬운 말로 알린다.
## 다른 모듈과는 ctx.bus로만 이야기한다. 어떤 소식을 주고받는지는 module.json과 docs/modules/diagnostics.md에 있다.
## 대화, 노트, 할 일, 기억의 내용은 어떤 길로도 기록하지 않는다. 거르는 곳은 core/privacy.gd 한 곳이다.

signal changed # 상태나 문제 목록이 바뀌었다. 화면이 다시 그린다
signal noticed(notice: Dictionary)

const Privacy := preload("core/privacy.gd")
const EngineLogger := preload("core/engine_logger.gd")
const LogBook := preload("core/log_book.gd")
const ProblemBook := preload("core/problem_book.gd")
const SessionMark := preload("core/session_mark.gd")
const ServiceHost := preload("core/service_host.gd")
const MachineCheck := preload("core/machine_check.gd")
const FrameWatch := preload("core/frame_watch.gd")
const SaveGuard := preload("core/save_guard.gd")
const Wording := preload("core/wording.gd")
const Report := preload("core/report.gd")
const Notices := preload("ui/notices.gd")
const DevOverlay := preload("ui/dev_overlay.gd")
const CENTER := "ui/problem_center.gd"

const STORE_ID := "diagnostics"
const DEFAULTS := {
	folder = "user://diagnostics", # 기록과 보고서
	save_folder = "", # 저장 파일이 있는 곳. 비어 있으면 저장 파일을 살피지 않는다
	version = "", # 앱의 판. 비어 있으면 프로젝트 설정에서 읽는다
	overlay_key = KEY_F3,
	level = "info",
	engine_log = "", # 엔진 기록 파일. 비어 있으면 프로젝트 설정에서 읽는다
	clean_engine_logs = null, # 지난 엔진 기록을 지울지. 정하지 않으면 내보낸 앱에서만 지운다
	machine_every = 30.0,
	ui = true, # 알림과 개발자 화면을 직접 띄울지
	services = {},
}

var config: Dictionary = {}
var version := ""
var log_book := LogBook.new()
var book := ProblemBook.new()
var frames := FrameWatch.new()
var machine := MachineCheck.new()
var hosts: Dictionary = {} # 서버 이름 → ServiceHost
var instead: Dictionary = {} # 서버 이름 → 지금 대신 쓰는 것. 없으면 평소대로다
var health := { gpu = &"unknown", disk = &"unknown", saves = &"unknown" }
var latency: Dictionary = {} # 서버 이름 → { first_ms, total_ms }
var held: Dictionary = {} # 지금 들고 있는 동작과 그림. "종류/이름" → 바이트
var theme: Theme
var focusing := false
var safe_mode := false
var logger := EngineLogger.new()

var _ctx: Dictionary = {}
var _heard: Dictionary = {}
var _mark := SessionMark.new()
var _waiting: Array[Dictionary] = [] # 집중이 끝나면 보여 줄 알림
var _last_notice: Dictionary = {} # 지문 → 알린 때
var _notices: Notices
var _overlay: DevOverlay
var _center: Control
var _last_tick := 0
var _drain_at := 0.0
var _save_at := 0.0
var _beat_at := 0.0
var _machine_at := 0.0
var _gpu_step := 0
var _gpu_at := 0.0
var _own_errors := 0
var _tell_safe := false
var _open := false


func _init() -> void:
	OS.add_logger(logger) # 되도록 일찍 붙여야 다른 모듈을 여는 동안의 오류도 받는다


func setup(ctx: Dictionary) -> void:
	_ctx = ctx
	config = DEFAULTS.duplicate(true)
	var given: Variant = ctx.get("settings", {}).get("diagnostics", {}) if ctx.get("settings") is Dictionary else {}
	config.merge(given if given is Dictionary else {}, true)
	version = str(config.version) if config.version else str(ProjectSettings.get_setting("application/config/version", ""))
	if version == "":
		version = "0.0.0"
	var now := now_unix()
	log_book.least = LogBook.level_of(config.level)
	log_book.open(folder("logs"), version, "%s-%d" % [Time.get_datetime_string_from_unix_time(int(now)).replace(":", "").replace("-", "").replace("T", "-"), OS.get_process_id()])
	book.known = _json("data/known_problems.json").get("problems", [])
	var saved: Variant = ctx.store.read(STORE_ID) if ctx.get("store") else {}
	book.load_from(saved if saved is Dictionary else {})
	_open = true
	_listen()
	_look_back(now)
	_setup_services()
	check_saves()
	machine.start(folder())
	_machine_at = _ticks() + float(config.machine_every)
	if config.ui:
		_setup_ui()
	_add_monitors()
	_last_tick = Time.get_ticks_usec()
	frames.ignore_until = _ticks() + 5.0
	if log_book.broken:
		note(LogBook.Level.ERROR, "diagnostics", "LOG.WRITE_FAILED")
	note(LogBook.Level.INFO, "app", "APP.STARTED", _about())


func teardown() -> void:
	if not _open:
		OS.remove_logger(logger)
		return
	_drain()
	_open = false
	for host: ServiceHost in hosts.values():
		host.set_process(false) # 정리하는 동안 새 소식을 내지 않게 한다
		host.stop(true)
		host.queue_free()
	hosts.clear()
	machine.finish()
	note(LogBook.Level.INFO, "app", "APP.CLOSED")
	_save_book()
	log_book.close()
	_mark.finish()
	OS.remove_logger(logger)
	if _ctx.get("bus") and _ctx.bus.has_method("unsubscribe"):
		for name: StringName in _heard:
			_ctx.bus.unsubscribe(name, _heard[name])
	_heard.clear()
	for name in Performance.get_custom_monitor_names():
		if name.begins_with("SeatMate/"):
			Performance.remove_custom_monitor(name)
	for node: Node in [_notices, _overlay, _center]:
		if is_instance_valid(node):
			node.queue_free()
	_notices = null
	_overlay = null
	_center = null


func _process(_delta: float) -> void:
	if not _open:
		return
	# 엔진이 주는 delta는 다듬은 값이라 멈칫한 것이 작게 보인다. 시계로 직접 잰다
	var tick := Time.get_ticks_usec()
	if _tell_safe:
		_tell_safe = false # 다른 모듈이 모두 열린 뒤에 알린다. 여는 동안에는 safe_mode를 직접 읽는다
		publish(&"diagnostics.safe_mode", { on = true })
		publish(&"diagnostics.lighter_graphics", { reason = "safe_mode" })
	var ms := (tick - _last_tick) / 1000.0
	_last_tick = tick
	var now := _ticks()
	for found in frames.push(ms, now, _watching_frames()):
		if found.code == "PERF.SLOW":
			publish(&"diagnostics.lighter_graphics", { reason = "slow" })
		note(LogBook.Level.WARN, "app", found.code, found.data)
	if now >= _drain_at:
		_drain_at = now + 0.25
		_drain()
	var sample := machine.poll()
	if not sample.is_empty():
		_on_machine(sample, now)
	if now >= _machine_at:
		_machine_at = now + float(config.machine_every)
		machine.start(folder())
	if now >= _beat_at:
		_beat_at = now + 30.0
		_mark.beat(now_unix(), _children())
	if now >= _save_at:
		_save_at = now + 3.0
		log_book.flush()
		_save_book()


func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key and key.pressed and not key.echo and key.keycode == int(config.get("overlay_key", KEY_F3)):
		toggle_overlay()
		get_viewport().set_input_as_handled()


# ---------- 적기 ----------

## 사건 하나를 적는다. 모든 기록이 여기를 지난다. 걸러진 것만 파일과 문제 모음에 들어간다.
## more: file, function, line, text(Privacy.Clean. 그냥 글이면 다시 거른다), times
func note(level: int, module: String, code: String, data: Dictionary = {}, more: Dictionary = {}) -> Dictionary:
	var now := now_unix()
	log_book.write(level, module, code, data, now, more.get("text"))
	if level < LogBook.Level.WARN or not Privacy.is_code(code):
		return {}
	var clean := Privacy.fields(data)
	var told := book.report({
		code = code, module = Privacy.module(module), level = level, version = version,
		where = "%s:%s" % [Privacy.path(more.file), Privacy.message(str(more.get("function", "")), str(more.get("function", "")))] if more.get("file") else "",
		line = more.get("line", 0), text = Privacy.text_of(more.get("text")), data = clean, times = more.get("times", 1),
	}, now)
	publish(&"diagnostics.problem_changed", { id = told.problem.id, code = code, state = told.change, count = told.problem.count })
	if told.change in [&"new", &"back"] or _ticks() - float(_last_notice.get(told.problem.id, -INF)) > 1800.0:
		_notice(told.problem, told.change)
	changed.emit()
	return told.problem


## 엔진 기록에 쌓인 오류를 꺼내 적는다.
func _drain() -> void:
	if logger.dropped > 0:
		log_book.write(LogBook.Level.WARN, "diagnostics", "LOG.DROPPED", { count = logger.dropped }, now_unix())
		logger.dropped = 0
	for e: Dictionary in logger.take():
		_on_engine(e)


## 엔진이 알려 준 오류를 우리 코드로 바꾼다.
func _on_engine(e: Dictionary) -> void:
	var frame: Dictionary = e.frames[0] if e.frames else {}
	var script := str(frame.get("file", e.file if str(e.file).begins_with("res://") else ""))
	# 우리 쪽 코드가 틀려서 난 오류가 끝없이 이어지지 않게 한다
	if script.contains("/diagnostics/"):
		_own_errors += 1
		if _own_errors > 20:
			return
	var module := String(e.during) if e.during else module_of(script)
	var fatal_text := str(e.rationale) if e.rationale else str(e.code)
	var more := {
		file = script, function = frame.get("function", e.function), line = frame.get("line", e.line), times = e.times,
		text = Privacy.engine(e.function, e.code, e.rationale, _source_line(script, int(frame.get("line", 0)))),
	}
	var data := { file = e.file, line = e.line }
	var tag := Privacy.tag(str(e.code))
	if tag != "":
		note(LogBook.Level.WARN if e.type == Logger.ERROR_TYPE_WARNING else LogBook.Level.ERROR, module, tag, data, more)
	elif e.type == Logger.ERROR_TYPE_WARNING:
		note(LogBook.Level.INFO, module, "ENGINE.WARNING", data, more)
	elif e.type == Logger.ERROR_TYPE_SHADER:
		note(LogBook.Level.ERROR, module, "SHADER.ERROR", data, more)
	elif e.type == Logger.ERROR_TYPE_SCRIPT:
		note(LogBook.Level.ERROR, module, "SCRIPT.ERROR", data, more)
	else:
		var lost := _lost_resource(fatal_text)
		if lost != "":
			# 어디서 불렀든 같은 파일이면 같은 문제다
			note(LogBook.Level.ERROR, module_of(lost), "LOAD.FAILED", { path = lost }, { times = e.times, line = more.line })
		else:
			note(LogBook.Level.ERROR if not script.is_empty() or e.function != "push_error" else LogBook.Level.WARN, module, "ENGINE.ERROR", data, more)


static func _lost_resource(text: String) -> String:
	for start: String in ["Resource file not found: ", "Failed loading resource: ", "No loader found for resource: ", "Failed to load script \"", "Cannot open file '", "Error loading resource: '"]:
		if text.begins_with(start):
			var path := text.trim_prefix(start).get_slice(" (", 0).get_slice("'", 0).get_slice("\"", 0).trim_suffix(".")
			return path if path.begins_with("res://") else ""
	return ""


static func _source_line(path: String, line: int) -> String:
	if line <= 0 or not path.begins_with("res://") or not FileAccess.file_exists(path):
		return "" # 내보낸 앱에는 코드가 없다. 그때는 더 많이 가려진다
	return FileAccess.get_file_as_string(path).get_slice("\n", line - 1)


static func module_of(path: String) -> String:
	if path.begins_with("res://modules/"):
		var name := path.trim_prefix("res://modules/").get_slice("/", 0)
		return Privacy.module(name)
	return "app"


# ---------- 알림 ----------

func _notice(problem: Dictionary, change: StringName) -> void:
	var words := Wording.of(problem)
	if words.notice != "show":
		return
	_last_notice[problem.id] = _ticks()
	var notice := { id = problem.id, title = words.title, text = words.works, state = change, level = problem.level }
	# 집중하는 동안에는 미룬다. 저장이 안 되는 것만 조용히 한 줄로 알린다
	if focusing and not problem.code in ["SAVE.WRITE_FAILED", "DISK.FULL"]:
		_waiting.append(notice)
		noticed.emit({ dot = true, count = _waiting.size() })
		return
	notice.quiet = focusing
	noticed.emit(notice)
	publish(&"diagnostics.notice", { id = problem.id, code = problem.code, quiet = focusing })


func _after_focus() -> void:
	focusing = false
	if _waiting.is_empty():
		return
	var last: Dictionary = _waiting.back()
	if _waiting.size() > 1:
		last = { id = "", title = "집중하는 동안 알릴 일이 %d가지 있었어요" % _waiting.size(), text = "급한 것은 아니에요. 편할 때 보세요.", state = &"new", level = 2 }
	last.quiet = false
	_waiting.clear()
	noticed.emit(last)


# ---------- 소식 ----------

func publish(name: StringName, data: Dictionary) -> void:
	if _ctx.get("bus"):
		_ctx.bus.publish(name, data)


func _listen() -> void:
	_heard = {
		&"diagnostics.log": _on_log,
		&"diagnostics.open": func(_d: Dictionary) -> void: open_center(),
		&"diagnostics.overlay": func(_d: Dictionary) -> void: toggle_overlay(),
		&"diagnostics.retry": func(d: Dictionary) -> void: retry(str(d.get("service", ""))),
		&"service.configured": func(d: Dictionary) -> void: configure_service(str(d.get("service", "")), d),
		&"service.wanted": func(d: Dictionary) -> void: want_service(str(d.get("service", "")), bool(d.get("on", true))),
		&"service.used": _on_used,
		&"module.failed": _on_module_failed,
		&"asset.loaded": func(d: Dictionary) -> void: held["%s/%s" % [d.get("kind", "asset"), d.get("name", d.get("path", ""))]] = int(d.get("bytes", 0)),
		&"asset.released": func(d: Dictionary) -> void: held.erase("%s/%s" % [d.get("kind", "asset"), d.get("name", d.get("path", ""))]),
		&"asset.failed": func(d: Dictionary) -> void: note(LogBook.Level.WARN, str(d.get("module", "app")), "LOAD.FAILED", d),
		&"save.failed": func(d: Dictionary) -> void: note(LogBook.Level.ERROR, str(d.get("module", "app")), "SAVE.WRITE_FAILED", { kind = str(d.get("module", "")) }),
		&"save.restored": func(d: Dictionary) -> void:
			if not d.get("by_diagnostics", false):
				_tell_restored(str(d.get("module", "app")), str(d.get("from", "bak")), int(d.get("lost_s", 0))),
		&"memory.trouble": func(d: Dictionary) -> void:
			# 장기 기억은 코드와 횟수만 보낸다. 내용은 받지도 않는다
			note(LogBook.Level.WARN, "memory", "APP.PROBLEM", { reason = str(d.get("code", "")), count = int(d.get("count", 1)) }),
		&"memory.forgotten": func(_d: Dictionary) -> void:
			if config.save_folder: # 따로 둔 깨진 사본에도 잊은 내용이 있을 수 있다
				for name in DirAccess.get_files_at(config.save_folder):
					if name.begins_with("memory"):
						SaveGuard.drop_broken(config.save_folder, name.get_slice(".", 0)),
		&"theme.changed": func(d: Dictionary) -> void: set_theme(d.get("theme")),
		&"loading.started": func(d: Dictionary) -> void: frames.busy = Privacy.name_of(str(d.get("kind", "loading"))),
		&"loading.finished": func(_d: Dictionary) -> void: frames.busy = "",
		&"focus.started": func(_d: Dictionary) -> void: focusing = true,
		&"focus.finished": func(_d: Dictionary) -> void: _after_focus(),
	}
	if _ctx.get("bus"):
		for name: StringName in _heard:
			_ctx.bus.subscribe(name, _heard[name])


## 다른 모듈이 보낸 기록. { level, module, code, data }
func _on_log(d: Dictionary) -> void:
	note(LogBook.level_of(d.get("level", "info")), str(d.get("module", "app")), str(d.get("code", "")), d.get("data", {}) if d.get("data") is Dictionary else {})


func _on_module_failed(d: Dictionary) -> void:
	var stage := str(d.get("stage", "setup"))
	note(LogBook.Level.ERROR, str(d.get("module", "app")), "MODULE.SETUP_FAILED" if stage == "setup" else "MODULE.BROKEN", { stage = stage })


## 대화나 목소리를 한 번 쓴 결과. { service, ok, reason, first_ms, total_ms }. 내용은 받지 않는다.
func _on_used(d: Dictionary) -> void:
	var id := str(d.get("service", ""))
	if d.get("ok", true):
		latency[id] = { first_ms = float(d.get("first_ms", 0)), total_ms = float(d.get("total_ms", 0)) }
		log_book.write(LogBook.Level.DEBUG, id, "SERVICE.USED", d, now_unix())
		return
	if hosts.has(id):
		hosts[id].watch.stumbled(_ticks())
	note(LogBook.Level.WARN, id, id.to_upper() + ".BAD_REPLY", { service = id, reason = str(d.get("reason", "")), total_ms = d.get("total_ms", 0) })


# ---------- 서버 ----------

func _setup_services() -> void:
	var table: Dictionary = _json("data/services.json").get("services", {})
	for id: String in table:
		var options: Dictionary = table[id].duplicate(true)
		options.merge(config.services.get(id, {}), true)
		var host := ServiceHost.new()
		host.name = id
		add_child(host)
		host.setup(id, options)
		hosts[id] = host
		host.fallback.connect(_on_fallback.bind(id))
		host.problem.connect(_on_service_problem.bind(id))
		host.recovered.connect(_on_service_recovered.bind(id))
		host.restart_wanted.connect(func(d: Dictionary) -> void: publish(&"diagnostics.restart_service", d))
		host.watch.state_changed.connect(func(from: StringName, to: StringName) -> void:
			log_book.write(LogBook.Level.INFO, id, "SERVICE.STATE", { service = id, state = String(to), step = String(from) }, now_unix())
			publish(&"diagnostics.health", { service = id, state = to })
			changed.emit())
		if options.get("on", false):
			want_service(id, true)


func configure_service(id: String, options: Dictionary) -> void:
	if hosts.has(id):
		hosts[id].configure(options)


func want_service(id: String, on: bool) -> void:
	if not hosts.has(id):
		return
	if on and safe_mode:
		_say_instead(id, true)
		return # 가볍게 열었을 때는 사람이 누를 때만 켠다
	hosts[id].want(on)
	if not on:
		instead.erase(id)
		changed.emit()


## '다시 켜기'. 가볍게 연 상태라면 이 서버만 풀어 준다.
func retry(id: String) -> void:
	if not hosts.has(id):
		return
	var host: ServiceHost = hosts[id]
	if host.watch.state == &"off":
		host.want(true)
	else:
		host.retry()
	_gpu_step = mini(_gpu_step, 1)
	changed.emit()


func _on_fallback(on: bool, id: String) -> void:
	_say_instead(id, on)


func _say_instead(id: String, on: bool) -> void:
	if on == instead.has(id):
		return
	var mode := str(hosts[id].config.get("instead", "silent"))
	if on:
		instead[id] = mode
	else:
		instead.erase(id)
	publish(&"diagnostics.fallback", { service = id, mode = mode if on else "normal" })
	changed.emit()


func _on_service_problem(d: Dictionary, id: String) -> void:
	var told := note(LogBook.Level.ERROR if d.get("gave_up", false) else LogBook.Level.WARN, id, "%s.%s" % [id.to_upper(), str(d.reason).to_upper()], d)
	hosts[id].set_meta("problem", told.get("id", ""))


func _on_service_recovered(d: Dictionary, id: String) -> void:
	log_book.write(LogBook.Level.INFO, id, "SERVICE.RECOVERED", d, now_unix())
	book.recovered(str(hosts[id].get_meta("problem", "")))
	changed.emit()


func _children() -> Array:
	var out := []
	for host: ServiceHost in hosts.values():
		if host.pid > 0:
			out.append({ service = host.watch.id, pid = host.pid, exe = str(host.config.command).get_file() })
	return out


# ---------- 컴퓨터와 저장 파일 ----------

func _on_machine(sample: Dictionary, now: float) -> void:
	var judged := MachineCheck.judge(sample, config.get("limits", MachineCheck.LIMITS))
	if judged.disk != health.disk and judged.disk in [&"low", &"full"]:
		note(LogBook.Level.ERROR if judged.disk == &"full" else LogBook.Level.WARN, "app", "DISK." + String(judged.disk).to_upper(), { free_mb = sample.disk_free_mb })
	if judged.disk != health.disk:
		# 가득 차면 기록이 남은 자리를 차지하지 않게 하고, 자리가 생기면 되돌린다
		log_book.least = LogBook.Level.WARN if judged.disk == &"full" else LogBook.level_of(config.level)
	_ease_gpu(judged.gpu, sample, now)
	var was := health.duplicate()
	health.merge(judged, true)
	if was != health:
		changed.emit()


## 그래픽 메모리가 모자라면 덜 아쉬운 것부터 하나씩 내려놓는다: 캐시 → 화려한 그래픽 → 목소리.
func _ease_gpu(state: StringName, sample: Dictionary, now: float) -> void:
	if state in [&"ok", &"unknown"]:
		if now - _gpu_at > 120.0:
			_gpu_step = 0
		return
	if _gpu_step == 0:
		note(LogBook.Level.WARN, "app", "GPU.LOW", { free_mb = sample.gpu_free_mb, total_mb = sample.get("gpu_total_mb", 0) })
		_free("cache", now)
	elif state == &"full" and _gpu_step == 1:
		note(LogBook.Level.ERROR, "app", "GPU.FULL", { free_mb = sample.gpu_free_mb, total_mb = sample.get("gpu_total_mb", 0) })
		publish(&"diagnostics.lighter_graphics", { reason = "memory" })
		_free("graphics", now)
	elif state == &"full" and _gpu_step == 2 and hosts.has("voice") and hosts.voice.watch.state != &"off":
		hosts.voice.watch.hold(&"memory", _ticks())
		_free("voice", now)


func _free(step: String, now: float) -> void:
	_gpu_step += 1
	_gpu_at = now
	publish(&"diagnostics.free_memory", { step = step })
	_machine_at = minf(_machine_at, now + 10.0) # 나아졌는지 곧 다시 본다


## 저장 파일을 모두 살피고, 깨졌으면 마지막으로 멀쩡했던 것을 되살린다.
func check_saves() -> void:
	var where := str(config.save_folder)
	if where == "":
		return
	health.saves = &"ok"
	for found in SaveGuard.sweep(where):
		if found.state != &"broken":
			continue
		var got := SaveGuard.read(where, found.name)
		var module: String = str(found.name).get_slice("_", 0)
		if got.from == &"lost":
			health.saves = &"lost"
			note(LogBook.Level.ERROR, module, "SAVE.LOST", { kind = module })
		else:
			_tell_restored(module, String(got.from), int(got.get("lost_s", 0)))
			publish(&"save.restored", { module = module, id = found.name, from = got.from, by_diagnostics = true })


func _tell_restored(module: String, from: String, lost_s: int) -> void:
	var told := note(LogBook.Level.ERROR, module, "SAVE.RESTORED", { kind = module, copy = from, lost_s = lost_s })
	book.recovered(str(told.get("id", "")))


# ---------- 지난 실행 ----------

func _look_back(now: float) -> void:
	var last := _mark.begin(folder("session"), version, now)
	var log_path := str(config.engine_log) if config.engine_log else str(ProjectSettings.get_setting_with_override("debug/file_logging/log_path"))
	var clean: bool = not OS.has_feature("editor") if config.clean_engine_logs == null else config.clean_engine_logs
	var crashes := SessionMark.harvest(log_path, clean)
	ServiceHost.end_orphans(last.children)
	if not last.crashed:
		return
	if crashes.is_empty():
		note(LogBook.Level.WARN, "app", "APP.CUT_OFF", { ran_s = last.ran_s })
	else:
		var c: Dictionary = crashes.back()
		var spot: Dictionary = c.frames[0] if c.frames else {}
		note(LogBook.Level.FATAL, module_of(str(spot.get("file", ""))), "APP.CRASHED", { signal_no = c.code, ran_s = last.ran_s, streak = last.streak }, spot)
	if last.streak >= 3:
		safe_mode = true
		note(LogBook.Level.ERROR, "app", "APP.SAFE_MODE", { streak = last.streak })
		_tell_safe = true


# ---------- 화면 ----------

func _setup_ui() -> void:
	_notices = Notices.new()
	_notices.diag = self
	add_child(_notices)
	_overlay = DevOverlay.new()
	_overlay.diag = self
	_overlay.visible = false
	add_child(_overlay)


func toggle_overlay() -> void:
	if _overlay:
		_overlay.visible = not _overlay.visible


func open_center(id := "") -> void:
	if not is_instance_valid(_center):
		var layer := CanvasLayer.new()
		layer.layer = 80
		add_child(layer)
		_center = (load((get_script() as Script).resource_path.get_base_dir().path_join(CENTER)) as Script).new()
		_center.bind(self)
		layer.add_child(_center)
		_center.tree_exited.connect(layer.queue_free)
	_center.show_problem(id)


## 한눈에 보는 상태. 화면 맨 위 한 문장이 된다.
func overall() -> StringName:
	if safe_mode:
		return &"safe"
	if not instead.is_empty() and instead.keys().any(func(id: String) -> bool: return hosts[id].watch.reason != &"" or hosts[id].watch.state in [&"gave_up", &"waiting", &"shaky"]):
		return &"partly"
	if health.disk == &"full" or health.saves == &"lost" or health.gpu == &"full":
		return &"care"
	return &"fine"


func make_report(with_notes := false) -> String:
	return Report.build(self, with_notes)


func save_report(text: String) -> String:
	return Report.save(folder("reports"), text, now_unix())


# ---------- 작은 것 ----------

func folder(name := "") -> String:
	return str(config.folder).path_join(name) if name else str(config.folder)


func now_unix() -> float:
	var clock: Variant = _ctx.get("clock")
	return float(clock.now_unix()) if clock is Object and clock.has_method("now_unix") else Time.get_unix_time_from_system()


func _ticks() -> float:
	return Time.get_ticks_msec() * 0.001


func _watching_frames() -> bool:
	return DisplayServer.get_name() != "headless" and get_window().has_focus() and not OS.low_processor_usage_mode


func _save_book() -> void:
	if book.dirty and _ctx.get("store"):
		_ctx.store.write(STORE_ID, book.to_data())
		book.dirty = false


func _json(name: String) -> Dictionary:
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string((get_script() as Script).resource_path.get_base_dir().path_join(name)))
	return read if read is Dictionary else {}


func _about() -> Dictionary:
	return Report.machine_facts()


## 꾸밈 모듈이 보낸 Theme. 없으면 ui/look.gd의 기본 모양을 쓴다.
func set_theme(to: Variant) -> void:
	theme = to as Theme
	changed.emit()


func _add_monitors() -> void:
	var add := func(name: String, get_value: Callable) -> void:
		if not Performance.has_custom_monitor(name):
			Performance.add_custom_monitor(name, get_value)
	add.call("SeatMate/동작과 그림(개)", func() -> int: return held.size())
	add.call("SeatMate/AI 첫 말(ms)", func() -> float: return latency.get("llm", {}).get("first_ms", 0.0))
	add.call("SeatMate/목소리 첫 소리(ms)", func() -> float: return latency.get("voice", {}).get("first_ms", 0.0))
	add.call("SeatMate/남은 그래픽 메모리(MB)", func() -> int: return machine.last.get("gpu_free_mb", 0))

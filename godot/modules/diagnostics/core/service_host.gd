extends Node
## 서버 하나를 실제로 켜고, 묻고, 끈다. 언제 할지는 service_watch.gd가 정한다.
## 명령이 적혀 있지 않으면 직접 켜지 않고 다시 켜 달라는 소식만 보낸다. 우리가 켜지 않은 것은 끄지 않는다.

signal problem(data: Dictionary)
signal recovered(data: Dictionary)
signal fallback(on: bool)
signal restart_wanted(data: Dictionary)

const Watch := preload("service_watch.gd")
## 대화를 파일이나 화면에 남기는 옵션. 이런 옵션으로는 켜지 않는다.
const LEAKY: PackedStringArray = ["-v", "--verbose", "--log-verbose", "--log-prompts-dir", "--log-file", "--log-jsonl"]

var watch := Watch.new()
var config: Dictionary = {}
var pid := 0 # 우리가 켠 것만 들어 있다
var adopted := false # 이미 켜져 있던 것을 쓰는 중

var _http: HTTPRequest
var _pipes: Array[FileAccess] = []
var _why := &""
var _kind := "" # 까닭을 더 자세히 나눈 것. 미리 적어 둔 문제를 찾을 때 쓴다
var _tail := "" # 읽다가 줄이 잘릴 때를 위한 바로 앞의 글. 메모리에만 잠깐 있다
var _asked_at := 0
var _checked_first := false


func setup(id: String, options: Dictionary) -> void:
	watch.id = id
	_http = HTTPRequest.new()
	_http.timeout = float(options.get("probe_timeout", 4.0))
	_http.max_redirects = 0
	_http.body_size_limit = 64 * 1024
	_http.request_completed.connect(_on_answer)
	add_child(_http)
	configure(options)


func configure(options: Dictionary) -> void:
	config.merge(options, true)
	watch.setup(config)


func want(on: bool) -> void:
	watch.want(on, _now())


func retry() -> void:
	watch.retry(_now())


func _process(_delta: float) -> void:
	_read_pipes()
	if pid > 0 and not OS.is_process_running(pid):
		_read_pipes() # 마지막 말에 까닭이 들어 있다
		_pipes.clear()
		pid = 0
		watch.exited(_why, _now())
	_work()


## 정해진 일을 한다. 답을 받은 자리에서도 불러서, 상태가 바뀌면 소식이 바로 나간다.
func _work() -> void:
	for job in watch.tick(_now()):
		match job.do:
			"probe": _ask()
			"start": _start()
			"stop": stop(false)
			"fallback": fallback.emit(job.on)
			"recovered": recovered.emit({ service = watch.id, attempts = job.attempts })
			"problem":
				job.erase("do")
				job.service = watch.id
				if _kind and job.reason == _why:
					job.kind = _kind
				problem.emit(job)


func _exit_tree() -> void:
	stop(true)


func _now() -> float:
	return Time.get_ticks_msec() * 0.001


func _ask() -> void:
	var url := str(config.get("url", ""))
	_asked_at = Time.get_ticks_msec()
	if url == "" or _http.request(url + str(config.get("health", "/health"))) != OK:
		_http.cancel_request()
		watch.answered(&"none", 0, _now())


func _on_answer(result: int, status: int, _headers: PackedStringArray, _body: PackedByteArray) -> void:
	var ms := float(Time.get_ticks_msec() - _asked_at)
	var kind := &"none"
	if result == HTTPRequest.RESULT_SUCCESS:
		# 상태를 알려 주는 주소가 없는 서버는 무엇이든 대답하면 켜진 것으로 본다(health_any)
		kind = &"loading" if status == 503 else &"ok" if status in range(200, 300) or config.get("health_any", false) else &"bad"
	# 켜기 전에 한 번 물어봤을 때
	if not _checked_first:
		_checked_first = true
		if kind in [&"ok", &"loading"]:
			adopted = true
		else:
			_launch()
	watch.answered(kind, ms, _now())
	_work()


## 이미 켜져 있는 것이 있으면 그것을 쓴다. 같은 포트에 두 개를 켜지 않는다.
func _start() -> void:
	_why = &""
	_kind = ""
	_tail = ""
	adopted = false
	_checked_first = false


func _launch() -> void:
	var command := str(config.get("command", ""))
	if command == "":
		restart_wanted.emit({ service = watch.id, attempt = watch.attempts.size(), low_memory = watch.low_memory })
		return
	var args := PackedStringArray(config.get("args_low" if watch.low_memory and config.has("args_low") else "args", []))
	for arg in args:
		if arg.get_slice("=", 0) in LEAKY:
			watch.exited.call_deferred(&"leaky", _now())
			return
	if not FileAccess.file_exists(command):
		watch.exited.call_deferred(&"no_program", _now())
		return
	var made := OS.execute_with_pipe(command, args, false)
	if made.is_empty():
		watch.exited.call_deferred(&"no_program", _now())
		return
	pid = made.pid
	_pipes = [made.stdio, made.stderr]


## 서버가 찍는 글에는 대화가 있을 수 있다. 까닭을 알려 주는 말만 찾고 버린다. 읽지 않으면 서버가 멈춘다.
func _read_pipes() -> void:
	for pipe in _pipes:
		for i in 16:
			var bytes := pipe.get_buffer(4096)
			if bytes.is_empty():
				break
			if _why == &"":
				var text := _tail + bytes.get_string_from_utf8()
				var sign := sign_in(text, config.get("signs", []))
				_why = StringName(str(sign.get("reason", "")))
				_kind = str(sign.get("kind", ""))
				_tail = text.right(120) if _why == &"" else ""


## 서버의 마지막 말에서 아는 까닭을 찾는다. 앞에 적힌 것이 먼저다.
static func sign_in(text: String, signs: Array) -> Dictionary:
	for sign: Dictionary in signs:
		for has: String in sign.get("has", []):
			if text.containsn(has):
				return sign
	return {}


## 지난번에 앱이 갑자기 꺼져 남은 우리 서버를 끈다. 번호를 다른 프로그램이 물려받았을 수 있어 이름까지 맞을 때만 끈다.
static func end_orphans(children: Array) -> int:
	var ended := 0
	for child: Variant in children:
		if not child is Dictionary:
			continue
		var left := int(child.get("pid", 0))
		if left <= 0 or not OS.is_process_running(left) or OS.get_name() != "Windows":
			continue
		var out: Array = []
		OS.execute("tasklist", ["/FI", "PID eq %d" % left, "/FO", "CSV", "/NH"], out)
		var program := str(child.get("exe", ""))
		if program != "" and str(out[0]).to_lower().begins_with("\"%s\"" % program.to_lower()):
			OS.execute("taskkill", ["/PID", str(left), "/T", "/F"])
			ended += 1
	return ended


func stop(quitting: bool) -> void:
	if _http and is_inside_tree():
		_http.cancel_request()
	if pid <= 0:
		return
	# uv처럼 다른 프로그램을 거쳐 켜면 자식이 따로 있다. 자식까지 함께 끝내야 그래픽 메모리가 빈다
	if OS.get_name() == "Windows":
		var args := ["/PID", str(pid), "/T", "/F"]
		if quitting:
			OS.execute("taskkill", args)
		else:
			OS.create_process("taskkill", args)
	else:
		OS.kill(pid)
	pid = 0
	_pipes.clear()

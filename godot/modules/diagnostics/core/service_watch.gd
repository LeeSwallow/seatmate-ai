extends RefCounted
## 서버 하나(대화 AI, 목소리)의 상태를 정한다. 프로세스나 통신은 모르고, 시각과 결과만 받아 할 일을 내놓는다.
## 다시 켜기는 간격을 늘려 가며 정해진 횟수까지만 하고, 그 뒤에는 멈춘다. 끝없이 껐다 켜는 일이 없다.

## off 꺼 둠 / starting 켜는 중 / ok 잘 됨 / shaky 한두 번 대답이 없음 / waiting 다시 켜기를 기다림 / gave_up 그만둠
signal state_changed(from: StringName, to: StringName)

const RESTARTABLE: Array[StringName] = [&"exited", &"no_answer", &"slow_start", &"memory", &"unknown"]

var id := ""
var state := &"off"
var state_since := 0.0
var reason := &"" # 마지막으로 멈춘 까닭
var attempts: Array[float] = [] # 최근에 다시 켠 때
var low_memory := false # 작게 다시 켰다
var last_ms := 0.0
var next_try := 0.0 # waiting일 때 다시 켤 시각

var probe_every := 10.0
var probe_starting := 1.0
var probe_gave_up := 60.0
var fails_allowed := 3
var start_limit := 180.0 # 큰 모델은 읽는 데 오래 걸린다
var backoff: Array[float] = [2.0, 8.0, 30.0]
var window := 900.0 # 이 시간(초) 안에 backoff 개수만큼만 다시 켠다

var _fails := 0
var _next_probe := 0.0
var _asking := false
var _out: Array[Dictionary] = []


func setup(options: Dictionary) -> void:
	for key in ["probe_every", "probe_starting", "probe_gave_up", "fails_allowed", "start_limit", "window"]:
		if options.has(key):
			set(key, options[key])
	if options.has("backoff"):
		backoff.assign(options.backoff)


## 쓰고 싶은지. 끄면 바로 멈추고 더는 살피지 않는다.
func want(on: bool, now: float) -> void:
	if on == (state != &"off"):
		return
	_fails = 0
	_asking = false
	if on:
		low_memory = false
		_next_probe = now
		_go(&"starting", now)
		_do("fallback", { on = true }) # 준비될 때까지는 대신할 것을 쓴다
		_do("start")
	else:
		_go(&"off", now)
		_do("stop")


## 사용자가 '다시 시도'를 눌렀다. 센 횟수를 지우고 처음부터 한다.
func retry(now: float) -> void:
	if state in [&"off", &"ok", &"starting"]:
		return
	attempts.clear()
	low_memory = false
	_fails = 0
	_restart(now)


func tick(now: float) -> Array[Dictionary]:
	match state:
		&"starting":
			if now - state_since > start_limit:
				_fail(&"slow_start", now)
		&"waiting":
			if now >= next_try:
				attempts.append(now)
				_restart(now)
	if state not in [&"off", &"waiting"] and not _asking and now >= _next_probe:
		_asking = true
		_do("probe")
	var out := _out
	_out = []
	return out


## 물어본 결과. kind: ok, loading(켜는 중이라고 답함), none(답이 없음), bad(이상한 답)
func answered(kind: StringName, ms: float, now: float) -> void:
	_asking = false
	if state in [&"off", &"waiting"]:
		return
	last_ms = ms
	match kind:
		&"ok":
			_fails = 0
			if state != &"ok":
				var was := state
				_go(&"ok", now)
				if was != &"shaky" and reason != &"":
					_do("recovered", { attempts = attempts.size() })
				reason = &""
				_do("fallback", { on = false })
		&"loading":
			_fails = 0
			# 그만둔 뒤에는 '읽는 중'이라는 답만 믿고 다시 시작하지 않는다. 정말 준비됐을 때만 되돌린다
			if state in [&"ok", &"shaky"]:
				_go(&"starting", now) # 누군가 다시 켰다. 모델을 읽는 중이다
				_do("fallback", { on = true })
		_:
			if state == &"ok":
				_go(&"shaky", now)
			if state == &"shaky":
				_fails += 1
				if _fails >= fails_allowed:
					_fail(&"no_answer", now)
	_next_probe = now + { &"ok": probe_every, &"starting": probe_starting, &"gave_up": probe_gave_up }.get(state, 2.0)


## 프로세스가 끝났다. why는 마지막 말에서 알아낸 까닭이다.
func exited(why: StringName, now: float) -> void:
	if state in [&"off", &"waiting", &"gave_up"]:
		return
	_fail(why if why != &"" else &"exited", now)


## 멈추고 사람이 누를 때까지 다시 켜지 않는다. 그래픽 메모리를 비워야 할 때 쓴다.
func hold(why: StringName, now: float) -> void:
	if state in [&"off", &"gave_up"]:
		return
	_give_up(why, now)


## 쓰다가 실패했다(대답이 없음, 시간 넘김). 다음 순서를 기다리지 않고 바로 물어본다.
func stumbled(now: float) -> void:
	if state == &"ok":
		_next_probe = now


func _fail(why: StringName, now: float) -> void:
	attempts = attempts.filter(func(at: float) -> bool: return now - at < window)
	var again := why in RESTARTABLE and attempts.size() < backoff.size()
	if why == &"memory":
		again = again and not low_memory # 작게 켜도 모자라면 더 해도 소용없다
		low_memory = true
	if not again:
		_give_up(why, now)
		return
	_halt(why)
	next_try = now + backoff[attempts.size()]
	_go(&"waiting", now)
	_do("problem", { reason = why, attempt = attempts.size() + 1, wait_s = backoff[attempts.size()] })


func _give_up(why: StringName, now: float) -> void:
	_halt(why)
	_next_probe = now + probe_gave_up
	_go(&"gave_up", now)
	_do("problem", { reason = why, attempt = attempts.size(), gave_up = true })


func _halt(why: StringName) -> void:
	reason = why
	_fails = 0
	_asking = false
	_do("fallback", { on = true })
	_do("stop")


func _restart(now: float) -> void:
	_next_probe = now + probe_starting
	_go(&"starting", now)
	_do("start")


func _go(to: StringName, now: float) -> void:
	var from := state
	state = to
	state_since = now
	if from != to:
		state_changed.emit(from, to)


func _do(what: String, more: Dictionary = {}) -> void:
	more.do = what
	_out.append(more)

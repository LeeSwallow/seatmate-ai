extends Node
## 뽀모도로. 끝나는 시각을 저장해 두어서 껐다 켜도 이어진다. (웹 app/session.ts)
##   focus.started { minutes, task_id }, focus.finished { minutes, task_id }, focus.stopped {}, rest.finished {}
## 함께 집중한 시간만큼 사이가 가까워진다. 쓰다듬기나 대화로는 오르지 않는다.

signal changed # 시작, 끝, 길이 바꾸기. 1초마다 줄어드는 것은 알리지 않는다

const ID := "session"
const VERSION := 1
const LENGTHS: Array[int] = [10, 25, 50]
const REST := 5
const LEVELS: Array[int] = [0, 30, 80, 150] # 웹 shared/rules.ts
const PER_MINUTE := 0.4

var mode := "idle" # idle, focus, rest
var length := 25 # 다음에 집중할 길이(분)
var minutes := 0 # 지금 하고 있는 것의 길이(분)
var task_id := ""
var affection := 0
var total := 0 # 끝까지 집중한 시간을 모두 더한 것(분)
var _end := 0.0
var _ctx: Dictionary = {}
var _saved: Dictionary = {}


func setup(ctx: Dictionary) -> void:
	_ctx = ctx
	_saved = ctx.store.read(ID)
	length = int(_saved.get("length", length))
	affection = int(_saved.get("affection", 0))
	total = int(_saved.get("total", 0))
	if length not in LENGTHS:
		length = 25
	if _saved.get("mode") in ["focus", "rest"] and _saved.get("end") is float:
		mode = _saved.mode
		minutes = int(_saved.get("minutes", length))
		task_id = str(_saved.get("task_id", ""))
		_end = _saved.end
		if mode == "focus": # 다른 모듈도 이어서 알아야 한다. 끝났으면 tick이 마친 것으로 센다
			_tell(&"focus.started")
	ctx.bus.subscribe(&"task.focus_requested", _on_request)


## 남은 시간(초)
func left() -> int:
	return maxi(0, ceili(_end - _ctx.clock.now_unix())) if mode != "idle" else 0


func clock() -> String:
	var s := left() if mode != "idle" else length * 60
	return "%02d:%02d" % [s / 60, s % 60]


## 얼마나 가까운 사이인지: 1~4
func level() -> int:
	return LEVELS.filter(func(need: int) -> bool: return affection >= need).size()


func set_length(value: int) -> void:
	if value in LENGTHS:
		length = value
		_keep()


func start(on := "", how_long := 0) -> void:
	if mode == "focus":
		return
	task_id = on
	_go("focus", how_long if how_long > 0 else length)
	_tell(&"focus.started")


## 집중을 그만두거나 쉬는 시간을 끝낸다
func stop() -> void:
	if mode == "idle":
		return
	var was := mode
	_go("idle", 0)
	_ctx.bus.publish(&"focus.stopped" if was == "focus" else &"rest.finished", {})


func _process(_dt: float) -> void:
	if mode != "idle" and left() == 0:
		if mode == "focus":
			_finish()
		else:
			stop()


func _finish() -> void:
	total += minutes
	affection += roundi(minutes * PER_MINUTE)
	var done := { minutes = minutes, task_id = task_id }
	_go("rest", REST)
	_ctx.bus.publish(&"focus.finished", done)


func _go(next: String, how_long: int) -> void:
	mode = next
	minutes = how_long
	_end = _ctx.clock.now_unix() + how_long * 60.0
	_keep()


func _keep() -> void:
	_saved.merge({ version = VERSION, mode = mode, length = length, minutes = minutes, task_id = task_id, end = _end, affection = affection, total = total }, true)
	_ctx.store.write(ID, _saved)
	changed.emit()


func _tell(what: StringName) -> void:
	_ctx.bus.publish(what, { minutes = minutes, task_id = task_id })


func _on_request(data: Dictionary) -> void:
	start(str(data.get("task_id", "")), int(data.get("minutes", 0)))

extends Logger
## 엔진과 스크립트의 오류를 받는다. OS.add_logger()로 붙인다.
## 여러 스레드에서 동시에 불리므로 자물쇠를 쓰고, 여기서는 print나 push_error를 부르지 않는다(끝없이 되돌아온다).
## 받은 글은 메모리에만 있다가 take()로 꺼낼 때 가려진다. 파일로 바로 쓰지 않는다.

const ROOM := 200 # 서로 다른 오류를 이만큼까지 들고 있는다

var during := &"" # 지금 하고 있는 일. 모듈을 여는 동안 모듈 이름이 들어 있다
var dropped := 0

var _lock := Mutex.new()
var _seen: Dictionary = {}
var _main := OS.get_main_thread_id()


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _notify: bool, type: int, backtraces: Array[ScriptBacktrace]) -> void:
	# 매 프레임 되풀이되는 오류가 많다. 같은 자리의 오류는 횟수만 센다
	var frames: Array[Dictionary] = []
	for trace in backtraces:
		for i in mini(trace.get_frame_count(), 6):
			frames.append({file = trace.get_frame_file(i), line = trace.get_frame_line(i), function = trace.get_frame_function(i)})
	var spot := "%s:%d:%s" % [file, line, frames[0] if frames else ""]
	if file.ends_with(".cpp"):
		spot += rationale if rationale else code # 엔진의 한 자리에서 파일마다 오류가 난다
	_lock.lock()
	if _seen.has(spot):
		_seen[spot].times += 1
	elif _seen.size() >= ROOM:
		dropped += 1
	else:
		_seen[spot] = {
			function = function, file = file, line = line, code = code, rationale = rationale, type = type, frames = frames, times = 1,
			during = during if OS.get_thread_caller_id() == _main else &"",
		}
	_lock.unlock()


## 화면에 찍은 글에는 대화가 섞일 수 있어서 받지 않는다.
func _log_message(_message: String, _error: bool) -> void:
	pass


func take() -> Array:
	_lock.lock()
	var out := _seen.values()
	_seen.clear()
	_lock.unlock()
	return out


func count() -> int:
	_lock.lock()
	var n := _seen.size()
	_lock.unlock()
	return n

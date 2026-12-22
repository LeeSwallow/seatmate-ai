extends Logger
## 시험 중에 난 스크립트 오류를 센다. 오류가 나도 시험이 통과한 것처럼 보이지 않게 한다.

var errors: Array[String] = []
var _lock := Mutex.new()


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _editor: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
	if type == ERROR_TYPE_WARNING:
		return
	_lock.lock()
	if errors.size() < 20:
		errors.append("%s:%d %s %s %s" % [file, line, function, code, rationale])
	_lock.unlock()

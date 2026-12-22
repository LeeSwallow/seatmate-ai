extends Logger
## 스크립트 오류를 센다. 오류로 중간에 끊긴 시험이 통과로 보이지 않게 한다.

var errors := 0


func _log_error(_function: String, _file: String, _line: int, _code: String, _rationale: String, _editor: bool, type: int, _traces: Array[ScriptBacktrace]) -> void:
	if type != ERROR_TYPE_WARNING:
		errors += 1

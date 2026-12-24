extends "provider.gd"
## 주소로 물어보는 AI가 함께 쓰는 통신. 늦거나 끊기거나 이상한 답이 와도 앱이 기다리다 멈추지 않는다.

const BIGGEST := 1 << 20 # 답이 1MB를 넘으면 받지 않는다

var _line: HTTPRequest
var _cancelled := false


func cancel() -> void:
	_cancelled = true
	if is_instance_valid(_line):
		_line.cancel_request()
		_line.request_completed.emit(HTTPRequest.RESULT_REQUEST_FAILED, 0, PackedStringArray(), PackedByteArray())


## { code, json } 또는 { error }. 끊긴 것과 서버의 잠깐 오류는 시간이 남아 있으면 한 번 더 해 본다
func ask(method: HTTPClient.Method, url: String, headers: PackedStringArray, body: Variant, seconds: float) -> Dictionary:
	_cancelled = false
	var until := Time.get_ticks_msec() + int(seconds * 1000)
	var got := {}
	for turn in 2:
		got = await _once(method, url, headers, body, maxf((until - Time.get_ticks_msec()) / 1000.0, 0.5))
		var again: bool = got.get("error") == &"network" or got.get("code", 0) >= 500
		if _cancelled or not again or until - Time.get_ticks_msec() < seconds * 500:
			break
	return { error = &"cancelled" } if _cancelled else got


func _once(method: HTTPClient.Method, url: String, headers: PackedStringArray, body: Variant, seconds: float) -> Dictionary:
	if not is_instance_valid(host) or not host.is_inside_tree():
		return { error = &"cancelled" }
	var line := HTTPRequest.new()
	_line = line
	line.timeout = seconds
	line.body_size_limit = BIGGEST
	line.max_redirects = 0 # 열쇠를 다른 곳으로 넘기지 않는다
	host.add_child(line)
	var sent := line.request(url, PackedStringArray(["Content-Type: application/json"]) + headers, method, JSON.stringify(body) if body != null else "")
	if sent != OK:
		line.queue_free()
		return { error = &"bad_url" if sent == ERR_INVALID_PARAMETER else &"network" }
	var got: Array = await line.request_completed
	line.queue_free()
	if got[0] == HTTPRequest.RESULT_TIMEOUT:
		return { error = &"slow" }
	if got[0] != HTTPRequest.RESULT_SUCCESS:
		return { error = &"network" }
	var json := JSON.new()
	var fine := json.parse((got[3] as PackedByteArray).get_string_from_utf8()) == OK
	return { code = got[1], json = json.data if fine else null }

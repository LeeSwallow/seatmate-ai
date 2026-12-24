extends Node
## 시험에서 AI 서버인 척한다. 받은 요청을 적어 두고, 정해 둔 답을 차례로 준다.

var port := 0
var requests: Array = [] # { line, headers, body }
var answers: Array = [] # { code, body, wait } 또는 "drop"
var _server := TCPServer.new()
var _open: Array = []


func _init() -> void:
	for p in range(38200, 38300):
		if _server.listen(p, "127.0.0.1") == OK:
			port = p
			return


func say(body: Variant, code := 200, wait := 0.0) -> void:
	answers.append({ code = code, body = body if body is String else JSON.stringify(body), at = wait })


func _process(_dt: float) -> void:
	while _server.is_connection_available():
		_open.append({ peer = _server.take_connection(), text = PackedByteArray(), asked = false, until = 0 })
	for one: Dictionary in _open.duplicate():
		var peer: StreamPeerTCP = one.peer
		peer.poll()
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_open.erase(one)
			continue
		if not one.asked:
			if peer.get_available_bytes() > 0:
				one.text.append_array(peer.get_data(peer.get_available_bytes())[1])
			_read(one)
		if one.asked and Time.get_ticks_msec() >= one.until:
			if one.answer is Dictionary:
				var body: PackedByteArray = one.answer.body.to_utf8_buffer()
				peer.put_data(("HTTP/1.1 %d X\r\nContent-Type: application/json\r\nContent-Length: %d\r\nConnection: close\r\n\r\n" % [one.answer.code, body.size()]).to_utf8_buffer() + body)
			peer.disconnect_from_host()
			_open.erase(one)


func _read(one: Dictionary) -> void:
	var text: String = one.text.get_string_from_utf8()
	var cut := text.find("\r\n\r\n")
	if cut < 0:
		return
	var head := text.left(cut).split("\r\n")
	var headers := {}
	for line in head.slice(1):
		headers[line.get_slice(":", 0).to_lower()] = line.substr(line.find(":") + 1).strip_edges()
	var body := text.substr(cut + 4)
	if body.to_utf8_buffer().size() < int(headers.get("content-length", "0")):
		return
	requests.append({ line = head[0], headers = headers, body = JSON.parse_string(body) if body else null })
	one.answer = answers.pop_front() if answers else { code = 500, body = "{}", at = 0.0 }
	one.until = Time.get_ticks_msec() + (int(one.answer.at * 1000) if one.answer is Dictionary else 0)
	one.asked = true

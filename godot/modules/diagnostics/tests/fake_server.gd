extends SceneTree
## 시험용 가짜 서버. 진짜 프로세스로 켜서 멈춤, 죽음, 메모리 부족을 일부러 일으킨다.
##   -- --port=18555 --mode=ok|load|hang|crash|oom|port [--after=초] [--once=<파일>]
## --once: 그 파일이 이미 있으면 mode를 무시하고 잘 돈다. 두 번째에 되살아나는 것을 시험한다.

var _server := TCPServer.new()
var _peers: Array[StreamPeerTCP] = []
var _mode := "ok"
var _after := 0.0
var _start := 0


func _initialize() -> void:
	var port := 18555
	var once := ""
	for arg in OS.get_cmdline_user_args():
		var value := arg.get_slice("=", 1)
		match arg.get_slice("=", 0):
			"--port": port = value.to_int()
			"--mode": _mode = value
			"--after": _after = value.to_float()
			"--once": once = arg.trim_prefix("--once=")
	if once != "":
		if FileAccess.file_exists(once):
			_mode = "ok"
		else:
			FileAccess.open(once, FileAccess.WRITE).store_string("1")
	print("prompt: 하린아 오늘 우울해") # 진짜 서버도 대화를 찍을 수 있다. 기록에 남으면 안 된다
	if _mode == "oom":
		printerr("ggml_vulkan: Device memory allocation failed: ErrorOutOfDeviceMemory")
		quit(1)
		return
	if _server.listen(port, "127.0.0.1") != OK:
		printerr("couldn't bind HTTP server socket")
		quit(1)


func _process(_delta: float) -> bool:
	OS.delay_msec(5)
	# 켜지는 속도가 그때그때 달라서, 처음 대답한 때부터 잰다
	var ran := 0.0 if _start == 0 else (Time.get_ticks_msec() - _start) / 1000.0
	if _mode == "crash" and ran > _after:
		quit(9)
	while _server.is_connection_available():
		_peers.append(_server.take_connection())
	for peer in _peers.duplicate():
		peer.poll()
		if peer.get_available_bytes() > 0:
			peer.get_data(peer.get_available_bytes())
			if _start == 0:
				_start = Time.get_ticks_msec()
			if _mode == "hang" and ran > _after:
				continue # 받기만 하고 대답하지 않는다
			var loading := _mode == "load" and ran < _after
			var body := '{"error":{"code":503,"message":"Loading model"}}' if loading else '{"status":"ok"}'
			peer.put_data(("HTTP/1.1 %s\r\nContent-Type: application/json\r\nContent-Length: %d\r\nConnection: close\r\n\r\n%s" % ["503 Service Unavailable" if loading else "200 OK", body.length(), body]).to_utf8_buffer())
		if peer.get_status() != StreamPeerTCP.STATUS_CONNECTED:
			_peers.erase(peer)
	return false

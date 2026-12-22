extends "embedder.gd"
## 이 컴퓨터에서 도는 llama-server에 임베딩을 부탁한다(OpenAI와 같은 /v1/embeddings).
##   llama-server -m ggml-model-q8_0.gguf --embedding --pooling mean --device none --port 8097

const LOCAL := ["127.0.0.1", "localhost", "::1"]
var host := "127.0.0.1"
var port := 8097
var prefix := {"query": "query: ", "passage": "passage: "} # E5 계열은 앞에 이 말을 붙여야 한다
var timeout := 1500 # 이보다 늦으면 낱말로만 찾는다
var _ok := false


func _init(where := "127.0.0.1", at := 8097, name := "KoEn-E5-Tiny-q8") -> void:
	host = where if where in LOCAL else "127.0.0.1" # 기억은 이 컴퓨터 밖으로 보내지 않는다
	port = at
	model = name


## 서버가 떠 있는지 한 번 본다
func check() -> bool:
	_ok = not (await embed(PackedStringArray(["확인"]), "query")).is_empty()
	return _ok


func ready() -> bool:
	return _ok


func embed(texts: PackedStringArray, kind: String) -> Array:
	var http := HTTPClient.new()
	var tree := Engine.get_main_loop() as SceneTree
	var until := Time.get_ticks_msec() + timeout
	if http.connect_to_host(host, port) != OK:
		return []
	while http.get_status() in [HTTPClient.STATUS_CONNECTING, HTTPClient.STATUS_RESOLVING]:
		http.poll()
		if Time.get_ticks_msec() > until:
			return []
		await tree.process_frame
	if http.get_status() != HTTPClient.STATUS_CONNECTED:
		_ok = false
		return []
	var input: Array = []
	for t in texts:
		input.append(prefix.get(kind, "") + t)
	http.request(HTTPClient.METHOD_POST, "/v1/embeddings", ["Content-Type: application/json"], JSON.stringify({input = input, model = model}))
	while http.get_status() == HTTPClient.STATUS_REQUESTING:
		http.poll()
		if Time.get_ticks_msec() > until:
			return []
		await tree.process_frame
	var body := PackedByteArray()
	while http.get_status() == HTTPClient.STATUS_BODY:
		http.poll()
		var piece := http.read_response_body_chunk()
		if piece.is_empty():
			if Time.get_ticks_msec() > until:
				return []
			await tree.process_frame
		else:
			body.append_array(piece)
	var got: Variant = JSON.parse_string(body.get_string_from_utf8())
	if not (got is Dictionary) or not (got.get("data") is Array) or got.data.size() != texts.size():
		return []
	var out: Array = []
	for row: Dictionary in got.data:
		out.append(unit(PackedFloat32Array(row.embedding)))
	return out

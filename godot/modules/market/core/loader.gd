extends Node
## 쓸 때 부르고, 떠나면 버린다. 여러 파일을 한 표(ticket)로 묶어 부른다.
## Godot에는 부르던 것을 멈추는 함수가 없다. 취소하면 결과를 받자마자 놓아 메모리에 남지 않게 한다.

class Ticket:
	signal done(found: Dictionary)
	signal failed(message: String)
	var paths: Array[String] = []
	var found: Dictionary = {}
	var settled := false
	var cancelled := false
	var progress := 0.0

	func cancel() -> void:
		cancelled = not settled
		settled = true
		found.clear()


## 사용자가 넣은 원본 파일을 읽는 일. 화면이 멈추지 않게 따로 돌린다
class Job:
	var task := -1
	var result: Variant = null


var _tickets: Array[Ticket] = []
var _busy: Dictionary[String, Job] = {} # 부르고 있는 파일. Godot 자료면 빈 값


func load_all(paths: Array) -> Ticket:
	var t := Ticket.new()
	for p: String in paths:
		if not p in t.paths:
			t.paths.append(p)
	_tickets.append(t)
	set_process(true)
	for p in t.paths:
		if _busy.has(p):
			continue
		if ResourceLoader.exists(p):
			if ResourceLoader.load_threaded_request(p) != OK:
				_fail.call_deferred(t, p)
				break
			_busy[p] = null
		elif FileAccess.file_exists(p):
			var job := Job.new()
			job.task = WorkerThreadPool.add_task(func() -> void: job.result = _read_plain(p), false, "market load")
			_busy[p] = job
		else:
			_fail.call_deferred(t, p)
			break
	return t


func waiting() -> int:
	return _busy.size()


func _process(_delta: float) -> void:
	for p: String in _busy.keys():
		var job := _busy[p]
		if job:
			if WorkerThreadPool.is_task_completed(job.task):
				WorkerThreadPool.wait_for_task_completion(job.task)
				_arrive(p, job.result)
			continue
		var part := []
		match ResourceLoader.load_threaded_get_status(p, part):
			ResourceLoader.THREAD_LOAD_IN_PROGRESS:
				for t in _tickets:
					if p in t.paths:
						t.progress = maxf(t.progress, float(part[0]) * 0.95)
			ResourceLoader.THREAD_LOAD_LOADED:
				_arrive(p, ResourceLoader.load_threaded_get(p)) # 받지 않으면 메모리에 남는다
			_:
				_arrive(p, null)
	for t: Ticket in _tickets.duplicate():
		if not t.settled and t.found.size() == t.paths.size():
			t.settled = true
			t.progress = 1.0
			t.done.emit(t.found)
		if t.settled:
			_tickets.erase(t)
	if _busy.is_empty() and _tickets.is_empty():
		set_process(false)


func _arrive(path: String, result: Variant) -> void:
	_busy.erase(path)
	for t in _tickets:
		if path in t.paths and not t.settled:
			if result == null:
				_fail(t, path)
			else:
				t.found[path] = result


func _fail(t: Ticket, path: String) -> void:
	if t.settled:
		return
	t.settled = true
	t.failed.emit("%s 파일을 불러오지 못했습니다" % path.get_file())


## 하던 일을 모두 마치고 놓는다
func drain() -> void:
	for t in _tickets:
		t.cancel()
	_tickets.clear()
	for p: String in _busy.keys():
		var job := _busy[p]
		if job:
			WorkerThreadPool.wait_for_task_completion(job.task)
		else:
			ResourceLoader.load_threaded_get(p)
	_busy.clear()


func _exit_tree() -> void:
	drain()


static func _read_plain(path: String) -> Variant:
	match path.get_extension().to_lower():
		"png", "jpg", "jpeg", "webp":
			var image := Image.load_from_file(path)
			if image == null or image.is_empty():
				return null
			image.generate_mipmaps()
			return ImageTexture.create_from_image(image)
		"glb", "gltf":
			var state := GLTFState.new()
			var doc := GLTFDocument.new()
			if doc.append_from_file(path, state) != OK:
				return null
			var made := doc.generate_scene(state)
			if made == null:
				return null
			for n in made.find_children("*", "", true, false):
				n.owner = made
			var scene := PackedScene.new()
			var ok := scene.pack(made)
			made.free()
			return scene if ok == OK else null
		"ogg":
			return AudioStreamOggVorbis.load_from_file(path)
		"mp3":
			return AudioStreamMP3.load_from_file(path)
		"wav":
			return AudioStreamWAV.load_from_file(path)
		"json":
			return JSON.parse_string(FileAccess.get_file_as_string(path))
	return null

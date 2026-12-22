extends RefCounted
## 동작과 표정의 창고. 켤 때는 목록(data/manifest.json)만 읽고, 파일은 부를 때 다른 스레드에서 읽는다.
## 읽은 것은 정해 둔 개수와 크기까지만 들고 있다가, 오래 안 쓴 것부터 놓는다.
## 열쇠는 "motion/wave", "expression/smirk"처럼 종류와 이름을 이은 것이다.

signal ready_now(key: StringName, resource: Resource)
signal failed(key: StringName, reason: String)

const AT_ONCE := 3 # 동시에 읽는 파일 수

## 들고 있을 수 있는 수와 크기(바이트). 붙들어 둔 것(pin)은 넘쳐도 놓지 않는다
var limit_count := 24
var limit_bytes := 400_000
var home := ""
var manifest: Dictionary = {}
var tick := 0
var stats := { hits = 0, loads = 0, prefetches = 0, evicted = 0, failed = 0 }

var _held: Dictionary[StringName, Dictionary] = {} # key → { res, bytes, used }
var _pins: Dictionary[StringName, int] = {}
var _queue: Array[StringName] = []
var _wanted: Dictionary[StringName, bool] = {} # true면 지금 쓸 것, false면 미리 부르는 것
var _loading: Dictionary[StringName, String] = {}
var _bad: Dictionary[StringName, String] = {}


## 목록만 읽는다. 사람이 앱에 넣은 것(user://)의 목록이 있으면 뒤에 합친다
func open(module_dir: String, user_dir := "") -> bool:
	home = module_dir
	var main := _read_manifest(module_dir.path_join("data/manifest.json"), module_dir)
	manifest = main if not main.is_empty() else { motions = {}, expressions = {}, gestures = {}, emotions = {}, fallback = {} }
	if user_dir != "" and FileAccess.file_exists(user_dir.path_join("manifest.json")):
		var extra := _read_manifest(user_dir.path_join("manifest.json"), user_dir)
		for part: String in ["motions", "expressions"]:
			(manifest[part] as Dictionary).merge(extra.get(part, {})) # 원래 있던 이름은 덮지 않는다
	return not main.is_empty()


static func _read_manifest(path: String, dir: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_warning("동작 목록이 없다: %s" % path)
		return {}
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not data is Dictionary or int(data.get("version", 0)) != 1:
		push_warning("읽을 수 없는 동작 목록: %s" % path)
		return {}
	for part: String in ["motions", "expressions"]:
		for id: String in data.get(part, {}):
			var e: Dictionary = data[part][id]
			e.path = dir.path_join(e.file)
	return data


static func key_of(kind: String, id: String) -> StringName:
	return StringName(kind + "/" + id)


func info(key: StringName) -> Dictionary:
	var p := String(key).split("/", true, 1)
	return manifest.get(p[0] + "s", {}).get(p[1], {}) if p.size() == 2 else {}


## 지금 들고 있으면 바로 준다. 없으면 부르기를 시작하고 null을 준다. 다 읽으면 ready_now로 알린다
func want(key: StringName) -> Resource:
	if _held.has(key):
		stats.hits += 1
		return touch(key)
	_ask(key, true)
	return null


## 곧 쓸 것 같은 것을 미리 부른다. 이미 바쁘면 뒤로 밀린다
func prefetch(keys: Array) -> void:
	for key: StringName in keys:
		if not _held.has(key) and not _bad.has(key) and not info(key).is_empty():
			_ask(key, false)


func has(key: StringName) -> bool:
	return _held.has(key)


func is_bad(key: StringName) -> bool:
	return _bad.has(key)


func is_loading(key: StringName) -> bool:
	return _wanted.has(key)


func held() -> Array[StringName]:
	return _held.keys()


func bytes() -> int:
	var sum := 0
	for key in _held:
		sum += int(_held[key].bytes)
	return sum


## 쓰는 동안 놓지 않게 붙든다. 붙든 만큼 놓아 준다(unpin)
func pin(key: StringName) -> void:
	_pins[key] = _pins.get(key, 0) + 1


func unpin(key: StringName) -> void:
	_pins[key] = _pins.get(key, 0) - 1
	if _pins[key] <= 0:
		_pins.erase(key)
	_trim()


func touch(key: StringName) -> Resource:
	tick += 1
	_held[key].used = tick
	return _held[key].res


func _ask(key: StringName, now: bool) -> void:
	if _bad.has(key):
		_fail_later(key, _bad[key])
		return
	if info(key).is_empty():
		_bad[key] = "목록에 없다"
		_fail_later(key, _bad[key])
		return
	if _wanted.has(key):
		if now and not _wanted[key]:
			_wanted[key] = true
			if _queue.has(key): # 미리 부르던 것이 급해졌으면 맨 앞으로 옮긴다
				_queue.erase(key)
				_queue.push_front(key)
		return
	_wanted[key] = now
	if now:
		_queue.push_front(key)
	else:
		_queue.push_back(key)
		stats.prefetches += 1
	_start()


func _fail_later(key: StringName, reason: String) -> void:
	failed.emit.call_deferred(key, reason)


func _start() -> void:
	while _loading.size() < AT_ONCE and not _queue.is_empty():
		var key: StringName = _queue.pop_front()
		var path: String = info(key).path
		var err := ERR_FILE_NOT_FOUND
		if ResourceLoader.exists(path):
			err = ResourceLoader.load_threaded_request(path, "Animation" if String(key).begins_with("motion/") else "", false, ResourceLoader.CACHE_MODE_REUSE)
		if err:
			_wanted.erase(key)
			_mark_bad(key, error_string(err))
			continue
		_loading[key] = path


## 매 프레임 부른다. 다 읽은 것을 꺼내고 다음 것을 시작한다
func poll() -> void:
	for key: StringName in _loading.keys():
		var status := ResourceLoader.load_threaded_get_status(_loading[key])
		if status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			continue
		var res: Resource = null
		if status == ResourceLoader.THREAD_LOAD_LOADED:
			res = ResourceLoader.load_threaded_get(_loading[key])
		_loading.erase(key)
		_wanted.erase(key)
		if not _fits(key, res):
			_mark_bad(key, "파일이 깨졌거나 형식이 다르다")
			continue
		_keep(key, res)
		ready_now.emit(key, res)
	_start()


## 기다렸다가 바로 돌려준다. 첫 화면에 꼭 필요한 기본 자세에만 쓴다
func want_now(key: StringName) -> Resource:
	var res := want(key)
	var began := Time.get_ticks_msec()
	while res == null and _wanted.has(key) and Time.get_ticks_msec() - began < 3000:
		OS.delay_msec(1)
		poll()
		res = _held[key].res if _held.has(key) else null
	return res


func _fits(key: StringName, res: Resource) -> bool:
	if res == null:
		return false
	if String(key).begins_with("motion/"):
		return res is Animation and (res as Animation).get_track_count() > 0
	return &"parts" in res


func _keep(key: StringName, res: Resource) -> void:
	stats.loads += 1
	tick += 1
	var e := info(key)
	_held[key] = { res = res, bytes = int(e.get("memory", int(e.get("size", 4096)) * 3)), used = tick }
	_trim()


func _trim() -> void:
	while _held.size() > limit_count or bytes() > limit_bytes:
		var oldest := &""
		for key in _held:
			if not _pins.has(key) and (oldest == &"" or _held[key].used < _held[oldest].used):
				oldest = key
		if oldest == &"" or (_held[oldest].used == tick and _held.size() == 1):
			return
		_held.erase(oldest)
		stats.evicted += 1


func _mark_bad(key: StringName, reason: String) -> void:
	_bad[key] = reason
	stats.failed += 1
	push_warning("%s: %s. 이 이름은 건너뛴다" % [key, reason])
	failed.emit(key, reason)


## 불러온 것을 모두 놓는다. 읽는 중인 것은 끝날 때까지 기다렸다 버린다
func close() -> void:
	_queue.clear()
	for key: StringName in _loading.keys():
		if ResourceLoader.load_threaded_get_status(_loading[key]) in [ResourceLoader.THREAD_LOAD_IN_PROGRESS, ResourceLoader.THREAD_LOAD_LOADED]:
			ResourceLoader.load_threaded_get(_loading[key])
	_loading.clear()
	_wanted.clear()
	_held.clear()
	_pins.clear()


## 조건에 맞는 동작의 이름들. 연출이나 AI가 고를 때 쓴다
func find_motions(tag := "", emotion := "", posture := "seated") -> Array[String]:
	var out: Array[String] = []
	for id: String in manifest.motions:
		var e: Dictionary = manifest.motions[id]
		if e.layer in ["full", "additive"] or not e.get("posture", "any") in ["any", posture]:
			continue
		if tag != "" and not (e.get("tags", []) as Array).has(tag):
			continue
		var moods: Array = e.get("emotions", [])
		if emotion != "" and not moods.is_empty() and not moods.has(emotion):
			continue
		out.append(id)
	return out

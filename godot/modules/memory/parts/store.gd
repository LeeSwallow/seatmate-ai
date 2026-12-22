extends RefCounted
## 기억을 넣어 두는 곳. ctx.store만 쓴다.
##
##   memory                     설정, 지우는 중인 것, 넣어 둔 곳 목록
##   memory_log_<곳>_<번호>     일어난 일을 차례로 덧붙인 기록. 한 토막에 64줄
##   memory_view_<곳>           지금의 모습. 기록을 다시 읽지 않아도 바로 쓸 수 있다
##   memory_vec_<곳>            임베딩(켰을 때만)
##
## 기록과 모습은 서로의 예비다. 하나가 깨져도 다른 하나로 되살린다.
## 지울 때는 기록의 그 줄까지 비우고, 두 번 써서 ctx.store가 남기는 직전 저장본에서도 없앤다.

const Item := preload("item.gd")

signal changed(scope: String, ids: Array)
signal trouble(code: String, count: int)

const VERSION := 1
const SEGMENT := 64
const VIEW_EVERY := 64 # 이만큼 바뀌면 모습을 다시 쓴다. 그 사이의 일은 기록에 있다
const DEFAULTS := {
	version = VERSION, paused = false, topics = {}, scopes = [], segments = {}, pending = {}, gone_refs = [], gone_turns = [], embed = false,
}

var settings: Dictionary = {}
var _disk: Object
var _items: Dictionary = {} # 곳 → {id → 기억}
var _seq: Dictionary = {}
var _open: Dictionary = {} # 곳 → 지금 쓰는 토막 {first, records}
var _dirty: Dictionary = {}
var _loaded := false


func open(disk: Object) -> void:
	_disk = disk
	var raw := _read("memory")
	settings = _clean_settings(raw)
	if raw.is_empty():
		_recover_settings()
	if not settings.pending.is_empty():
		_scrub(str(settings.pending.get("scope", "")), settings.pending.get("ids", []), settings.pending.get("again", []))
		settings.pending = {}
		_save_settings()
	_loaded = true


# ---------- 읽기 ----------
func scopes() -> Array:
	return settings.scopes


func all(scope: String) -> Array:
	_load(scope)
	return _items[scope].values()


func live(scope: String) -> Array:
	return all(scope).filter(Item.live)


## 이 캐릭터가 볼 수 있는 것: 자기 것과 함께 쓰는 것
func visible(scope: String) -> Array:
	var out := live(Item.SHARED)
	if scope != Item.SHARED:
		out += live(scope)
	return out


func find(id: String) -> Dictionary:
	for scope: String in settings.scopes:
		_load(scope)
		if _items[scope].has(id):
			return _items[scope][id]
	return {}


## 같은 사실의 지난 모습. 오래된 것부터
func chain(id: String) -> Array:
	var first := find(id)
	var guard := 0
	while not first.is_empty() and first.supersedes != "" and guard < 200:
		var before := find(first.supersedes)
		if before.is_empty():
			break
		first = before
		guard += 1
	var out: Array = []
	while not first.is_empty() and out.size() < 200:
		out.append(first)
		first = find(first.replaced_by) if first.replaced_by != "" else {}
	return out


## 이미 지운 것을 다시 가져오지 않는다
func was_forgotten(ref: String) -> bool:
	return ref != "" and settings.gone_refs.has(ref)


func turn_forgotten(turn: String) -> bool:
	return turn != "" and settings.gone_turns.has(turn)


# ---------- 쓰기 ----------
func add(item: Dictionary) -> Dictionary:
	var made := Item.make(item)
	if made.is_empty():
		return {}
	_load(made.scope)
	_items[made.scope][made.id] = made
	_append(made.scope, {op = "add", id = made.id, data = made})
	changed.emit(made.scope, [made.id])
	return made


func patch(id: String, values: Dictionary) -> Dictionary:
	var item := find(id)
	if item.is_empty():
		return {}
	var next := item.duplicate(true)
	next.merge(values, true)
	next = Item.clean(next)
	if next.is_empty():
		return {}
	_items[item.scope][id] = next
	var data := {}
	for key: String in values:
		data[key] = next.get(key)
	_append(item.scope, {op = "edit", id = id, data = data})
	changed.emit(item.scope, [id])
	return next


## 꺼내 쓴 횟수처럼 잃어도 되는 값. 기록에는 덧붙이지 않는다
func touch(id: String, now: int, why := "") -> void:
	var item := find(id)
	if not item.is_empty():
		item.uses += 1
		item.last_used = now
		item.last_why = why
		_dirty[item.scope] = int(_dirty.get(item.scope, 0)) + 1


## 정말로 지운다. 지우는 도중에 꺼져도 다음에 켤 때 마저 지운다.
## keep_out이면 같은 것을 다시 가져오지 않도록 번호만 적어 둔다. 오래되어 저절로 정리할 때는 적지 않는다
func erase(ids: Array, keep_out := true) -> Array:
	var by_scope := {}
	for id: String in ids:
		var item := find(id)
		if item.is_empty():
			continue
		if not by_scope.has(item.scope):
			by_scope[item.scope] = []
		by_scope[item.scope].append(id)
		if not keep_out:
			continue
		var ref: String = item.source.get("ref", "")
		if ref != "" and not settings.gone_refs.has(ref):
			settings.gone_refs.append(ref)
		var turn: String = item.source.get("turn", "")
		if turn != "" and not settings.gone_turns.has(turn):
			settings.gone_turns.append(turn)
	settings.gone_refs = settings.gone_refs.slice(-2000)
	settings.gone_turns = settings.gone_turns.slice(-500)
	var gone: Array = []
	for scope: String in by_scope:
		settings.pending = {scope = scope, ids = by_scope[scope]}
		_save_settings()
		_scrub(scope, by_scope[scope])
		settings.pending = {}
		_save_settings()
		gone += by_scope[scope]
		changed.emit(scope, by_scope[scope])
	return gone


## 사용자가 고친 글로 바꾼다. patch와 달리 고치기 전의 글을 기록에서도 없앤다
func rewrite(id: String, values: Dictionary) -> Dictionary:
	var item := find(id)
	var next := item.duplicate(true)
	next.merge(values, true)
	next = Item.clean(next)
	if item.is_empty() or next.is_empty():
		return {}
	settings.pending = {scope = item.scope, ids = [id], again = [next]}
	_save_settings()
	_scrub(item.scope, [id], [next])
	settings.pending = {}
	_save_settings()
	changed.emit(item.scope, [id])
	return next


func erase_scope(scope: String) -> int:
	_load(scope)
	return erase(_items[scope].keys(), false).size()


func set_settings(values: Dictionary) -> void:
	settings.merge(values, true)
	settings = _clean_settings(settings)
	_save_settings()


## 밀린 것을 쓴다. 앱을 닫을 때와 하루가 바뀔 때 부른다
func flush() -> void:
	for scope: String in _dirty.keys():
		if _dirty[scope] > 0:
			_save_view(scope)


## 기록이 지금 기억보다 훨씬 길어지면 지금 모습만 담은 새 기록으로 바꾼다
func compact(scope: String, force := false) -> bool:
	_load(scope)
	var span: Dictionary = settings.segments.get(scope, {first = 1, last = 1})
	var count: int = _items[scope].size()
	if not force and (span.last - span.first + 1) * SEGMENT < maxi(1024, count * 6):
		return false
	_save_view(scope)
	var old := range(span.first, span.last + 1)
	var next: int = span.last + 1
	_open[scope] = {index = next, records = []}
	span.last = next
	settings.segments[scope] = span
	for item: Dictionary in _items[scope].values():
		_append(scope, {op = "add", id = item.id, data = item}, false)
	_write_segment(scope)
	_save_view(scope)
	# 새 기록이 다 쓰인 뒤에야 옛 기록을 놓는다
	settings.segments[scope].first = next
	_save_settings()
	for i: int in old:
		_write(_log_id(scope, i), {version = VERSION, index = i, records = [], closed = true}, true)
	return true


## 사람이 읽을 수 있는 꼴로 모두 내보낸다
func dump(scope := "") -> Dictionary:
	var out := {what = "SeatMate 장기 기억", version = VERSION, scopes = {}}
	for s: String in settings.scopes:
		if scope == "" or s == scope:
			out.scopes[s] = all(s).duplicate(true)
	return out


# ---------- 파일 ----------
func _load(scope: String) -> void:
	if _items.has(scope):
		return
	if not settings.scopes.has(scope):
		settings.scopes.append(scope)
	var items := {}
	var view := _read("memory_view_" + scope)
	var view_ok := _view_ok(view)
	var span: Dictionary = settings.segments.get(scope, {first = 1, last = 1})
	var records := {}
	var broken := 0
	var bad_segments: Array = []
	var index: int = span.first
	var top := 0
	while true:
		var seg := _read(_log_id(scope, index))
		if seg.is_empty() or not (seg.get("records") is Array):
			if index > span.last:
				break
			if index < span.last or (view_ok and int(view.get("n", 0)) > top):
				bad_segments.append(index)
		else:
			for line: Variant in seg.records:
				var rec := _unpack(line)
				if rec.is_empty():
					broken += 1
				else:
					records[int(rec.n)] = rec
					top = maxi(top, int(rec.n))
		index += 1
	span.last = maxi(span.last, index - 1 if top > 0 else span.last)
	span.last = maxi(span.first, span.last)
	settings.segments[scope] = span
	var start := 0
	if view_ok:
		var saved: Variant = JSON.parse_string(view.body)
		for raw: Variant in saved if saved is Array else []:
			var item := Item.clean(raw)
			if not item.is_empty():
				items[item.id] = item
		start = int(view.n)
	elif not view.is_empty():
		broken += 1
	var order := records.keys()
	order.sort()
	for n: int in order:
		if n <= start:
			continue
		_apply(items, records[n])
	_items[scope] = items
	_seq[scope] = maxi(top, start)
	var last := _read(_log_id(scope, span.last))
	_open[scope] = {index = span.last, records = last.get("records", []) if last.get("records") is Array else []}
	if broken > 0 or not bad_segments.is_empty() or (not view_ok and top > 0):
		# 남은 쪽으로 되살린 모습을 곧바로 양쪽에 다시 쓴다. 몇 군데였는지만 알리고 내용은 알리지 않는다
		trouble.emit("memory_repaired", broken + bad_segments.size() + (0 if view_ok or view.is_empty() else 1))
		_dirty[scope] = 1
		if broken > 0 or not bad_segments.is_empty():
			compact(scope, true)
		else:
			_save_view(scope)


func _apply(items: Dictionary, rec: Dictionary) -> void:
	match rec.op:
		"add":
			var item := Item.clean(rec.get("data"))
			if not item.is_empty():
				items[item.id] = item
		"edit":
			if items.has(rec.id) and rec.get("data") is Dictionary:
				var next: Dictionary = items[rec.id].duplicate(true)
				next.merge(rec.data, true)
				next = Item.clean(next)
				if not next.is_empty():
					items[rec.id] = next
		"gone":
			items.erase(rec.get("id", ""))


func _append(scope: String, rec: Dictionary, write_now := true) -> void:
	var n: int = _seq.get(scope, 0) + 1
	_seq[scope] = n
	rec.n = n
	var seg: Dictionary = _open[scope]
	if seg.records.size() >= SEGMENT:
		_write_segment(scope)
		seg = {index = seg.index + 1, records = []}
		_open[scope] = seg
		settings.segments[scope].last = seg.index
		_save_settings()
	seg.records.append(_pack(rec))
	if write_now:
		_write_segment(scope)
	_dirty[scope] = int(_dirty.get(scope, 0)) + 1
	if write_now and _dirty[scope] >= VIEW_EVERY:
		_save_view(scope)


## again은 지운 자리에 새로 넣을 기억. 고칠 때 쓴다
func _scrub(scope: String, ids: Array, again := []) -> void:
	if scope == "":
		return
	_load(scope)
	var gone := {}
	var back := {}
	for one: Variant in again:
		var item := Item.clean(one)
		if not item.is_empty():
			_items[scope][item.id] = item # 차례는 그대로 둔다
			back[item.id] = true
	for id: String in ids:
		gone[id] = true
		if not back.has(id):
			_items[scope].erase(id)
	# 남은 기억이 지운 것을 가리키지 않게 한다
	for item: Dictionary in _items[scope].values():
		if gone.has(item.supersedes) and not back.has(item.supersedes):
			item.supersedes = ""
		if gone.has(item.replaced_by) and not back.has(item.replaced_by):
			item.replaced_by = ""
		if item.parts.any(func(id: Variant) -> bool: return gone.has(id) and not back.has(id)):
			item.parts = item.parts.filter(func(id: Variant) -> bool: return not gone.has(id) or back.has(id))
	_write_view(scope, true)
	var span: Dictionary = settings.segments[scope]
	for i: int in range(span.first, span.last + 1):
		var seg: Dictionary = _open[scope] if i == _open[scope].index else _read(_log_id(scope, i))
		if not (seg.get("records") is Array):
			continue
		var hit := false
		var kept: Array = []
		for line: Variant in seg.records:
			var rec := _unpack(line)
			if not rec.is_empty() and gone.has(rec.get("id", "")):
				hit = true
				kept.append(_pack({n = rec.n, op = "gone", id = rec.id}))
			elif rec.is_empty():
				hit = true # 깨진 줄에 무엇이 들었는지 알 수 없으니 지울 때 함께 비운다
			else:
				kept.append(line)
		if hit:
			seg.records = kept
			_write(_log_id(scope, i), {version = VERSION, index = i, records = kept}, true)
	var vectors := _read("memory_vec_" + scope)
	if vectors.get("items") is Dictionary:
		for id: String in ids:
			vectors.items.erase(id)
		_write("memory_vec_" + scope, vectors, true)
	for id: String in back:
		_append(scope, {op = "add", id = id, data = _items[scope][id]})


func _save_view(scope: String) -> void:
	_write_view(scope, false)


func _write_view(scope: String, clean: bool) -> void:
	var body := JSON.stringify(_items[scope].values())
	var copy := settings.duplicate(true)
	copy.pending = {} # 고치는 중이던 글이 사본에 남지 않게 한다
	_write("memory_view_" + scope, {
		version = VERSION, n = _seq.get(scope, 0), sum = _sum(body), body = body, settings = copy,
	}, clean)
	_dirty[scope] = 0


func _view_ok(view: Dictionary) -> bool:
	return view.get("body") is String and (view.get("n") is float or view.get("n") is int) and view.get("sum") == _sum(view.body)


func _write_segment(scope: String) -> void:
	var seg: Dictionary = _open[scope]
	_write(_log_id(scope, seg.index), {version = VERSION, index = seg.index, records = seg.records})


func _log_id(scope: String, index: int) -> String:
	return "memory_log_%s_%04d" % [scope, index]


## 한 줄마다 검사 값을 붙인다. 파일 일부만 깨졌을 때 멀쩡한 줄을 살리기 위해서다
func _pack(rec: Dictionary) -> Dictionary:
	var body := JSON.stringify(rec)
	return {sum = body.sha256_text().left(12), body = body}


func _unpack(line: Variant) -> Dictionary:
	if not (line is Dictionary) or not (line.get("body") is String) or line.get("sum") != line.body.sha256_text().left(12):
		return {}
	var rec: Variant = JSON.parse_string(line.body)
	return rec if rec is Dictionary and rec.has("n") and rec.has("op") else {}


func _sum(body: String) -> String:
	return body.sha256_text().left(16)


func _read(id: String) -> Dictionary:
	var got: Variant = _disk.read(id)
	if not (got is Dictionary):
		return {}
	var version := int(got.get("version", VERSION)) if got.get("version", VERSION) is float or got.get("version", VERSION) is int else VERSION
	return Item.upgrade(got, version) if version < VERSION else got


func _write(id: String, data: Dictionary, clean := false) -> void:
	_disk.write(id, data)
	if clean:
		if _disk.has_method("purge_backup"):
			_disk.purge_backup(id)
		else:
			_disk.write(id, data) # 직전 저장본도 지운 뒤의 내용이 되게 한 번 더 쓴다


func _save_settings() -> void:
	settings.version = VERSION
	_write("memory", settings)


func _clean_settings(raw: Dictionary) -> Dictionary:
	var out := raw.duplicate(true)
	for key: String in DEFAULTS:
		if typeof(out.get(key)) != typeof(DEFAULTS[key]) and key != "version":
			out[key] = DEFAULTS[key].duplicate(true) if DEFAULTS[key] is Array or DEFAULTS[key] is Dictionary else DEFAULTS[key]
	var spans := {}
	for scope: Variant in out.segments:
		var s: Variant = out.segments[scope]
		if scope is String and s is Dictionary:
			var first := maxi(1, int(s.get("first", 1)))
			spans[scope] = {first = first, last = maxi(first, int(s.get("last", 1)))}
	out.segments = spans
	out.scopes = out.scopes.filter(func(s: Variant) -> bool: return s is String and s != "")
	if not out.scopes.has(Item.SHARED):
		out.scopes.push_front(Item.SHARED)
	out.version = VERSION
	return out


## 설정을 읽지 못했을 때. 모습에 넣어 둔 사본을 찾고, 사본도 없는데 기억이 남아 있으면 우선 멈춰 둔다.
## 적지 말라고 한 주제를 모르는 채로 계속 적으면 안 되기 때문이다
func _recover_settings() -> void:
	var view := _read("memory_view_" + Item.SHARED)
	if view.get("settings") is Dictionary and not view.settings.is_empty():
		settings = _clean_settings(view.settings)
		trouble.emit("memory_settings_restored", 1)
		_save_settings()
	elif not view.is_empty() or not _read(_log_id(Item.SHARED, 1)).is_empty():
		settings.paused = true
		trouble.emit("memory_settings_lost", 1)
		_save_settings()

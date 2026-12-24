extends RefCounted
## 노트와 페이지의 목록, 저장, 되살리기, 찾기.
##
## 저장은 ctx.store의 read/write만 쓴다. 한 파일이 망가져도 잃지 않도록 두 자리(a, b)에 번갈아 쓰고,
## 마지막 저장 뒤에 바뀐 것은 획 하나를 뗄 때마다 이어 적기(wal)에 남긴다.
##   notes-index-a, -b        노트와 페이지의 목록
##   notes-page-<id>-a, -b    페이지 하나의 필기와 글
##   notes-wal-<id>           마지막 두 번의 저장 뒤에 바뀐 것
##   notes-thumb-<id>         작은 그림

const Stroke := preload("stroke.gd")
const InkMath := preload("ink_math.gd")
const Codec := preload("ink_codec.gd")
const PageDoc := preload("page_doc.gd")

const VERSION := 1
const IDLE := 4.0 # 손을 멈추고 이만큼 지나면 통째로 저장한다(초)
const MANY := 48 # 이어 적은 것이 이만큼 쌓여도 통째로 저장한다
const TRASH_DAYS := 30

signal changed ## 목록이 바뀌었다
signal saved(page_id: String, title: String)
signal deleted(page_id: String)
signal trouble(message: String)

var store: Object
var clock: Object
var books: Array = [] # [{id, title, color, private, created, edited, pages: [id]}]
var pages: Dictionary = {} # id -> {title, template, size, created, edited, links, text}
var trash: Array = [] # [{page, book, at, info}]
var doc: PageDoc

var _extra := {}
var _index_gen := 0
var _gen := 0
var _ops: Array[PackedByteArray] = []
var _before: PackedByteArray # 바로 앞 저장 구간의 이어 적기
var _quiet := 0.0
var _dirty := false
var _blocks_dirty := 0.0
var _task := -1
var _mark := 0
var _saving: Dictionary = {}
var _load_task := -1
var _loading: Dictionary = {}


func setup(new_store: Object, new_clock: Object) -> void:
	store = new_store
	clock = new_clock
	_read_index()


func now() -> float:
	if clock != null and clock.has_method("now"):
		return clock.now()
	return Time.get_unix_time_from_system()


## 2026-12-22 꼴. 그 자리의 시간대를 쓴다.
func today() -> String:
	if clock != null and clock.has_method("today"):
		return clock.today()
	return day_of(now())


static func day_of(at: float) -> String:
	var shift: int = Time.get_time_zone_from_system().bias * 60
	return Time.get_date_string_from_unix_time(int(at) + shift)


static func fresh_id() -> String:
	return Crypto.new().generate_random_bytes(5).hex_encode()


# ---------- 목록 ----------

func _read_index() -> void:
	var best := {}
	for slot: String in ["a", "b"]:
		var got: Variant = store.read("notes-index-" + slot)
		if got is Dictionary and got.has("books") and int(got.get("gen", 0)) > int(best.get("gen", -1)):
			best = got
	if best.is_empty():
		return
	best = upgrade_index(best)
	_index_gen = int(best.gen)
	books = best.books
	pages = best.pages
	trash = best.get("trash", [])
	_extra = best
	_sweep()


## 예전 판을 지금 판으로 고친다. 판이 올라가면 여기에 한 단계씩 더한다.
static func upgrade_index(d: Dictionary) -> Dictionary:
	if int(d.get("version", 0)) < 1: # 0판: 페이지 목록이 배열이었다
		if d.get("pages") is Array:
			var byid := {}
			for p: Dictionary in d.pages:
				byid[p.id] = p
			d.pages = byid
		d.version = 1
	return d


func _write_index() -> void:
	_index_gen += 1
	var d := _extra.duplicate()
	d.merge({"version": maxi(VERSION, int(_extra.get("version", 1))), "gen": _index_gen, "books": books, "pages": pages, "trash": trash}, true)
	store.write("notes-index-" + ("a" if _index_gen % 2 else "b"), d)


func _sweep() -> void:
	var old := now() - TRASH_DAYS * 86400.0
	var keep := trash.filter(func(t: Dictionary) -> bool: return float(t.at) > old)
	if keep.size() != trash.size():
		trash = keep
		_write_index()


func add_book(title: String, options := {}) -> Dictionary:
	var at := now()
	var book := {"id": fresh_id(), "title": title, "color": "#3f6fb5", "private": false, "template": "ruled", "size": "a4", "created": at, "edited": at, "pages": []}
	book.merge(options, true)
	books.append(book)
	_write_index()
	changed.emit()
	return book


func book(id: String) -> Dictionary:
	for b: Dictionary in books:
		if b.id == id:
			return b
	return {}


func book_of(page_id: String) -> Dictionary:
	for b: Dictionary in books:
		if page_id in b.pages:
			return b
	return {}


func edit_book(id: String, values: Dictionary) -> void:
	book(id).merge(values, true)
	_write_index()
	changed.emit()


func add_page(book_id: String, options := {}, at := -1) -> String:
	var b := book(book_id)
	if b.is_empty():
		return ""
	var id := fresh_id()
	var made := now()
	var info := {"title": "", "template": b.get("template", "ruled"), "size": b.get("size", "a4"), "created": made, "edited": made, "links": [], "text": ""}
	info.merge(options, true)
	pages[id] = info
	if at < 0 or at > b.pages.size():
		b.pages.append(id)
	else:
		b.pages.insert(at, id)
	b.edited = made
	_write_index()
	changed.emit()
	return id


func edit_page(id: String, values: Dictionary) -> void:
	if not pages.has(id):
		return
	pages[id].merge(values, true)
	pages[id].edited = now()
	if doc != null and doc.id == id and values.has("template"):
		doc.template = values.template
	_write_index()
	changed.emit()


func move_page(id: String, to: int) -> void:
	var b := book_of(id)
	if b.is_empty():
		return
	b.pages.erase(id)
	b.pages.insert(clampi(to, 0, b.pages.size()), id)
	_write_index()
	changed.emit()


## 지운 페이지는 30일 동안 되살릴 수 있다. 필기 파일은 그대로 둔다.
func remove_page(id: String) -> void:
	var b := book_of(id)
	if b.is_empty():
		return
	trash.append({"page": id, "book": b.id, "at": now(), "index": b.pages.find(id), "info": pages[id]})
	b.pages.erase(id)
	pages.erase(id)
	_write_index()
	changed.emit()
	deleted.emit(id)


func restore_page(id: String) -> void:
	for t: Dictionary in trash:
		if t.page == id:
			var b := book(t.book)
			if b.is_empty():
				b = books[0]
			pages[id] = t.info
			b.pages.insert(clampi(int(t.index), 0, b.pages.size()), id)
			trash.erase(t)
			_write_index()
			changed.emit()
			return


func title_of(id: String) -> String:
	var info: Dictionary = pages.get(id, {})
	if info.get("title", "") != "":
		return info.title
	for line: String in String(info.get("text", "")).split("\n", false):
		return line.strip_edges().left(30)
	var b := book_of(id)
	return "%d쪽" % (b.pages.find(id) + 1) if not b.is_empty() else ""


## 다른 모듈에 알려도 되는 이름. 직접 붙인 제목만 쓴다. 본문의 첫 줄이나 나만 보는 노트의 제목은 내보내지 않는다.
func public_title(id: String) -> String:
	var b := book_of(id)
	var own: String = pages.get(id, {}).get("title", "")
	return own if own != "" and not b.get("private", false) else String(b.get("title", ""))


# ---------- 잇기 ----------

## kind는 "task"나 "day". 할 일은 id와 제목, 날은 date를 적는다.
func link(id: String, target: Dictionary) -> void:
	var links: Array = pages[id].links
	for l: Dictionary in links:
		if l.kind == target.kind and l.get("id", l.get("date")) == target.get("id", target.get("date")):
			return
	links.append(target)
	edit_page(id, {"links": links})


func unlink(id: String, target: Dictionary) -> void:
	var links: Array = pages[id].links
	links.erase(target)
	edit_page(id, {"links": links})


func linked(kind: String, key: String) -> Array[String]:
	var out: Array[String] = []
	for b: Dictionary in books:
		for id: String in b.pages:
			for l: Dictionary in pages[id].get("links", []):
				if l.kind == kind and l.get("id", l.get("date", "")) == key:
					out.append(id)
					break
	return out


# ---------- 찾기 ----------

## 제목과 친 글에서 찾는다. 낱말을 띄어 쓰면 모두 든 페이지만, 첫소리만 쳐도(ㅎㅇ → 회의) 찾는다.
func search(query: String) -> Array[Dictionary]:
	var words := query.strip_edges().to_lower().split(" ", false)
	var out: Array[Dictionary] = []
	if words.is_empty():
		return out
	for b: Dictionary in books:
		for id: String in b.pages:
			var info: Dictionary = pages[id]
			var title := title_of(id)
			var text: String = info.get("text", "")
			var links := " ".join(info.get("links", []).map(func(l: Dictionary) -> String: return l.get("title", l.get("date", ""))))
			var all := "\n".join([title, b.title, text, links]).to_lower()
			var score := 0
			for w in words:
				var target := all
				if is_initials(w):
					target = initials(all)
				var at := target.find(w)
				if at < 0:
					score = -1
					break
				score += 3 if at < title.length() else 1
			if score > 0:
				out.append({"page": id, "book": b.id, "title": title, "book_title": b.title, "snippet": snippet(text, words[0]), "score": score})
	out.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.score > y.score)
	return out


static func snippet(text: String, word: String) -> String:
	var flat := text.replace("\n", " ")
	var at := (initials(flat) if is_initials(word) else flat.to_lower()).find(word)
	if at < 0:
		return flat.left(40)
	var from := maxi(at - 14, 0)
	return ("…" if from > 0 else "") + flat.substr(from, 44)


static func is_initials(w: String) -> bool:
	for c in w:
		if c < "ㄱ" or c > "ㅎ":
			return false
	return not w.is_empty()


static func initials(text: String) -> String:
	const FIRST := "ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ"
	var out := ""
	for i in text.length():
		var c := text.unicode_at(i)
		if c >= 0xAC00 and c <= 0xD7A3:
			@warning_ignore("integer_division")
			out += FIRST[(c - 0xAC00) / 588]
		else:
			out += text[i]
	return out


# ---------- 펼치기 ----------

## 페이지를 읽는다. 필기를 푸는 일은 여러 스레드가 나눠 하므로 is_open()이 참이 될 때까지 poll()을 부른다.
func open(id: String) -> void:
	close()
	var info: Dictionary = pages.get(id, {})
	if info.is_empty():
		return
	doc = PageDoc.new()
	doc.id = id
	doc.template = info.get("template", "ruled")
	doc.size = preload("templates.gd").size_of(info.get("size", "a4"))
	_loading = _recover(id)
	var jobs: Array = _loading.bodies
	_loading.done = []
	_loading.done.resize(jobs.size())
	if jobs.is_empty():
		_finish_open()
	else:
		_load_task = WorkerThreadPool.add_group_task(_unpack.bind(jobs, _loading.done), jobs.size(), -1, true, "필기 풀기")


func is_open() -> bool:
	return doc != null and _load_task < 0


## 다 읽을 때까지 기다린다. 내보내기와 시험에서 쓴다.
func open_now(id: String) -> PageDoc:
	open(id)
	if _load_task >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_load_task)
		_load_task = -1
		_finish_open()
	return doc


static func _unpack(i: int, jobs: Array, done: Array) -> void:
	var list := Codec.unpack_strokes(jobs[i])
	for s in list:
		InkMath.build(s)
	done[i] = list


func _finish_open() -> void:
	for i in _loading.bodies.size():
		var list: Array[Stroke] = _loading.done[i]
		doc.take_group(list, _loading.bodies[i])
	doc.blocks.assign(_loading.blocks)
	doc.unknown.assign(_loading.unknown)
	doc.extra = _loading.extra
	doc.damaged = _loading.damaged
	for op: Dictionary in _loading.ops:
		match int(op.kind):
			Codec.Kind.STROKES:
				var list := Codec.unpack_strokes(op.body)
				for s in list:
					InkMath.build(s)
				doc.take(list)
			Codec.Kind.REMOVE:
				doc.drop(Codec.unpack_json(op.body))
			Codec.Kind.BLOCKS:
				doc.blocks.assign(Codec.unpack_json(op.body))
	doc.ink_logged.connect(_on_ink)
	doc.blocks_changed.connect(_on_blocks)
	if doc.damaged:
		trouble.emit("일부 필기를 복구하지 못했습니다.")
	_loading = {}


## 두 자리와 이어 적기를 맞춰 가장 새로운 상태를 찾는다.
func _recover(id: String) -> Dictionary:
	var slots: Array[Dictionary] = []
	for slot: String in ["a", "b"]:
		var got: Variant = store.read("notes-page-%s-%s" % [id, slot])
		if got is Dictionary:
			var d := upgrade_page(got)
			var parts := Codec.frames(_from64(d.get("ink", "")))
			var end := -1
			var bodies: Array[PackedByteArray] = []
			var unknown: Array[Dictionary] = []
			for f: Dictionary in parts.frames:
				match int(f.kind):
					Codec.Kind.STROKES: bodies.append(f.body)
					Codec.Kind.END: end = f.body.decode_u32(0)
					_: unknown.append(f)
			slots.append({"gen": int(d.get("gen", 0)), "whole": not parts.damaged and end == bodies.size(), "bodies": bodies, "unknown": unknown, "blocks": d.get("blocks", []), "extra": d})
	slots.sort_custom(func(x: Dictionary, y: Dictionary) -> bool: return x.gen > y.gen)
	var wal: Variant = store.read("notes-wal-" + id)
	var base := int(wal.get("base", 0)) if wal is Dictionary else -1
	var recent := _wal_part(wal, "ops")
	var older := _wal_part(wal, "before")
	var pick := {"gen": 0, "whole": true, "bodies": [] as Array[PackedByteArray], "unknown": [] as Array[Dictionary], "blocks": [], "extra": {}}
	var ops: Array = []
	var hurt: bool = older.damaged or recent.damaged
	if not slots.is_empty():
		pick = slots[0]
		if not pick.whole and slots.size() > 1 and slots[1].whole and base == slots[1].gen + 1:
			pick = slots[1]
	if base >= 0:
		if pick.gen == base:
			ops = recent.frames
			hurt = recent.damaged
		elif pick.gen == base - 1:
			ops = older.frames + recent.frames
		elif pick.gen > base: # 저장은 끝났는데 이어 적기를 비우기 전에 꺼졌다. 다시 적용해도 결과가 같다
			ops = recent.frames
			hurt = false
	hurt = hurt or not pick.whole or (base > pick.gen + 1)
	_gen = maxi(slots[0].gen if not slots.is_empty() else 0, maxi(base, 0))
	_ops.assign([])
	for f: Dictionary in ops:
		_ops.append(Codec.frame(f.kind, f.body))
	_before = PackedByteArray()
	_dirty = not ops.is_empty()
	_quiet = 0.0
	return {"bodies": pick.bodies, "unknown": pick.unknown, "blocks": pick.blocks, "extra": pick.extra, "ops": ops, "damaged": hurt}


static func _to64(raw: PackedByteArray) -> String:
	return "" if raw.is_empty() else Marshalls.raw_to_base64(raw)


## 뒤가 잘린 base64도 읽을 수 있는 데까지 읽는다.
static func _from64(text: String) -> PackedByteArray:
	var whole := text.left(text.length() - text.length() % 4)
	return PackedByteArray() if whole.is_empty() else Marshalls.base64_to_raw(whole)


static func _wal_part(wal: Variant, key: String) -> Dictionary:
	if not wal is Dictionary or String(wal.get(key, "")) == "":
		return {"frames": [], "damaged": false}
	return Codec.frames(_from64(wal[key]), false)


static func upgrade_page(d: Dictionary) -> Dictionary:
	if int(d.get("version", 0)) < 1: # 0판: 글이 문자열 하나였다
		if d.get("text") is String:
			d.blocks = [{"id": "t1", "x": 280.0, "y": 240.0, "w": 1700.0, "text": d.text, "size": 46.0}]
			d.erase("text")
		d.version = 1
	return d


# ---------- 저장 ----------

func _on_ink(gone: Array[Stroke], came: Array[Stroke]) -> void:
	if not gone.is_empty():
		_log(Codec.Kind.REMOVE, Codec.pack_json(gone.map(func(s: Stroke) -> int: return s.id)))
	if not came.is_empty():
		_log(Codec.Kind.STROKES, Codec.pack_strokes(came))
	_write_wal()


func _on_blocks() -> void:
	_dirty = true
	_quiet = 0.0
	if _blocks_dirty <= 0.0:
		_blocks_dirty = 0.8 # 글은 칠 때마다가 아니라 0.8초마다 남긴다


func _log(kind: int, body: PackedByteArray) -> void:
	_ops.append(Codec.frame(kind, body))
	_dirty = true
	_quiet = 0.0


func _write_wal() -> void:
	var ops := PackedByteArray()
	for o in _ops:
		ops.append_array(o)
	store.write("notes-wal-" + doc.id, {"version": VERSION, "base": _gen, "before": _to64(_before), "ops": _to64(ops)})


func flush_blocks() -> void:
	if _blocks_dirty > 0.0:
		_blocks_dirty = 0.0
		_log(Codec.Kind.BLOCKS, Codec.pack_json(doc.blocks))
		_write_wal()


## 매 프레임 부른다. 읽기와 저장의 뒷일을 조금씩 한다.
func poll(delta: float) -> void:
	if _load_task >= 0 and WorkerThreadPool.is_group_task_completed(_load_task):
		WorkerThreadPool.wait_for_group_task_completion(_load_task)
		_load_task = -1
		_finish_open()
	if not is_open():
		return
	if _blocks_dirty > 0.0:
		_blocks_dirty -= delta
		if _blocks_dirty <= 0.0:
			_blocks_dirty = 0.001
			flush_blocks()
	if _task >= 0:
		if WorkerThreadPool.is_task_completed(_task):
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1
			_finish_save()
	elif _dirty:
		_quiet += delta
		if _quiet > IDLE or _ops.size() > MANY:
			_start_save()


func _start_save() -> void:
	flush_blocks()
	_mark = _ops.size()
	var work: Array[Dictionary] = []
	for g in doc.groups:
		work.append({"group": g, "strokes": g.strokes.duplicate() if g.blob.is_empty() else [], "blob": g.blob})
	_saving = {"work": work, "blocks": doc.blocks.duplicate(true), "dirty": false}
	_dirty = false
	_task = WorkerThreadPool.add_task(_pack.bind(_saving, doc.unknown), true, "필기 저장")


static func _pack(job: Dictionary, unknown: Array[Dictionary]) -> void:
	var out := Codec.header()
	for w: Dictionary in job.work:
		if w.blob.is_empty():
			var list: Array[Stroke] = []
			list.assign(w.strokes)
			w.blob = Codec.pack_strokes(list)
		out.append_array(Codec.frame(Codec.Kind.STROKES, w.blob))
	for f in unknown:
		out.append_array(Codec.frame(f.kind, f.body))
	var end := PackedByteArray()
	end.resize(4)
	end.encode_u32(0, job.work.size())
	out.append_array(Codec.frame(Codec.Kind.END, end))
	job.ink = Marshalls.raw_to_base64(out)


func _finish_save() -> void:
	for w: Dictionary in _saving.work:
		# 저장하는 사이에 바뀐 묶음은 다음에 다시 만든다
		if w.group.blob.is_empty() and w.group.strokes == w.strokes:
			w.group.blob = w.blob
	var d := doc.extra.duplicate()
	d.merge({"version": maxi(VERSION, int(doc.extra.get("version", 1))), "gen": _gen + 1, "id": doc.id, "ink": _saving.ink, "blocks": _saving.blocks}, true)
	_gen += 1
	store.write("notes-page-%s-%s" % [doc.id, "a" if _gen % 2 else "b"], d)
	_before = PackedByteArray()
	for i in _mark:
		_before.append_array(_ops[i])
	_ops = _ops.slice(_mark)
	_write_wal()
	_saving = {}
	if pages.has(doc.id):
		pages[doc.id].text = doc.plain_text()
		pages[doc.id].edited = now()
		pages[doc.id].strokes = doc.strokes.size()
		var b := book_of(doc.id)
		if not b.is_empty():
			b.edited = now()
		_write_index()
		changed.emit()
		saved.emit(doc.id, public_title(doc.id))


func save_now() -> void:
	if not is_open():
		return
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_finish_save()
	if _dirty or _blocks_dirty > 0.0:
		_start_save()
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		_finish_save()


func close() -> void:
	if doc == null:
		return
	if _load_task >= 0:
		WorkerThreadPool.wait_for_group_task_completion(_load_task)
		_load_task = -1
		_finish_open()
	save_now()
	doc.ink_logged.disconnect(_on_ink)
	doc.blocks_changed.disconnect(_on_blocks)
	doc = null


# ---------- 작은 그림 ----------

func set_thumb(id: String, png: PackedByteArray) -> void:
	store.write("notes-thumb-" + id, {"version": 1, "png": Marshalls.raw_to_base64(png)})


func thumb(id: String) -> Image:
	var got: Variant = store.read("notes-thumb-" + id)
	if not got is Dictionary or not got.has("png"): # 없는 것을 null로 주는 저장도, 빈 사전으로 주는 저장도 있다
		return null
	var image := Image.new()
	return image if image.load_png_from_buffer(Marshalls.base64_to_raw(got.png)) == OK else null

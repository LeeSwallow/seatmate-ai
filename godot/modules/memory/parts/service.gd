extends RefCounted
## 기억의 여러 부분을 하나로 묶은 것. 통로(bus)를 모르므로 시험과 화면이 이것만으로 돈다.
##
##   hear(말)     대화 한 번을 듣고 기억한다
##   notice(이름, 자료)   할 일, 집중, 이벤트, 노트 소식을 듣는다
##   recall(물음)  프롬프트에 넣을 글을 돌려준다
##   forget(번호들)  요약과 예비 저장본까지 지운다

const When := preload("when.gd")
const Korean := preload("korean.gd")
const Item := preload("item.gd")
const Store := preload("store.gd")
const Capture := preload("capture.gd")
const Clause := preload("clause.gd")
const Consolidate := preload("consolidate.gd")
const Retrieve := preload("retrieve.gd")
const Privacy := preload("privacy.gd")
const WebImport := preload("web_import.gd")
const Embedder := preload("embedder.gd")

signal added(ids: Array)
signal forgotten(ids: Array, turns: Array)
signal skipped(level: String, kind: String)
signal unsure(ids: Array)
signal forget_asked(ids: Array, about: String)
signal settings_changed

var store: Store
var consolidate: Consolidate
var retrieve: Retrieve
var embedder: Embedder # 없어도 된다
var clock: Callable # 지금 시각(유닉스 초)을 돌려주는 함수
var _rolled: Dictionary = {}
var _vectors: Dictionary = {}


func open(time: Callable) -> void:
	clock = time
	store = Store.new()
	consolidate = Consolidate.new(store)
	retrieve = Retrieve.new(store)


## 신호를 이은 다음에 부른다. 깨진 파일을 되살렸다는 소식을 놓치지 않기 위해서다
func start(disk: Object) -> void:
	store.open(disk)


func close() -> void:
	if store:
		store.flush()
	if retrieve:
		retrieve.close()
	store = null
	consolidate = null
	retrieve = null
	embedder = null


func now() -> float:
	return float(clock.call())


func today() -> String:
	return When.day_of(now())


# ---------- 듣기 ----------
## turn: {text, turn, at?, place?, scope, safety?, proposals?, before?}. 돌려주는 값: {ids, blocked, command, did}
func hear(turn: Dictionary) -> Dictionary:
	var out := {ids = [], blocked = [], command = {}, did = []}
	var one := turn.duplicate()
	if not one.has("at") or float(one.at) <= 0.0:
		one.at = now()
	if not one.has("scope") or one.scope == "":
		one.scope = Item.SHARED
	one.topics = store.settings.topics
	if store.turn_forgotten(str(one.get("turn", ""))):
		return out
	var got := Capture.from_chat(one)
	out.command = got.command
	match got.command.get("type", ""):
		"mute":
			set_topic(got.command.topic, false)
			return out
		"unmute":
			set_topic(got.command.topic, true)
			return out
		"skip":
			return out
		"forget":
			# 글만 보고 바로 지우지 않는다. 무엇을 지울지 보여 주고 확인을 받는다
			var ids := find_to_forget(got.command.about, one)
			out.command.ids = ids
			forget_asked.emit(ids, got.command.about)
			return out
	if store.settings.paused:
		return out
	out.blocked = got.blocked
	for b: Dictionary in got.blocked:
		if b.level in ["secret", "sensitive"]:
			skipped.emit(b.level, b.kind)
	for c: Dictionary in got.items:
		_take(c, out)
	if not out.ids.is_empty():
		added.emit(out.ids)
	return out


func _take(c: Dictionary, out: Dictionary) -> void:
	var r := consolidate.absorb(c)
	out.did.append(r.did)
	match r.did:
		"added", "replaced":
			out.ids.append(r.id)
			if r.has("old"):
				_refresh_summaries([r.old])
		"erase":
			forget([r.id])
		"unsure":
			unsure.emit(r.ids)
	if not r.get("unsure", []).is_empty():
		unsure.emit(r.unsure)


## 다른 모듈의 소식. 이름은 통로의 이름과 같다
func notice(name: String, data: Dictionary) -> Dictionary:
	var out := {ids = [], did = [], blocked = []}
	var chosen: Dictionary = store.settings.topics
	if name == "note.deleted" or name == "task.deleted":
		# 원본을 지웠으면 기억도 지운다. 멈춰 둔 동안에도 지우는 일은 한다
		var ref := ("note:" if name.begins_with("note") else "task:") + str(data.get("id", ""))
		var ids: Array = []
		for item: Dictionary in store.all(Item.SHARED):
			if item.source.get("ref", "") == ref:
				ids.append(item.id)
		forget(ids)
		return out
	if store.settings.paused:
		return out
	var at := now()
	if name == "focus.finished":
		if Capture.allowed("tasks", chosen):
			var task := store.live(Item.SHARED).filter(func(x: Dictionary) -> bool: return x.slot == "task:" + str(data.get("task_id", "")))
			out.did.append(consolidate.add_focus(int(data.get("minutes", 0)), task[0].title if not task.is_empty() else "", at).did)
		return out
	var c := {}
	if name.begins_with("task."):
		c = Capture.from_task(name, data, at)
	elif name in ["event.finished", "minigame.finished"]:
		c = Capture.from_event(name, data, at)
		c.scope = data.get("scope", Item.SHARED) if not c.is_empty() else ""
	elif name == "note.saved":
		c = Capture.from_note(data, at)
	if c.get("text", "") == "" or not Capture.allowed(c.topic, chosen) or store.was_forgotten(c.source.ref):
		return out
	_take(c, out)
	return out


# ---------- 꺼내기 ----------
## ask: retrieve.gd의 pick과 같다. 임베딩을 켰으면 await로 기다린다
func recall(ask: Dictionary) -> Dictionary:
	var one := _ready_ask(ask)
	if embedder and embedder.ready() and store.settings.embed:
		one.meaning = await _meaning(one)
	return _picked(one)


## 기다리지 않고 낱말로만 찾는다
func recall_now(ask: Dictionary) -> Dictionary:
	return _picked(_ready_ask(ask))


func _ready_ask(ask: Dictionary) -> Dictionary:
	var one := ask.duplicate()
	if not one.has("now") or float(one.now) <= 0.0:
		one.now = now()
	return one


func _picked(one: Dictionary) -> Dictionary:
	if store.settings.paused:
		return {block = "", tokens = 0, items = [], count = 0, paused = true}
	var got := retrieve.pick(one)
	if one.get("keep", true):
		for row: Dictionary in got.items:
			store.touch(row.id, int(one.now), ". ".join(PackedStringArray(row.why)))
	return got


func suggest(ask: Dictionary) -> Dictionary:
	return {} if store.settings.paused else retrieve.suggest(_ready_ask(ask))


func mark_asked(id: String) -> void:
	store.patch(id, {asked = true})


# ---------- 임베딩 ----------
func _meaning(ask: Dictionary) -> Dictionary:
	var scope: String = ask.get("scope", Item.SHARED)
	var need: Array = []
	for item: Dictionary in store.visible(scope):
		var have: Variant = _vector_file(item.scope).items.get(item.id)
		if not (have is Dictionary) or have.get("text") != hash(item.text):
			need.append(item)
	for i in range(0, need.size(), 16):
		var part := need.slice(i, i + 16)
		var vectors: Array = await embedder.embed(PackedStringArray(part.map(func(x: Dictionary) -> String: return x.text)), "passage")
		if vectors.size() != part.size():
			return {}
		for k in part.size():
			_vector_file(part[k].scope).items[part[k].id] = {text = hash(part[k].text), v = Embedder.pack(vectors[k])}
			_vector_file(part[k].scope).dirty = true
	_save_vectors()
	var query: Array = await embedder.embed(PackedStringArray([str(ask.get("text", ""))]), "query")
	if query.is_empty() or not store:
		return {}
	var out := {}
	for item: Dictionary in store.visible(scope):
		var have: Variant = _vector_file(item.scope).items.get(item.id)
		if have is Dictionary:
			out[item.id] = Embedder.near(query[0], Embedder.unpack(have.v))
	return out


func _vector_file(scope: String) -> Dictionary:
	if not _vectors.has(scope):
		var raw := store._read("memory_vec_" + scope)
		if raw.get("model") != embedder.model or not (raw.get("items") is Dictionary):
			raw = {version = 1, model = embedder.model, items = {}}
		_vectors[scope] = raw
	return _vectors[scope]


func _save_vectors() -> void:
	for scope: String in _vectors:
		if _vectors[scope].get("dirty", false):
			_vectors[scope].erase("dirty")
			store._write("memory_vec_" + scope, _vectors[scope])


# ---------- 관리 ----------
## 고른 기억과 그것의 지난 모습, 이어진 결과, 그것으로 만든 요약까지 지운다
func forget(ids: Array) -> Array:
	var all := {}
	for id: String in ids:
		for item: Dictionary in store.chain(id):
			all[item.id] = true
			if item.outcome != "":
				all[item.outcome] = true
	if all.is_empty():
		return []
	var turns: Array = []
	for id: String in all:
		var turn: String = store.find(id).get("source", {}).get("turn", "")
		if turn != "" and not turns.has(turn):
			turns.append(turn)
	var summaries := consolidate.summaries_using(all.keys())
	for s: Dictionary in summaries:
		all[s.id] = true
	_forget_vectors(all.keys())
	var gone := store.erase(all.keys())
	consolidate.rebuild(summaries)
	forgotten.emit(gone, turns)
	return gone


## 모두 지운다. scope가 비어 있으면 모든 곳
func forget_all(scope := "") -> int:
	var count := 0
	var gone: Array = []
	var turns: Array = []
	for s: String in store.scopes().duplicate():
		if scope != "" and s != scope:
			continue
		for item: Dictionary in store.all(s):
			gone.append(item.id)
			var turn: String = item.source.get("turn", "")
			if turn != "" and not turns.has(turn):
				turns.append(turn)
		_forget_vectors(gone)
		count += store.erase_scope(s)
	forgotten.emit(gone, turns)
	return count


func _forget_vectors(ids: Array) -> void:
	for scope: String in _vectors:
		for id: String in ids:
			_vectors[scope].items.erase(id)


## 사용자가 고친다. 고치기 전의 글은 기록에도 요약에도 남지 않는다
func edit(id: String, text: String, values := {}) -> Dictionary:
	var item := store.find(id)
	var clean := Item.tidy(text, Item.SUMMARY if item.get("kind") == "summary" else Item.TEXT)
	if item.is_empty() or clean == "":
		return {error = "empty"}
	if Privacy.check(clean).level == "secret":
		return {error = "secret"}
	var change := {text = clean, said = false, confidence = 1.0, explicit = true}
	if item.kind == "plan":
		var dates := When.find(clean, today())
		if not dates.is_empty():
			change.when = dates[-1].day
			change.value = dates[-1].day
			change.clock = dates[-1].at
			change.text = Item.tidy(When.absolute(clean, today()))
	# 고치기 전의 낱말이 값이나 이름에 남지 않게 다시 읽는다
	var read := Clause.read(clean.trim_suffix("."), today())
	var kin: Dictionary = read[0] if not read.is_empty() else {}
	if item.kind == "plan":
		change.subject = kin.subject if kin.get("attr", "") == "plan" else " ".join(Korean.keys(When.without(clean, today())))
		change.slot = "plan:" + Clause.key(change.subject)
		change.loose = kin.get("loose", "") if change.has("when") or kin.get("loose", "") != "" else item.loose
	elif item.kind != "summary" and item.slot != "":
		if kin.get("slot", "") != "":
			change.slot = kin.slot
			change.value = kin.value
		elif item.slot.begins_with("taste:") or item.slot.begins_with("goal:"):
			change.slot = "" # 무엇에 대한 말인지 모르게 되었다
			change.value = ""
		else:
			change.value = clean
	if item.title != "" and not clean.contains(item.title):
		change.title = ""
	change.merge(values, true)
	var summaries := consolidate.summaries_using([id])
	var next := store.rewrite(id, change)
	if not summaries.is_empty():
		store.erase(summaries.map(func(s: Dictionary) -> String: return s.id), false)
		consolidate.rebuild(summaries)
	return next


## 사용자가 화면에서 직접 적는다
func write(text: String, scope: String, topic := "") -> Dictionary:
	var got := Capture.from_chat({text = text, asked = true, at = now(), scope = scope, topics = store.settings.topics, turn = ""})
	if got.items.is_empty():
		return {error = got.blocked[0].level if not got.blocked.is_empty() else "empty"}
	var out := {ids = [], did = [], blocked = []}
	for c: Dictionary in got.items:
		c.source.type = "user"
		if topic != "":
			c.topic = topic
		_take(c, out)
	return out


func pin(id: String, on: bool) -> void:
	store.patch(id, {pinned = on})


func pause(on: bool) -> void:
	store.set_settings({paused = on})
	settings_changed.emit()


func set_topic(topic: String, on: bool) -> void:
	var chosen: Dictionary = store.settings.topics.duplicate()
	chosen[topic] = on
	store.set_settings({topics = chosen})
	settings_changed.emit()


## '그 얘기 잊어 줘'에서 지울 만한 것. 확실하지 않으면 여럿을 보여 준다
func find_to_forget(about: String, turn: Dictionary) -> Array:
	var scope: String = turn.scope
	if Korean.keys(about).is_empty():
		var recent := store.live(scope).filter(func(x: Dictionary) -> bool: return float(turn.at) - x.last_seen <= Consolidate.TALK and x.source.get("type") != "summary")
		recent.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.last_seen > b.last_seen)
		return [recent[0].id] if not recent.is_empty() else []
	var got := retrieve.pick({text = about, now = turn.at, scope = scope, budget = 4000, max_items = 8})
	return got.items.map(func(x: Dictionary) -> String: return x.id)


# ---------- 하루가 바뀔 때 ----------
func roll_if_needed() -> void:
	var day := today()
	for scope: String in store.scopes().duplicate():
		if _rolled.get(scope, "") == day:
			continue
		_rolled[scope] = day
		consolidate.roll(scope, day)
		store.compact(scope)
	store.flush()


func _refresh_summaries(ids: Array) -> void:
	var used := consolidate.summaries_using(ids)
	if used.is_empty():
		return
	store.erase(used.map(func(s: Dictionary) -> String: return s.id), false)
	consolidate.rebuild(used)


# ---------- 가져오기와 내보내기 ----------
## 웹 버전의 자료를 읽어 기억만 가져온다. 파일은 읽기만 한다
func import_web(data: Variant, scopes := {"office": "harin", "campus": "harin"}) -> Dictionary:
	var out := {found = 0, taken = 0, known = 0, skipped = 0}
	for c: Dictionary in WebImport.read(data, scopes, now()):
		out.found += 1
		if store.was_forgotten(c.source.ref) or store.all(c.scope).any(func(x: Dictionary) -> bool: return x.source.get("ref", "") == c.source.ref):
			out.known += 1
			continue
		var safe := Privacy.check(c.text)
		if safe.level == "secret" or (safe.level == "sensitive" and not Capture.allowed(safe.kind, store.settings.topics)):
			out.skipped += 1
			continue
		if safe.level == "sensitive":
			c.sensitive = true
			c.topic = safe.kind
		var r := consolidate.absorb(c)
		out[{"added": "taken", "replaced": "taken"}.get(r.did, "known")] += 1
	return out


func export_json() -> String:
	return JSON.stringify(store.dump(), "\t", false)


## 내보낸 파일을 다시 들인다. 이미 있는 번호는 건너뛴다
func import_dump(raw: Variant) -> int:
	if not (raw is Dictionary) or not (raw.get("scopes") is Dictionary):
		return -1
	var count := 0
	for scope: Variant in raw.scopes:
		if not (raw.scopes[scope] is Array):
			continue
		for one: Variant in raw.scopes[scope]:
			var item := Item.clean(one)
			if item.is_empty() or Privacy.check(item.text).level == "secret" or not store.find(item.id).is_empty():
				continue
			item.scope = str(scope)
			store.add(item)
			count += 1
	return count

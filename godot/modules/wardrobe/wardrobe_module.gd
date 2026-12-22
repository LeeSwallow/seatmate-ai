extends Node
## 옷장 모듈의 입구. 마켓에서 고른 옷을 하린에게 입히고, 다른 옷으로 바꾸면 앞의 옷을 놓는다.
## 옷을 불러오지 못하면 기본 옷(카디건, 모델이 처음 입은 옷)으로 돌아가고 까닭을 알린다.
##
##   bus.subscribe(&"market.use", ...)        { kind: "outfit", id, folder, payload } 마켓의 옷을 입는다
##   bus.subscribe(&"wardrobe.wear", ...)     { garments: ["stripe_tee", ...], variants: { 옷 id: 색 } } 옷을 골라 입는다
##   bus.subscribe(&"wardrobe.reset", ...)    기본 옷으로 돌아간다
##   bus.publish(&"wardrobe.changed", ...)    { id, garments, look } 다 입었다
##   bus.publish(&"wardrobe.failed", ...)     { id, reason } 입지 못해 기본 옷으로 돌아갔다
##   bus.publish(&"market.current", ...)      기본 옷으로 돌아간 것을 마켓에 알린다
##   bus.publish(&"market.provide", ...)      마켓의 옷 미리보기를 옷장의 것으로 바꾼다(market.ask_providers에도 답한다)
##
## 캐릭터는 본 앱이 만든다. ctx.avatar로 주거나 나중에 attach()로 잇는다.

signal changed(id: String)
signal failed(id: String, reason: String)

const Dresser := preload("core/dresser.gd")
const Closet := preload("core/closet.gd")
const Painter := preload("core/painter.gd")
const Plans := preload("core/plans.gd")
## 마켓이 있으면 옷의 미리보기를 이것으로 바꾼다(마켓의 인형은 사람 뼈대의 쉼 자세를 모른다)
const PROVIDER := "res://modules/wardrobe/market/outfit_provider.gd"
const MARKET_PROVIDER := "res://modules/market/providers/provider.gd"
const DEFAULT := "outfit.cardigan"
const STORE := "wardrobe"
const DATA_VERSION := 1

var ctx: Dictionary = {}
var avatar: Node3D
var dresser: Dresser
var painter: Painter
var wearing := "" # 지금 입은 마켓 항목. 기본 옷이면 ""
var garments: Array[String] = [] # 지금 입은 옷 폴더의 id(안쪽부터)
var look := "default" # default, garments, textures
var loading := false
var plans := Plans.new()
var closet: Dictionary: # 옷 id → 폴더
	get:
		return plans.closet
var _job: Dictionary = {} # 불러오는 중인 것 { plan, paths, found, tasks }
var _orphans: Array = [] # 버렸지만 아직 불러오는 중인 것(경로 또는 일감 번호)
var _subs: Array = []
var _saved: Dictionary = {}


func setup(context: Dictionary) -> void:
	ctx = context
	var bus: Variant = ctx.get("bus")
	if bus != null:
		_listen(&"market.use", _on_use)
		_listen(&"wardrobe.wear", func(d: Dictionary) -> void: wear(d.get("garments", []), d.get("variants", {})))
		_listen(&"wardrobe.reset", func(_d: Dictionary) -> void: reset())
		_listen(&"market.ask_providers", func(_d: Dictionary) -> void: _provide())
		_provide()
	if ctx.get("store") != null:
		_saved = _upgrade(ctx.store.read(STORE))
	if ctx.get("avatar") is Node3D:
		attach(ctx.avatar)


func teardown() -> void:
	_cancel()
	_drain(true)
	detach()
	if ctx.get("bus") != null and ctx.bus.has_method("unsubscribe"):
		for s: Array in _subs:
			ctx.bus.unsubscribe(s[0], s[1])
	_subs.clear()
	ctx = {}


## 캐릭터를 잇는다. 저장해 둔 옷이 있으면 다시 입는다
func attach(model: Node3D) -> bool:
	detach()
	avatar = model
	dresser = Dresser.new()
	dresser.name = "Dresser"
	add_child(dresser)
	if not dresser.setup(model):
		dresser.queue_free()
		dresser = null
		avatar = null
		return false
	painter = Painter.new(model)
	var last: Dictionary = _saved.get("entry", {})
	if not last.is_empty():
		wear_entry(last)
	elif not (_saved.get("garments", []) as Array).is_empty():
		wear(_saved.garments, _saved.get("variants", {}))
	return true


## 캐릭터를 놓는다. 입힌 것을 모두 벗기고 처음 모습으로 돌린다
func detach() -> void:
	_cancel()
	if painter:
		painter.restore()
		painter = null
	if dresser:
		dresser.release()
		dresser.queue_free()
		dresser = null
	avatar = null
	wearing = ""
	garments.clear()
	look = "default"


# ── 입기 ──

## 마켓 항목을 입는다. entry: { id, folder, payload } (market.use와 같은 모양) 또는 { id, folder, item }
## now가 true면 그 자리에서 불러온다(시험과 미리보기). 시작했으면 true
func wear_entry(entry: Dictionary, now := false) -> bool:
	var plan := plan_of(entry)
	if plan.has("error"):
		_fail(str(entry.get("id", "")), plan.error)
		return false
	plan.source = { id = str(entry.get("id", "")), folder = str(entry.get("folder", "")), payload = entry.get("payload", entry.get("item", {}).get("payload", {})) }
	return _start(plan, now)


## 옷 폴더의 id로 입는다. variants: { 옷 id: 색 이름 }
func wear(ids: Array, variants: Dictionary = {}, now := false) -> bool:
	var plan := _plan_garments("", ids, variants)
	if plan.has("error"):
		_fail("", plan.error)
		return false
	return _start(plan, now)


## 기본 옷으로 돌아간다
func reset() -> void:
	_cancel()
	_apply({ id = "", garments = [], textures = {}, kind = "default" }, {})


## 마켓 항목 → 입을 것(core/plans.gd)
func plan_of(entry: Dictionary) -> Dictionary:
	return plans.of_entry(entry)


func _plan_garments(id: String, ids: Array, variants: Dictionary) -> Dictionary:
	return plans.of_garments(id, ids, variants)


func _start(plan: Dictionary, now: bool) -> bool:
	_cancel()
	if dresser == null:
		_fail(plan.id, "옷을 입힐 캐릭터가 없습니다")
		return false
	var paths := Plans.paths(plan)
	if now:
		var found := {}
		for p: String in paths:
			var r: Variant = Plans.load_now(p)
			if r == null:
				_fail(plan.id, "파일을 불러오지 못했습니다: %s" % p.get_file())
				return false
			found[p] = r
		return _apply(plan, found)
	loading = true
	_job = { plan = plan, paths = paths, found = {}, tasks = {} }
	for p: String in paths:
		if ResourceLoader.exists(p):
			if ResourceLoader.load_threaded_request(p) != OK:
				_job.found[p] = ResourceLoader.load(p)
		elif FileAccess.file_exists(p): # 사용자가 넣은 옷(user://)은 원본 파일을 따로 읽는다
			var box := {}
			_job.tasks[p] = { box = box, task = WorkerThreadPool.add_task(func() -> void: box.value = Plans.read_plain(p), false, "wardrobe load") }
		else:
			_job.found[p] = null
	set_process(true)
	return true


func _process(_dt: float) -> void:
	_drain(false)
	if _job.is_empty():
		set_process(not _orphans.is_empty())
		return
	for p: String in _job.paths:
		if _job.found.has(p):
			continue
		if _job.tasks.has(p):
			var t: Dictionary = _job.tasks[p]
			if WorkerThreadPool.is_task_completed(t.task):
				WorkerThreadPool.wait_for_task_completion(t.task)
				_job.tasks.erase(p)
				_job.found[p] = t.box.get("value")
			continue
		match ResourceLoader.load_threaded_get_status(p):
			ResourceLoader.THREAD_LOAD_LOADED:
				_job.found[p] = ResourceLoader.load_threaded_get(p)
			ResourceLoader.THREAD_LOAD_FAILED, ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
				_job.found[p] = null
	if _job.found.size() == _job.paths.size():
		var job := _job
		_job = {}
		loading = false
		for p: String in job.paths:
			if job.found[p] == null:
				_fail(job.plan.id, "파일을 불러오지 못했습니다: %s" % p.get_file())
				return
		_apply(job.plan, job.found)


## 부르던 것을 버린다. 고도에는 부르던 것을 멈추는 함수가 없어서, 다 불러오면 받아서 바로 놓는다
func _cancel() -> void:
	if not _job.is_empty():
		for p: String in _job.paths:
			if _job.found.has(p):
				continue
			if _job.tasks.has(p):
				_orphans.append(_job.tasks[p].task)
			elif ResourceLoader.exists(p):
				_orphans.append(p)
	_job = {}
	loading = false


# 버린 것을 거둔다. all이면 다 끝날 때까지 기다린다
func _drain(all: bool) -> void:
	for o: Variant in _orphans.duplicate():
		if o is int:
			if all or WorkerThreadPool.is_task_completed(o):
				WorkerThreadPool.wait_for_task_completion(o)
				_orphans.erase(o)
		elif all or ResourceLoader.load_threaded_get_status(o) != ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			ResourceLoader.load_threaded_get(o)
			_orphans.erase(o)


## 입힌다. 하나라도 틀리면 앞의 옷을 놓고 기본 옷으로 돌아간다
func _apply(plan: Dictionary, found: Dictionary) -> bool:
	if dresser == null:
		return false
	painter.restore()
	var made := Plans.assemble(plan, found)
	if made.has("error"):
		return _fail(plan.id, made.error)
	if plan.kind == "textures" and painter.paint(made.textures) == 0:
		painter.restore()
		return _fail(plan.id, "이 캐릭터에는 맞지 않는 옷입니다")
	var set_: Dictionary = made.set
	dresser.dress(set_)
	wearing = plan.id
	garments.assign(plan.garments.map(func(g: Dictionary) -> String: return g.id))
	look = plan.kind
	_save(plan)
	changed.emit(wearing)
	_tell(&"wardrobe.changed", { id = wearing, garments = garments.duplicate(), look = look })
	return true


func _fail(id: String, reason: String) -> bool:
	push_warning("옷장: %s (%s)" % [reason, id])
	if dresser:
		dresser.dress({})
	if painter:
		painter.restore()
	wearing = ""
	garments.clear()
	look = "default"
	_save({ id = "", garments = [], kind = "default" })
	failed.emit(id, reason)
	_tell(&"wardrobe.failed", { id = id, reason = reason })
	if id != "" and id != DEFAULT:
		_tell(&"market.current", { kind = "outfit", id = DEFAULT })
	return false


# ── 저장 ──

func _save(plan: Dictionary) -> void:
	if ctx.get("store") == null:
		return
	var data := _saved.duplicate(true)
	data.version = DATA_VERSION
	data.entry = {}
	data.garments = []
	data.variants = {}
	if plan.id != "" and plan.get("source") is Dictionary:
		data.entry = plan.source
	elif plan.kind == "garments":
		for g: Dictionary in plan.garments:
			data.garments.append(g.id)
			data.variants[g.id] = g.variant
	_saved = data
	ctx.store.write(STORE, data)


## 예전 판의 저장을 읽는다. 모르는 값은 버리지 않는다
static func _upgrade(data: Dictionary) -> Dictionary:
	if data.is_empty():
		return {}
	var out := data.duplicate(true)
	if not out.has("version"):
		out.version = DATA_VERSION
	if not out.get("entry") is Dictionary:
		out.entry = {}
	if not out.get("garments") is Array:
		out.garments = []
	if not out.get("variants") is Dictionary:
		out.variants = {}
	return out


# ── 통로 ──

func _on_use(d: Dictionary) -> void:
	if str(d.get("kind", "")) != "outfit":
		return
	if str(d.get("id", "")) == "":
		reset()
		return
	wear_entry({ id = str(d.id), folder = str(d.get("folder", "")), payload = d.get("payload", {}) })


## 마켓에 옷의 미리보기를 건넨다. 마켓 모듈이 없으면 아무것도 하지 않는다
func _provide() -> void:
	if not ResourceLoader.exists(MARKET_PROVIDER) or not ResourceLoader.exists(PROVIDER):
		return
	var script := load(PROVIDER) as Script
	if script and script.can_instantiate():
		_tell(&"market.provide", { provider = script.new() })


func _listen(name: StringName, to: Callable) -> void:
	ctx.bus.subscribe(name, to)
	_subs.append([name, to])


func _tell(name: StringName, data: Dictionary) -> void:
	if ctx.get("bus") != null:
		ctx.bus.publish(name, data)


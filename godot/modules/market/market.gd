extends Node
## 마켓 모듈의 입구. 항목을 모으고, 열고, 쓰고, 되돌리는 일을 맡는다. 화면은 ui/market_view.gd가 그린다.
##   bus.publish(&"market.open", { kind, id, collection })  마켓을 연다(본 앱이 view()를 태블릿에 붙인다)
##   bus.publish(&"market.provide", { provider })           갈래의 미리보기를 끼운다
##   bus.publish(&"market.current", { kind, id })           다른 곳에서 옷 등을 바꿨을 때 알린다
##   bus.subscribe(&"market.use", ...)                      { kind, id, ids, on, item, folder, payload, previous }

signal changed(id: String) # 연 것이나 쓰는 것이 바뀜
signal asked(target: Dictionary) # 다른 모듈이 마켓을 열어 달라고 함

const Catalog := preload("core/catalog.gd")
const Shelf := preload("core/shelf.gd")
const Entitlement := preload("core/entitlement.gd")
const Loader := preload("core/loader.gd")
const Thumbs := preload("core/thumbs.gd")
const Sandbox := preload("core/sandbox.gd")
const Stage := preload("core/preview_stage.gd")
const Korean := preload("core/korean.gd")
const Provider := preload("providers/provider.gd")
const Builtin := preload("providers/builtin.gd")
const VIEW := "ui/market_view.gd"

var config: Dictionary = {}
var catalog: Catalog
var shelf: Shelf
var gate: Entitlement
var loader: Loader
var thumbs: Thumbs
var stage: Stage
var providers: Dictionary[String, Provider] = {}
var _ctx: Dictionary = {}
var _roots: Array = Catalog.ROOTS
var _user_root := Catalog.USER_ROOT
var _feeds := true # 다른 모듈의 자료(속지, 게임)도 항목으로 보여 준다


func setup(ctx: Dictionary) -> void:
	_ctx = ctx
	config = _read_config()
	if ctx.get("settings") is Dictionary: # 시험과 본 앱에서 config.json을 덮어쓸 수 있다
		config.merge(ctx.settings.get("market", {}), true)
	catalog = Catalog.new(config.get("hide", []))
	shelf = Shelf.new(ctx.get("store"), catalog.kinds)
	gate = Entitlement.new(catalog, shelf, config.get("free_mode", true) == true, now)
	loader = Loader.new()
	add_child(loader)
	var limits: Dictionary = config.preview
	thumbs = Thumbs.new(loader, limits.thumbs_mb)
	add_child(thumbs)
	stage = Stage.new(self, limits)
	for p: Provider in Builtin.all(_feeds):
		providers[p.kind] = p
	if ctx.get("bus"):
		ctx.bus.subscribe(&"market.provide", _on_provide)
		ctx.bus.subscribe(&"market.current", _on_current)
		ctx.bus.subscribe(&"market.open", _on_open)
		ctx.bus.subscribe(&"focus.finished", _on_focus)
		ctx.bus.publish(&"market.ask_providers", {})
	rescan()


func teardown() -> void:
	if stage:
		stage.leave()
		stage.clear()
	if thumbs:
		thumbs.clear()
	if loader:
		loader.drain()
	if _ctx.get("bus") and _ctx.bus.has_method("unsubscribe"):
		_ctx.bus.unsubscribe(&"market.provide", _on_provide)
		_ctx.bus.unsubscribe(&"market.current", _on_current)
		_ctx.bus.unsubscribe(&"market.open", _on_open)
		_ctx.bus.unsubscribe(&"focus.finished", _on_focus)
	providers.clear()
	_ctx = {}


## 화면을 만든다. 본 앱은 이것을 태블릿에 붙이거나 화면 전체에 놓는다.
func view() -> Control:
	return (load((get_script() as Script).resource_path.get_base_dir().path_join(VIEW)) as Script).new(self)


## 폴더를 다시 찾는다. 앱을 켜 둔 채 폴더를 넣었을 때도 부른다
func rescan() -> void:
	catalog.scan(_roots, _user_root)
	for kind in providers:
		providers[kind].discover(catalog)
	changed.emit("")


func now() -> int:
	var clock: Variant = _ctx.get("clock")
	if clock is Object:
		for name in ["now_unix", "now"]:
			if clock.has_method(name):
				var t: Variant = clock.call(name)
				if t is float or t is int:
					return int(t)
	return int(Time.get_unix_time_from_system())


## 이 날짜 뒤에 나온 것이 새 항목이다
func new_since() -> String:
	return Time.get_date_string_from_unix_time(now() - int(config.new_days) * 86400)


func is_new(entry: Dictionary) -> bool:
	return str(entry.item.get("released", "")) >= new_since()


# ── 열기 ──
func open(id: String) -> Dictionary:
	var result := gate.open(id)
	if result.ok and result.fresh:
		_publish(&"market.unlocked", {"id": id, "kind": catalog.get_entry(id).kind})
		changed.emit(id)
	return result


## 방금 연 것을 되돌린다. 쓰고 있었으면 쓰는 것도 되돌린다
func take_back(id: String) -> void:
	var entry := catalog.get_entry(id)
	if entry and shelf.uses(entry.kind, id):
		var rest := shelf.used(entry.kind).filter(func(x: String) -> bool: return x != id)
		_set_used(entry.kind, rest, id, false)
	gate.take_back(id)
	changed.emit(id)


# ── 쓰기 ──
## 연 항목을 쓴다. 여러 개를 켜는 갈래는 다시 부르면 꺼진다. undo를 부르면 쓰기 전으로 돌아간다
func use(id: String) -> Dictionary:
	var entry := catalog.get_entry(id)
	if entry.is_empty() or not shelf.owns(id):
		return {"ok": false, "message": "먼저 열어야 합니다", "undo": Callable()}
	var kind: String = entry.kind
	var spec: Dictionary = catalog.kinds[kind]
	var name: String = entry.item.name
	if spec.mode == "launch": # 마켓을 닫고 그 모듈로 넘어간다
		if kind == "note_template":
			_publish(&"notes.open", {"template": entry.item.payload.template})
		else:
			_publish(&"minigame.start", {"id": entry.item.payload.get("game", id), "seed": now(), "difficulty": 1})
		return {"ok": true, "message": "%s 시작" % name, "undo": Callable(), "leave": true}
	var before := shelf.used(kind)
	var on := true
	var after: Array = [id]
	if spec.mode == "many":
		on = not id in before
		after = before.filter(func(x: String) -> bool: return x != id)
		if on:
			after.append(id)
	elif id in before:
		return {"ok": true, "message": "이미 쓰고 있습니다", "undo": Callable()}
	_set_used(kind, after, id, on)
	var said := "%s %s" % [Korean.with(name, "을", "를"), {"outfit": "입었습니다", "theme": "적용했습니다", "room_pack": "적용했습니다", "voice": "적용했습니다"}.get(kind, "켰습니다" if on else "껐습니다")]
	if kind == "character":
		said = "이제 %s 함께합니다" % Korean.with(name, "과", "와")
	return {"ok": true, "message": said, "undo": func() -> void: _set_used(kind, before, id, not on)}


func _set_used(kind: String, ids: Array, id: String, on: bool) -> void:
	var before := shelf.used(kind)
	shelf.set_used(kind, ids)
	shelf.save()
	var now_ids := shelf.used(kind)
	var main: String = id if catalog.kinds[kind].mode == "many" else (now_ids[0] if not now_ids.is_empty() else "")
	var entry := catalog.get_entry(main)
	var data := {
		"kind": kind, "id": main, "ids": now_ids, "on": on, "previous": before,
		"item": entry.item.duplicate(true) if entry else {}, "folder": entry.get("folder", ""), "payload": entry.item.payload.duplicate(true) if entry else {},
	}
	if entry and providers.has(kind):
		data.merge(providers[kind].use_data(entry), true)
	_publish(&"market.use", data)
	changed.emit(id)


# ── 미리보기 ──
## 미리보기에 건네는 것. 저장과 통로는 사본이다
func make_kit(motion: bool) -> Dictionary:
	var worn := shelf.used("outfit")
	var who := shelf.used("character")
	return {
		"loader": loader, "ctx": Sandbox.make(_ctx), "catalog": catalog, "motion": motion,
		"character": catalog.get_entry(who[0]) if not who.is_empty() else {},
		"outfit": catalog.get_entry(worn[0]) if not worn.is_empty() else {},
		"one_bytes": int(config.preview.one_mb * Stage.MB),
	}


## 자세히 보는 동안 3D를 하나 더 그린다. 본 앱이 하린의 화면을 쉬게 할 수 있도록 알린다
func tell_preview(on: bool, entry: Dictionary) -> void:
	_publish(&"market.preview", {"on": on, "kind": entry.kind, "id": entry.id})


func tell_closed() -> void:
	_publish(&"market.closed", {})


# ── 통로 ──
func _publish(name: StringName, data: Dictionary) -> void:
	if _ctx.get("bus"):
		_ctx.bus.publish(name, data)


func _on_provide(data: Dictionary) -> void:
	var p: Variant = data.get("provider")
	if not p is Provider or not catalog.kinds.has(p.kind):
		push_warning("마켓: 쓸 수 없는 provider입니다. providers/provider.gd를 잇고 kind를 적으세요")
		return
	providers[p.kind] = p
	if not catalog.entries.is_empty():
		p.discover(catalog)
		changed.emit("")


func _on_current(data: Dictionary) -> void:
	var kind := str(data.get("kind", ""))
	if not catalog.kinds.has(kind):
		return
	var ids: Array = data.ids if data.get("ids") is Array else [str(data.get("id", ""))]
	if ids != shelf.used(kind):
		shelf.set_used(kind, ids)
		shelf.save()
		changed.emit(str(data.get("id", "")))


func _on_open(data: Dictionary) -> void:
	asked.emit(data)


## 나중에 free_mode를 끌 때를 위해 집중한 시간만큼 포인트를 모아 둔다. 켜져 있는 동안은 화면에 나오지 않는다
func _on_focus(data: Dictionary) -> void:
	var minutes: Variant = data.get("minutes", 0)
	if minutes is float or minutes is int:
		shelf.data.points = int(shelf.data.points) + int(maxf(0.0, minutes) * float(config.points_per_focus_minute))
		shelf.save()


func _read_config() -> Dictionary:
	var out := {"free_mode": true, "points_per_focus_minute": 1, "new_days": 30, "preview": {"one_mb": 192.0, "total_mb": 288.0, "keep": 2, "thumbs_mb": 48.0}}
	var read: Variant = JSON.parse_string(FileAccess.get_file_as_string((get_script() as Script).resource_path.get_base_dir().path_join("config.json")))
	if read is Dictionary:
		out.merge(read, true)
	return out

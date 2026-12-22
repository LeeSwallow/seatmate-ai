extends RefCounted
## 미리보기에 건네는 가짜 ctx. 읽을 때는 진짜 값의 사본을 주고, 쓰는 것은 여기에만 남는다.
## 미리보기가 무엇을 하든 저장된 설정과 다른 모듈에는 닿지 않는다.


class Bus:
	var _heard: Dictionary = {}
	var sent: Array = []

	func publish(name: StringName, data: Dictionary) -> void:
		sent.append([name, data])
		if sent.size() > 64:
			sent.pop_front()
		for c: Callable in _heard.get(name, []).duplicate():
			if c.is_valid():
				c.call(data)

	func subscribe(name: StringName, callable: Callable) -> void:
		_heard.get_or_add(name, []).append(callable)

	func unsubscribe(name: StringName, callable: Callable) -> void:
		if _heard.has(name):
			_heard[name].erase(callable)


class Store:
	var _real: Variant
	var _kept: Dictionary = {}

	func _init(real: Variant) -> void:
		_real = real

	func read(id: String) -> Variant:
		if _kept.has(id):
			return _kept[id].duplicate(true)
		var found: Variant = _real.read(id) if _real else {}
		return found.duplicate(true) if found is Dictionary or found is Array else found

	func write(id: String, data: Dictionary) -> void:
		_kept[id] = data.duplicate(true)


static func make(ctx: Dictionary) -> Dictionary:
	var settings: Variant = ctx.get("settings", {})
	return {
		"bus": Bus.new(), "store": Store.new(ctx.get("store")), "clock": ctx.get("clock"),
		"settings": settings.duplicate(true) if settings is Dictionary else {}, "preview": true,
	}

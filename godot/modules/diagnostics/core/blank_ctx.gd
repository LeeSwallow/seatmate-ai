extends RefCounted
## 점검할 때 모듈에 건네는 빈 ctx. 아무 데도 저장하지 않아서 사용자의 자료를 건드리지 않는다.


class Bus:
	var _heard: Dictionary = {}

	func publish(name: StringName, data: Dictionary) -> void:
		for to: Callable in _heard.get(name, []).duplicate():
			if to.is_valid():
				to.call(data)

	func subscribe(name: StringName, to: Callable) -> void:
		if not _heard.has(name):
			_heard[name] = []
		_heard[name].append(to)

	func unsubscribe(name: StringName, to: Callable) -> void:
		if _heard.has(name):
			_heard[name].erase(to)


class Store:
	var _kept: Dictionary = {}

	func read(id: String) -> Dictionary:
		return _kept.get(id, {}).duplicate(true)

	func write(id: String, data: Dictionary) -> void:
		_kept[id] = data.duplicate(true)


class Clock:
	func now_unix() -> float:
		return Time.get_unix_time_from_system()


static func make() -> Dictionary:
	return { bus = Bus.new(), store = Store.new(), clock = Clock.new(), settings = {} }

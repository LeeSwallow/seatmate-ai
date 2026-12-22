extends RefCounted
## 시험과 시연에 쓰는 가짜 ctx. 통로는 보낸 것을 모두 기억하고, 저장은 파일에 다녀온 것처럼 복사한다.


class Bus:
	var sent: Array = []
	var heard: Dictionary = {}

	func publish(name: StringName, data: Dictionary) -> void:
		sent.append([name, data])
		for c: Callable in heard.get(name, []).duplicate():
			if c.is_valid():
				c.call(data)

	func subscribe(name: StringName, callable: Callable) -> void:
		if not heard.has(name):
			heard[name] = []
		heard[name].append(callable)

	func unsubscribe(name: StringName, callable: Callable) -> void:
		if heard.has(name):
			heard[name].erase(callable)

	func names() -> Array:
		return sent.map(func(x: Array) -> StringName: return x[0])

	func last(name: StringName) -> Dictionary:
		for i in range(sent.size() - 1, -1, -1):
			if sent[i][0] == name:
				return sent[i][1]
		return {}


class Store:
	var files: Dictionary = {}

	func read(id: String) -> Dictionary:
		return files.get(id, {}).duplicate(true)

	func write(id: String, data: Dictionary) -> void:
		files[id] = JSON.parse_string(JSON.stringify(data))


class Clock:
	func now_unix() -> float:
		return Time.get_unix_time_from_system()


static func make() -> Dictionary:
	return { bus = Bus.new(), store = Store.new(), clock = Clock.new(), settings = {} }

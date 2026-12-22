extends RefCounted
## 시험과 시연에 쓰는 가짜 ctx.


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


class Store:
	var files: Dictionary = {}

	func read(id: String) -> Dictionary:
		return files.get(id, {}).duplicate(true)

	func write(id: String, data: Dictionary) -> void:
		files[id] = JSON.parse_string(JSON.stringify(data)) # 파일에 다녀온 것처럼 만든다


class Clock:
	var fixed := 0.0 # 0이면 진짜 시각

	func now_unix() -> float:
		return fixed if fixed > 0.0 else Time.get_unix_time_from_system()

	## 이 컴퓨터의 시각으로 맞춘다. "2026-12-22 10:00"
	func put(text: String) -> void:
		fixed = Time.get_unix_time_from_datetime_string(text.replace(" ", "T") + ":00") - Time.get_time_zone_from_system().bias * 60


static func make(at := "") -> Dictionary:
	var clock := Clock.new()
	if at != "":
		clock.put(at)
	return {bus = Bus.new(), store = Store.new(), clock = clock, settings = {}}

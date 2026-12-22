## 하린이 무엇을 하고, 어디를 보고, 어떻게 치는지 정하는 상태 머신들. (웹 activity.ts, gaze.ts, gestures.ts, typist.ts)

const Data := preload("../core/data.gd")
const Machine := preload("../core/machine.gd")
const Spring := preload("../core/spring.gd")
const HandRig := preload("hand_rig.gd")


static func activity() -> Machine:
	return Machine.new("activity", "하는 일", "idle", {
		idle = { label = "쉬는 중", on = { WORK = "working", SPEAK = "talking" } },
		talking = { label = "말하는 중", on = { HUSH = "idle", WORK = "answering" } },
		working = { label = "일하는 중", on = { REST = "idle", SPEAK = "answering" } },
		answering = { label = "일하다 대답", on = { HUSH = "working", REST = "talking" } },
	})


class Gaze:
	var machine: Machine
	var directed := "" # 씬이 정한 시선. 비어 있으면 감정에 맡긴다
	var current := "user"
	var held := 0.0
	var _rest_at := "away"
	var looks: Dictionary

	func _init(table: Dictionary) -> void:
		looks = table
		var t: Dictionary = Data.of("motion").GAZE
		machine = Machine.new("gaze", "시선", "meet", {
			meet = { label = "눈 맞춤", on = { WORK = "screen" }, after = { time = t.meet, to = "drift" } },
			drift = { label = "딴 데 보기", on = { WORK = "screen", FACE = "meet" }, after = { time = t.drift, to = "meet" } },
			screen = { label = "일 보기", on = { FACE = "meet" }, after = { time = t.untilGlance, to = "glance" } },
			glance = { label = "힐끔", on = { FACE = "meet", NOTICE = "caught" }, after = { time = t.glance, to = "screen" } },
			caught = { label = "눈 마주침", on = { FACE = "meet" }, after = { time = t.caught, to = "screen" } },
		})
		machine.changed.connect(func(_from, to, _by):
			if to == "drift":
				_rest_at = "away" if randf() < 0.6 else "tasks")

	func look() -> Dictionary:
		return looks[current]

	## 쉬는 눈짓은 눈만 움직인다. 고개와 몸까지 따라가면 계속 흔들려 보인다
	func body() -> Dictionary:
		return looks["user" if machine.state == "drift" and current == _rest_at and directed == "" else current]

	func update(dt: float, shy: bool, busy: bool, typing: bool) -> void:
		if busy and machine.state == "drift":
			machine.send("FACE")
		if not (busy and machine.state == "meet"):
			machine.update(dt)
		var wanted := "user"
		if machine.state == "screen":
			wanted = "keys" if typing else "work"
		elif directed != "":
			wanted = directed
		elif shy:
			wanted = "away"
		elif machine.state == "drift":
			wanted = _rest_at
		held = held + dt if wanted == current else 0.0
		current = wanted


class Gestures:
	var machine: Machine
	var current := "none"
	var _poses: Dictionary = Data.of("poses")

	func _init() -> void:
		machine = Machine.new("gesture", "몸짓", "rest", {
			rest = { label = "쉬는 자세", on = { PLAY = "play" } },
			play = { label = "몸짓 중", on = { PLAY = "play", STOP = "rest" }, after = { time = func(): return _poses.gestures[current].get("time", 0.0), to = "rest" } },
		})
		machine.changed.connect(func(_from, to, _by):
			if to == "rest":
				current = "none")

	func play(name: String) -> void:
		if name == "none":
			machine.send("STOP")
			return
		current = name
		machine.send("PLAY")

	## 끄덕이기처럼 되풀이하는 움직임의 지금 값. 처음과 끝은 0에서 부드럽게 이어진다
	func beat(name: String) -> float:
		if current != name:
			return 0.0
		var b: Dictionary = _poses.beats[name]
		var left: float = _poses.gestures[name].get("time", 0.0) - machine.time
		return sin(machine.time * b.speed) * b.size * minf(1, minf(machine.time * 5, maxf(0, left) * 5))


class Typist:
	var machine: Machine
	var scan := 0.0
	var reach := { Right = Spring.new(), Left = Spring.new() }
	var _aim := { Right = 0.0, Left = 0.0 }
	var _pressed := {}
	var _clock := 0.0
	var _next := 0.0
	var _type: Dictionary = Data.of("motion").TYPE
	var _speed: float = Data.of("motion").SPEED.reach

	func _init() -> void:
		machine = Machine.new("typing", "타자", "off", {
			off = { label = "손 뗌", on = { START = "gap" } },
			burst = { label = "치는 중", on = { STOP = "off", READ = "read" }, after = { time = _type.burst, to = "gap" } },
			gap = { label = "잠깐 멈춤", on = { STOP = "off", READ = "read" }, after = { time = _type.gap, to = "burst" } },
			read = { label = "화면 읽기", on = { STOP = "off" }, after = { time = _type.read, to = "burst" } },
		})
		machine.changed.connect(func(from, to, _by):
			if to == "gap" or to == "read":
				scan = (randf() - 0.5) * _type.scan
			if from == "burst" and to == "gap" and randf() < _type.readChance:
				machine.send("READ"))

	func update(dt: float, on: bool) -> void:
		_clock += dt
		machine.send("START" if on else "STOP")
		machine.update(dt)
		if machine.state == "burst" and _clock >= _next:
			_strike()
		for side: String in reach:
			reach[side].to(_aim[side] if on else 0.0, _speed, dt)

	## 글쇠를 치려고 손가락을 든 정도
	func press(side: String, finger: String) -> float:
		var t: float = (_clock - _pressed.get(side + finger, -1.0)) / _type.press
		return sin(PI * t) if t < 1 else 0.0

	func _strike() -> void:
		var side := "Right" if randf() < 0.5 else "Left"
		var roll := randf()
		var finger := "Index"
		for i in 4:
			roll -= _type.fingers[i]
			if roll < 0:
				finger = HandRig.FINGERS[i]
				break
		_pressed[side + finger] = _clock
		_aim[side] = (randf() - 0.5) * _type.reach
		_next = _clock + Data.pick(_type.key)

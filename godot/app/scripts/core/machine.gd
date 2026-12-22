## 표로 적는 상태 머신. on은 사건, after는 시간이 지나면 넘어가는 상태다. (웹 core/machine.ts)
## 표: { 상태: { label, on: { 사건: 상태 }, after: { time: 숫자|[최소, 최대]|Callable, to: 상태 } } }

const Data := preload("data.gd")

signal changed(from: String, to: String, by: String)

static var all := {} # 디버그 패널이 읽는 목록. 웹의 MachineManager

var name: String
var label: String
var table: Dictionary
var state: String
var time := 0.0
var frozen := false
var _limit := INF

func _init(id: String, title: String, initial: String, rows: Dictionary) -> void:
	name = id
	label = title
	table = rows
	state = initial
	all[id] = self
	_arm()

func at(states: Array) -> bool:
	return state in states

func send(event: String) -> bool:
	var to: String = table[state].get("on", {}).get(event, "")
	if to == "" or frozen:
		return false
	_go(to, event)
	return true

func update(dt: float) -> void:
	if frozen:
		return
	time += dt
	if time >= _limit:
		_go(table[state].after.to, "after")

func _go(to: String, by: String) -> void:
	var from := state
	state = to
	_arm()
	changed.emit(from, to, by)

func _arm() -> void:
	time = 0.0
	var after: Variant = table[state].get("after")
	if after == null:
		_limit = INF
	elif after.time is Callable:
		_limit = after.time.call()
	else:
		_limit = Data.pick(after.time)

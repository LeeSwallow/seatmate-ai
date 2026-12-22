extends RefCounted
## 화면이 버벅이는지 본다. 한 번 튄 것(멈칫)과 줄곧 느린 것을 나눠 센다.

const KEEP := 240
const HITCH_MS := 120.0
const SLOW_MS := 36.0 # 초당 28장 아래

var times := PackedFloat32Array() # 최근 프레임이 걸린 시간(ms). 겉도는 고리다
var at := 0
var busy := "" # 무언가 불러오는 중이면 그 이름. 이때 멈칫한 것은 따로 적는다
var ignore_until := 0.0

var _worst := 0.0
var _hitches := 0
var _busy_hitch := ""
var _span := PackedFloat32Array()
var _span_start := -1.0
var _slow_spans := 0


func _init() -> void:
	times.resize(KEEP)


## 프레임 하나. 10초마다 모아서 알릴 것이 있으면 돌려준다. [{ code, data }]
func push(ms: float, now: float, watching := true) -> Array[Dictionary]:
	times[at] = ms
	at = (at + 1) % KEEP
	var out: Array[Dictionary] = []
	if not watching or now < ignore_until:
		_reset(now)
		return out
	if _span_start < 0.0:
		_reset(now)
	_span.append(ms)
	if ms > HITCH_MS:
		_hitches += 1
		if ms > _worst:
			_worst = ms
			_busy_hitch = busy
	if now - _span_start < 10.0:
		return out
	_span.sort()
	var middle := _span[_span.size() / 2]
	if _hitches > 0:
		out.append({ code = "PERF.HITCH", data = { worst_ms = _worst, count = _hitches, during = _busy_hitch if _busy_hitch else "none" } })
	_slow_spans = _slow_spans + 1 if middle > _slow_line() else 0
	if _slow_spans == 3: # 30초 내내 느릴 때 한 번만
		out.append({ code = "PERF.SLOW", data = { frame_ms = middle } })
	_reset(now)
	return out


func _reset(now: float) -> void:
	_span_start = now
	_span.clear()
	_hitches = 0
	_worst = 0.0
	_busy_hitch = ""


# 사용자가 초당 장수를 낮게 묶어 두었으면 느린 것이 아니다
static func _slow_line() -> float:
	return maxf(SLOW_MS, 1300.0 / Engine.max_fps) if Engine.max_fps > 0 else SLOW_MS


## { fps, middle, low(느린 1%), worst }
func summary() -> Dictionary:
	var sorted := PackedFloat32Array()
	for t in times:
		if t > 0.0:
			sorted.append(t)
	if sorted.is_empty():
		return { fps = 0.0, middle = 0.0, low = 0.0, worst = 0.0 }
	sorted.sort()
	var total := 0.0
	for t in sorted:
		total += t
	return {
		fps = 1000.0 * sorted.size() / total,
		middle = sorted[sorted.size() / 2],
		low = sorted[mini(sorted.size() - 1, int(sorted.size() * 0.99))],
		worst = sorted[-1],
	}

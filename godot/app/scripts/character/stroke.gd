## 쓰다듬기의 셈. 문지른 횟수와 하린이 편안해지는 정도. (웹 app/rub.ts, app/comfort.ts)

const Data := preload("../core/data.gd")


## 눈을 감고 손에 기댈 만큼 마음이 놓였는지(0~1). 어색함을 넘어선 뒤에야 오른다
static func melt(comfort: float) -> float:
	var shy: float = Data.of("motion").PET.shy
	return clampf((comfort - shy) / (1.0 - shy), 0.0, 1.0)


## 방향을 바꿔 가며 쓸어 준 횟수를 센다. 한 방향으로 끌거나 손이 떨린 것은 세지 않는다
class Rub:
	const TURN := 0.3 # 한 번 쓰는 길이의 이만큼은 되돌아가야 방향을 돌린 것이다
	var strokes := 0
	var _least: float # 이만큼은 가야 한 번 쓴 것으로 본다(픽셀)
	var _run := Vector2.ZERO # 지금 쓸고 있는 방향으로 간 만큼
	var _back := Vector2.ZERO # 그 반대로 되돌아간 만큼. 흔들린 것인지 방향을 돌린 것인지 아직 모른다

	func _init(least: float) -> void:
		_least = least

	## 움직인 만큼 넣는다. 방향을 돌려 한 번을 다 쓸었으면 true
	func move(by: Vector2) -> bool:
		if _run.dot(by) >= 0.0:
			_run += _back + by
			_back = Vector2.ZERO
			return false
		_back += by
		if _back.length() < _least * TURN:
			return false
		var stroked := _run.length() >= _least
		_run = _back if stroked else _run + _back
		_back = Vector2.ZERO
		if stroked:
			strokes += 1
		return stroked


## 쓸어 줄 때마다 오르고, 손을 떼면 천천히 가라앉는다. 가까운 사이일수록 빨리, 끝까지 오른다. 시각은 초로 센다
class Comfort:
	var _pet: Dictionary = Data.of("motion").PET
	var _value := 0.0
	var _left := -1.0 # 손을 뗀 때. 얹고 있는 동안에는 -1

	## close: 얼마나 가까운 사이인지(0~1). 쓸어 준 뒤의 값을 돌려준다
	func stroke(close: float, now: float) -> float:
		var top: float = _pet.shy + (1.0 - _pet.shy) * close
		_value = minf(top, at(now) + _pet.gain * (0.5 + close / 2.0))
		_left = -1.0
		return _value

	func leave(now: float) -> void:
		_value = at(now)
		_left = now

	func at(now: float) -> float:
		return _value if _left < 0.0 else maxf(0.0, _value - _pet.fade * (now - _left))

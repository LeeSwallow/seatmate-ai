extends RefCounted
## 눈 깜빡임. 말할 때는 잦고 화면을 읽을 때는 드물다. 감는 것은 빠르고 뜨는 것은 느리다.

var tuning: Dictionary
var rng := RandomNumberGenerator.new()
var _wait := 2.0
var _time := -1.0 # 0보다 크면 깜빡이는 중
var _again := false


func _init(values: Dictionary) -> void:
	tuning = values


func now(twice := false) -> void:
	if _time < 0:
		_time = 0.0
		_again = twice


## 0이면 뜬 눈, 1이면 감은 눈
func update(dt: float, mood: String, rate: float, turned: bool) -> float:
	if turned and rng.randf() < float(tuning.on_turn):
		now()
	if _time < 0:
		_wait -= dt * rate
		if _wait > 0:
			return 0.0
		_wait = rng.randf_range(tuning[mood][0], tuning[mood][1])
		now(rng.randf() < float(tuning.twice))
	_time += dt
	var x := _time / float(tuning.shut)
	if x >= 1.0:
		_time = 0.0 if _again else -1.0
		_again = false
		return 0.0
	return smoothstep(0.0, 0.35, x) if x < 0.35 else 1.0 - smoothstep(0.45, 1.0, x)

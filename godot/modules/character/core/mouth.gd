extends RefCounted
## 입. 소리의 크기, 입 모양(비짐), 글 가운데 있는 것을 쓴다. 아무것도 없으면 말하는 흉내를 낸다.

const SHAPES := { aa = "MTH_A", ih = "MTH_I", ou = "MTH_U", ee = "MTH_E", oh = "MTH_O" }
# 한글 가운뎃소리 21개를 입 모양으로. 겹홀소리는 뒤의 소리를 따른다
const VOWELS := ["aa", "ee", "aa", "ee", "oh", "ee", "oh", "ee", "oh", "aa", "ee", "ee", "oh", "ou", "oh", "ee", "ih", "ou", "ih", "ih", "ih"]
const CLOSED := [6, 7, 8, 17] # 첫소리 ㅁ ㅂ ㅃ ㅍ은 입술을 다문다

var tuning: Dictionary
var talking := false
var weights: Dictionary[String, float] = {}
var _clock := 0.0
var _level := -1.0 # 소리의 크기. 0보다 작으면 받은 적이 없다
var _level_age := 0.0
var _visemes: Dictionary = {}
var _script: Array[Dictionary] = [] # { at, until, shape, open }
var _script_time := 0.0


func _init(values: Dictionary) -> void:
	tuning = values
	for k: String in SHAPES:
		weights[k] = 0.0


## 소리의 크기(0~1). 소리를 내는 쪽이 매 프레임 보낸다. 0.25초 동안 오지 않으면 끝난 것으로 본다
func hear(level: float) -> void:
	_level = clampf(level, 0, 1)
	_level_age = 0.0


func shape(visemes: Dictionary) -> void:
	_visemes = visemes
	_level_age = 0.0


## 글을 읽는 입 모양을 만든다. seconds를 모르면 0을 넣는다
func read(text: String, seconds := 0.0) -> float:
	_script.clear()
	_script_time = 0.0
	var at := 0.0
	for c in text:
		var code := c.unicode_at(0) - 0xAC00
		if code >= 0 and code < 11172:
			@warning_ignore("integer_division")
			var first := code / 588
			@warning_ignore("integer_division")
			var vowel := (code % 588) / 28
			if CLOSED.has(first):
				at += 0.035
			_script.append({ at = at, until = at + 0.13, shape = VOWELS[vowel], open = 0.75 if VOWELS[vowel] == "aa" else 0.55 })
			at += 0.135
		elif c in ".!?…~,":
			at += 0.28 if c != "," else 0.18
		elif c == " ":
			at += 0.03
		else:
			_script.append({ at = at, until = at + 0.1, shape = "ee", open = 0.4 })
			at += 0.11
	if seconds > 0 and at > 0:
		var k := seconds / at
		for s in _script:
			s.at *= k
			s.until *= k
		at = seconds
	return at


func quiet() -> void:
	talking = false
	_script.clear()
	_level = -1.0
	_visemes = {}


func update(dt: float) -> Dictionary[String, float]:
	_clock += dt
	_level_age += dt
	if _level_age > 0.25:
		_level = -1.0
		_visemes = {}
	var want := { aa = 0.0, ih = 0.0, ou = 0.0, ee = 0.0, oh = 0.0 }
	if not _visemes.is_empty():
		want.merge(_visemes, true)
	elif not _script.is_empty():
		_script_time += dt
		for s in _script:
			if _script_time >= s.at and _script_time < s.until:
				want[s.shape] = s.open * (0.35 + 0.9 * _level if _level >= 0 else 1.0)
		if _script_time > float(_script[-1].until) + 0.1:
			_script.clear()
	elif _level >= 0:
		want.aa = _level * 0.75
		want.oh = maxf(0, sin(_clock * 7.0)) * _level * 0.25
	elif talking: # 웹 앱과 같은 흉내
		want.aa = float(tuning.open) + float(tuning.swing) * absf(sin(_clock * 13) * sin(_clock * 5.3))
	for k: String in SHAPES:
		weights[k] = weights[k] + (float(want[k]) - weights[k]) * (1 - exp(-dt * float(tuning.speed)))
	return weights


func moving() -> bool:
	return talking or not _script.is_empty() or _level > 0.02 or not _visemes.is_empty()

extends RefCounted
## 얼굴 하나. 표정, 눈 깜빡임, 말하는 입을 얼굴 모양(블렌드 셰이프)에 옮긴다.
## VRoid 모델의 Fcl_ 모양을 쓰고, 없는 모델이면 VRM 표준 표정으로 대신한다.

const VOWELS := ["A", "E", "A", "E", "O", "E", "O", "E", "O", "A", "E", "E", "O", "U", "O", "E", "I", "U", "I", "I", "I"]
const CLOSED := [6, 7, 8, 17] # ㅁ ㅂ ㅃ ㅍ은 입술을 다문다
const STANDARD := { A = "aa", E = "ee", I = "ih", O = "oh", U = "ou" }

var targets: Dictionary[String, Array] = {} # 모양(소문자) → [[메시, 번호], ...]
var presets: Dictionary[String, Dictionary] = {} # 표준 표정 → { 모양: 세기 }
var faces: Dictionary
var eyes := { blink_every = [2.4, 6.0], double = 0.15 }
var talking := false
var expression := "neutral"
var mouth_gain := 1.0
var _want: Dictionary[String, float] = {}
var _now: Dictionary[String, float] = {}
var _shown: Dictionary[String, float] = {}
var _speed := 7.0
var _hold := 0.0
var _before := "neutral"
var _blink_rate := 1.0
var _blink_in := 2.0
var _blink_at := -1.0
var _again := false
var _words: Array[Dictionary] = []
var _at := 0.0
var _level := 0.0
var _level_age := 9.0


func start(avatar: Node, table: Dictionary) -> void:
	faces = table
	for m: MeshInstance3D in avatar.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null:
			continue
		for i in m.mesh.get_blend_shape_count():
			var name := short(m.mesh.get_blend_shape_name(i))
			if not targets.has(name):
				targets[name] = []
			targets[name].append([m, i])
	_read_presets(avatar)
	_blink_in = randf_range(0.6, 3.0)


static func short(name: String) -> String:
	var low := name.to_lower()
	var at := low.rfind("fcl_")
	return low.substr(at + 4) if at >= 0 else low


## 표준 표정은 애드온이 애니메이션으로 만들어 둔다. 마지막 값만 읽고 재생은 멈춘다
func _read_presets(avatar: Node) -> void:
	for p: AnimationPlayer in avatar.find_children("*", "AnimationPlayer", true, false):
		for name in p.get_animation_list():
			var a := p.get_animation(name)
			var set_ := {}
			for i in a.get_track_count():
				if a.track_get_type(i) == Animation.TYPE_BLEND_SHAPE and a.track_get_key_count(i) > 0:
					set_[short(String(a.track_get_path(i)).get_slice(":", 1))] = float(a.track_get_key_value(i, a.track_get_key_count(i) - 1))
			if not set_.is_empty():
				presets[String(name).get_file().to_lower()] = set_
		p.stop(true)
		p.active = false


## 모양의 이름(BRW_Joy)이나 표준 표정(happy)을 이 모델이 가진 모양으로 바꾼다
func _resolve(id: String) -> Dictionary[String, float]:
	var out: Dictionary[String, float] = {}
	var face: Dictionary = faces.get(id, faces.neutral)
	var have := true
	for s: String in face.shapes:
		have = have and targets.has(s.to_lower())
	if have:
		for s: String in face.shapes:
			out[s.to_lower()] = float(face.shapes[s])
	else:
		for p: String in face.get("instead", {}):
			for s: String in presets.get(p, {}):
				out[s] = maxf(out.get(s, 0.0), presets[p][s] * float(face.instead[p]))
	return out


## 모르는 표정이면 평소 얼굴이 된다. hold(초)가 있으면 그만큼 뒤에 앞의 얼굴로 돌아간다
func express(id: String, weight := 1.0, fade := 0.35, hold := 0.0) -> bool:
	var known := faces.has(id) and id != "설명"
	if not known:
		id = "neutral"
	if hold > 0 and _hold <= 0:
		_before = expression
	_hold = hold
	expression = id
	_blink_rate = float(faces[id].get("blink", 1.0))
	_speed = 2.4 / maxf(fade, 0.03)
	_want.clear()
	var parts := _resolve(id)
	for s in parts:
		_want[s] = parts[s] * weight
	return known


## 글을 읽는 입 모양을 만든다. 걸리는 시간(초)을 돌려준다. seconds를 주면 거기에 맞춘다
func read(text: String, seconds := 0.0) -> float:
	_words.clear()
	_at = 0.0
	var at := 0.05
	for c in text:
		var code := c.unicode_at(0) - 0xAC00
		if code >= 0 and code < 11172:
			@warning_ignore("integer_division")
			var first := code / 588
			@warning_ignore("integer_division")
			var vowel := (code % 588) / 28
			at += 0.03 if CLOSED.has(first) else 0.0
			_words.append({ at = at, until = at + 0.12, shape = VOWELS[vowel], open = 0.62 if VOWELS[vowel] == "A" else 0.46 })
			at += 0.13
		elif c in ".!?…~":
			at += 0.28
		elif c == ",":
			at += 0.18
		elif c == " ":
			at += 0.03
		else:
			_words.append({ at = at, until = at + 0.09, shape = "E", open = 0.32 })
			at += 0.10
	if seconds > 0 and at > 0:
		for w in _words:
			w.at *= seconds / at
			w.until *= seconds / at
		at = seconds
	talking = not _words.is_empty()
	return at


## 목소리의 크기(0~1). 소리를 내는 쪽이 매 프레임 보낸다
func hear(level: float) -> void:
	_level = clampf(level, 0, 1)
	_level_age = 0.0


func hush() -> void:
	_words.clear()
	talking = false


func update(dt: float) -> void:
	if _hold > 0:
		_hold -= dt
		if _hold <= 0:
			express(_before, 1.0, 0.5)
	var ease := 1.0 - exp(-dt * _speed)
	for s: String in _want:
		if not _now.has(s):
			_now[s] = 0.0
	var out: Dictionary[String, float] = {}
	for s: String in _now:
		_now[s] = lerpf(_now[s], _want.get(s, 0.0), ease)
		if _now[s] > 0.002:
			out[s] = _now[s]
	_add_mouth(out, dt)
	_add_blink(out, dt)
	for s: String in out:
		_put(s, out[s])
	for s: String in _shown.keys():
		if not out.has(s):
			_put(s, 0.0)
			_shown.erase(s)


func _add_mouth(out: Dictionary[String, float], dt: float) -> void:
	_level_age += dt
	var open := { A = 0.0, E = 0.0, I = 0.0, O = 0.0, U = 0.0 }
	if not _words.is_empty():
		_at += dt
		if _at > float(_words[-1].until) + 0.1:
			hush()
		for w in _words:
			if _at > w.at - 0.05 and _at < w.until + 0.06:
				var k := smoothstep(w.at - 0.05, w.at + 0.02, _at) * (1.0 - smoothstep(w.until - 0.02, w.until + 0.06, _at))
				if _level_age < 0.25:
					k *= clampf(_level * 1.6, 0.15, 1.0)
				open[w.shape] = maxf(open[w.shape], w.open * k * mouth_gain)
	elif _level_age < 0.25:
		open.A = _level * 0.6 * mouth_gain
	var most := 0.0
	for v: String in open:
		most = maxf(most, open[v])
	if most < 0.01:
		return
	# 말하는 동안에는 웃는 입을 조금 풀어야 입이 겹쳐 일그러지지 않는다
	for s: String in out.keys():
		if s.begins_with("mth_") or s.begins_with("all_"):
			out[s] *= 1.0 - 0.45 * minf(1.0, most * 1.8)
	for v: String in open:
		if open[v] < 0.01:
			continue
		var shape := "mth_" + v.to_lower()
		if targets.has(shape):
			out[shape] = maxf(out.get(shape, 0.0), open[v])
		else:
			for s: String in presets.get(STANDARD[v], {}):
				out[s] = maxf(out.get(s, 0.0), presets[STANDARD[v]][s] * open[v])


func _add_blink(out: Dictionary[String, float], dt: float) -> void:
	_blink_in -= dt * _blink_rate
	if _blink_in <= 0 and _blink_at < 0:
		_blink_at = 0.0
		if _again:
			_again = false
			_blink_in = randf_range(eyes.blink_every[0], eyes.blink_every[1])
		else:
			_again = randf() < float(eyes.double)
			_blink_in = 0.30 if _again else randf_range(eyes.blink_every[0], eyes.blink_every[1])
	if _blink_at < 0:
		return
	_blink_at += dt
	var k := smoothstep(0.0, 0.07, _blink_at) * (1.0 - smoothstep(0.10, 0.22, _blink_at))
	if _blink_at > 0.23:
		_blink_at = -1.0
	# 이미 감긴 만큼은 빼고 감는다
	var shut := maxf(out.get("eye_close", 0.0), maxf(out.get("eye_joy", 0.0), out.get("all_joy", 0.0)))
	var add := k * (1.0 - shut)
	if targets.has("eye_close"):
		out["eye_close"] = minf(1.0, out.get("eye_close", 0.0) + add)
	else:
		for s: String in presets.get("blink", {}):
			out[s] = minf(1.0, out.get(s, 0.0) + presets.blink[s] * add)


func blink_now() -> void:
	_blink_in = minf(_blink_in, 0.0)


func _put(shape: String, value: float) -> void:
	if absf(_shown.get(shape, 0.0) - value) < 0.0015 and _shown.has(shape):
		return
	_shown[shape] = value
	for t: Array in targets.get(shape, []):
		if is_instance_valid(t[0]):
			(t[0] as MeshInstance3D).set_blend_shape_value(t[1], value)


func value(shape: String) -> float:
	return _shown.get(shape.to_lower(), 0.0)

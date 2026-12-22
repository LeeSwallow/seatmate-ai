extends RefCounted
## 손글씨처럼 보이는 획을 만든다. 시험, 속도 재기, 화면 확인에 쓴다. 실제 필기 자료를 쓰지 않는다.
## 자모의 뼈대(0..1 네모 안의 점)를 글자 칸에 맞춰 놓고 손 떨림, 기울기, 필압을 더한다.

const Stroke := preload("../core/stroke.gd")
const InkMath := preload("../core/ink_math.gd")

const JAMO := {
	"ㄱ": [[[0.05, 0.12], [0.88, 0.08], [0.82, 0.5], [0.6, 0.95]]], "ㄴ": [[[0.12, 0.05], [0.12, 0.85], [0.95, 0.82]]],
	"ㄷ": [[[0.1, 0.1], [0.9, 0.08]], [[0.12, 0.12], [0.12, 0.88], [0.92, 0.86]]],
	"ㄹ": [[[0.1, 0.08], [0.88, 0.08], [0.86, 0.45], [0.14, 0.48], [0.14, 0.9], [0.95, 0.88]]],
	"ㅁ": [[[0.12, 0.1], [0.14, 0.9]], [[0.12, 0.12], [0.88, 0.1], [0.86, 0.9], [0.14, 0.88]]],
	"ㅂ": [[[0.15, 0.05], [0.15, 0.92]], [[0.85, 0.05], [0.85, 0.92]], [[0.15, 0.48], [0.85, 0.46]], [[0.15, 0.9], [0.85, 0.9]]],
	"ㅅ": [[[0.52, 0.05], [0.42, 0.5], [0.05, 0.95]], [[0.46, 0.42], [0.92, 0.92]]],
	"ㅇ": [[[0.5, 0.06], [0.14, 0.26], [0.1, 0.62], [0.42, 0.94], [0.82, 0.78], [0.88, 0.38], [0.52, 0.05]]],
	"ㅈ": [[[0.1, 0.1], [0.9, 0.08], [0.5, 0.52], [0.06, 0.95]], [[0.5, 0.5], [0.94, 0.92]]],
	"ㅊ": [[[0.45, 0.0], [0.6, 0.06]], [[0.1, 0.22], [0.9, 0.2], [0.5, 0.58], [0.06, 0.96]], [[0.5, 0.56], [0.94, 0.94]]],
	"ㅋ": [[[0.05, 0.12], [0.88, 0.08], [0.82, 0.5], [0.6, 0.95]], [[0.1, 0.48], [0.8, 0.44]]],
	"ㅌ": [[[0.12, 0.1], [0.9, 0.08]], [[0.14, 0.48], [0.86, 0.46]], [[0.13, 0.1], [0.13, 0.88], [0.92, 0.88]]],
	"ㅍ": [[[0.08, 0.12], [0.92, 0.1]], [[0.32, 0.14], [0.35, 0.84]], [[0.68, 0.13], [0.65, 0.84]], [[0.04, 0.88], [0.96, 0.86]]],
	"ㅎ": [[[0.42, 0.0], [0.6, 0.05]], [[0.1, 0.24], [0.9, 0.22]], [[0.5, 0.38], [0.2, 0.56], [0.3, 0.92], [0.72, 0.9], [0.8, 0.54], [0.5, 0.38]]],
	"ㅏ": [[[0.35, 0.0], [0.36, 1.0]], [[0.38, 0.45], [0.95, 0.44]]], "ㅑ": [[[0.35, 0.0], [0.36, 1.0]], [[0.38, 0.34], [0.95, 0.33]], [[0.38, 0.58], [0.95, 0.57]]],
	"ㅓ": [[[0.05, 0.45], [0.62, 0.44]], [[0.64, 0.0], [0.65, 1.0]]], "ㅕ": [[[0.05, 0.34], [0.62, 0.33]], [[0.05, 0.6], [0.62, 0.58]], [[0.64, 0.0], [0.65, 1.0]]],
	"ㅐ": [[[0.25, 0.05], [0.26, 0.95]], [[0.28, 0.48], [0.68, 0.46]], [[0.7, 0.0], [0.71, 1.0]]], "ㅔ": [[[0.02, 0.45], [0.36, 0.44]], [[0.38, 0.05], [0.39, 0.95]], [[0.74, 0.0], [0.75, 1.0]]],
	"ㅣ": [[[0.5, 0.0], [0.5, 1.0]]], "ㅡ": [[[0.0, 0.5], [1.0, 0.46]]],
	"ㅗ": [[[0.5, 0.05], [0.5, 0.65]], [[0.0, 0.72], [1.0, 0.68]]], "ㅛ": [[[0.35, 0.05], [0.36, 0.65]], [[0.64, 0.05], [0.64, 0.65]], [[0.0, 0.72], [1.0, 0.68]]],
	"ㅜ": [[[0.0, 0.3], [1.0, 0.26]], [[0.5, 0.32], [0.48, 0.98]]], "ㅠ": [[[0.0, 0.3], [1.0, 0.26]], [[0.34, 0.32], [0.3, 0.98]], [[0.66, 0.32], [0.68, 0.98]]],
}
const FIRST := ["ㄱ", "ㄱㄱ", "ㄴ", "ㄷ", "ㄷㄷ", "ㄹ", "ㅁ", "ㅂ", "ㅂㅂ", "ㅅ", "ㅅㅅ", "ㅇ", "ㅈ", "ㅈㅈ", "ㅊ", "ㅋ", "ㅌ", "ㅍ", "ㅎ"]
const VOWEL := ["ㅏ", "ㅐ", "ㅑ", "ㅐ", "ㅓ", "ㅔ", "ㅕ", "ㅔ", "ㅗ", "ㅗㅏ", "ㅗㅐ", "ㅗㅣ", "ㅛ", "ㅜ", "ㅜㅓ", "ㅜㅔ", "ㅜㅣ", "ㅠ", "ㅡ", "ㅡㅣ", "ㅣ"]
const LAST := ["", "ㄱ", "ㄱㄱ", "ㄱㅅ", "ㄴ", "ㄴㅈ", "ㄴㅎ", "ㄷ", "ㄹ", "ㄹㄱ", "ㄹㅁ", "ㄹㅂ", "ㄹㅅ", "ㄹㅌ", "ㄹㅍ", "ㄹㅎ", "ㅁ", "ㅂ", "ㅂㅅ", "ㅅ", "ㅅㅅ", "ㅇ", "ㅈ", "ㅊ", "ㅋ", "ㅌ", "ㅍ", "ㅎ"]
const DIGITS := {
	"0": [[[0.5, 0.0], [0.15, 0.3], [0.18, 0.75], [0.5, 1.0], [0.82, 0.7], [0.82, 0.28], [0.5, 0.0]]], "1": [[[0.3, 0.18], [0.55, 0.0], [0.52, 1.0]]],
	"2": [[[0.15, 0.22], [0.5, 0.0], [0.82, 0.25], [0.5, 0.62], [0.12, 0.98], [0.9, 0.95]]], "3": [[[0.18, 0.08], [0.7, 0.06], [0.78, 0.32], [0.42, 0.48], [0.82, 0.68], [0.55, 0.98], [0.14, 0.9]]],
	"4": [[[0.6, 0.0], [0.1, 0.66], [0.92, 0.64]], [[0.66, 0.35], [0.62, 1.0]]], "5": [[[0.8, 0.02], [0.28, 0.04], [0.22, 0.45], [0.68, 0.42], [0.8, 0.75], [0.45, 1.0], [0.14, 0.9]]],
	"6": [[[0.7, 0.0], [0.25, 0.45], [0.2, 0.85], [0.55, 1.0], [0.82, 0.74], [0.5, 0.54], [0.22, 0.72]]], "7": [[[0.12, 0.05], [0.86, 0.04], [0.42, 1.0]]],
	"8": [[[0.72, 0.14], [0.3, 0.12], [0.36, 0.46], [0.78, 0.7], [0.48, 1.0], [0.18, 0.76], [0.68, 0.4], [0.72, 0.14]]], "9": [[[0.78, 0.3], [0.46, 0.5], [0.2, 0.28], [0.48, 0.02], [0.8, 0.22], [0.66, 1.0]]],
	"/": [[[0.8, 0.0], [0.2, 1.0]]], ":": [[[0.5, 0.35], [0.52, 0.38]], [[0.5, 0.75], [0.52, 0.78]]], "-": [[[0.15, 0.52], [0.85, 0.5]]], ".": [[[0.4, 0.95], [0.44, 0.98]]],
	"=": [[[0.1, 0.38], [0.9, 0.36]], [[0.1, 0.64], [0.9, 0.62]]], "x": [[[0.15, 0.35], [0.8, 0.95]], [[0.8, 0.35], [0.12, 0.98]]], "?": [[[0.2, 0.2], [0.5, 0.0], [0.8, 0.22], [0.5, 0.55], [0.48, 0.72]], [[0.48, 0.95], [0.5, 0.98]]],
}

var rng := RandomNumberGenerator.new()


func _init(seed_value := 7) -> void:
	rng.seed = seed_value


## 글자마다의 획(칸 0..1 안의 점 목록)
func skeleton(c: String) -> Array:
	var out := []
	var code := c.unicode_at(0)
	if code < 0xAC00 or code > 0xD7A3:
		return DIGITS.get(c, []).map(func(s: Array) -> Array: return s.map(func(v: Array) -> Vector2: return Vector2(v[0], v[1])))
	var n := code - 0xAC00
	@warning_ignore("integer_division")
	var first: String = FIRST[n / 588]
	@warning_ignore("integer_division")
	var vowel: String = VOWEL[n % 588 / 28]
	var last: String = LAST[n % 28]
	var high := 0.56 if last != "" else 1.0
	var wide_vowel := vowel[0] in "ㅗㅛㅜㅠㅡ"
	if vowel.length() == 2:
		_put(out, first, Rect2(0.02, 0.0, 0.52, high * 0.55))
		_put(out, vowel[0], Rect2(0.0, high * 0.52, 0.62, high * 0.46))
		_put(out, vowel[1], Rect2(0.64, 0.0, 0.34, high))
	elif wide_vowel:
		_put(out, first, Rect2(0.2, 0.0, 0.58, high * 0.52))
		_put(out, vowel, Rect2(0.04, high * 0.5, 0.92, high * 0.5))
	else:
		_put(out, first, Rect2(0.02, high * 0.1, 0.5, high * 0.78))
		_put(out, vowel, Rect2(0.56, 0.0, 0.42, high))
	if last != "":
		_put(out, last, Rect2(0.2, 0.62, 0.62, 0.38))
	return out


func _put(out: Array, jamo: String, box: Rect2) -> void:
	var w := box.size.x / jamo.length()
	for i in jamo.length():
		for s: Array in JAMO.get(jamo[i], []):
			out.append(s.map(func(v: Array) -> Vector2: return box.position + Vector2((v[0] + i) * w, v[1] * box.size.y)))


## 한 줄을 쓴다. at은 왼쪽 위, size는 글자 높이(0.1mm).
func write(text: String, at: Vector2, size := 52.0, options := {}) -> Array[Stroke]:
	var out: Array[Stroke] = []
	var x := at.x
	for c in text:
		if c == " ":
			x += size * 0.5
			continue
		var narrow := 0.62 if DIGITS.has(c) else 1.0
		var tall := size * rng.randf_range(0.9, 1.06)
		var wide := size * narrow * rng.randf_range(0.84, 0.98)
		var y := at.y + rng.randf_range(-0.05, 0.05) * size
		for s: Array in skeleton(c):
			var way := PackedVector2Array()
			for v: Vector2 in s:
				var slant := (0.5 - v.y) * 0.1
				way.append(Vector2(x + (v.x + slant) * wide, y + v.y * tall) + Vector2(rng.randfn(0, 0.014), rng.randfn(0, 0.014)) * size)
			out.append(trace(way, options))
		x += wide + size * rng.randf_range(0.1, 0.17)
	return out


## 지나갈 점을 따라 펜이 움직인 것처럼 1/120초마다 점을 찍는다.
func trace(way: PackedVector2Array, options := {}) -> Stroke:
	var s := Stroke.new()
	s.tool = options.get("tool", Stroke.Tool.BALLPOINT)
	s.color = options.get("color", Color("#1d2430"))
	s.width = options.get("width", 4.5)
	s.grain = options.get("grain", 1.6)
	s.started = 1782000000.0
	var curve := Curve2D.new()
	for i in way.size():
		var pull := (way[mini(i + 1, way.size() - 1)] - way[maxi(i - 1, 0)]) * float(options.get("round", 0.17))
		curve.add_point(way[i], -pull if i > 0 else Vector2.ZERO, pull if i < way.size() - 1 else Vector2.ZERO)
	var length := maxf(curve.get_baked_length(), 0.5)
	var pace: float = options.get("pace", 5.5) # 점 사이 거리
	var steps := maxi(3, int(length / pace))
	var points := PackedVector2Array()
	var pressure := PackedFloat32Array()
	var gaps := PackedInt32Array()
	var tilt := PackedVector2Array()
	var base := rng.randf_range(0.42, 0.6)
	for i in steps + 1:
		var t := float(i) / steps
		var eased := lerpf(t, smoothstep(0.0, 1.0, t), 0.5) # 처음과 끝은 느리다
		var p := curve.sample_baked(eased * length, true)
		p = (p / s.grain).round() * s.grain # 화면 픽셀에 맞춰 들어온다
		points.append(Stroke.snap(p))
		var swell := sin(PI * clampf(t * 1.05, 0.0, 1.0))
		pressure.append(roundf(clampf(base * (0.4 + 0.75 * swell) + rng.randfn(0, 0.015), 0.02, 1.0) * 1024.0) / 1024.0)
		gaps.append(0 if i == 0 else 83 + rng.randi_range(-4, 4))
		tilt.append(Vector2(roundf(28 + rng.randfn(0, 1)), roundf(-18 + rng.randfn(0, 1))) / 90.0)
	s.points = points
	if not options.get("mouse", false):
		s.pressure = pressure
		s.tilt = tilt
	s.gaps = gaps
	InkMath.build(s)
	return s


## 속도를 재려고 페이지를 가득 채운다.
func fill(count: int, page := Vector2(2100, 2970)) -> Array[Stroke]:
	const WORDS := "강의 정리 실험 계획 회의 내용 다음 주까지 자료 조사 발표 준비 과제 제출 그래프 비교 결과 해석 참고 문헌 질문 목록 복습 시험 범위 확인"
	var out: Array[Stroke] = []
	var size := 52.0
	var y := 60.0
	while out.size() < count:
		var x := 60.0
		while x < page.x - 500.0 and out.size() < count:
			var word := WORDS.split(" ")[rng.randi() % 24]
			var made := write(word, Vector2(x, y), size)
			out.append_array(made)
			x += word.length() * size * 1.15 + size * 0.5
		y += size * 1.35
		if y > page.y - 80.0:
			y = 60.0 + rng.randf_range(0, 40) # 넘치면 겹쳐 쓴다
	return out.slice(0, count)

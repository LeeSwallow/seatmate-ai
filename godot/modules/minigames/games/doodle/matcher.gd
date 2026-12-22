extends RefCounted
## 낙서를 본보기와 견준다. AI 모델을 쓰지 않는다.
## 그림을 같은 크기로 맞추고 고르게 점을 찍은 다음, 양쪽에서 서로 가장 가까운 점까지의 거리를 잰다(chamfer).
## 점마다 선의 방향도 가지고 있어서 자리는 가깝지만 방향이 다른 점은 멀다고 친다. 획의 차례와 수는 상관없다.
## 점무늬로 획의 차례를 무시하는 생각은 $P 인식기(Vatavu, Anthony, Wobbrock, 2012)에서 배웠고, 재는 방법과 코드는 따로 만들었다.

const POINTS := 44
const TURN := 0.30 # 방향이 직각으로 다르면 이만큼 떨어진 것으로 친다(그림 크기가 1)
const FAR := 0.35 # 이보다 먼 점은 모두 같게 친다. 한 획만 엉뚱해도 전체를 망치지 않게
const SHAPE := 0.03 # 가로세로 비율이 다를 때의 벌점

var words: Array = [] # [{id, name, group, forms: [{x, y, a, b, wide}]}]


## 크기 1에 맞추고 점을 고르게 찍는다. a, b는 방향(두 배 각의 cos, sin이라 앞뒤가 같다)
static func dots(strokes: Array) -> Dictionary:
	var low := Vector2(INF, INF)
	var high := -low
	var length := 0.0
	for s: PackedVector2Array in strokes:
		for i in s.size():
			low = low.min(s[i])
			high = high.max(s[i])
			if i > 0:
				length += s[i].distance_to(s[i - 1])
	var box := high - low
	var big := maxf(box.x, box.y)
	if length < 1.0 or big < 1.0:
		return {}
	var middle := (low + high) / 2.0
	var gap := length / POINTS
	var out := {x = PackedFloat32Array(), y = PackedFloat32Array(), a = PackedFloat32Array(), b = PackedFloat32Array(), wide = clampf(log(maxf(box.x, big * 0.05) / maxf(box.y, big * 0.05)), -1.6, 1.6)}
	var left := gap / 2.0
	for s: PackedVector2Array in strokes:
		if s.size() == 1 or (s.size() == 2 and s[0].distance_to(s[1]) < big * 0.02): # 콕 찍은 점
			_put(out, (s[0] - middle) / big, 0.0, 0.0)
			continue
		for i in range(1, s.size()):
			var step := s[i] - s[i - 1]
			var far := step.length()
			if far <= 0.0:
				continue
			var turn := step.angle() * 2.0
			while left <= far:
				_put(out, (s[i - 1] + step * (left / far) - middle) / big, cos(turn), sin(turn))
				left += gap
			left -= far
	return out


static func _put(out: Dictionary, p: Vector2, a: float, b: float) -> void:
	out.x.append(p.x)
	out.y.append(p.y)
	out.a.append(a)
	out.b.append(b)


## 얼마나 다른지. 0이면 똑같다. worst를 넘을 것이 뻔하면 거기서 멈춘다
static func apart(p: Dictionary, q: Dictionary, worst := INF) -> float:
	var n: int = p.x.size()
	var m: int = q.x.size()
	if n == 0 or m == 0:
		return INF
	var px: PackedFloat32Array = p.x
	var py: PackedFloat32Array = p.y
	var pa: PackedFloat32Array = p.a
	var pb: PackedFloat32Array = p.b
	var qx: PackedFloat32Array = q.x
	var qy: PackedFloat32Array = q.y
	var qa: PackedFloat32Array = q.a
	var qb: PackedFloat32Array = q.b
	var near := PackedFloat32Array()
	near.resize(m)
	near.fill(FAR)
	var sum := absf(p.wide - q.wide) * SHAPE * 2.0
	var limit := worst * 2.0
	for i in n:
		var x := px[i]
		var y := py[i]
		var a := pa[i]
		var b := pb[i]
		var best := FAR
		for j in m:
			var dx := qx[j] - x
			var dy := qy[j] - y
			var d := sqrt(dx * dx + dy * dy)
			if d < FAR:
				d += TURN * 0.5 * (1.0 - a * qa[j] - b * qb[j]) if (a != 0.0 or b != 0.0) and (qa[j] != 0.0 or qb[j] != 0.0) else 0.0
				if d < best:
					best = d
				if d < near[j]:
					near[j] = d
		sum += best / n
		if sum > limit:
			return INF
	for j in m:
		sum += near[j] / m
	return sum / 2.0


# ---------- 본보기 ----------
func open(path: String) -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	for w: Dictionary in data.words:
		var one := {id = w.id, name = w.name, group = int(w.group), strokes = [], forms = []}
		for f: Array in w.forms:
			var strokes := f.map(stroke_of)
			one.strokes.append(strokes)
			one.forms.append(dots(strokes))
		words.append(one)


## "c 50 50 20" 같은 글을 점의 줄로 바꾼다
static func stroke_of(text: String) -> PackedVector2Array:
	var v := text.substr(2).split_floats(" ", false)
	var out := PackedVector2Array()
	match text[0]:
		"c", "e", "a":
			var rx := v[2]
			var ry := v[2] if text[0] == "c" else v[3]
			var from := deg_to_rad(v[4]) if text[0] == "a" else -PI / 2.0
			var to := deg_to_rad(v[5]) if text[0] == "a" else from + TAU
			var n := maxi(6, ceili(absf(to - from) * maxf(rx, ry) / 4.0))
			for i in n + 1:
				var t := lerpf(from, to, i / float(n))
				out.append(Vector2(v[0] + cos(t) * rx, v[1] + sin(t) * ry))
		_:
			var raw := PackedVector2Array()
			for i in range(0, v.size() - 1, 2):
				raw.append(Vector2(v[i], v[i + 1]))
			if text[0] == "l":
				return raw
			for i in raw.size() - 1: # 점들을 지나는 부드러운 선
				for k in 8:
					out.append(raw[i].cubic_interpolate(raw[i + 1], raw[maxi(0, i - 1)], raw[mini(raw.size() - 1, i + 2)], k / 8.0))
			out.append(raw[raw.size() - 1])
	return out


## 닮은 차례로 [{word, far}]. pool은 words의 일부
static func rank(strokes: Array, pool: Array) -> Array:
	var mine := dots(strokes)
	var out := []
	for w: Dictionary in pool:
		out.append({word = w, far = distance(mine, w)})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.far < b.far)
	return out


static func distance(mine: Dictionary, word: Dictionary) -> float:
	var best := INF
	if not mine.is_empty():
		for f: Dictionary in word.forms:
			best = minf(best, apart(mine, f, best))
	return best

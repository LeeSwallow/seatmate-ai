extends RefCounted
## 획의 계산. 떨림 고르기, 곡선 잇기, 점 줄이기, 굵기, 그릴 모양 만들기, 지우개와 올가미 판정.
## 여러 스레드에서 함께 부르므로 밖의 값을 바꾸지 않는다.

const Stroke := preload("stroke.gd")
const Shapes := preload("shapes.gd")

## 곡선을 나누고 점을 줄일 때 생기는 어긋남의 한도(0.1mm 단위). 8배로 키워도 1/3 픽셀을 넘지 않는다.
const CURVE_ERROR := 0.05
const TRIM_ERROR := 0.10
const SAME_MOMENT := 5 # 0.5ms 안에 온 점들은 한 프레임에 몰려 들어온 것이라 시간을 믿지 않는다
const PASSES := 3
const REACH := 1.3 # 화면 픽셀의 이 배수를 움직일 때까지 점을 모은다
const CHUNK := 48 # 줄이기를 나눠서 하는 크기. 긴 획도 점 수에 비례하는 시간에 끝난다

static var pens: Array[Dictionary] = []
static var ink_colors: Array = ["#1d2430"]
static var marker_colors: Array = ["#ffe45c"]


## data/pens.json을 읽는다. 파일이 잘못되면 볼펜 하나만 쓴다.
static func _static_init() -> void:
	var dir := (new() as RefCounted).get_script().resource_path.get_base_dir() as String
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("../data/pens.json").simplify_path()))
	if raw is Dictionary and raw.get("pens") is Array and raw.pens.size() == 4:
		pens.assign(raw.pens)
		ink_colors = raw.get("ink_colors", ink_colors)
		marker_colors = raw.get("marker_colors", marker_colors)
	else:
		push_error("data/pens.json을 읽지 못해 볼펜 하나만 씁니다.")
		pens = [{"tool": 0, "name": "볼펜", "widths": [3, 4.5, 7], "thin": 0.82, "gain": 0.3, "curve": 1.0, "speed": 0.0, "taper": 0, "alpha": 1.0, "alpha_gain": 0.0, "tilt": 0.0}]


static func pen(tool: int) -> Dictionary:
	return pens[clampi(tool, 0, pens.size() - 1)]


## 화면 픽셀 하나를 넘지 않게 움직인 점들을 하나로 모은다. 천천히 쓸 때 생기는 계단이 여기서 없어진다.
## 처음과 끝은 그대로 둔다. 앞에서부터 차례로 모으므로 쓰는 중에 이어서 부를 수 있다.
## 결과: [점, 굵기]
static func gather(raw: PackedVector2Array, w: PackedVector2Array, reach: float) -> Array[PackedVector2Array]:
	var n := raw.size()
	if n < 3:
		return [raw, w]
	var pts := PackedVector2Array([raw[0]])
	var out := PackedVector2Array([w[0]])
	var last := raw[0]
	var sum := Vector2.ZERO
	var heavy := Vector2.ZERO
	var count := 0
	var reach2 := reach * reach
	for i in range(1, n - 1):
		sum += raw[i]
		heavy += w[i]
		count += 1
		if raw[i].distance_squared_to(last) >= reach2:
			last = raw[i]
			pts.append(sum / count)
			out.append(heavy / count)
			sum = Vector2.ZERO
			heavy = Vector2.ZERO
			count = 0
	pts.append(raw[n - 1])
	out.append(w[n - 1])
	return [pts, out]


## 떨림을 고른 점. 앞뒤 세 점까지만 보므로 쓰는 중에 굳은 부분은 다 쓴 뒤에도 바뀌지 않는다.
static func smooth(raw: PackedVector2Array, limit: float) -> PackedVector2Array:
	var n := raw.size()
	var cur := raw.duplicate()
	if n < 3:
		return cur
	var limit2 := limit * limit
	for _pass in PASSES:
		var before := cur[0]
		for i in range(1, n - 1):
			var here := cur[i]
			var shift := (before + here + here + cur[i + 1]) * 0.25 - raw[i]
			var far := shift.length_squared()
			if far > limit2:
				shift *= limit / sqrt(far)
			before = here
			cur[i] = raw[i] + shift
	return cur


## 점마다의 굵기(반지름)와 진하기. x가 반지름, y가 진하기다.
static func weights(s: Stroke, pts: PackedVector2Array, size: float, whole := true) -> PackedVector2Array:
	var p := pen(s.tool)
	var n := pts.size()
	var out := PackedVector2Array()
	out.resize(n)
	var half := s.width * size * 0.5
	var speed: float = p.speed
	var leaning := s.tilt.size() == n
	var pressed := s.pressure.size() == n
	if not pressed and speed <= 0.0:
		out.fill(weigh(p, half, 0.6, 0.0))
		return out
	var timed := s.gaps.size() == n
	var force := s.pressure[0] if pressed else 0.62
	var moved := 0.0
	for i in n:
		if pressed:
			force = lerpf(force, s.pressure[i], 0.5)
		elif timed and i > 0:
			moved += pts[i].distance_to(pts[i - 1]) / size
			if s.gaps[i] >= SAME_MOMENT:
				force = by_speed(force, moved, s.gaps[i], speed)
				moved = 0.0
		out[i] = weigh(p, half, force, s.tilt[i].length() if leaning else 0.0)
	# 필압이 없을 때만 처음과 끝을 가늘게 뺀다
	var taper: float = p.taper
	if whole and not pressed and taper > 0.0 and n > 3:
		var walked := 0.0
		for i in n:
			if i > 0:
				walked += pts[i].distance_to(pts[i - 1])
			if walked > taper:
				break
			out[i].x *= 0.45 + 0.55 * walked / taper
		walked = 0.0
		for i in range(n - 1, -1, -1):
			if i < n - 1:
				walked += pts[i].distance_to(pts[i + 1])
			if walked > taper:
				break
			out[i].x *= 0.3 + 0.7 * walked / taper
	return out


static func weigh(p: Dictionary, half: float, force: float, lean: float) -> Vector2:
	var r: float = half * (p.thin + p.gain * pow(force, p.curve))
	var a: float = p.alpha + p.alpha_gain * force
	if p.tilt > 0.0 and lean > 0.35: # 연필은 눕히면 넓고 옅게 칠해진다
		r *= 1.0 + p.tilt * (minf(lean, 1.0) - 0.35)
		a *= 1.0 - 0.5 * (minf(lean, 1.0) - 0.35)
	return Vector2(r, a)


## 필압이 없으면 빠를수록 가늘게 한다. 거리는 0.1mm, 시간은 0.1ms다.
static func by_speed(force: float, moved: float, gap: float, speed: float) -> float:
	return lerpf(force, clampf(0.72 - moved / maxf(gap, 1.0) * speed * 4.0, 0.16, 0.72), 0.22)


## 고른 점을 부드러운 곡선으로 잇는다. 결과의 z는 반지름, w는 진하기다.
## first..last 사이만 만들 수도 있다. 이때도 앞뒤 점을 보고 방향을 정하므로 나눠 만들어도 이어진다.
static func bend(p: PackedVector2Array, w: PackedVector2Array, first := 0, last := -1) -> PackedVector4Array:
	var n := p.size()
	var out := PackedVector4Array()
	if n == 0:
		return out
	if last < 0:
		last = n - 1
	out.append(Vector4(p[first].x, p[first].y, w[first].x, w[first].y))
	if first >= last:
		return out
	var from := p[first]
	var step := p[first + 1] - from
	var length := step.length()
	var dir := step / length if length > 0.0 else Vector2.ZERO
	var leave := dir
	if first > 0:
		step = from - p[first - 1]
		leave = _tangent(step.normalized(), step.length(), dir, length)
	for i in range(first, last):
		var to := p[i + 1]
		var next_dir := dir
		var next_length := 0.0
		var arrive := dir
		var next_leave := dir
		if i + 2 < n:
			step = p[i + 2] - to
			next_length = step.length()
			next_dir = step / next_length if next_length > 0.0 else dir
			next_leave = next_dir
			if dir.dot(next_dir) > 0.1: # 꺾인 곳은 모서리로 남긴다
				var both := length + next_length
				if both > 0.0:
					arrive = (dir * next_length + next_dir * length) / both
				next_leave = arrive
		if length > 0.0:
			var third := length / 3.0
			var b1 := from + leave * third
			var b2 := to - arrive * third
			# 왕의 공식: 이만큼 나누면 곡선과 CURVE_ERROR 안에서 맞는다
			var bulge := maxf((from - b1 - b1 + b2).length_squared(), (b1 - b2 - b2 + to).length_squared())
			var parts := clampi(ceili(sqrt(0.75 * sqrt(bulge) / CURVE_ERROR)), 1, 24)
			if parts > 1:
				var w0 := w[i]
				var w1 := w[i + 1]
				for k in range(1, parts):
					var t := float(k) / parts
					var q := from.bezier_interpolate(b1, b2, to, t)
					var m := w0.lerp(w1, t)
					out.append(Vector4(q.x, q.y, m.x, m.y))
		out.append(Vector4(to.x, to.y, w[i + 1].x, w[i + 1].y))
		from = to
		dir = next_dir
		length = next_length
		leave = next_leave
	return out


static func _tangent(a: Vector2, a_length: float, b: Vector2, b_length: float) -> Vector2:
	var both := a_length + b_length
	return (a * b_length + b * a_length) / both if a.dot(b) > 0.1 and both > 0.0 else b


## 어긋남이 limit을 넘지 않는 만큼만 점을 뺀다(더글러스-포이커). 굵기의 차이도 거리로 친다.
static func trim(q: PackedVector4Array, limit: float) -> PackedVector4Array:
	var n := q.size()
	if n < 3:
		return q
	var out := PackedVector4Array()
	out.append(q[0])
	var limit2 := limit * limit
	var stack := PackedInt32Array()
	var start := 0
	while start < n - 1:
		var stop := mini(start + CHUNK, n - 1)
		stack.append(stop)
		var a := start
		while not stack.is_empty():
			var b := stack[-1]
			var worst := 0.0
			var at := -1
			if b - a > 1:
				var qa := q[a]
				var qb := q[b]
				var ab := Vector2(qb.x - qa.x, qb.y - qa.y)
				var inv := ab.length_squared()
				inv = 1.0 / inv if inv > 0.0 else 0.0
				var ax := qa.x
				var ay := qa.y
				for i in range(a + 1, b):
					var c := q[i]
					var cx := c.x - ax
					var cy := c.y - ay
					var t := clampf((cx * ab.x + cy * ab.y) * inv, 0.0, 1.0)
					cx -= ab.x * t
					cy -= ab.y * t
					var far := cx * cx + cy * cy
					var thick := c.z - qa.z - (qb.z - qa.z) * t
					thick *= thick
					if thick > far:
						far = thick
					if far > worst:
						worst = far
						at = i
			if worst > limit2:
				stack.append(at)
			else:
				out.append(q[b])
				a = b
				stack.remove_at(stack.size() - 1)
		start = stop
	return out


## 화면에 그릴 선과 모양을 채운다. raw 점은 건드리지 않는다.
static func build(s: Stroke) -> void:
	var size := scale_of(s.xf)
	var path: PackedVector4Array
	if s.fit.is_empty():
		path = curve(s, size)
	else:
		path = shape_path(s, size)
	_finish(s, path)


static func scale_of(xf: Transform2D) -> float:
	return 1.0 if xf == Transform2D.IDENTITY else sqrt(absf(xf.determinant()))


static func curve(s: Stroke, size: float, whole := true) -> PackedVector4Array:
	var raw := s.points if s.xf == Transform2D.IDENTITY else s.xf * s.points
	var fine := grain_of(s, size)
	var few := gather(raw, weights(s, raw, size, whole), fine * REACH)
	return trim(bend(smooth(few[0], fine), few[1]), TRIM_ERROR)


static func grain_of(s: Stroke, size: float) -> float:
	return clampf(s.grain, 0.3, 4.0) * size


static func shape_path(s: Stroke, size: float) -> PackedVector4Array:
	var outline := s.xf * Shapes.outline(s.fit)
	var p := pen(s.tool)
	var r: float = s.width * size * 0.5 * (p.thin + p.gain * 0.6)
	var a: float = p.alpha + p.alpha_gain * 0.6
	var out := PackedVector4Array()
	for v in outline:
		out.append(Vector4(v.x, v.y, r, a))
	return trim(out, TRIM_ERROR)


static func _finish(s: Stroke, path: PackedVector4Array) -> void:
	var n := path.size()
	var line := PackedVector2Array()
	var radii := PackedFloat32Array()
	line.resize(n)
	radii.resize(n)
	var low := Vector2(INF, INF)
	var high := Vector2(-INF, -INF)
	var wide := 0.0
	for i in n:
		var v := path[i]
		var p := Vector2(v.x, v.y)
		line[i] = p
		radii[i] = v.z
		low = low.min(p)
		high = high.max(p)
		if v.z > wide:
			wide = v.z
	s.line = line
	s.radii = radii
	s.box = Rect2(low, high - low).grow(wide) if n > 0 else Rect2()
	var m := strip(path, s.color, s.tool)
	s.mesh_points = m[0]
	s.mesh_uv = m[1]
	s.mesh_shape = m[2]
	s.mesh_colors = m[3]


## 길을 띠 모양 삼각형으로 바꾼다. 처음과 끝 점을 한 번씩 더 넣어, 여러 획을 그대로 이어 붙이면
## 넓이 없는 삼각형으로 끊어진다. 번호표(index)가 필요 없다.
## uv는 붓 끝에서의 자리(-1..1), shape는 (벌릴 방향 x, y, 반지름, 도구)다. 실제로 벌리는 일은 셰이더가 한다.
static func strip(path: PackedVector4Array, color: Color, tool: int, head := true, tail := true) -> Array:
	var n := path.size()
	if n == 0:
		return [PackedVector2Array(), PackedVector2Array(), PackedFloat32Array(), PackedColorArray()]
	var kind := float(tool)
	var marker := tool == Stroke.Tool.MARKER
	# 꺾인 곳을 먼저 센다. 꺾인 곳은 둥근 끝 두 개로 잇는다
	var dirs := PackedVector2Array()
	dirs.resize(n)
	var splits := 0
	var was := Vector2.ZERO
	for i in n - 1:
		var d := Vector2(path[i + 1].x - path[i].x, path[i + 1].y - path[i].y).normalized()
		dirs[i] = d
		if i > 0 and not marker and was.dot(d) < 0.2:
			splits += 1
		was = d
	dirs[n - 1] = dirs[n - 2] if n > 1 else Vector2.RIGHT
	if n == 1:
		dirs[0] = Vector2.RIGHT
	var total := 2 * (n + splits * 3 + int(head) + int(tail)) + 2
	var pts := PackedVector2Array()
	var uv := PackedVector2Array()
	var shape := PackedVector4Array()
	var colors := PackedColorArray()
	pts.resize(total)
	uv.resize(total)
	shape.resize(total)
	colors.resize(total)
	colors.fill(Color(color, path[0].w))
	var soft := tool == Stroke.Tool.PENCIL
	var up := Vector2(0, 1)
	var down := Vector2(0, -1)
	var v := 1
	var first := path[0]
	if head:
		_pair(pts, uv, shape, v, first, dirs[0], -1.0, kind)
		v += 2
	was = dirs[0]
	for i in n:
		var q := path[i]
		var d := dirs[i]
		var arm := Vector2(-d.y, d.x)
		var dot := was.dot(d)
		if i > 0 and dot < 0.2 and not marker:
			_pair(pts, uv, shape, v, q, was, 0.0, kind)
			_pair(pts, uv, shape, v + 2, q, was, 1.0, kind)
			_pair(pts, uv, shape, v + 4, q, d, -1.0, kind)
			v += 6
		elif dot < 0.999:
			var mid := arm + Vector2(-was.y, was.x)
			arm = mid * (2.0 / maxf(mid.length_squared(), 0.7)) # 꺾임에 맞춰 늘인 길이
		var c := Vector2(q.x, q.y)
		pts[v] = c
		pts[v + 1] = c
		uv[v] = up
		uv[v + 1] = down
		shape[v] = Vector4(arm.x, arm.y, q.z, kind)
		shape[v + 1] = Vector4(-arm.x, -arm.y, q.z, kind)
		if soft:
			var tone := Color(color, q.w)
			colors[v] = tone
			colors[v + 1] = tone
		v += 2
		was = d
	if tail:
		_pair(pts, uv, shape, v, path[n - 1], was, 1.0, kind)
		if soft:
			colors[v] = Color(color, path[n - 1].w)
			colors[v + 1] = colors[v]
		v += 2
	pts[0] = pts[1]
	uv[0] = uv[1]
	shape[0] = shape[1]
	pts[v] = pts[v - 1]
	uv[v] = uv[v - 1]
	shape[v] = shape[v - 1]
	return [pts, uv, shape.to_byte_array().to_float32_array(), colors]


## 끝이나 모서리에 놓는 두 점. 둥근 모양은 셰이더가 깎는다.
static func _pair(pts: PackedVector2Array, uv: PackedVector2Array, shape: PackedVector4Array, v: int, q: Vector4, d: Vector2, along: float, kind: float) -> void:
	var c := Vector2(q.x, q.y)
	var side := Vector2(-d.y, d.x)
	var a := d * along + side
	var b := d * along - side
	pts[v] = c
	pts[v + 1] = c
	uv[v] = Vector2(along, 1)
	uv[v + 1] = Vector2(along, -1)
	shape[v] = Vector4(a.x, a.y, q.z, kind)
	shape[v + 1] = Vector4(b.x, b.y, q.z, kind)


## 획의 가운데 선에서 가장 가까운 거리. 획의 반지름은 뺀 값이다.
static func distance(s: Stroke, p: Vector2) -> float:
	var best := INF
	var line := s.line
	if line.size() == 1:
		return maxf(line[0].distance_to(p) - s.radii[0], 0.0)
	for i in line.size() - 1:
		var near := Geometry2D.get_closest_point_to_segment(p, line[i], line[i + 1])
		best = minf(best, near.distance_to(p) - maxf(s.radii[i], s.radii[i + 1]))
	return maxf(best, 0.0)


## 지우개가 a에서 b로 지나갈 때 획에 닿는가.
static func touches(s: Stroke, a: Vector2, b: Vector2, reach: float) -> bool:
	if not s.box.grow(reach).intersects(Rect2(a, Vector2.ZERO).expand(b).grow(0.01)):
		return false
	var line := s.line
	if line.size() == 1:
		return Geometry2D.get_closest_point_to_segment(line[0], a, b).distance_to(line[0]) <= reach + s.radii[0]
	for i in line.size() - 1:
		var two := Geometry2D.get_closest_points_between_segments(line[i], line[i + 1], a, b)
		if two[0].distance_to(two[1]) <= reach + maxf(s.radii[i], s.radii[i + 1]):
			return true
	return false


## 선분 p-q에서 지우개 자리(a-b를 잇는 둥근 띠)에 드는 구간. 없으면 (1, 0).
## 띠는 볼록하므로 구간은 하나뿐이다. 두 원과 가운데 네모의 구간을 합치면 정확하다.
static func covered(p: Vector2, q: Vector2, a: Vector2, b: Vector2, reach: float) -> Vector2:
	var low := INF
	var high := -INF
	var d := q - p
	var dd := d.length_squared()
	for c: Vector2 in ([a] if a == b else [a, b]):
		var m := p - c
		var over := m.length_squared() - reach * reach
		if dd == 0.0:
			if over <= 0.0:
				low = 0.0
				high = 1.0
			continue
		var half := m.dot(d)
		var root := half * half - dd * over
		if root < 0.0:
			continue
		root = sqrt(root)
		low = minf(low, (-half - root) / dd)
		high = maxf(high, (-half + root) / dd)
	if a != b:
		var axis := b - a
		var length := axis.length()
		axis /= length
		var span := _slab((p - a).dot(axis), d.dot(axis), 0.0, length)
		var cross := _slab((p - a).dot(axis.orthogonal()), d.dot(axis.orthogonal()), -reach, reach)
		var from := maxf(span.x, cross.x)
		var to := minf(span.y, cross.y)
		if from <= to:
			low = minf(low, from)
			high = maxf(high, to)
	low = maxf(low, 0.0)
	high = minf(high, 1.0)
	return Vector2(low, high) if low <= high else Vector2(1, 0)


static func _slab(at: float, speed: float, low: float, high: float) -> Vector2:
	if is_zero_approx(speed):
		return Vector2(-INF, INF) if at >= low and at <= high else Vector2(1, 0)
	var t0 := (low - at) / speed
	var t1 := (high - at) / speed
	return Vector2(minf(t0, t1), maxf(t0, t1))


## 지우개가 지나간 자리만 지운다. 닿지 않았으면 null, 닿았으면 남은 조각(없을 수도 있다)을 돌려준다.
## 남은 점은 원래 값 그대로이고, 잘린 자리에만 사이값 점이 하나씩 생긴다.
static func split(s: Stroke, a: Vector2, b: Vector2, reach: float) -> Variant:
	if not touches(s, a, b, reach):
		return null
	var src := s if s.fit.is_empty() else _hand_drawn(s)
	var pts := src.xf * src.points
	var n := pts.size()
	var wide := reach + s.width * scale_of(s.xf) * 0.5 * (pen(s.tool).thin as float)
	var pieces: Array[Stroke] = []
	if n == 1:
		return pieces
	var piece: Stroke = null
	var cut_any := false
	for i in n - 1:
		var span := covered(pts[i], pts[i + 1], a, b, wide)
		var hit := span.x <= span.y
		cut_any = cut_any or hit
		if not hit:
			if piece == null:
				piece = _piece(src)
				_put(piece, src, i, 0.0)
			_put(piece, src, i + 1, 0.0)
			continue
		if span.x > 0.0:
			if piece == null:
				piece = _piece(src)
				_put(piece, src, i, 0.0)
			_put(piece, src, i, span.x)
		if piece != null:
			pieces.append(piece)
			piece = null
		if span.y < 1.0:
			piece = _piece(src)
			_put(piece, src, i, span.y)
			_put(piece, src, i + 1, 0.0)
	if piece != null:
		pieces.append(piece)
	if not cut_any:
		return null
	return pieces.filter(func(x: Stroke) -> bool: return x.points.size() > 1)


## 다듬은 도형은 지우기 전에 점으로 풀어 준다.
static func _hand_drawn(s: Stroke) -> Stroke:
	var out := s.copy() as Stroke
	var outline := Shapes.outline(s.fit)
	var pts := PackedVector2Array()
	for i in outline.size() - 1:
		var steps := maxi(1, ceili(outline[i].distance_to(outline[i + 1]) / 20.0))
		for k in steps:
			pts.append(Stroke.snap(outline[i].lerp(outline[i + 1], float(k) / steps)))
	pts.append(Stroke.snap(outline[-1]))
	out.points = pts
	out.fit = {}
	out.pressure = PackedFloat32Array()
	out.gaps = PackedInt32Array()
	out.tilt = PackedVector2Array()
	return out


static func _piece(s: Stroke) -> Stroke:
	var out := Stroke.new()
	for key: StringName in [&"order", &"tool", &"color", &"width", &"grain", &"started", &"xf"]:
		out.set(key, s.get(key))
	out.extra = s.extra.duplicate(true)
	return out


static func _put(to: Stroke, s: Stroke, i: int, t: float) -> void:
	var j := i + 1 if t > 0.0 else i
	to.points.append(s.points[i] if t == 0.0 else Stroke.snap(s.points[i].lerp(s.points[j], t)))
	if not s.pressure.is_empty():
		to.pressure.append(lerpf(s.pressure[i], s.pressure[j], t))
	if not s.gaps.is_empty():
		to.gaps.append(0 if to.gaps.is_empty() else (s.gaps[i] if t == 0.0 else int(s.gaps[j] * t)))
	if not s.tilt.is_empty():
		to.tilt.append(s.tilt[i].lerp(s.tilt[j], t))


## 올가미 안에 든 비율.
static func inside(s: Stroke, loop: PackedVector2Array) -> float:
	var n := s.line.size()
	if n == 0:
		return 0.0
	var hit := 0
	for p in s.line:
		if Geometry2D.is_point_in_polygon(p, loop):
			hit += 1
	return float(hit) / n

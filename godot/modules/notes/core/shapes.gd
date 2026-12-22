extends RefCounted
## 손으로 그린 획을 직선, 네모, 세모, 원으로 알아본다. 확실하지 않으면 빈 값을 돌려준다.

const SAMPLES := 64


## 도형의 둘레. 닫힌 도형은 처음 점을 끝에 한 번 더 넣는다.
static func outline(fit: Dictionary) -> PackedVector2Array:
	var out := PackedVector2Array()
	match fit.get("kind", ""):
		"line", "poly":
			for v: Array in fit.points:
				out.append(Vector2(v[0], v[1]))
			if fit.kind == "poly":
				out.append(out[0])
		"ellipse":
			var c := Vector2(fit.center[0], fit.center[1])
			var r := Vector2(fit.radius[0], fit.radius[1])
			var turn: float = fit.angle
			# 반지름이 r인 원을 n각형으로 그리면 r(1-cos(pi/n))만큼 어긋난다
			var steps := clampi(ceili(PI / acos(1.0 - minf(0.05 / maxf(r.x, r.y), 0.5))), 16, 180)
			for i in steps + 1:
				out.append(c + (Vector2.from_angle(TAU * i / steps) * r).rotated(turn))
	return out


static func recognize(raw: PackedVector2Array) -> Dictionary:
	if raw.size() < 3:
		return {}
	var total := 0.0
	for i in raw.size() - 1:
		total += raw[i].distance_to(raw[i + 1])
	if total < 40.0: # 4mm보다 짧은 획은 글씨일 때가 많다
		return {}
	var p := even(raw, total, SAMPLES)
	var gap := p[0].distance_to(p[-1])
	if gap > total * 0.9:
		return _line(p)
	if gap > total * 0.16:
		return {}
	return _closed(p, total)


static func even(raw: PackedVector2Array, total: float, count: int) -> PackedVector2Array:
	var out := PackedVector2Array([raw[0]])
	var step := total / (count - 1)
	var need := step
	for i in raw.size() - 1:
		var length := raw[i].distance_to(raw[i + 1])
		var at := 0.0
		while length - at >= need and out.size() < count - 1:
			at += need
			need = step
			out.append(raw[i].lerp(raw[i + 1], at / length))
		need -= length - at
	out.append(raw[-1])
	return out


static func _line(p: PackedVector2Array) -> Dictionary:
	var a := p[0]
	var b := p[-1]
	var worst := 0.0
	for v in p:
		worst = maxf(worst, v.distance_to(Geometry2D.get_closest_point_to_segment(v, a, b)))
	if worst > a.distance_to(b) * 0.05:
		return {}
	return line(a, b, true)


## snapped이면 가로, 세로, 45도에 가까울 때 꼭 맞춘다.
static func line(a: Vector2, b: Vector2, snapped := false) -> Dictionary:
	if snapped:
		var d := b - a
		var near := snappedf(d.angle(), PI / 4)
		if absf(angle_difference(d.angle(), near)) < deg_to_rad(4):
			b = a + Vector2.from_angle(near) * d.length()
	return {"kind": "line", "points": [[a.x, a.y], [b.x, b.y]]}


static func _closed(p: PackedVector2Array, total: float) -> Dictionary:
	var center := Vector2.ZERO
	for v in p:
		center += v
	center /= p.size()
	var corners := _corners(p, total)
	var ring := _ellipse(p, center)
	if corners.size() == 4:
		var box := _box(corners)
		if not box.is_empty() and (ring.is_empty() or _miss(p, outline(box)) <= _miss(p, outline(ring))):
			return box
	if corners.size() == 3 and (ring.is_empty() or _miss(p, outline(_poly(corners))) < _miss(p, outline(ring))):
		return _poly(corners)
	return ring


static func _poly(corners: PackedVector2Array) -> Dictionary:
	return {"kind": "poly", "points": Array(corners).map(func(v: Vector2) -> Array: return [v.x, v.y])}


## 닫힌 획의 모서리. 가장 먼 두 점에서 시작해 벗어난 점을 더해 간다.
static func _corners(p: PackedVector2Array, total: float) -> PackedVector2Array:
	var n := p.size() - 1
	var far := 0
	for i in n:
		if p[0].distance_squared_to(p[i]) > p[0].distance_squared_to(p[far]):
			far = i
	var first := far # 시작점은 모서리가 아닐 수 있으니 가장 먼 점에서 다시 잰다
	var second := 0
	for i in n:
		if p[first].distance_squared_to(p[i]) > p[first].distance_squared_to(p[second]):
			second = i
	var marks: Array[int] = [mini(first, second), maxi(first, second)]
	var limit := total * 0.045
	var grew := true
	while grew and marks.size() < 7:
		grew = false
		for m in marks.size():
			var a := marks[m]
			var b := marks[(m + 1) % marks.size()]
			var worst := limit
			var at := -1
			var i := (a + 1) % n
			while i != b:
				var d := p[i].distance_to(Geometry2D.get_closest_point_to_segment(p[i], p[a], p[b]))
				if d > worst:
					worst = d
					at = i
				i = (i + 1) % n
			if at >= 0:
				marks.append(at)
				marks.sort()
				grew = true
				break
	var out := PackedVector2Array()
	for m in marks:
		out.append(p[m])
	return out


static func _box(c: PackedVector2Array) -> Dictionary:
	var angle := 0.0
	for i in 4:
		var a := (c[(i + 1) % 4] - c[i]).normalized()
		var b := (c[(i + 2) % 4] - c[(i + 1) % 4]).normalized()
		if absf(a.dot(b)) > sin(deg_to_rad(20)):
			return {}
	# 네 변의 방향을 90도로 접어 평균을 낸다
	var fold := Vector2.ZERO
	for i in 4:
		var side := c[(i + 1) % 4] - c[i]
		fold += Vector2.from_angle(side.angle() * 4.0) * side.length()
	angle = fold.angle() / 4.0
	if absf(angle) < deg_to_rad(6):
		angle = 0.0
	var mid := (c[0] + c[1] + c[2] + c[3]) / 4.0
	var half := Vector2.ZERO
	for v in c:
		var q := (v - mid).rotated(-angle)
		half += q.abs() / 4.0
	if maxf(half.x, half.y) / maxf(minf(half.x, half.y), 0.01) < 1.08:
		half = Vector2.ONE * (half.x + half.y) * 0.5
	var out := PackedVector2Array()
	for s: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		out.append(mid + (s * half).rotated(angle))
	return _poly(out)


static func _ellipse(p: PackedVector2Array, center: Vector2) -> Dictionary:
	var xx := 0.0
	var yy := 0.0
	var xy := 0.0
	for v in p:
		var q := v - center
		xx += q.x * q.x
		yy += q.y * q.y
		xy += q.x * q.y
	var angle := 0.5 * atan2(2.0 * xy, xx - yy)
	var most := Vector2.ZERO
	var least := Vector2.ZERO
	for v in p:
		var q := (v - center).rotated(-angle)
		most = most.max(q)
		least = least.min(q)
	var r := (most - least) * 0.5
	if minf(r.x, r.y) < 8.0:
		return {}
	var mid := center + ((most + least) * 0.5).rotated(angle)
	if maxf(r.x, r.y) / minf(r.x, r.y) < 1.14:
		r = Vector2.ONE * (r.x + r.y) * 0.5
		angle = 0.0
	elif absf(sin(2.0 * angle)) < sin(deg_to_rad(16)): # 거의 똑바로 선 타원은 바로 세운다
		var turned := roundi(angle / (PI / 2)) % 2 != 0
		angle = 0.0
		if turned:
			r = Vector2(r.y, r.x)
	var out := {"kind": "ellipse", "center": [mid.x, mid.y], "radius": [r.x, r.y], "angle": angle}
	return out if _miss(p, outline(out)) < maxf(r.x, r.y) * 0.075 else {}


## 획의 점이 도형의 둘레에서 떨어진 거리의 평균.
static func _miss(p: PackedVector2Array, ring: PackedVector2Array) -> float:
	var sum := 0.0
	for v in p:
		var best := INF
		for i in ring.size() - 1:
			best = minf(best, v.distance_squared_to(Geometry2D.get_closest_point_to_segment(v, ring[i], ring[i + 1])))
		sum += sqrt(best)
	return sum / p.size()

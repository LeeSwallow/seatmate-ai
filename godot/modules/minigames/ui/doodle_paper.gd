extends Control
## 낙서 한 장. 저장해 둔 획(0~100의 정수)을 종이에 다시 그린다.

var doodle: Dictionary = {}: # {word, strokes: [[x, y, x, y, ...]]}
	set(v):
		doodle = v
		queue_redraw()


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	draw_rect(Rect2(Vector2(2, 3), size), Color(0.1, 0.12, 0.2, 0.14))
	draw_rect(Rect2(Vector2.ZERO, size), Color("#fffdf6"))
	var low := Vector2(INF, INF)
	var high := -low
	for s: Variant in doodle.get("strokes", []):
		for i in range(0, s.size() - 1, 2):
			low = low.min(Vector2(s[i], s[i + 1]))
			high = high.max(Vector2(s[i], s[i + 1]))
	if low.x == INF:
		return
	var box := (high - low).max(Vector2(8, 8))
	var k := minf((size.x * 0.82) / box.x, (size.y * 0.82) / box.y)
	var move := size / 2.0 - (low + high) / 2.0 * k
	for s: Variant in doodle.strokes:
		var line := PackedVector2Array()
		for i in range(0, s.size() - 1, 2):
			line.append(Vector2(s[i], s[i + 1]) * k + move)
		if line.size() > 1:
			draw_polyline(line, Color("#2b2a33"), maxf(1.2, size.x * 0.016), true)
		elif line:
			draw_circle(line[0], maxf(1.0, size.x * 0.014), Color("#2b2a33"), true, -1.0, true)

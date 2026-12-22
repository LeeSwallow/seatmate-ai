extends Control
## 상태 표시. 색을 못 가려도 알 수 있게 모양을 다르게 그린다: 체크, 느낌표, 멈춤, 줄.

const Look := preload("look.gd")

var kind := &"ok": ## ok 잘 됨 / wait 기다리는 중 / care 살펴볼 것 / stop 멈춤 / off 꺼 둠
	set(to):
		kind = to
		queue_redraw()


static func make(as_kind: StringName, side := 20.0) -> Control:
	var m := new()
	m.kind = as_kind
	m.custom_minimum_size = Vector2(side, side)
	m.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return m


func _draw() -> void:
	var s := minf(size.x, size.y)
	var at := (size - Vector2(s, s)) / 2.0
	var p := func(x: float, y: float) -> Vector2: return at + Vector2(x, y) * s
	var line := s * 0.11
	match kind:
		&"ok":
			var c := Look.color(self, &"good")
			draw_circle(p.call(0.5, 0.5), s * 0.5, Look.color(self, &"good_soft"), true, -1, true)
			draw_polyline([p.call(0.28, 0.52), p.call(0.44, 0.67), p.call(0.73, 0.35)], c, line, true)
		&"wait":
			var c := Look.color(self, &"accent")
			draw_arc(p.call(0.5, 0.5), s * 0.4, -PI * 0.5, PI * 1.0, 24, c, line, true)
		&"care":
			var c := Look.color(self, &"danger")
			draw_colored_polygon([p.call(0.5, 0.04), p.call(0.99, 0.93), p.call(0.01, 0.93)], Look.color(self, &"danger_soft"))
			draw_polyline([p.call(0.5, 0.06), p.call(0.98, 0.92), p.call(0.02, 0.92), p.call(0.5, 0.06)], c, line * 0.75, true)
			draw_line(p.call(0.5, 0.38), p.call(0.5, 0.62), c, line, true)
			draw_circle(p.call(0.5, 0.77), line * 0.62, c, true, -1, true)
		&"stop":
			var c := Look.color(self, &"danger")
			draw_circle(p.call(0.5, 0.5), s * 0.5, c, true, -1, true)
			draw_rect(Rect2(p.call(0.32, 0.32), Vector2(s, s) * 0.36), Look.color(self, &"surface"))
		_:
			var c := Look.color(self, &"outline")
			draw_arc(p.call(0.5, 0.5), s * 0.42, 0, TAU, 32, c, line * 0.75, true)
			draw_line(p.call(0.3, 0.5), p.call(0.7, 0.5), c, line * 0.9, true)

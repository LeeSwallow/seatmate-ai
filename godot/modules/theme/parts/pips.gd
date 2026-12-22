extends Control
## 예상한 집중 횟수와 실제로 한 횟수. 빈 동그라미는 남은 예상, 찬 것은 한 것, 네모는 예상을 넘긴 것이다.

const SEAT := preload("../theme_builder.gd").SEAT
const MAX := 8
var planned := 0
var spent := 0


func _init(plan := 0, done := 0) -> void:
	planned = plan
	spent = done
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	accessibility_name = "집중 %d회, 예상 %d회" % [spent, planned]


## 많아지면 동그라미 대신 수로 적는다
static func fits(plan: int, done: int) -> bool:
	return maxi(plan, done) <= MAX


func _get_minimum_size() -> Vector2:
	return Vector2(maxi(planned, spent) * 12 - 3, 12)


func _draw() -> void:
	for i in maxi(planned, spent):
		var at := Vector2(i * 12 + 4.5, size.y / 2.0)
		if i >= planned:
			draw_rect(Rect2(at - Vector2(3.6, 3.6), Vector2(7.2, 7.2)), get_theme_color("ochre_ink", SEAT))
		elif i < spent:
			draw_circle(at, 4.5, get_theme_color("accent", SEAT), true, -1.0, true)
		else:
			draw_circle(at, 3.7, get_theme_color("outline", SEAT), false, 1.6, true)

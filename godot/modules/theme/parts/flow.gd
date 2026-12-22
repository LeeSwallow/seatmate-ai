extends Container
## 칩을 늘어놓고 자리가 없으면 다음 줄로 보낸다. 기본 HFlowContainer는 말줄임 글을 0폭으로 눌러 버려 따로 둔다.

var gap := 8
var _height := 0.0


func _notification(what: int) -> void:
	if what == NOTIFICATION_SORT_CHILDREN:
		_place(true)


func _get_minimum_size() -> Vector2:
	var wide := 0.0
	for c in get_children():
		if c is Control and c.visible:
			wide = maxf(wide, minf(c.get_combined_minimum_size().x, 160.0))
	return Vector2(wide, _height)


func _place(apply: bool) -> void:
	var at := Vector2.ZERO
	var tall := 0.0
	var line: Array[Control] = []
	for c in get_children():
		if not (c is Control and c.visible):
			continue
		var want: Vector2 = c.get_combined_minimum_size()
		want.x = minf(want.x, size.x)
		if at.x > 0.0 and at.x + want.x > size.x + 0.5:
			at = Vector2(0, at.y + tall + gap)
			tall = 0.0
			line.clear()
		if apply:
			fit_child_in_rect(c, Rect2(at, want))
		line.append(c)
		tall = maxf(tall, want.y)
		for other in line: # 같은 줄은 가운데를 맞춘다
			if apply:
				other.position.y = at.y + (tall - other.size.y) / 2.0
		at.x += want.x + gap
	var total := at.y + tall
	if absf(total - _height) > 0.5:
		_height = total
		update_minimum_size()

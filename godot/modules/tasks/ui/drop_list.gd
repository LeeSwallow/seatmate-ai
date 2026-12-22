extends VBoxContainer
## 끌어 놓을 수 있는 목록. 놓일 자리에 줄을 긋는다. 받을지와 받은 뒤의 일은 부르는 쪽이 정한다.

const UI := preload("../../theme/ui.gd")

var allow := Callable() # (id) -> bool
var take := Callable() # (id, 앞에 놓을 카드의 id 또는 "end") -> void
var ordered := true # 날짜순처럼 차례가 정해진 목록이면 끈다
var _line := -1.0
var _over := false


func _init(on_take := Callable(), on_allow := Callable(), gap := 8) -> void:
	take = on_take
	allow = on_allow
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", gap)
	mouse_filter = Control.MOUSE_FILTER_PASS


func cards() -> Array:
	return get_children().filter(func(c: Node) -> bool: return "task" in c)


func _can_drop_data(at: Vector2, data: Variant) -> bool:
	return can_take(at, data)


func _drop_data(at: Vector2, data: Variant) -> void:
	drop(at, data)


func can_take(at: Vector2, data: Variant) -> bool:
	var yes: bool = data is Dictionary and data.get("kind") == "task" and take.is_valid() and (not allow.is_valid() or allow.call(data.id))
	if yes and not ordered and cards().any(func(c: Control) -> bool: return c.task.id == data.id):
		yes = false # 차례가 정해진 목록의 카드를 제자리에 놓을 일은 없다
	var line := -1.0
	if yes and ordered:
		var next := _after(at.y, data.id)
		if next:
			line = next.position.y - 5
		elif not cards().is_empty():
			line = cards()[-1].position.y + cards()[-1].size.y + 4
	if yes != _over or line != _line:
		_over = yes
		_line = line
		queue_redraw()
	set_process(yes)
	return yes


# 끄는 동안에는 나갔다는 알림이 오지 않으므로 직접 본다
func _process(_delta: float) -> void:
	if not Rect2(Vector2.ZERO, size).has_point(get_local_mouse_position()):
		_clear()


func drop(at: Vector2, data: Dictionary) -> void:
	var next := _after(at.y, data.id) if ordered else null
	_clear()
	take.call(data.id, next.task.id if next else "end")


func _after(y: float, moving: String) -> Control:
	for c: Control in cards():
		if c.task.id != moving and y < c.position.y + c.size.y / 2.0:
			return c
	return null


func _clear() -> void:
	_over = false
	_line = -1.0
	set_process(false)
	queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END or what == NOTIFICATION_MOUSE_EXIT:
		_clear()


func _draw() -> void:
	if not _over:
		return
	var accent := UI.color(self, &"accent")
	if _line >= 0.0:
		draw_circle(Vector2(5, _line), 5, accent, true, -1.0, true)
		draw_line(Vector2(5, _line), Vector2(size.x, _line), accent, 3.0, true)
	else:
		draw_style_box(UI.Builder.box(Color(accent, 0.08), 14, Vector4i.ZERO, 2, accent), Rect2(Vector2(-2, -2), size + Vector2(4, 4)))

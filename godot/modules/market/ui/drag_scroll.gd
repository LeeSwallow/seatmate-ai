extends Node
## 펜으로 끌어서 넘긴다. Godot은 손가락만 끌어 넘기고 펜은 마우스로 보기 때문에 따로 둔다.
## 조금만 움직이면 누른 것으로 본다. 마우스로 끌 때는 아무 일도 하지 않는다.

const SLACK := 14.0

var _box: ScrollContainer
var _down := false
var _moved := 0.0
var _sliding := false
var _speed := 0.0


static func on(box: ScrollContainer) -> ScrollContainer:
	var me := new()
	me._box = box
	box.add_child(me, false, Node.INTERNAL_MODE_BACK)
	return box


func _input(ev: InputEvent) -> void:
	if not _box.is_visible_in_tree():
		return
	if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		if ev.pressed:
			_down = _box.get_global_rect().has_point(_box.get_global_transform_with_canvas().affine_inverse() * ev.position + _box.global_position)
			_moved = 0.0
			_speed = 0.0
		else:
			if _sliding:
				_box.propagate_notification(Control.NOTIFICATION_SCROLL_END)
			_down = false
			_sliding = false
	elif ev is InputEventMouseMotion and _down and ev.pressure > 0.0:
		_moved += ev.relative.y
		if not _sliding and absf(_moved) > SLACK:
			_sliding = true
			_box.propagate_notification(Control.NOTIFICATION_SCROLL_BEGIN) # 누르고 있던 버튼이 눌리지 않게 한다
		if _sliding:
			_box.scroll_vertical -= roundi(ev.relative.y)
			_speed = lerpf(_speed, -ev.relative.y * 60.0, 0.4)
			get_viewport().set_input_as_handled()


func _process(dt: float) -> void:
	if not _sliding and absf(_speed) > 20.0:
		_box.scroll_vertical += roundi(_speed * dt)
		_speed *= exp(-dt * 5.0)

extends Button
## 둥근 확인칸. 그림은 26이지만 누르는 자리는 44다.

const SEAT := preload("../theme_builder.gd").SEAT
var _fill := 0.0
var _tween: Tween


func _init(title := "", on := false) -> void:
	theme_type_variation = &"Bare"
	toggle_mode = true
	button_pressed = on
	_fill = 1.0 if on else 0.0
	accessibility_name = title
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		custom_minimum_size = Vector2.ONE * maxf(44.0, get_theme_constant("target", SEAT) * 0.9)


func _toggled(on: bool) -> void:
	if _tween:
		_tween.kill()
	if not is_inside_tree() or get_theme_constant("motion", SEAT) == 0:
		_grow(1.0 if on else 0.0)
		return
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_grow, _fill, 1.0 if on else 0.0, 0.18)


func _grow(v: float) -> void:
	_fill = v
	queue_redraw()


func _draw() -> void:
	var mid := size / 2.0
	var r := 12.5 * maxf(1.0, get_theme_constant("scale", SEAT) / 115.0)
	var accent := get_theme_color("accent", SEAT)
	var edge := accent if is_hovered() else get_theme_color("outline", SEAT)
	if _fill < 1.0:
		if is_hovered():
			draw_circle(mid, r, get_theme_color("accent_soft", SEAT), true, -1.0, true)
		draw_circle(mid, r - 1.0, edge, false, 2.0, true)
	if _fill > 0.0:
		draw_circle(mid, r * lerpf(0.4, 1.0, _fill), accent, true, -1.0, true)
		var k := r / 12.5
		var tick := PackedVector2Array([mid + Vector2(-5.2, 0.4) * k, mid + Vector2(-1.6, 4.0) * k, mid + Vector2(5.4, -3.8) * k])
		draw_polyline(tick, Color(get_theme_color("on_accent", SEAT), _fill), 2.4 * k, true)

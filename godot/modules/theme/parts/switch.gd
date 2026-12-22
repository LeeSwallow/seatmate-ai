extends Button
## 켜고 끄기. 설정처럼 바로 적용되는 값에 쓴다.

const Builder := preload("../theme_builder.gd")
const SEAT := Builder.SEAT
var _at := 0.0


func _init(title := "", on := false) -> void:
	theme_type_variation = &"Bare"
	toggle_mode = true
	button_pressed = on
	_at = 1.0 if on else 0.0
	accessibility_name = title
	custom_minimum_size = Vector2(60, 44)


func _toggled(on: bool) -> void:
	if not is_inside_tree() or get_theme_constant("motion", SEAT) == 0:
		_move(1.0 if on else 0.0)
	else:
		create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_method(_move, _at, 1.0 if on else 0.0, 0.18)


func _move(v: float) -> void:
	_at = v
	queue_redraw()


func _draw() -> void:
	var track := Rect2(size / 2.0 - Vector2(25, 15), Vector2(50, 30))
	var off := get_theme_color("outline", SEAT)
	draw_style_box(Builder.box(off.lerp(get_theme_color("accent", SEAT), _at), 15), track)
	var knob := track.position + Vector2(lerpf(15, 35, _at), 15)
	draw_circle(knob, 11.5, get_theme_color("surface", SEAT), true, -1.0, true)

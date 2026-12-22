extends Control
## 얼마나 왔는지 보여 주는 막대.

const Builder := preload("../theme_builder.gd")
var ratio := 0.0:
	set(v):
		ratio = clampf(v, 0.0, 1.0)
		queue_redraw()
var ink := &"accent"


func _init(at := 0.0, color := &"accent") -> void:
	ratio = at
	ink = color
	custom_minimum_size.y = 8
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	var strong := get_theme_constant("contrast", Builder.SEAT) == 1 # 고대비에서는 빈 곳을 비워 두고 테두리로 알린다
	var line := get_theme_color("line", Builder.SEAT)
	draw_style_box(Builder.box(Color(line, 0.0) if strong else line, 4, Vector4i.ZERO, 1 if strong else 0, line), Rect2(Vector2.ZERO, size))
	if ratio > 0.0:
		draw_style_box(Builder.box(get_theme_color(ink, Builder.SEAT), 4), Rect2(Vector2.ZERO, Vector2(maxf(8.0, size.x * ratio), size.y)))

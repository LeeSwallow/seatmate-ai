extends Label
## 하린이 펜으로 적어 둔 한마디. 마지막 줄 밑에 손으로 그은 줄이 붙는다.

const Tokens := preload("../tokens.gd")
const SEAT := preload("../theme_builder.gd").SEAT
var underline := true


func _init(words := "", line := true) -> void:
	text = words
	underline = line
	theme_type_variation = &"Note"
	language = Tokens.KOREAN
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func _draw() -> void:
	if not underline or text.is_empty() or size.x < 10:
		return
	var last := text.length() - 1
	var end := get_character_bounds(last)
	var start := get_character_bounds(maxi(0, last - 5))
	if end.size == Vector2.ZERO or start.position.y != end.position.y:
		start = Rect2(Vector2(maxf(0, end.position.x - 40), end.position.y), end.size)
	var y := end.end.y + 1.0
	var points := PackedVector2Array()
	for i in 13:
		var k := i / 12.0
		points.append(Vector2(lerpf(start.position.x, end.end.x + 4, k), y + sin(k * 7.0 + last) * 1.3 - k * 2.2))
	draw_polyline(points, Color(get_theme_color("harin", SEAT), 0.55), 1.8, true)

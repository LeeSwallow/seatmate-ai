extends HBoxContainer
## 수를 하나씩 바꾼다. 예상 집중 횟수, 동시에 할 일의 한도에 쓴다.

signal stepped(value: int)

const Icons := preload("../icons.gd")
var value := 0
var low := 0
var high := 20
var unit := ""
var _label := Label.new()
var _less: Button
var _more: Button


func _init(title := "", start := 0, from := 0, to := 20, suffix := "") -> void:
	value = start
	low = from
	high = to
	unit = suffix
	add_theme_constant_override("separation", 2)
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_less = _make(&"minus", "%s 줄이기" % title, -1)
	_label.theme_type_variation = &"Number"
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	add_child(_label)
	_more = _make(&"plus", "%s 늘리기" % title, 1)
	_show()


func _make(icon: StringName, title: String, step: int) -> Button:
	var b := Button.new()
	b.theme_type_variation = &"IconOnly"
	b.icon = Icons.get_icon(icon, 18)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.custom_minimum_size = Vector2(44, 44)
	b.accessibility_name = title
	b.tooltip_text = title
	b.pressed.connect(func() -> void: put(value + step))
	add_child(b)
	return b


func put(v: int, quiet := false) -> void:
	v = clampi(v, low, high)
	if v == value:
		return
	value = v
	_show()
	if not quiet:
		stepped.emit(v)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED and _less:
		_show()


func _show() -> void:
	_label.text = "%d%s" % [value, unit]
	_label.custom_minimum_size.x = maxf(48.0, _label.get_theme_font("font").get_string_size("%d%s" % [high, unit], HORIZONTAL_ALIGNMENT_LEFT, -1, _label.get_theme_font_size("font_size")).x + 12.0)
	_less.disabled = value <= low
	_more.disabled = value >= high

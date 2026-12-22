extends PanelContainer
## 나눠 고르기. 화살표로 옮기고, 고른 칸 뒤로 흰 판이 미끄러진다.

signal chosen(index: int)

const Builder := preload("../theme_builder.gd")
const Tokens := preload("../tokens.gd")
const SEAT := Builder.SEAT

var index := 0
var _row := HBoxContainer.new()
var _thumb := Rect2()
var _tween: Tween


func _init(items: Array = [], at := 0) -> void:
	theme_type_variation = &"Track"
	size_flags_vertical = Control.SIZE_SHRINK_CENTER
	index = at
	_row.add_theme_constant_override("separation", 2)
	add_child(_row)
	_row.sort_children.connect(_settle.bind(true))
	var group := ButtonGroup.new()
	for i in items.size():
		var b := Button.new()
		b.text = items[i]
		b.theme_type_variation = &"Segment"
		b.language = Tokens.KOREAN
		b.toggle_mode = true
		b.button_group = group
		b.button_pressed = i == at
		b.focus_mode = Control.FOCUS_ALL if i == at else Control.FOCUS_CLICK
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(select.bind(i))
		b.gui_input.connect(_keys)
		_row.add_child(b)


func select(i: int) -> void:
	if i < 0 or i >= _row.get_child_count():
		return
	var changed := i != index
	index = i
	for k in _row.get_child_count():
		var b: Button = _row.get_child(k)
		b.set_pressed_no_signal(k == i)
		b.focus_mode = Control.FOCUS_ALL if k == i else Control.FOCUS_CLICK
	_settle(false)
	if changed:
		chosen.emit(i)


func set_text(i: int, text: String) -> void:
	(_row.get_child(i) as Button).text = text


func _keys(ev: InputEvent) -> void:
	var step := 0
	if ev.is_action_pressed("ui_left"):
		step = -1
	elif ev.is_action_pressed("ui_right"):
		step = 1
	if step == 0:
		return
	accept_event()
	var to := wrapi(index + step, 0, _row.get_child_count())
	select(to)
	(_row.get_child(to) as Button).grab_focus()


func _settle(now: bool) -> void:
	if _row.get_child_count() == 0:
		return
	var b: Button = _row.get_child(index)
	var to := Rect2(_row.position + b.position, b.size)
	if _tween:
		_tween.kill()
	if now or not is_inside_tree() or get_theme_constant("motion", SEAT) == 0:
		_slide(to)
		return
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_tween.tween_method(_slide, _thumb, to, 0.2)


func _slide(r: Rect2) -> void:
	_thumb = r
	queue_redraw()


func _draw() -> void:
	var fill := Builder.box(get_theme_color("thumb", SEAT), 10)
	fill.shadow_color = get_theme_color("shadow", SEAT)
	fill.shadow_size = 5
	fill.shadow_offset = Vector2(0, 1)
	if get_theme_constant("contrast", SEAT):
		fill.set_border_width_all(2)
		fill.border_color = get_theme_color("accent", SEAT)
	draw_style_box(fill, _thumb)

extends Control
## 옆이나 아래에서 올라오는 판. 뒤를 누르거나 Esc로 닫고, 닫으면 있던 자리로 초점이 돌아간다.

signal closed

const Builder := preload("../theme_builder.gd")
const Icons := preload("../icons.gd")
const Tokens := preload("../tokens.gd")
const SEAT := Builder.SEAT

var body: Control
var wide := 460.0
var _panel := PanelContainer.new()
var _head := HBoxContainer.new()
var _title := Label.new()
var _scrim := ColorRect.new()
var _behind: Array[Control] = []
var _back: Control
var _shown := 0.0
var _closing := false


## host는 화면 전체를 덮는 Control이다
func start(host: Control, title: String, content: Control, width: float) -> Control:
	body = content
	wide = width
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_back = host.get_viewport().gui_get_focus_owner() if host.is_inside_tree() else null
	for c in host.get_children():
		if c is Control and c.focus_behavior_recursive != Control.FOCUS_BEHAVIOR_DISABLED:
			_behind.append(c)
			c.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	_scrim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scrim.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			close())
	add_child(_scrim)
	_panel.theme_type_variation = &"SheetPanel"
	add_child(_panel)
	_title.text = title
	_title.theme_type_variation = &"Heading"
	_title.language = Tokens.KOREAN
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	var shut := Button.new()
	shut.theme_type_variation = &"IconOnly"
	shut.icon = Icons.get_icon(&"close", 22)
	shut.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shut.custom_minimum_size = Vector2(44, 44)
	shut.tooltip_text = "닫기 (Esc)"
	shut.accessibility_name = "닫기"
	shut.pressed.connect(close)
	_head.add_child(_title)
	_head.add_child(shut)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	var inner := MarginContainer.new() # 초점 테두리가 잘리지 않을 만큼 띄운다
	for side in ["left", "right", "top", "bottom"]:
		inner.add_theme_constant_override("margin_%s" % side, 6)
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_child(content)
	scroll.add_child(inner)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 8)
	all.add_child(_head)
	all.add_child(scroll)
	_panel.add_child(all)
	host.add_child(self)
	resized.connect(_place)
	var first := content.find_next_valid_focus()
	while first is BaseButton and first.disabled and is_ancestor_of(first):
		first = first.find_next_valid_focus()
	if first and is_ancestor_of(first):
		first.grab_focus()
	else:
		shut.grab_focus()
	_slide(0.0)
	var t := 0.28 if get_theme_constant("motion", SEAT) else 0.0
	if t > 0.0:
		create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_method(_slide, 0.0, 1.0, t)
	else:
		_slide(1.0)
	return self


func rename(title: String) -> void:
	_title.text = title


func _slide(v: float) -> void:
	_shown = v
	_place()


func _place() -> void:
	var c := get_theme_color("scrim", SEAT)
	_scrim.color = Color(c, c.a * _shown)
	var gap := 12.0
	if size.x < 760.0 or size.y > size.x: # 좁거나 세로면 아래에서 올라온다
		var tall := minf(size.y * 0.86, 760.0)
		_panel.position = Vector2(gap, size.y - (tall + gap) * _shown)
		_panel.size = Vector2(size.x - gap * 2, tall)
	else:
		var w := minf(wide * clampf(get_theme_constant("scale", SEAT) / 100.0, 1.0, 1.3), size.x * 0.7)
		_panel.position = Vector2(size.x - (w + gap) * _shown, gap)
		_panel.size = Vector2(w, size.y - gap * 2)


func close() -> void:
	if _closing:
		return
	_closing = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for c in _behind:
		if is_instance_valid(c):
			c.focus_behavior_recursive = Control.FOCUS_BEHAVIOR_INHERITED
	focus_behavior_recursive = Control.FOCUS_BEHAVIOR_DISABLED
	closed.emit()
	if is_instance_valid(_back) and _back.is_inside_tree():
		_back.grab_focus()
	if get_theme_constant("motion", SEAT) == 0:
		queue_free()
		return
	var t := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	t.tween_method(_slide, _shown, 0.0, 0.2)
	t.tween_callback(queue_free)


func _unhandled_key_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_cancel") and not _closing:
		get_viewport().set_input_as_handled()
		close()

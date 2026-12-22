extends VBoxContainer
## 방금 한 일의 결과와 되돌리기. 아래 가운데에 세 개까지 쌓인다.

const Tokens := preload("../tokens.gd")
const Builder := preload("../theme_builder.gd")
const MAX := 2


func _init() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	offset_bottom = -20
	alignment = BoxContainer.ALIGNMENT_END
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_theme_constant_override("separation", 8)
	accessibility_live = AccessibilityServer.LIVE_POLITE # 화면 낭독이 새 알림을 읽는다


func say(text: String, action_name := "", action := Callable(), hold := 8.0) -> Control:
	while get_child_count() >= MAX:
		var old := get_child(0)
		remove_child(old)
		old.queue_free()
	var card := PanelContainer.new()
	card.theme_type_variation = &"ToastPanel"
	card.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var words := Label.new()
	words.text = text
	words.language = Tokens.KOREAN
	words.theme_type_variation = &"Body"
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	words.custom_minimum_size.y = 44
	row.add_child(words)
	if action.is_valid():
		var b := Button.new()
		b.text = action_name
		b.theme_type_variation = &"OnToast"
		b.pressed.connect(func() -> void:
			_drop(card)
			action.call())
		row.add_child(b)
	else:
		row.add_child(Control.new())
	card.add_child(row)
	add_child(card)
	words.add_theme_color_override("font_color", get_theme_color("surface", Builder.SEAT))
	# 넓은 글은 화면 안에서 줄을 바꾼다
	if words.get_combined_minimum_size().x > size.x * 0.6 and size.x > 0:
		words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.custom_minimum_size.x = size.x * 0.55
	if get_theme_constant("motion", Builder.SEAT):
		card.modulate.a = 0.0
		card.create_tween().tween_property(card, "modulate:a", 1.0, 0.2)
	var wait := card.create_tween()
	wait.tween_interval(hold)
	wait.tween_callback(_drop.bind(card))
	return card


func _drop(card: Control) -> void:
	if is_instance_valid(card) and card.get_parent() == self:
		remove_child(card)
		card.queue_free()

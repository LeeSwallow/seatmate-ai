extends PanelContainer
## 항목 하나의 카드. 그림을 누르면 자세히, 아래 버튼을 누르면 바로 열거나 쓴다.

signal opened_detail(id: String)
signal acted(id: String)

const UI := preload("../../theme/ui.gd")
const Icons := preload("icons.gd")
const Builder := preload("../../theme/theme_builder.gd")

const SHAPE := 1.2 # 그림의 세로 ÷ 가로

var entry: Dictionary
var market: Node
var cover: Button
var action: Button
var _art := TextureRect.new()
var _blank: TextureRect
var _mark: Label
var _asked := false


func _init(the_market: Node, the_entry: Dictionary) -> void:
	market = the_market
	entry = the_entry
	theme_type_variation = &"Card"
	name = "Card_" + entry.id.replace(".", "_")

	cover = Button.new()
	cover.theme_type_variation = &"Bare"
	cover.clip_contents = false
	cover.accessibility_name = "%s, %s. 자세히 보기" % [entry.item.name, market.catalog.kinds[entry.kind].label]
	cover.pressed.connect(func() -> void: opened_detail.emit(entry.id))
	cover.mouse_entered.connect(queue_redraw)
	cover.mouse_exited.connect(queue_redraw)
	var frame := Panel.new()
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UI.follow(frame, func() -> void: frame.add_theme_stylebox_override("panel", Builder.box(UI.color(frame, &"inset"), 12)))
	cover.add_child(frame)
	_blank = TextureRect.new()
	_blank.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_blank.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_blank.texture = Icons.get_icon(entry.kind, 56)
	_blank.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.follow(_blank, func() -> void: _blank.self_modulate = Color(UI.color(_blank, &"outline"), 0.55))
	frame.add_child(_blank)
	_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(_art)

	var title: Label = UI.line(entry.item.name, &"Strong")
	_mark = UI.line("", &"Caption")
	action = UI.button("", &"Tonal", func() -> void: acted.emit(entry.id))
	var words: VBoxContainer = UI.column(0, [title, _mark])
	add_child(UI.column(10, [cover, UI.row(8, [words, action])]))
	var fit := func() -> void:
		add_theme_stylebox_override("panel", Builder.box(UI.color(self, &"surface"), 18, Vector4i(10, 10, 10, 12), 2 if get_theme_constant("contrast", UI.SEAT) else 0, UI.color(self, &"outline")))
	UI.follow(self, fit)
	cover.resized.connect(func() -> void: cover.custom_minimum_size.y = roundf(cover.size.x * SHAPE))
	UI.follow(action, func() -> void: action.add_theme_color_override("font_disabled_color", UI.color(action, &"muted"))) # '입는 중'도 읽혀야 한다
	refresh()


func refresh() -> void:
	var gate: Dictionary = market.gate.check(entry.id)
	var spec: Dictionary = market.catalog.kinds[entry.kind]
	var using: bool = market.shelf.uses(entry.kind, entry.id)
	var tail: String = "연 항목" if gate.state == "owned" else gate.label
	if not entry.shipped:
		tail += " · 직접 넣음"
	_mark.text = ("새 항목 · " if gate.state != "owned" and market.is_new(entry) and not market.shelf.data.seen.has(entry.id) else "") + tail
	if gate.state != "owned":
		action.text = "열기" if gate.can_open else gate.label
		action.disabled = not gate.can_open
		action.theme_type_variation = &"Tonal"
	elif using and spec.mode == "one":
		action.text = spec.using
		action.disabled = true
		action.theme_type_variation = &"Quiet"
	elif using:
		action.text = "끄기"
		action.disabled = false
		action.theme_type_variation = &"Quiet"
	else:
		action.text = spec.use
		action.disabled = false
		action.theme_type_variation = &"Quiet"
	action.accessibility_name = "%s %s" % [entry.item.name, action.text]


## 화면에 보일 때 그림을 부른다
func wake() -> void:
	if _asked:
		return
	_asked = true
	market.thumbs.want(entry, _put_art)


func _put_art(t: Texture2D) -> void:
	_art.texture = t
	_blank.visible = t == null
	if UI.seconds(self, 0.2) > 0.0 and is_inside_tree():
		_art.modulate.a = 0.0
		create_tween().tween_property(_art, "modulate:a", 1.0, 0.18)


## 화면에서 멀어지면 그림을 놓는다. 다시 오면 다시 부른다
func rest() -> void:
	if _asked and _art.texture:
		_asked = false
		_art.texture = null
		_blank.visible = true

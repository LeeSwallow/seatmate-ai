extends CanvasLayer
## 화면 귀퉁이의 조용한 알림. 창을 띄우지 않고, 누르던 곳을 빼앗지 않는다.
## 집중하는 동안에는 작은 점만 보이고, 끝나면 한 번에 모아 알린다.

const Look := preload("look.gd")
const STAY := 9.0

var diag: Node

var _corner: MarginContainer
var _toast: PanelContainer
var _dot: PanelContainer
var _left := 0.0
var _id := ""


func _ready() -> void:
	layer = 90
	_corner = MarginContainer.new()
	_corner.set_anchors_preset(Control.PRESET_FULL_RECT)
	_corner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side in ["left", "top", "right", "bottom"]:
		_corner.add_theme_constant_override("margin_" + side, 24)
	add_child(_corner)
	diag.noticed.connect(_on_noticed)


func _process(delta: float) -> void:
	if _toast == null:
		return
	# 읽는 중이면 사라지지 않는다
	if not _toast.get_global_rect().has_point(_toast.get_global_mouse_position()):
		_left -= delta
	if _left <= 0.0:
		_clear()


func _on_noticed(notice: Dictionary) -> void:
	if notice.get("dot", false):
		_show_dot(notice.count)
		return
	_clear()
	_corner.theme = Look.theme_of(diag)
	_left = STAY
	_id = notice.id
	_toast = Look.panel(&"ToastPanel")
	_toast.size_flags_horizontal = Control.SIZE_SHRINK_END
	_toast.size_flags_vertical = Control.SIZE_SHRINK_END
	var row := Look.row(12)
	var texts := Look.column(2)
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	var title := Look.label(notice.title, &"Strong")
	texts.add_child(title)
	_toast.add_child(row)
	row.add_child(texts)
	var ink := Look.color(_corner, &"surface")
	if not notice.quiet:
		var body := Look.label(notice.text, &"Small", true)
		body.custom_minimum_size.x = 380
		texts.add_child(body)
		body.add_theme_color_override("font_color", Color(ink, 0.82))
		var see := Look.button("자세히", &"OnToast", _open)
		see.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		see.focus_mode = Control.FOCUS_NONE # 쓰던 글칸에서 커서를 빼앗지 않는다
		row.add_child(see)
	title.add_theme_color_override("font_color", ink)
	_corner.add_child(_toast)


func _show_dot(count: int) -> void:
	if _dot:
		_dot.queue_free()
	_corner.theme = Look.theme_of(diag)
	_dot = Look.panel(&"ToastPanel")
	_dot.size_flags_horizontal = Control.SIZE_SHRINK_END
	_dot.size_flags_vertical = Control.SIZE_SHRINK_END
	_dot.modulate.a = 0.55
	var text := Look.label("알림 %d" % count, &"Caption")
	text.add_theme_color_override("font_color", Look.color(_corner, &"surface"))
	_dot.add_child(text)
	_corner.add_child(_dot)


func _open() -> void:
	var id := _id
	_clear()
	diag.open_center(id)


func _clear() -> void:
	for node: Control in [_toast, _dot]:
		if node:
			node.queue_free()
	_toast = null
	_dot = null

extends "../../theme/parts/toasts.gd"
## 할 일 화면의 알림. 한 번에 하나만, 제목 줄에서 탭 왼쪽의 빈자리에 띄운다.
## 아래에 쌓으면 카드의 버튼과 시간표의 칸을 가린다. 자리가 바뀌면 떠 있는 동안 따라간다.

signal placed(box: Rect2) # 떠 있는 동안 프레임마다 알림이 차지한 자리(창 기준). 사라지면 빈 Rect2를 한 번

const LINES := 2

var room := Callable() # {zone = 띄워도 되는 자리(부모 기준 Rect2), middle = 나란히 놓을 높이}
var _room := {}


func _init(find_room: Callable) -> void:
	room = find_room
	set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	set_process(false)


func say(text: String, action_name := "", action := Callable(), hold := 8.0) -> Control:
	for old in get_children():
		_drop(old)
	var card := super.say(text, action_name, action, hold)
	card.size_flags_horizontal = Control.SIZE_SHRINK_END # 버튼이 늘 같은 자리에 온다
	_room = {}
	_fit()
	set_process(true)
	return card


# 창 크기, 글자 크기, 열린 판이 바뀌면 자리도 바뀐다
func _process(_delta: float) -> void:
	_fit()
	var up := get_child_count() > 0
	placed.emit(get_child(0).get_global_rect() if up else Rect2())
	set_process(up)


func _notification(what: int) -> void:
	if what == NOTIFICATION_THEME_CHANGED:
		_room = {} # 색과 글자 크기를 새 테마로 다시 맞춘다


func _fit() -> void:
	if get_child_count() == 0:
		return
	var now: Dictionary = room.call()
	if now == _room:
		return
	_room = now
	var zone: Rect2 = now.zone
	var card: Control = get_child(0)
	_shape(card, zone.size)
	var tall := card.get_combined_minimum_size().y
	position = Vector2(zone.position.x, clampf(now.middle - tall / 2.0, zone.position.y, maxf(zone.position.y, zone.end.y - tall)))
	size = Vector2(zone.size.x, tall)


# 한 줄로 넣어 보고, 넘치면 두 줄로, 그래도 넘치면 작은 글씨로 줄인다. 끝까지 넘치는 긴 이름은 말줄임표로 끝낸다
func _shape(card: Control, space: Vector2) -> void:
	var words: Label = card.get_child(0).get_child(0)
	words.autowrap_mode = TextServer.AUTOWRAP_OFF
	words.text_overrun_behavior = TextServer.OVERRUN_NO_TRIMMING
	words.max_lines_visible = -1
	words.custom_minimum_size.x = 0
	words.theme_type_variation = &"Body"
	words.add_theme_color_override("font_color", get_theme_color("surface", Builder.SEAT))
	_pad(card, 2) # 한 줄이면 옆의 탭과 높이가 같다
	var width := maxf(80.0, space.x - (card.get_combined_minimum_size().x - words.get_combined_minimum_size().x))
	if words.get_combined_minimum_size().x <= width:
		return
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size.x = width
	_pad(card, 6)
	for kind: StringName in [&"Body", &"Small"]:
		words.theme_type_variation = kind
		words.size = Vector2(width, 0)
		if words.get_line_count() <= LINES and card.get_combined_minimum_size().y <= space.y:
			return
	words.max_lines_visible = LINES
	words.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS


static func _pad(card: Control, tall: int) -> void:
	card.remove_theme_stylebox_override("panel") # 테마의 것을 읽는다. 전에 덮어쓴 것이 먼저 읽힌다
	var look: StyleBoxFlat = card.get_theme_stylebox("panel", "ToastPanel").duplicate()
	look.content_margin_top = tall
	look.content_margin_bottom = tall
	card.add_theme_stylebox_override("panel", look)

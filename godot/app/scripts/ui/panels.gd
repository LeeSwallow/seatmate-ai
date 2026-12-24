extends Control
## 할 일, 노트, 마켓, 게임을 화면 가득 연다. 한 번에 하나만 열린다. 화면은 모두 모듈이 만들고, 여기서는 열고 닫기만 한다.

const UI := preload("res://modules/theme/ui.gd")

signal opened(name: String)
signal closed

## own: 모듈의 화면에 닫는 단추가 이미 있다
const PANELS := {
	tasks = { title = "할 일", own = false },
	notes = { title = "노트", own = true },
	market = { title = "마켓", own = true },
	minigames = { title = "게임", own = false },
}

var modules: Dictionary
var room := func() -> Rect2: return get_rect() # 휴대폰의 카메라 구멍과 자판을 뺀 자리
var current := ""
var view: Control
var _back: PanelContainer
var _frame: VBoxContainer


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func open(name: String) -> void:
	if name == current or not modules.has(name) or not PANELS.has(name):
		return
	close()
	current = name
	_back = PanelContainer.new()
	_back.theme_type_variation = &"Screen"
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_back)
	_frame = UI.column(0)
	if not PANELS[name].own:
		var shut := UI.icon_button(&"close", "닫기 (Esc)", close)
		_frame.add_child(UI.pad(UI.row(12, [UI.label(PANELS[name].title, &"Heading"), UI.space(), shut]), 28, 10, 20, 0))
	view = modules[name].view() if name == "market" else modules[name].make_screen()
	var holder := Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.clip_contents = true
	holder.add_child(view)
	view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_frame.add_child(holder)
	add_child(_frame)
	_place()
	opened.emit(name)


func close() -> void:
	if current == "":
		return
	var was := current
	current = ""
	match was:
		"tasks": view.flush() # Enter 없이 적어 둔 글도 남긴다
		"minigames": modules.minigames.close()
		"notes": # 노트 화면은 하나를 계속 쓴다
			modules.notes.library.save_now()
			view.get_parent().remove_child(view)
	view = null
	for node: Control in [_back, _frame]:
		remove_child(node)
		node.queue_free()
	closed.emit()


## 한 걸음 물러난다(Android의 뒤로 가기). 물러날 것이 있었으면 true
func back() -> bool:
	if current == "":
		return false
	if current == "market":
		view.step_back()
	elif current == "minigames" and modules.minigames.run:
		modules.minigames.close()
	else:
		close()
	return true


func _process(_dt: float) -> void:
	if current != "":
		_place()


func _place() -> void:
	var area: Rect2 = room.call()
	if _frame.get_rect() != area:
		_frame.position = area.position
		_frame.size = area.size


func _unhandled_key_input(event: InputEvent) -> void:
	if current != "" and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		back()

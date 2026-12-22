extends "preview.gd"
## 테마의 미리보기. 진짜 화면 조각을 그 테마로 그려 보여 준다. 지금 쓰는 테마는 바꾸지 않는다.

const BUILDER := "res://modules/theme/theme_builder.gd"
const PARTS := "res://modules/theme/ui.gd"

var _dark := false
var _scale := 1.0
var _base: Dictionary = {}
var _box: PanelContainer


func _build(_found: Dictionary) -> String:
	if not ResourceLoader.exists(BUILDER) or not ResourceLoader.exists(PARTS):
		return "테마 모듈이 없어 그림으로 보여 줍니다"
	_base = entry.item.payload.get("options", {})
	_dark = _base.get("dark", false)
	_scale = maxf(1.0, get_theme_constant("scale", "Seat") / 100.0)
	_box = PanelContainer.new()
	_box.theme_type_variation = &"Screen"
	_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_box.clip_contents = true
	add_child(_box)
	_box.add_child(_screen())
	_paint()
	return ""


## 항목의 색을 얹은 Theme. 저장된 테마와 따로 만든다
static func make_theme(item: Dictionary, dark: bool, scale: float) -> Theme:
	var options: Dictionary = item.payload.get("options", {}).duplicate()
	options.merge({"dark": dark, "scale": scale}, true)
	var made: Theme = load(BUILDER).build(options)
	var colors: Dictionary = item.payload.get("dark_colors" if dark else "colors", {})
	if colors.is_empty():
		return made
	return load("res://modules/market/preview/recolor.gd").apply(made, colors)


func _paint() -> void:
	_box.theme = make_theme(entry.item, _dark, _scale)


func _screen() -> Control:
	var UI := load(PARTS)
	var tasks: VBoxContainer = UI.column(10, [UI.label("오늘", &"Heading")])
	for t: Array in [["선행연구 정리", "졸업논문", "plum", true], ["그림 3 다시 그리기", "졸업논문", "plum", false], ["단어 40개", "영어", "ochre", false], ["발표 자료 초안", "팀 과제", "coral", false]]:
		var name: Label = UI.line(t[0])
		tasks.add_child(UI.row(10, [UI.Check.new(t[0], t[3]), name, UI.badge(t[1], t[2])]))
	tasks.add_child(UI.row(8, [UI.button("할 일 추가", &"Primary", Callable(), &"plus"), UI.button("모두 보기", &"Plain")]))
	var timer: VBoxContainer = UI.column(8, [UI.label("집중", &"Heading"), UI.label("24:07", &"BigNumber"), UI.Meter.new(0.42), UI.row(8, [UI.button("멈춤", &"Tonal"), UI.button("그만하기")])])
	var note: VBoxContainer = UI.column(6, [UI.label("하린의 메모", &"Heading"), UI.label("셋이면 충분해. 나머지는 내일 봐도 돼.", &"Note", true)])
	var right: VBoxContainer = UI.column(14, [UI.card(timer), UI.card(note)])
	var left: PanelContainer = UI.card(tasks)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.35
	var days: HBoxContainer = UI.row(8)
	for d: Array in [["월", 21, 3], ["화", 22, 4], ["수", 23, 2], ["목", 24, 1], ["금", 25, 0], ["토", 26, 0], ["일", 27, 1]]:
		var one: PanelContainer = UI.card(UI.column(2, [UI.label(d[0], &"Caption"), UI.label(str(d[1]), &"Heading"), UI.line("%d개" % d[2] if d[2] else "", &"Small")]), &"Lifted" if d[1] == 22 else &"Inset")
		one.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		days.add_child(one)
	var week: PanelContainer = UI.card(UI.column(10, [UI.label("이번 주", &"Heading"), days]))
	var write: PanelContainer = UI.card(UI.column(10, [UI.label("새 할 일", &"Heading"), UI.row(8, [UI.field("할 일 이름"), UI.chip("오늘", true), UI.chip("내일"), UI.button("추가", &"Primary")])]))
	var page: VBoxContainer = UI.column(14, [UI.label("12월 22일 화요일", &"Title"), UI.row(14, [left, right]), week, write])
	for c: Node in page.find_children("*", "Control", true, false): # 보여 주기만 한다. 초점이 여기로 새지 않게 한다
		c.focus_mode = Control.FOCUS_NONE
	return UI.scroll(UI.pad(page, 24, 20))


func controls() -> Array[Dictionary]:
	if not ready_now:
		return []
	return [
		{"id": "dark", "label": "밝기", "type": "choice", "items": [{"id": "no", "label": "밝게"}, {"id": "yes", "label": "어둡게"}], "value": "yes" if _dark else "no"},
		{"id": "scale", "label": "글자", "type": "choice", "items": [{"id": "100", "label": "100%"}, {"id": "125", "label": "125%"}, {"id": "150", "label": "150%"}], "value": str(roundi(_scale * 100))},
	]


func put(id: String, value: Variant) -> void:
	if id == "dark":
		_dark = value == "yes"
	elif id == "scale":
		_scale = float(value) / 100.0
	_paint()
	controls_changed.emit()

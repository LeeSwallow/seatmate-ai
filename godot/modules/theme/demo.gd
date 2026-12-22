extends Control
## 조각을 한눈에 보는 시연 화면. 위의 조작으로 밝기, 대비, 글자 크기를 바꿔 본다.

const UI := preload("ui.gd")
const Module := preload("theme_module.gd")
const Fake := preload("tests/fake_ctx.gd")

var ctx: Dictionary
var module: Node
var toasts: Control
var frozen := false # 화면을 찍을 때는 저장된 설정을 따르지 않는다


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if ctx.is_empty():
		ctx = Fake.make()
	module = Module.new()
	add_child(module)
	ctx.bus.subscribe(&"theme.changed", func(d: Dictionary) -> void: theme = d.theme)
	module.setup(ctx)
	theme = module.theme
	_build()


func _build() -> void:
	var back := PanelContainer.new()
	back.theme_type_variation = &"Screen"
	back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(back)
	var page := UI.column(18)
	back.add_child(UI.scroll(UI.pad(page, 32, 24)))

	var mode := UI.Segmented.new(["자동", "밝게", "어둡게"], Module.MODES.find(module.options.mode))
	mode.chosen.connect(func(i: int) -> void: ctx.bus.publish(&"theme.set", {mode = Module.MODES[i]}))
	var size := UI.Segmented.new(["100%", "110%", "125%", "150%"], UI.Tokens.TEXT_SCALES.find(module.options.scale))
	size.chosen.connect(func(i: int) -> void: ctx.bus.publish(&"theme.set", {scale = UI.Tokens.TEXT_SCALES[i]}))
	var contrast := UI.Switch.new("고대비", module.options.contrast)
	contrast.toggled.connect(func(on: bool) -> void: ctx.bus.publish(&"theme.set", {contrast = on}))
	page.add_child(UI.flow(16, [mode, size, UI.row(8, [UI.label("고대비"), contrast])]))

	var words := UI.column(10, [
		UI.label("내일 3시 세미나 발표", &"Title"),
		UI.label("선행연구 정리", &"Heading"),
		UI.label("내일까지 선행연구 정리를 끝내고 교수님께 메일을 보내야 합니다. 참고문헌(APA 7판)은 초고를 쓴 뒤에 맞춥니다.", &"Body", true),
		UI.label("12월 24일 (목) 오후 3:00까지", &"Small"),
		UI.label("어제 추가함", &"Caption"),
		UI.row(20, [UI.label("24:07", &"BigNumber"), UI.column(2, [UI.label("1,118분", &"Number"), UI.label("0,889분", &"Number")])]),
		UI.Scribble.new("셋이면 충분해. 나머지는 내일 봐도 돼."),
	])
	var buttons := UI.column(14, [
		UI.flow(10, [
			UI.button("추가", &"Primary", func() -> void: toasts.say("추가됨: 세미나 발표 자료", "실행 취소", func() -> void: pass), &"plus"),
			UI.button("시간표에 넣기", &"Tonal"), UI.button("취소"), UI.button("모두 보기", &"Plain"), UI.button("삭제", &"Danger", _open_sheet),
		]),
		UI.flow(8, [UI.chip("#논문", true), UI.chip("#세미나"), UI.chip("내일 오후 3:00", true, Callable(), &"clock"), UI.badge("졸업논문", &"plum"), UI.badge("회계 원리", &"green"), UI.badge("팀 과제", &"coral"), UI.badge("영어", &"ochre"), UI.badge("동아리", &"blue"), UI.badge("기타")]),
		UI.field("할 일 추가"),
		UI.row(8, [UI.Check.new("끝냄", true), UI.Check.new("안 끝냄"), UI.Switch.new("켜짐", true), UI.Switch.new("꺼짐"), UI.Stepper.new("예상 집중", 3, 0, 12, "회")]),
		UI.row(16, [UI.Pips.new(4, 2), UI.Pips.new(2, 4), UI.Meter.new(0.42)]),
		UI.Segmented.new(["오늘", "할 일", "보드", "프로젝트"], 0),
	])
	var icons := UI.flow(6)
	for name: String in UI.Icons.names():
		icons.add_child(UI.icon_button(name, name))
	var left := UI.card(words)
	var right := UI.card(buttons)
	for c: Control in [left, right]:
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var pair := UI.row(18, [left, right])
	page.add_child(pair)
	page.add_child(UI.card(icons, &"Inset"))
	toasts = UI.Toasts.new()
	add_child(toasts)


func _open_sheet() -> void:
	UI.sheet(self, "발표 자료", UI.column(14, [
		UI.setting("글자 크기", "태블릿 안의 글자에도 적용됩니다.", UI.Stepper.new("글자 크기", 100, 100, 150, "%")),
		UI.setting("고대비", "", UI.Switch.new("고대비")),
		UI.area("메모", "발표는 15분, 질문 5분.\n그림 3은 새로 그린다."),
		UI.button("저장", &"Primary"),
	]))

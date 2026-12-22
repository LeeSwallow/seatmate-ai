extends Control
## 마켓만 따로 띄워 보는 장면. 저장은 가짜라서 껐다 켜면 처음으로 돌아간다.
##   F6 밝기, F7 글자 크기

const Fake := preload("tests/fake_ctx.gd")
const Market := preload("market.gd")
const Builder := preload("../theme/theme_builder.gd")
const ThemePreview := preload("preview/theme_preview.gd")

var ctx: Dictionary
var market: Market
var view: Control
var look := {"dark": false, "scale": 1.0, "motion": true, "contrast": false}


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if ctx.is_empty():
		ctx = Fake.make()
	market = Market.new()
	add_child(market)
	market.setup(ctx)
	ctx.bus.subscribe(&"market.use", _on_use)
	theme = Builder.build(look)
	view = market.view()
	add_child(view)


# 본 앱이 할 일을 흉내 낸다: 테마를 고르면 화면 전체를 그 테마로 바꾼다
func _on_use(d: Dictionary) -> void:
	if d.kind == "theme":
		repaint()


func repaint() -> void:
	var entry: Dictionary = market.catalog.get_entry(market.shelf.used("theme")[0])
	theme = ThemePreview.make_theme(entry.item, look.dark, look.scale)


func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev.is_pressed():
		return
	match ev.keycode:
		KEY_F6:
			look.dark = not look.dark
		KEY_F7:
			look.scale = {1.0: 1.25, 1.25: 1.5, 1.5: 1.0}[look.scale]
		_:
			return
	repaint()

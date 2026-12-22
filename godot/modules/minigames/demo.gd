extends Control
## 미니게임만 따로 켜 보는 시연. 본 앱이 없어도 고르고, 하고, 끝낼 수 있다.

const Fake := preload("tests/fake_ctx.gd")
const Module := preload("minigames_module.gd")
const Theme_ := preload("../theme/theme_module.gd")

var ctx: Dictionary = Fake.make()
var module := Module.new()
var themes := Theme_.new()
var screen: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(themes)
	add_child(module)
	ctx.bus.subscribe(&"theme.changed", func(d: Dictionary) -> void: theme = d.theme)
	themes.setup(ctx)
	module.setup(ctx)
	module.theme = themes.theme
	screen = module.make_screen()
	add_child(screen)

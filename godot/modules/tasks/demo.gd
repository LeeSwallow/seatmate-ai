extends Control
## 할 일 모듈만 켜 보는 시연. 저장은 하지 않는다. F5 어둡게, F6 글자 크기, F7 집중 1분 흉내

const UI := preload("../theme/ui.gd")
const Theming := preload("../theme/theme_module.gd")
const Module := preload("tasks_module.gd")
const Fake := preload("tests/fake_ctx.gd")
const Sample := preload("tests/sample.gd")

var ctx: Dictionary
var tasks: Node
var theming: Node
var screen: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if ctx.is_empty():
		ctx = Fake.make()
	theming = Theming.new()
	tasks = Module.new()
	add_child(theming)
	add_child(tasks)
	tasks.setup(ctx)
	theming.setup(ctx)
	if tasks.book.tasks.is_empty():
		Sample.fill(tasks.book)
	ctx.bus.subscribe(&"task.focus_requested", func(d: Dictionary) -> void: ctx.bus.publish(&"focus.started", {minutes = d.minutes, task_id = d.task_id}))
	screen = tasks.make_screen()
	add_child(screen)


func _unhandled_key_input(ev: InputEvent) -> void:
	if not ev.is_pressed():
		return
	match (ev as InputEventKey).keycode:
		KEY_F5: ctx.bus.publish(&"theme.set", {mode = "light" if theming.is_dark() else "dark"})
		KEY_F6:
			var sizes: Array = UI.Tokens.TEXT_SCALES
			ctx.bus.publish(&"theme.set", {scale = sizes[(sizes.find(theming.options.scale) + 1) % sizes.size()]})
		KEY_F7:
			if not tasks.focusing.is_empty():
				ctx.bus.publish(&"focus.finished", {minutes = tasks.focusing.minutes, task_id = tasks.focusing.task_id})

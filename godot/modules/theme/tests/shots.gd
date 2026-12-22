extends Node
## 시연 화면을 크기와 테마별로 찍는다. 결과는 임시 프로젝트의 shots/에 남는다.

const Demo := preload("../demo.gd")
const Fake := preload("fake_ctx.gd")


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://shots")
	for spec: Array in [
		["theme-light-1280", Vector2i(1280, 720), {mode = "light"}, false],
		["theme-dark-1920", Vector2i(1920, 1080), {mode = "dark"}, false],
		["theme-hc-light", Vector2i(1280, 960), {mode = "light", contrast = true}, false],
		["theme-hc-dark-150", Vector2i(1280, 960), {mode = "dark", contrast = true, scale = 1.5}, false],
		["theme-sheet", Vector2i(1280, 960), {mode = "light", scale = 1.1}, true],
	]:
		await _shot(spec[0], spec[1], spec[2], spec[3])
	get_tree().quit()


func _shot(name: String, size: Vector2i, options: Dictionary, sheet: bool) -> void:
	var view := SubViewport.new()
	view.size = size
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var demo := Demo.new()
	demo.ctx = Fake.make("2026-12-22 14:00")
	demo.ctx.store.write("theme", options)
	view.add_child(demo)
	await get_tree().create_timer(0.2).timeout
	if sheet:
		demo._open_sheet()
		demo.toasts.say("추가됨: 세미나 발표 자료", "실행 취소", func() -> void: pass)
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("res://shots/%s.png" % name)
	view.queue_free()

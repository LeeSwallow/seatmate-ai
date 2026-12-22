extends Node
## 화면을 크기별로 찍는다. 결과는 임시 프로젝트의 shots/에 남는다.
## -- cans 처럼 이름을 주면 그것만 찍는다

const Fake := preload("fake_ctx.gd")
const Module := preload("../minigames_module.gd")
const ThemeModule := preload("../../theme/theme_module.gd")


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute("res://shots")
	var only := OS.get_cmdline_user_args()
	for spec: Array in [
		["shelf-1280", Vector2i(1280, 720), "", 0.0, {mode = "light"}], ["shelf-1920-dark", Vector2i(1920, 1080), "", 0.0, {mode = "dark"}],
		["cans-ready-1280", Vector2i(1280, 720), "cans", 0.0, {mode = "light"}], ["cans-1280", Vector2i(1280, 720), "cans", 4.0, {mode = "light"}], ["cans-late-1920", Vector2i(1920, 1080), "cans", 10.0, {mode = "light"}],
		["refs-1280", Vector2i(1280, 720), "refs", 2.4, {mode = "light"}], ["refs-1920", Vector2i(1920, 1080), "refs", 4.2, {mode = "light"}],
		["sill-look-1280", Vector2i(1280, 720), "sill", 1.5, {mode = "light"}], ["sill-closing-1280", Vector2i(1280, 720), "sill", 3.4, {mode = "light"}], ["sill-find-1920", Vector2i(1920, 1080), "sill", 7.6, {mode = "light"}],
		["doodle-1280", Vector2i(1280, 720), "doodle", 3.0, {mode = "light"}], ["doodle-1920", Vector2i(1920, 1080), "doodle", 8.0, {mode = "light"}],
		["pause-1280", Vector2i(1280, 720), "sill", -1.0, {mode = "light"}], ["result-1280", Vector2i(1280, 720), "doodle", 90.0, {mode = "light"}], ["result-1920-150", Vector2i(1920, 1080), "cans", 90.0, {mode = "light", scale = 1.5}],
	]:
		if only.is_empty() or Array(only).any(func(n: String) -> bool: return spec[0].begins_with(n)):
			await _shot(spec)
	get_tree().quit()


func _shot(spec: Array) -> void:
	var view := SubViewport.new()
	view.size = spec[1]
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var ctx := Fake.make("2026-12-22 14:00")
	ctx.store.write("theme", spec[4])
	ctx.store.write("minigames", {version = 1, games = {cans = {plays = 3, best = 88, level = 2, last = "good"}, doodle = {plays = 1, best = 80, level = 1, last = "good"}}})
	var themes := ThemeModule.new()
	var m := Module.new()
	add_child(themes)
	add_child(m)
	themes.setup(ctx)
	m.setup(ctx)
	m.theme = themes.theme
	var s: Control = m.make_screen()
	view.add_child(s)
	if spec[2] != "":
		m.open(spec[2], 20, 0 if spec[2] == "cans" else 2)
		while s._play._state != &"ready":
			await get_tree().process_frame
		if spec[3] != 0.0:
			s._play.play()
			var game: Control = s._play.stage.game
			game.autoplay = true
			var left: float = absf(spec[3])
			while left > 0.0 and s._play._state == &"play":
				for i in 4: # 네 배로 빠르게 돌린다
					game.step(1.0 / 60.0)
					left -= 1.0 / 60.0
				await get_tree().process_frame
			game.autoplay = spec[3] > 60.0
			if spec[3] < 0.0:
				s._play.pause()
			s._play.stage.running = false
	await get_tree().create_timer(0.5).timeout
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png("res://shots/mini-%s.png" % spec[0])
	m.teardown()
	m.queue_free()
	themes.teardown()
	themes.queue_free()
	view.queue_free()
	await get_tree().process_frame

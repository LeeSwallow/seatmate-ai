extends "window_script.gd"
## 노트가 떠 있는 채로 앱을 끌 때 죽지 않는지 본다. 창을 띄워야 드러난다(창 없이는 늘 0이다).
## 엔진은 이 스크립트가 끝난 뒤에 죽으므로, 판정은 프로세스가 끝난 값으로 한다. dev.ps1 quit가 경우마다 여러 번 돌려 센다.
##   pwsh -File tests/dev.ps1 quit
##   pwsh -File tests/dev.ps1 run -s res://modules/notes/tests/exit_check.gd -- <경우>
##
## 경우 (모두 노트를 내리지 않은 채로 끈다)
##   idle         띄워 두었다가 끈다
##   thumb        작은 그림을 찍기 시작한 프레임에 끈다
##   turn         페이지를 넘긴 프레임에 끈다. 앞 페이지의 그림은 아직 찍는 중이다
##   png          PNG로 내보내기 시작한 프레임에 끈다
##   tablet       3D 태블릿 화면에서 페이지를 넘기고 바로 끈다
##   bare         데모 없이 모듈과 화면만 둔다. 본 앱이 teardown을 부르지 않고 끄는 경우다
##   orphan       bare에서 화면을 떼어 어디에도 붙이지 않은 채 작은 그림을 찍다가 끈다

const Module := preload("../notes_module.gd")
const FakeCtx := preload("fake_ctx.gd")
const Renderer := preload("../view/page_renderer.gd")


func go() -> void:
	var how := OS.get_cmdline_user_args()
	var mode: String = how[0] if not how.is_empty() else "idle"
	var screen: Control
	if mode in ["bare", "orphan"]:
		screen = await _bare()
	else:
		var demo := fresh_demo()
		await wait(0.6)
		screen = demo.module.make_screen()
		if mode == "tablet":
			demo.show_full(false)
			await wait(0.6)
	match mode:
		"thumb":
			screen._take_thumb()
		"turn", "tablet":
			_open_other(screen)
		"png":
			screen.save_png(OUT + "exit-check.png")
		"orphan":
			screen.get_parent().remove_child(screen)
			screen._take_thumb()
	print("%s: 찍는 중 %d, 남은 그림 %d. 지금 끈다" % [mode, _pending(screen), Renderer.alive])
	# 바로 끈다. 찍던 그림이 끝나기 전에 엔진이 내려가야 이 시험이 뜻이 있다
	quit(1 if _watcher.errors > 0 else 0)


func _bare() -> Control:
	var ctx := FakeCtx.make()
	ctx.store = FakeCtx.Store.new(OUT + "store-exit")
	var module := Module.new()
	root.add_child(module)
	module.setup(ctx)
	if module.library.books.is_empty():
		preload("sample.gd").fill(module.library)
	var layer := CanvasLayer.new()
	root.add_child(layer)
	var screen := module.make_screen()
	layer.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	await wait(0.6)
	return screen


func _open_other(screen: Control) -> void:
	for id: String in screen.library.pages:
		if id != screen.page_id:
			screen.open_page(id)
			return


func _pending(screen: Control) -> int:
	var list: Array = screen.page_view._letting_go.duplicate()
	list.append(screen.page_view.renderer)
	var count := 0
	for r: Renderer in list:
		if r != null:
			count += r._shots.size()
	return count

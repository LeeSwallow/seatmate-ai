extends SceneTree
# 켠 직후 몇 장을 찍어 얼굴이 언제 나타나는지 본다
const Rig := preload("res://modules/character/core/character_rig.gd")
const Stage := preload("res://modules/character/demo_stage.gd")
func _init() -> void: _run.call_deferred()
func _run() -> void:
	var raw := OS.get_cmdline_user_args().has("raw")
	root.size = Vector2i(300, 300)
	var stage := Stage.new()
	root.add_child(stage)
	var avatar: Node3D = (load("res://avatar/character.vrm") as PackedScene).instantiate()
	root.add_child(avatar)
	var eye := Camera3D.new()
	root.add_child(eye)
	Stage.place(eye, "close")
	eye.current = true
	if not raw:
		var rig := Rig.new()
		root.add_child(rig)
		rig.attach(avatar, "res://modules/character", { camera = eye, chair = stage.chair, user_dir = "" })
		print("얼굴 만들기 ", rig.face.built_ms, "ms")
	var sheet := Image.create(300 * 8, 300, false, Image.FORMAT_RGB8)
	for i in 8:
		var t := Time.get_ticks_msec()
		await RenderingServer.frame_post_draw
		var img := root.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(img, Rect2i(0, 0, 300, 300), Vector2i(i * 300, 0))
		print(i, " ", Time.get_ticks_msec() - t, "ms")
	sheet.save_png("res://shots/first%s.png" % ("_raw" if raw else ""))
	quit()

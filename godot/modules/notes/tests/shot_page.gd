extends SceneTree
const Synth := preload("synth.gd")
const PageDoc := preload("../core/page_doc.gd")
const PageView := preload("../view/page_view.gd")
func _init() -> void:
	_go()
func _go() -> void:
	await process_frame
	root.size = Vector2i(1280, 900)
	var bg := ColorRect.new()
	bg.color = Color("#e9edf4")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var v := PageView.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(v)
	await process_frame
	var doc := PageDoc.new()
	var y := Synth.new(3)
	doc.add([y.trace(PackedVector2Array([Vector2(300, 370), Vector2(900, 372)]), {"tool": 3, "color": Color("#ffe45c"), "width": 48.0})])
	doc.add(y.write("강의 정리 3주차", Vector2(300, 340), 56.0))
	doc.add(y.write("만년필로 쓴 글씨", Vector2(300, 500), 56.0, {"tool": 1, "width": 8.0, "color": Color("#1f4fb0")}))
	doc.add(y.write("연필로 쓴 글씨 2048", Vector2(300, 660), 56.0, {"tool": 2, "width": 8.0, "color": Color("#3a3f4a")}))
	doc.add(y.write("마우스로 쓴 만년필", Vector2(300, 820), 56.0, {"tool": 1, "width": 8.0, "mouse": true}))
	for t in 4:
		doc.add([y.trace(PackedVector2Array([Vector2(1200, 1000 + t * 90), Vector2(1400, 940 + t * 90), Vector2(1600, 1040 + t * 90), Vector2(1900, 960 + t * 90)]), {"tool": t, "width": [7.0, 12.0, 14.0, 48.0][t], "color": Color("#1d2430") if t < 3 else Color("#a6ec8f")})])
	doc.set_blocks([{"id": "a", "x": 280.0, "y": 960.0, "w": 800.0, "text": "친 글은 줄 위에 앉는다. 이진 탐색 트리는 왼쪽이 작고 오른쪽이 크다.", "size": 46, "step": 80.0}])
	v.show_page(doc)
	v.fit()
	for i in 6: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.out/page1.png")
	v.zoom_at(Vector2(300, 250), 4.5)
	v.origin = -Vector2(280, 300) * v.zoom
	v._clamp()
	for i in 20: await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.out/page2.png")
	print("tiles ", v.renderer._tiles.size(), " mb ", v.renderer.memory_mb(), " baked ", v.renderer.baked)
	print(ProjectSettings.globalize_path("user://"))
	v.free()
	quit()

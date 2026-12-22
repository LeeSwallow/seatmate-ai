extends SceneTree
## 그림 여러 장을 한 장으로 모은다: godot --headless --path godot -s res://app/tests/sheet.gd -- 나갈.png 가로칸 칸너비 그림...
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var cols := int(a[1])
	var w := int(a[2])
	var list: Array[Image] = []
	for i in range(3, a.size()):
		var one := Image.load_from_file(a[i]) # 전체 경로로 준다
		if one == null:
			quit(1)
			return
		one.resize(w, roundi(w * one.get_height() / float(one.get_width())), Image.INTERPOLATE_LANCZOS)
		one.convert(Image.FORMAT_RGB8)
		list.append(one)
	var h := 0
	for one in list: h = maxi(h, one.get_height())
	var sheet := Image.create_empty(cols * w, ceili(list.size() / float(cols)) * h, false, Image.FORMAT_RGB8)
	for i in list.size():
		sheet.blit_rect(list[i], Rect2i(Vector2i.ZERO, list[i].get_size()), Vector2i(i % cols * w, i / cols * h))
	if a[0].ends_with(".jpg"): sheet.save_jpg(a[0], 0.88)
	else: sheet.save_png(a[0])
	quit()

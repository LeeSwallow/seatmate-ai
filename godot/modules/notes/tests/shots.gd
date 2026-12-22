extends "window_script.gd"
## 화면을 크기마다 찍어 res://.out에 둔다. 창이 잠깐 뜬다.
##   pwsh -File tests/dev.ps1 run -s res://modules/notes/tests/shots.gd


func go() -> void:
	var demo := fresh_demo()
	var s: Control = demo.module.make_screen()
	var lib: RefCounted = demo.module.library
	for size: Vector2i in [Vector2i(1920, 1080), Vector2i(1280, 720)]:
		root.size = size
		await wait(0.3)
		var tag := "%d" % size.x
		var pages: Array = lib.books[0].pages
		for i in 3: # 썸네일이 생기도록 한 번씩 편다
			s.open_page(pages[i])
			await wait(0.6)
		s.open_page(pages[0])
		s.page_view.fit()
		await shot("main-" + tag)
		s.open_page(pages[1])
		await shot("cornell-" + tag)
		s.open_page(pages[0])
		await wait(0.3)
		s.set_mode(2)
		var list: Array = s.page_view.doc.near(Rect2(560, 1200, 1000, 700))
		s.page_view.pan(Vector2(0, -400))
		var picked: Array = s.page_view.selected
		picked.assign(list)
		s.page_view.select(picked.duplicate(), [] as Array[Dictionary])
		await shot("lasso-" + tag)
		s.page_view.drop_selection()
		s.set_mode(0)
		s._open_templates(s._tools.get_child(s._tools.get_child_count() - 4), false)
		await shot("menu-" + tag)
		s._shut()
		s._open_books()
		await shot("books-" + tag)
		s._shut()
		s._side_forced = 1
		s._fold()
		s._search.text = "ㅎㅅ"
		s._refresh_side()
		await shot("search-" + tag)
		s._search.text = ""
		s._side_forced = 0
		s._fold()
		s._refresh_side()
	root.size = Vector2i(1024, 700)
	await wait(0.3)
	s._side_forced = 1
	s._fold()
	await shot("narrow")
	root.size = Vector2i(1920, 1080)
	demo.show_full(false)
	await wait(0.5)
	await shot("tablet")
	s.page_view.zoom_at(Vector2(700, 400), 1.8)
	await shot("tablet-zoom")
	demo.queue_free()

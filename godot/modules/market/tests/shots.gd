extends SceneTree
## 화면을 찍는다. godot --path modules/market/dev -s res://modules/market/tests/shots.gd -- [장면 이름 ...]
## 그림은 dev/shots에 남는다.

const Fake := preload("fake_ctx.gd")
const Demo := preload("../demo.gd")

const BIG := Vector2i(1920, 1080)
const SMALL := Vector2i(1280, 720)
const SQUARE := Vector2i(1600, 1100)
const TABLET := Vector2i(1280, 871)

var demo: Control
var box: SubViewport


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	DirAccess.make_dir_recursive_absolute("res://shots")
	var want := OS.get_cmdline_user_args()
	for s: Array in _list():
		if not want.is_empty() and not want.has(s[0]):
			continue
		await _shoot(s[0], s[1], s[2], s[3] if s.size() > 3 else {})
	quit()


func _list() -> Array:
	var detail := func(id: String) -> Callable: return func(v: Control) -> void: v.open_to({"id": id})
	return [
		["home", BIG, func(_v: Control) -> void: pass],
		["home_small", SMALL, func(_v: Control) -> void: pass],
		["home_dark", BIG, func(_v: Control) -> void: pass, {"dark": true}],
		["home_150", SMALL, func(_v: Control) -> void: pass, {"scale": 1.5}],
		["home_narrow", Vector2i(800, 1000), func(_v: Control) -> void: pass],
		["outfits", BIG, func(v: Control) -> void: v.go("outfit")],
		["search", SMALL, _search.bind("ㅋㄷㄱ")],
		["search_none", SMALL, _search.bind("잠수함")],
		["owned", TABLET, func(v: Control) -> void: v.go("@owned")],
		["outfit", BIG, detail.call("outfit.campus")],
		["outfit_small", SMALL, detail.call("outfit.office")],
		["outfit_tablet", TABLET, detail.call("outfit.office")],
		["outfit_150", SMALL, detail.call("outfit.campus"), {"scale": 1.5}],
		["character", BIG, detail.call("character.harin")],
		["motion", BIG, detail.call("motion_pack.cheer")],
		["expression", BIG, detail.call("expression_pack.joy")],
		["note", BIG, func(v: Control) -> void:
			v.go("note_template")
			v.show_detail("note_template.cornell")],
		["note_seminar", SMALL, detail.call("note_template.seminar")],
		["game", BIG, detail.call("minigame.cans")],
		["game_refs", SMALL, detail.call("minigame.refs")],
		["game_sill", SMALL, detail.call("minigame.sill")],
		["motion_full", SMALL, _then.bind("motion_pack.talk", "view", "full")],
		["sit", BIG, _then.bind("outfit.campus", "pose", "sit")],
		["wave", BIG, _then.bind("outfit.campus", "pose", "wave")],
		["wave_a", SQUARE, _then.bind("outfit.office", ["pose", "view"], ["wave", "upper"])],
		["wave_b", SQUARE, _then.bind("outfit.campus", ["pose", "view"], ["wave", "upper"])],
		["open_a", SQUARE, _then.bind("outfit.office", ["pose", "view"], ["open", "upper"])],
		["open_b", SQUARE, _then.bind("outfit.cardigan", ["pose", "view"], ["wave", "upper"])],
		["face", SMALL, _then.bind("outfit.campus", "view", "face")],
		["night", SMALL, _then.bind("outfit.campus", "light", "night")],
		["sunset", SMALL, _then.bind("outfit.campus", "light", "sunset")],
		["theme", BIG, detail.call("theme.fir")],
		["room", BIG, detail.call("room_pack.plain")],
		["empty", BIG, _empty.bind("voice")],
		["voice", SMALL, detail.call("voice.computer")],
		["opened", BIG, func(v: Control) -> void:
			v.open_to({"id": "outfit.campus"})
			v.detail.act()
			v.detail.act()],
	]


# 미리보기가 뜬 뒤에 조작 하나를 누른다
func _then(v: Control, id: String, control: Variant, value: Variant) -> void:
	v.open_to({"id": id})
	while demo.market.stage.state == "loading":
		await process_frame
	if control is Array:
		for i in control.size():
			demo.market.stage.current.put(control[i], value[i])
	else:
		demo.market.stage.current.put(control, value)


# 항목이 하나도 없는 갈래. 그 갈래의 항목을 목록에서 빼고, 다른 모듈이 그 갈래를 열어 달라고 한 것처럼 간다
func _empty(v: Control, kind: String) -> void:
	var c: Object = demo.market.catalog
	for id: String in c.entries.keys():
		if c.entries[id].kind == kind:
			c.entries.erase(id)
	v._draw_nav()
	v.open_to({"kind": kind})


func _search(v: Control, words: String) -> void:
	v._find.text = words
	v._find.text_changed.emit(words)


func _shoot(name: String, size: Vector2i, act: Callable, look := {}) -> void:
	box = SubViewport.new() # 창 크기와 상관없이 정한 크기로 그린다
	box.size = size
	box.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	box.gui_embed_subwindows = true
	root.add_child(box)
	demo = Demo.new()
	demo.ctx = Fake.make("2026-12-22 10:00")
	demo.look.merge(look, true)
	demo.look.motion = false
	box.add_child(demo)
	for i in 4:
		await process_frame
	await act.call(demo.view)
	var end := Time.get_ticks_msec() + 25000
	await create_timer(0.4).timeout
	while (demo.market.stage.state == "loading" or demo.market.loader.waiting() > 0) and Time.get_ticks_msec() < end:
		await process_frame
	await create_timer(1.2).timeout
	await RenderingServer.frame_post_draw
	box.get_texture().get_image().save_png("res://shots/%s.png" % name)
	print("%s  상태 %s %s  미리보기 %.0fMB  그림 %.0fMB" % [name, demo.market.stage.state, demo.market.stage.message, demo.market.stage.held / 1048576.0, demo.market.thumbs.held / 1048576.0])
	demo.market.teardown()
	box.queue_free()
	await process_frame
	await process_frame

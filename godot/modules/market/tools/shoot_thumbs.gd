extends SceneTree
## 카드에 쓰는 그림을 찍는다. 자세히 보기와 같은 미리보기를 4:5로 그려 thumbs/<id>.webp에 둔다.
##   godot --path modules/market/dev -s res://modules/market/tools/shoot_thumbs.gd            그림이 없는 항목만
##   godot --path modules/market/dev -s res://modules/market/tools/shoot_thumbs.gd -- all     모두 다시
##   godot --path modules/market/dev -s res://modules/market/tools/shoot_thumbs.gd -- theme   이름이 theme으로 시작하는 것만
## item.json에 thumbnail이 있는 항목은 그 그림을 쓰므로 찍지 않는다. 찍은 뒤에는 --import를 한 번 돌린다.

const Fake := preload("../tests/fake_ctx.gd")
const Market := preload("../market.gd")
const Builder := preload("../../theme/theme_builder.gd")
const OUT := "res://modules/market/thumbs"
const SIZE := Vector2i(480, 576)
# 갈래마다 그림에 어울리는 모습. [조작, 값]
const POSE := {
	"outfit": [["view", "full"]], "character": [["view", "upper"]], "motion_pack": [["view", "upper"]], "expression_pack": [["view", "face"]],
}
# 화면 조각은 크게 그려 줄인다. 글자가 카드에서 너무 크지 않게
const DRAW := {"theme": 1.6, "note_template": 2.2}

var market: Market


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var want := Array(OS.get_cmdline_user_args())
	market = Market.new()
	market.name = "Market"
	root.add_child(market)
	market.setup(Fake.make("2026-12-22 10:00"))
	for id: String in market.catalog.entries:
		var entry: Dictionary = market.catalog.get_entry(id)
		var path := OUT.path_join(id + ".webp")
		if entry.item.has("thumbnail") or entry.kind == "voice" or (want.is_empty() and FileAccess.file_exists(path)):
			continue
		if not want.is_empty() and not want.has("all") and not want.any(func(w: String) -> bool: return id.begins_with(w)):
			continue
		await _shoot(entry, path)
	market.teardown()
	market.queue_free()
	for i in 4: # 놓은 것이 다 치워진 뒤에 끝낸다
		await process_frame
	quit()


func _shoot(entry: Dictionary, path: String) -> void:
	var k: float = DRAW.get(entry.kind, 1.0)
	var box := SubViewport.new()
	box.size = Vector2i(Vector2(SIZE) * k)
	box.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(box)
	var host := Panel.new()
	host.theme = Builder.build({"motion": false})
	host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.add_theme_stylebox_override("panel", Builder.box(Color("#e9eef6"), 0))
	box.add_child(host)
	if entry.kind == "minigame":
		await _shoot_icon(entry, path, box, host)
		return
	market.stage.show(entry, host, false)
	while market.stage.state == "loading":
		await process_frame
	if market.stage.state != "shown":
		print("%s: %s" % [entry.id, market.stage.message])
	else:
		for p: Array in POSE.get(entry.kind, []):
			market.stage.current.put(p[0], p[1])
		var table: Variant = market.stage.current.get("table")
		if table is Object and table:
			table.turn_to(entry.item.get("x-thumb-turn", -16.0 if entry.kind in ["outfit", "character"] else -8.0))
			table._snap = 5.0
		await create_timer(1.3).timeout
		await RenderingServer.frame_post_draw
		var image := box.get_texture().get_image()
		if entry.kind == "note_template": # 종이의 왼쪽 위만 크게 보인다. 다 넣으면 글씨가 점으로 보인다
			var page: Rect2 = market.stage.current.paper.page()
			image = image.get_region(Rect2i(Vector2i(page.position) - Vector2i(26, 14), Vector2i(Vector2(SIZE) * 1.22)))
		image.resize(SIZE.x, SIZE.y, Image.INTERPOLATE_LANCZOS)
		image.convert(Image.FORMAT_RGB8)
		image.save_webp(path, true, 0.88)
		print("%s: %dKB" % [entry.id, FileAccess.get_file_as_bytes(path).size() / 1024])
	market.stage.leave()
	market.stage.clear()
	box.queue_free()
	await process_frame


# 게임은 한 장면을 잘라 내면 무엇인지 알기 어려워 게임이 가진 그림을 쓴다
func _shoot_icon(entry: Dictionary, path: String, box: SubViewport, host: Panel) -> void:
	var m: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(entry.folder.path_join("manifest.json")))
	var icon: Texture2D = load(entry.folder.path_join(m.get("icon", "icon.png")))
	var tint := host.get_theme_color(m.get("tint", "blue") + "_soft", "Seat") if host.has_theme_color(m.get("tint", "blue") + "_soft", "Seat") else Color("#e9eef6")
	host.add_theme_stylebox_override("panel", Builder.box(tint, 0))
	var art := TextureRect.new()
	art.texture = icon
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 34)
	host.add_child(art)
	await process_frame
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	var image := box.get_texture().get_image()
	image.convert(Image.FORMAT_RGB8)
	image.save_webp(path, true, 0.9)
	print("%s: 게임 그림" % entry.id)
	box.queue_free()
	await process_frame

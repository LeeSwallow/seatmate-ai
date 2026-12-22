extends PanelContainer
## 미니게임 화면. 고르는 책장과 노는 자리를 오간다. 크기는 어디에 넣든 그 자리에 맞춘다.

const UI := preload("../../theme/ui.gd")
const Day := preload("../core/day_kit.gd")
const Records := preload("../core/records.gd")
const PlayView := preload("play_view.gd")

var module: Node
var _shelf: Control
var _play: Control


func _init() -> void:
	theme_type_variation = &"Screen"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	module.opened.connect(_show)
	module.changed.connect(_on_changed)
	_show()


func _on_changed() -> void:
	if _shelf:
		_build_shelf()


func _show() -> void:
	if module.run:
		if _play:
			_play.begin()
			return
		if _shelf:
			_shelf.queue_free()
			_shelf = null
		_play = PlayView.new()
		_play.module = module
		add_child(_play)
		_play.begin()
		return
	if _play:
		_play.finish_up()
		_play.queue_free()
		_play = null
	_build_shelf()


func _build_shelf() -> void:
	if _shelf:
		_shelf.queue_free()
	var today: String = module.today()
	var id: String = module.daily_for(today)
	var list := UI.column(22, [UI.label("쉬는 시간 게임", &"Title")])
	if id != "":
		list.add_child(_today_card(id, today))
	list.add_child(UI.label("하고 싶은 게임 고르기", &"Heading"))
	var grid := UI.flow(14)
	for other: String in module.registry.ids():
		grid.add_child(_card(other))
	list.add_child(grid)
	_shelf = UI.scroll(UI.pad(list, 28, 22, 28, 28))
	add_child(_shelf)
	var first := _shelf.find_next_valid_focus()
	if first and _shelf.is_ancestor_of(first):
		first.grab_focus(true)


func _icon(m: Dictionary, size_px: int) -> TextureRect:
	var t := TextureRect.new()
	t.texture = load(m.folder.path_join(m.icon)) if ResourceLoader.exists(m.folder.path_join(m.icon)) else null
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(size_px, size_px)
	t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


func _today_card(id: String, day: String) -> Control:
	var m: Dictionary = module.registry.games[id]
	var done: Dictionary = module.done_on(day, id)
	var tags := UI.row(8, [UI.badge(Day.label(day), &"slate", &"Small"), UI.badge("%s분쯤" % _minutes(m), m.get("tint", "blue"), &"Small")])
	if done:
		tags.add_child(UI.badge("했음", &"green", &"Small"))
	var words := UI.column(8, [tags, UI.label("오늘의 게임: %s" % m.name, &"Heading", true), UI.label(m.about if done.is_empty() else done.line, &"Body", true)])
	words.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var go := UI.button("다시 하기" if done else "시작", &"Tonal" if done else &"Primary", func() -> void: module.open(id), &"play")
	var row := UI.row(20, [_icon(m, 132), words, go])
	return UI.card(UI.pad(row, 8, 4), &"Lifted")


func _card(id: String) -> Control:
	var m: Dictionary = module.registry.games[id]
	var g: Dictionary = module.state.games.get(id, {})
	var note := "가장 잘한 기록 %d점" % g.best if g.get("plays", 0) > 0 else "아직 안 해 봄"
	var col := UI.column(6, [
		UI.row(14, [_icon(m, 92), UI.column(4, [UI.label(m.name, &"Strong", true), UI.label(m.about, &"Small", true)])]),
		UI.row(8, [UI.line(note, &"Small"), UI.button("열기", &"Quiet", func() -> void: module.open(id, randi(), 0), &"right")]),
	])
	var card := UI.card(UI.pad(col, 4), &"Card")
	card.custom_minimum_size.x = 372 * UI.scale(self)
	return card


static func _minutes(m: Dictionary) -> String:
	return str(m.minutes) if m.minutes != floorf(m.minutes) else str(int(m.minutes))

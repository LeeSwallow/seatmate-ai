extends PanelContainer
## 미니게임 화면. 고르는 책장과 노는 자리를 오간다. 크기는 어디에 넣든 그 자리에 맞춘다.

const UI := preload("../../theme/ui.gd")
const Day := preload("../core/day_kit.gd")
const Records := preload("../core/records.gd")
const PlayView := preload("play_view.gd")

const SIDE := 28 # 책장 양옆의 여백
const GAP := 14 # 카드 사이
const CARD := 372.0 # 카드가 이보다 좁아지면 한 줄에 놓는 수를 줄인다
const CARD_MOST := 680.0 # 카드가 이보다 넓어지지 않게, 남는 폭은 양옆에 고루 나눈다
const ICON := 92.0 # 카드 그림의 기본 크기
const ICON_MOST := 124.0 # 한 줄에 다 들어갈 때 그림을 키우는 한도

var module: Node
var _shelf: ScrollContainer
var _play: Control
var _frame: MarginContainer # 책장의 여백. 넓은 창에서는 양옆 여백을 늘려 가운데에 모은다
var _grid: GridContainer
var _icons: Array[TextureRect] = []


func _init() -> void:
	theme_type_variation = &"Screen"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	module.opened.connect(_show)
	module.changed.connect(_on_changed)
	# 글자 크기를 바꾸면 카드의 가장 좁은 폭도 바뀐다. 이 신호가 올 때는 아직 예전 크기가 읽히므로 조금 미룬다
	theme_changed.connect(_fit_shelf, CONNECT_DEFERRED)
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
	_icons.clear()
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", GAP)
	_grid.add_theme_constant_override("v_separation", GAP)
	_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for other: String in module.registry.ids():
		_grid.add_child(_card(other))
	list.add_child(_grid)
	_frame = UI.pad(list, SIDE, 22, SIDE, 28)
	_shelf = UI.scroll(_frame)
	# 카드의 가장 좁은 폭이 화면까지 밀어 넓히면, 창을 줄여도 책장이 좁아지지 않아 다시 놓을 수가 없다
	_shelf.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	_shelf.resized.connect(_fit_shelf)
	add_child(_shelf)
	_fit_shelf()
	var first := _shelf.find_next_valid_focus()
	if first and _shelf.is_ancestor_of(first):
		first.grab_focus(true)


## 한 줄에 놓을 카드 수를 정한다. 카드는 줄의 폭을 똑같이 나눠 가져서 오른쪽만 비는 일이 없다.
## 줄마다 수가 고르게(4개면 4, 2+2) 놓고, 아주 넓은 창에서는 카드가 지나치게 넓어지지 않게 가운데에 모은다.
## 세로 막대의 자리는 막대가 없을 때도 빼고 센다. 막대가 생기고 없어질 때 줄 수가 오락가락하거나 옆으로 넘치지 않는다.
func _fit_shelf() -> void:
	if _grid == null or not is_instance_valid(_grid) or not is_instance_valid(_frame) or not is_instance_valid(_shelf):
		return
	var count := _grid.get_child_count()
	if count == 0:
		return
	var k := UI.scale(self)
	var wide := _shelf.size.x if _shelf.size.x > 0.0 else size.x
	var room := maxf(0.0, wide - SIDE * 2)
	var bar := _shelf.get_v_scroll_bar().get_combined_minimum_size().x
	var cols := plan_columns(room - bar, count, k)
	var card := (room - GAP * (cols - 1)) / cols
	var extra := 0.0
	if card > CARD_MOST * k:
		card = CARD_MOST * k
		extra = room - card * cols - GAP * (cols - 1)
	var side := SIDE + floori(extra / 2.0)
	var least := clampf(floorf(card - bar), 0.0, CARD * k) # 한 장도 다 못 놓는 좁은 창에서는 창에 맞춘다
	for c: Control in _grid.get_children():
		if c.custom_minimum_size.x != least:
			c.custom_minimum_size.x = least
	if _grid.columns != cols:
		_grid.columns = cols
	if _frame.get_theme_constant("margin_left") != side:
		_frame.add_theme_constant_override("margin_left", side)
		_frame.add_theme_constant_override("margin_right", side)
	var icon := ICON if ceili(count / float(cols)) > 1 else clampf(roundf(card * 0.26), ICON, ICON_MOST)
	for t: TextureRect in _icons:
		if is_instance_valid(t) and t.custom_minimum_size.x != icon:
			t.custom_minimum_size = Vector2(icon, icon)


## room 폭에 count개의 카드를 놓을 때 한 줄의 수. 들어가는 만큼 놓되, 마지막 줄에 하나만 남지 않게 줄마다 고르게 나눈다
static func plan_columns(room: float, count: int, k := 1.0) -> int:
	if count <= 0:
		return 1
	var most := clampi(floori((room + GAP) / (CARD * k + GAP)), 1, count)
	var rows := ceili(count / float(most))
	return ceili(count / float(rows))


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
	var icon := _icon(m, int(ICON))
	_icons.append(icon)
	var col := UI.column(6, [
		UI.row(14, [icon, UI.column(4, [UI.label(m.name, &"Strong", true), UI.label(m.about, &"Small", true)])]),
		UI.row(8, [UI.line(note, &"Small"), UI.button("열기", &"Quiet", func() -> void: module.open(id, randi(), 0), &"right")]),
	])
	var card := UI.card(UI.pad(col, 4), &"Card")
	card.custom_minimum_size.x = CARD * UI.scale(self)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL # 줄의 폭을 다른 카드와 똑같이 나눠 갖는다
	return card


static func _minutes(m: Dictionary) -> String:
	return str(m.minutes) if m.minutes != floorf(m.minutes) else str(int(m.minutes))

extends Control
## 마켓 화면. 어떤 크기에 놓아도 스스로 자리를 맞춘다(전체 화면, 1280×720, 태블릿 1280×871).
## 이 화면은 그리기만 한다. 열고 쓰는 일은 market.gd에 부탁한다.

signal closed

const UI := preload("../../theme/ui.gd")
const Builder := preload("../../theme/theme_builder.gd")
const Icons := preload("icons.gd")
const Card := preload("card.gd")
const Detail := preload("detail.gd")
const DragScroll := preload("drag_scroll.gd")
const Validator := preload("../schema/validator.gd")
const Catalog := preload("../core/catalog.gd")

const ROOM := 24 # 화면 가장자리와의 거리
const SPECIAL := {"": ["둘러보기", "shop"], "@owned": ["연 항목", "box"], "@liked": ["찜", "heart"], "@broken": ["문제 있는 항목", "warn"]}

var market: Node
var place := "" # 고른 곳: ""(둘러보기), 갈래, @owned, @liked, @broken, #모음
var text := ""
var sort := "new"
var tag := ""
var only_owned := false
var only_new := false
var only_fit := false
var detail: Detail
var toasts: Control
var cards: Array[Card] = []

var _back := Panel.new()
var _row := BoxContainer.new()
var _nav_box: PanelContainer
var _main: VBoxContainer
var _head: Control
var _filters: Container
var _find: LineEdit
var _scroll: ScrollContainer
var _page: VBoxContainer
var _detail_box: Control
var _narrow := false
var _keep := {} # 자세히 보기에서 돌아올 자리
var _built_for := Vector2.ZERO # 이 화면을 짠 때의 [너비, 글자 배율]


func _init(the_market: Node) -> void:
	market = the_market
	name = "MarketView"
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	clip_contents = true


func _ready() -> void:
	if not has_theme_color("accent", UI.SEAT): # 본 앱이 테마를 물려주지 않았을 때
		theme = Builder.build({})
	_back.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UI.follow(_back, func() -> void: _back.add_theme_stylebox_override("panel", Builder.box(UI.color(_back, &"bg"), 0)))
	add_child(_back)
	_row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_row.add_theme_constant_override("separation", 0)
	add_child(_row)
	toasts = UI.Toasts.new()
	add_child(toasts)
	_build()
	market.changed.connect(_on_changed)
	market.asked.connect(open_to)
	resized.connect(_fit)
	theme_changed.connect(_fit)
	_find.grab_focus.call_deferred()


func _exit_tree() -> void:
	if detail:
		detail.close()
	market.stage.clear()
	market.thumbs.clear()


# ── 뼈대 ──
func _is_narrow() -> bool:
	return size.x < 980.0 * lerpf(1.0, UI.scale(self), 0.5)


func _build() -> void:
	UI.clear(_row)
	_narrow = _is_narrow()
	_built_for = Vector2(size.x, UI.scale(self))
	_row.vertical = _narrow
	_nav_box = PanelContainer.new()
	var edge := Vector4i(14, 10, 14, 10) if _narrow else Vector4i(14, 18, 14, 14)
	UI.follow(_nav_box, func() -> void: _nav_box.add_theme_stylebox_override("panel", Builder.box(UI.color(_nav_box, &"surface"), 0, edge)))
	_row.add_child(_nav_box)
	_main = UI.column(0)
	_main.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_row.add_child(_main)

	_find = UI.field("항목 찾기", text)
	_find.clear_button_enabled = true
	UI.follow(_find, func() -> void:
		_find.add_theme_color_override("clear_button_color", UI.color(_find, &"muted"))
		_find.add_theme_color_override("clear_button_color_pressed", UI.color(_find, &"text")))
	_find.text_changed.connect(func(t: String) -> void:
		text = t
		_draw_page())
	_find.text_submitted.connect(func(_t: String) -> void:
		if not cards.is_empty():
			cards[0].cover.grab_focus())
	_find.gui_input.connect(_on_find_key)
	_filters = UI.flow(8)
	_head = UI.pad(UI.column(10, [UI.row(10, [_find, _sorter()]), _filters]), ROOM, 18, ROOM, 12)
	_main.add_child(_head)
	_page = UI.column(26)
	_scroll = DragScroll.on(UI.scroll(UI.pad(_page, ROOM, 4, ROOM, 90)))
	# 굴리기, 창 크기, 새로 그리기, 글의 줄바꿈은 모두 이 둘 가운데 하나를 다시 배치한다
	_scroll.sort_children.connect(_wake_soon)
	_page.sort_children.connect(_wake_soon)
	_main.add_child(_scroll)
	_draw_nav()
	_draw_page()


# 크기나 글자가 바뀌면 다시 짠다. 자세히 보는 중이면 돌아올 때 짠다
func _fit() -> void:
	if detail == null and _built_for.distance_to(Vector2(size.x, UI.scale(self))) > 0.01:
		_rebuild.call_deferred()


func _rebuild() -> void:
	if detail == null and is_inside_tree() and _built_for.distance_to(Vector2(size.x, UI.scale(self))) > 0.01:
		var at := _scroll.scroll_vertical
		_build()
		await get_tree().process_frame
		if is_instance_valid(_scroll):
			_scroll.scroll_vertical = at


func _sorter() -> Button:
	var b := OptionButton.new()
	b.language = UI.Tokens.KOREAN
	b.accessibility_name = "정렬"
	b.tooltip_text = "정렬"
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	for id: String in Catalog.SORTS:
		b.add_item(Catalog.SORTS[id])
		b.set_item_metadata(b.item_count - 1, id)
		if id == sort:
			b.select(b.item_count - 1)
	UI.follow(b, func() -> void: _dress_menu(b))
	b.item_selected.connect(func(i: int) -> void:
		sort = b.get_item_metadata(i)
		_draw_page())
	return b


# 고르는 목록도 화면과 같은 색과 글꼴로 보인다
func _dress_menu(b: OptionButton) -> void:
	var k := UI.scale(b)
	for state: String in ["normal", "hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(state, b.get_theme_stylebox(state, "Button"))
	b.add_theme_icon_override("arrow", UI.Icons.get_icon(&"down", roundi(18 * k)))
	b.add_theme_color_override("font_color", UI.color(b, &"text"))
	b.add_theme_font_size_override("font_size", roundi(16 * k))
	b.add_theme_constant_override("arrow_margin", 12)
	b.add_theme_constant_override("modulate_arrow", 1)
	var menu := b.get_popup()
	menu.add_theme_stylebox_override("panel", Builder.box(UI.color(b, &"raised"), 12, Vector4i(6, 6, 6, 6), 1, UI.color(b, &"line")))
	menu.add_theme_stylebox_override("hover", Builder.box(UI.color(b, &"accent_soft"), 8))
	menu.add_theme_color_override("font_color", UI.color(b, &"text"))
	menu.add_theme_color_override("font_hover_color", UI.color(b, &"accent_text"))
	menu.add_theme_font_size_override("font_size", roundi(16 * k))
	menu.add_theme_constant_override("v_separation", roundi(14 * k))


# ── 왼쪽(좁으면 위) 메뉴 ──
func _draw_nav() -> void:
	UI.clear(_nav_box)
	var list: BoxContainer = UI.row(4) if _narrow else UI.column(2)
	_nav_button(list, "")
	for kind: String in market.catalog.kinds:
		var n: int = market.catalog.query({"kind": kind}).size()
		if n > 0:
			_nav_button(list, kind, n)
	if not _narrow:
		list.add_child(UI.pad(HSeparator.new(), 12, 10))
	_nav_button(list, "@owned", market.catalog.query({"owned": market.shelf.owns}).size())
	_nav_button(list, "@liked", market.shelf.data.liked.size())
	if not market.catalog.problems.is_empty():
		_nav_button(list, "@broken", market.catalog.problems.size())
	var shut: Button = UI.icon_button(&"close", "마켓 닫기 (Esc)", close)
	if _narrow:
		var s := ScrollContainer.new()
		s.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		s.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
		s.follow_focus = true
		s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		s.add_child(list)
		_nav_box.custom_minimum_size.x = 0
		_nav_box.add_child(UI.row(10, [UI.label("마켓", &"Heading"), s, shut]))
		return
	_nav_box.custom_minimum_size.x = 236.0 * lerpf(1.0, UI.scale(self), 0.72)
	var head: HBoxContainer = UI.row(8, [UI.label("마켓", &"Title"), UI.space(), shut])
	_nav_box.add_child(UI.column(14, [UI.pad(head, 12, 0, 0, 0), DragScroll.on(UI.scroll(list))]))


func _nav_button(list: Container, id: String, count := -1) -> void:
	var title: String = SPECIAL[id][0] if SPECIAL.has(id) else market.catalog.kinds[id].label
	var b: Button = UI.button(title, &"Row", go.bind(id))
	b.toggle_mode = true
	b.button_pressed = place == id
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.size_flags_horizontal = Control.SIZE_FILL if _narrow else Control.SIZE_EXPAND_FILL
	b.set_meta(&"place", id)
	Icons.dress(b, SPECIAL[id][1] if SPECIAL.has(id) else id, 20)
	if count >= 0:
		b.accessibility_description = "%d개" % count
	if count >= 0 and not _narrow:
		var n: Label = UI.label(str(count), &"Caption")
		n.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		n.offset_right = -12
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		n.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(n)
	# 고른 메뉴는 옅은 강조색 바탕으로 보인다
	UI.follow(b, func() -> void:
		for state: String in ["pressed", "hover_pressed"]:
			var box: StyleBoxFlat = b.get_theme_stylebox("normal").duplicate()
			box.bg_color = UI.color(b, &"accent_soft")
			b.add_theme_stylebox_override(state, box)
		for c: String in ["font_pressed_color", "font_hover_pressed_color", "icon_pressed_color", "icon_hover_pressed_color"]:
			b.add_theme_color_override(c, UI.color(b, &"accent_text")))
	list.add_child(b)


## 메뉴의 한 곳으로 간다
func go(to: String) -> void:
	if detail:
		_drop_detail()
	place = to
	tag = ""
	_scroll.scroll_vertical = 0
	for b: Node in _nav_box.find_children("*", "Button", true, false):
		if b.has_meta(&"place"):
			b.set_pressed_no_signal(b.get_meta(&"place") == to)
	_draw_page()


## 다른 모듈이 부탁한 곳을 연다. { kind, id, collection }
func open_to(target: Dictionary) -> void:
	if market.catalog.has(str(target.get("id", ""))):
		go(market.catalog.get_entry(target.id).kind)
		show_detail(target.id)
	elif market.catalog.collections.has(str(target.get("collection", ""))):
		go("#" + target.collection)
	elif market.catalog.kinds.has(str(target.get("kind", ""))):
		go(target.kind)


# ── 가운데 ──
func _want() -> Dictionary:
	# 찾는 말이 있으면 잘 맞는 것부터 보인다. 정렬을 따로 골랐으면 그것을 따른다
	var w := {"text": text, "sort": "" if text.strip_edges() != "" and sort == "new" else sort, "tag": tag}
	if place.begins_with("#"):
		w.collection = place.substr(1)
	elif place == "@liked":
		w.only = market.shelf.data.liked
	elif place != "" and not place.begins_with("@"):
		w.kind = place
	if only_owned or place == "@owned":
		w.owned = market.shelf.owns
	if only_new:
		w.new_since = market.new_since()
	if only_fit:
		var who: Array = market.shelf.used("character")
		w.fits = who[0] if not who.is_empty() else ""
	return w


func _filtering() -> bool:
	return text.strip_edges() != "" or tag != "" or only_owned or only_new or only_fit


func _draw_filters() -> void:
	UI.clear(_filters)
	if place == "@broken":
		return
	if place != "@owned":
		_filter("연 항목만", only_owned, func(on: bool) -> void: only_owned = on)
	_filter("새 항목만", only_new, func(on: bool) -> void: only_new = on)
	if place in ["outfit", "", "@owned", "@liked"] or place.begins_with("#"):
		_filter("지금 캐릭터에 맞는 것", only_fit, func(on: bool) -> void: only_fit = on)
	if market.catalog.kinds.has(place):
		for t: String in market.catalog.tags(place).slice(0, 6):
			_filter(t, tag == t, func(on: bool) -> void: tag = t if on else "")
	if _filtering():
		_filters.add_child(UI.button("조건 지우기", &"Plain", clear_filters))


func _filter(title: String, on: bool, put: Callable) -> void:
	var b: Button = UI.chip(title, on)
	b.toggled.connect(func(now: bool) -> void:
		put.call(now)
		_draw_page()
		for c in _filters.get_children(): # 새로 그린 뒤에도 누른 자리에 초점을 둔다
			if c is Button and c.text == title:
				c.grab_focus())
	_filters.add_child(b)


func clear_filters() -> void:
	text = ""
	_find.text = ""
	tag = ""
	only_owned = false
	only_new = false
	only_fit = false
	_draw_page()
	_find.grab_focus()


func _draw_page() -> void:
	_draw_filters()
	UI.clear(_page)
	cards.clear()
	if place == "@broken":
		_draw_broken()
	elif place == "" and not _filtering():
		_draw_home()
	else:
		_draw_list()


func _draw_list() -> void:
	var found: Array[Dictionary] = market.catalog.query(_want())
	var title: String
	if text.strip_edges() != "":
		title = "‘%s’ 찾은 결과" % text.strip_edges()
	elif place.begins_with("#"):
		title = market.catalog.collections[place.substr(1)].label
	elif SPECIAL.has(place):
		title = SPECIAL[place][0] if place != "" else "모든 항목"
	else:
		title = market.catalog.kinds[place].label
	_page.add_child(UI.row(10, [UI.label(title, &"Title"), UI.label("%d개" % found.size(), &"Body")]))
	if place.begins_with("#") and text == "":
		_page.add_child(UI.label(market.catalog.collections[place.substr(1)].summary, &"Body", true))
	if found.is_empty():
		_draw_empty()
	else:
		_page.add_child(_make_grid(found))


# 처음 화면: 모음 하나를 크게, 그다음은 한 줄씩
func _draw_home() -> void:
	if market.catalog.entries.is_empty():
		_draw_empty()
		return
	var ids: Array = market.catalog.collections.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return market.catalog.collections[a].order < market.catalog.collections[b].order)
	var first := true
	var small: Container = UI.flow(8)
	for id: String in ids:
		var list: Array[Dictionary] = market.catalog.query({"collection": id})
		if list.is_empty():
			continue
		if first:
			first = false
			_page.add_child(_banner(id, list))
			var fresh: Array[Dictionary] = market.catalog.query({"new_since": market.new_since()})
			if not fresh.is_empty():
				_page.add_child(_shelf("새로 들어온 항목", "", fresh, func() -> void:
					only_new = true
					_draw_page()))
		elif list.size() < 3: # 항목이 적은 모음은 한 줄을 다 쓰지 않고 아래에 모은다
			small.add_child(UI.button("%s %d" % [market.catalog.collections[id].label, list.size()], &"Quiet", go.bind("#" + id)))
		else:
			_page.add_child(_shelf(market.catalog.collections[id].label, market.catalog.collections[id].summary, list, go.bind("#" + id)))
	if small.get_child_count() > 0:
		_page.add_child(UI.column(8, [UI.label("다른 모음", &"Heading"), small]))
	else:
		small.free()


func _banner(id: String, list: Array[Dictionary]) -> Control:
	var c: Dictionary = market.catalog.collections[id]
	var tint := Color(c.tint)
	var b := PanelContainer.new()
	UI.follow(b, func() -> void: b.add_theme_stylebox_override("panel", Builder.box(tint.darkened(0.12) if b.get_theme_constant("dark", UI.SEAT) else tint, 22, Vector4i(30, 24, 24, 24))))
	var title: Label = UI.label(c.label, &"Title")
	var words: Label = UI.label(c.summary, &"Body", true)
	for l: Label in [title, words]:
		l.add_theme_color_override("font_color", Color.WHITE)
	var see: Button = UI.button("%d개 모두 보기" % list.size(), &"Quiet", go.bind("#" + id))
	see.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var left: VBoxContainer = UI.column(8, [title, words, UI.pad(see, 0, 6, 0, 0)])
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	left.custom_minimum_size.x = 220
	var row: HBoxContainer = UI.row(12, [left])
	var room := size.x - _nav_box.custom_minimum_size.x - 420.0 * UI.scale(self)
	var shown: Array = list.filter(func(x: Dictionary) -> bool: return market.thumbs.path_of(x) != "")
	for e: Dictionary in shown.slice(0, clampi(int(room / 162.0), 0, 6)):
		var p: Button = picture(e, Vector2(150, 188), 14)
		p.pressed.connect(show_detail.bind(e.id))
		row.add_child(p)
	b.add_child(row)
	return b


## 그림만 있는 버튼. 배너와 '어울리는 것'에서 쓴다
func picture(e: Dictionary, box: Vector2, radius: int) -> Button:
	var b := Button.new()
	b.theme_type_variation = &"Bare"
	b.custom_minimum_size = box
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.tooltip_text = e.item.name
	b.accessibility_name = "%s 자세히 보기" % e.item.name
	var frame := Panel.new()
	frame.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UI.follow(frame, func() -> void: frame.add_theme_stylebox_override("panel", Builder.box(UI.color(frame, &"inset"), radius)))
	var art := TextureRect.new()
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.add_child(art)
	b.add_child(frame)
	if market.thumbs.path_of(e) == "":
		art.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		art.texture = Icons.get_icon(e.kind, 32)
		UI.follow(art, func() -> void: art.self_modulate = Color(UI.color(art, &"outline"), 0.6))
	market.thumbs.want(e, func(t: Texture2D) -> void:
		if is_instance_valid(art):
			art.texture = t)
	return b


# 한 줄에 들어가는 만큼만 보인다. 옆으로 미는 목록은 숨은 항목을 놓치기 쉬워 쓰지 않는다
func _shelf(title: String, about: String, list: Array[Dictionary], all: Callable) -> Control:
	var head: HBoxContainer = UI.row(12, [UI.label(title, &"Heading"), UI.line(about, &"Small")])
	var n := _count_columns()
	if list.size() > n:
		head.add_child(UI.button("모두 보기", &"Plain", all))
	return UI.column(8, [head, _make_grid(list.slice(0, n))])


func _make_grid(list: Array[Dictionary]) -> GridContainer:
	var g := GridContainer.new()
	g.columns = _count_columns()
	g.add_theme_constant_override("h_separation", 14)
	g.add_theme_constant_override("v_separation", 14)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for e in list:
		var c := Card.new(market, e)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		c.opened_detail.connect(show_detail)
		c.acted.connect(_on_act)
		cards.append(c)
		g.add_child(c)
	for i in maxi(0, g.columns - list.size()): # 한 줄이 안 차도 카드가 커지지 않게 빈 칸을 채운다
		g.add_child(UI.space())
	return g


func _count_columns() -> int:
	var room := size.x - (0.0 if _narrow else _nav_box.custom_minimum_size.x) - ROOM * 2 - 10
	return maxi(2, int((room + 14.0) / (214.0 * lerpf(1.0, UI.scale(self), 0.6) + 14.0)))


# 보이는 카드와 그 위아래 조금만 그림을 들고 있는다
func _wake() -> void:
	if not is_inside_tree() or detail:
		return
	var seen := _scroll.get_global_rect().grow_individual(0, 200, 0, 300)
	var far := seen.grow_individual(0, 1400, 0, 1400)
	for c in cards:
		var r := c.get_global_rect()
		if seen.intersects(r):
			c.wake()
		elif not far.intersects(r):
			c.rest()


# 목록이나 쪽이 자리를 다시 잡을 때마다 불린다. 카드가 옮겨지기 전에 재면 보이는 카드를
# 놓쳐 그림 없이 남으므로, 굴린 값이 바뀐 때나 새로 그린 때가 아니라 배치된 뒤에 잰다.
# 안쪽 칸의 배치까지 같은 프레임에 이어지니 다음 프레임에 한 번만 잰다.
# await로 기다리면 그 사이 화면이 없어질 때 오류가 나서, 한 번짜리로 이어 둔다
func _wake_soon() -> void:
	if is_inside_tree() and not get_tree().process_frame.is_connected(_wake):
		get_tree().process_frame.connect(_wake, CONNECT_ONE_SHOT)


func _draw_empty() -> void:
	var words: Array = {
		"@owned": ["아직 연 항목이 없습니다", "카드의 '열기'를 누르면 바로 열리고 여기에 모입니다."],
		"@liked": ["찜한 항목이 없습니다", "자세히 보기에서 하트를 누르면 여기에 모입니다."],
	}.get(place, ["항목이 없습니다", "폴더에 item.json을 넣으면 나타납니다."])
	if _filtering():
		words = ["찾는 항목이 없습니다", "첫소리만 적어도 찾습니다. 예: ㅋㄷㄱ → 카디건"]
	var b: Button = UI.button("조건 지우기", &"Tonal", clear_filters) if _filtering() else UI.button("둘러보기", &"Tonal", go.bind(""))
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var box: VBoxContainer = UI.column(10, [UI.label(words[0], &"Heading", true), UI.label(words[1], &"Body", true), b])
	for l: Node in box.get_children():
		if l is Label:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_page.add_child(UI.pad(box, 20, 80))


func _draw_broken() -> void:
	var again: Button = UI.button("다시 찾기", &"Tonal", func() -> void:
		market.rescan()
		if market.catalog.problems.is_empty():
			go(""), &"repeat")
	again.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_page.add_child(UI.column(10, [
		UI.label("문제 있는 항목", &"Title"),
		UI.label("목록 파일을 읽지 못해 마켓에 나오지 않는 폴더입니다. 고친 뒤 '다시 찾기'를 누르세요.", &"Body", true), again]))
	for p: Dictionary in market.catalog.problems:
		var title: String = p.item.name if p.item.get("name") is String else p.folder.get_file()
		var box: VBoxContainer = UI.column(6, [UI.label(title, &"Strong", true), UI.label(ProjectSettings.globalize_path(p.folder), &"Caption", true)])
		for e: Dictionary in p.errors:
			box.add_child(UI.label(Validator.line(e), &"Body", true))
		if p.folder.begins_with("user://"):
			var b: Button = UI.button("폴더 열기", &"Quiet", func() -> void: OS.shell_open(ProjectSettings.globalize_path(p.folder)))
			Icons.dress(b, "folder", 18)
			b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			box.add_child(b)
		_page.add_child(UI.card(box))


# ── 누르기 ──
func _on_act(id: String) -> void:
	if market.gate.check(id).state != "owned":
		var r: Dictionary = market.open(id)
		toasts.say(r.message, "되돌리기", market.take_back.bind(id) if r.ok else Callable())
		return
	var r: Dictionary = market.use(id)
	if r.get("leave", false):
		close()
		return
	toasts.say(r.message, "되돌리기", r.undo)


func show_detail(id: String) -> void:
	if not market.catalog.has(id):
		return
	if detail:
		_drop_detail()
	else:
		_keep = {"scroll": _scroll.scroll_vertical, "focus": id}
	_head.visible = false
	_scroll.visible = false
	_nav_box.visible = size.x - _nav_box.size.x > 900.0 * lerpf(1.0, UI.scale(self), 0.6) or _narrow
	for c in cards: # 보이지 않는 동안 카드의 그림은 놓는다
		c.rest()
	detail = Detail.new(market, self, market.catalog.get_entry(id))
	detail.picked.connect(show_detail)
	var back: Button = UI.button("목록으로", &"Plain", leave_detail, &"left")
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var hold := Control.new()
	hold.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hold.add_child(detail)
	_detail_box = UI.pad(UI.column(8, [back, hold]), ROOM, 12, ROOM, 20)
	_detail_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_main.add_child(_detail_box)
	detail.main_button.grab_focus()
	market.tell_preview(true, detail.entry)


func leave_detail() -> void:
	if detail == null:
		return
	_drop_detail()
	_rebuild()
	for c in cards:
		c.refresh()
		if c.entry.id == _keep.get("focus", ""):
			c.cover.grab_focus()
	await get_tree().process_frame
	if is_inside_tree() and is_instance_valid(_scroll):
		_scroll.scroll_vertical = _keep.get("scroll", 0)


func _drop_detail() -> void:
	detail.close()
	market.tell_preview(false, detail.entry)
	detail = null
	_main.remove_child(_detail_box)
	_detail_box.queue_free()
	_detail_box = null
	_head.visible = true
	_scroll.visible = true
	_nav_box.visible = true


func _on_changed(id: String) -> void:
	market.stage.clear() # 입은 것이 바뀌면 남겨 둔 미리보기의 '지금 옷'도 달라진다
	if id == "" and detail == null:
		_draw_page()
	for c in cards:
		c.refresh()
	if detail:
		detail.refresh()
	_draw_nav()


func close() -> void:
	if detail:
		_drop_detail()
	closed.emit()
	market.tell_closed()


## Esc 한 번에 한 걸음 물러난다: 자세히 보기 → 걸러 보기 → 둘러보기 → 닫기
func step_back() -> void:
	if detail:
		leave_detail()
	elif _filtering():
		clear_filters()
	elif place != "":
		go("")
	else:
		close()


# 찾기 칸은 Esc를 받으면 적기만 멈추고 삼킨다. 처음 초점이 여기에 있으니
# 칸이 받기 전에 가로채서 다른 곳에서 누를 때와 똑같이 물러난다.
# 한글을 조합하는 중이면 그 Esc는 조합을 끝내는 데 쓴다
func _on_find_key(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_cancel") and not _find.has_ime_text():
		_find.accept_event()
		step_back()


func _unhandled_key_input(ev: InputEvent) -> void:
	if ev.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		step_back()
	elif ev is InputEventKey and ev.pressed and detail == null and ((ev.keycode == KEY_F and ev.ctrl_pressed) or ev.keycode == KEY_SLASH):
		get_viewport().set_input_as_handled()
		_find.grab_focus()

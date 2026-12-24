extends Control
## 노트 화면. 왼쪽에 노트와 페이지, 위에 도구, 가운데에 종이가 있다.
## 화면 전체에도, 3D 태블릿의 작은 화면(SubViewport)에도 같은 것을 쓴다. 옮길 때는 부모만 바꾸면 된다.

const Platform := preload("../../platform/platform.gd")
const Style := preload("style.gd")
const Icons := preload("icons.gd")
const PageView := preload("page_view.gd")
const Library := preload("../core/library.gd")
const Templates := preload("../core/templates.gd")
const TextLayout := preload("../core/text_layout.gd")
const InkMath := preload("../core/ink_math.gd")
const Stroke := preload("../core/stroke.gd")
const Pdf := preload("../core/pdf_export.gd")
const Journal := preload("../core/journal_import.gd")

const SIDE := 268
const THUMB := Vector2(108, 153)
const NARROW := 1270.0 # 이보다 좁으면 왼쪽을 접고, 펴면 종이 위에 겹친다
const PEN_ICONS := ["ballpoint", "fountain", "pencil", "marker"]
const BOOK_COLORS := ["#3f6fb5", "#3a8a6d", "#b0574a", "#7a5c8e", "#a67a2f", "#4b5568"]
const PNG_SCALE := 0.8 # 0.1mm당 픽셀. 200dpi쯤이다

signal close_wanted
signal full_wanted
signal link_opened(link: Dictionary)
signal writing(active: bool)
signal tasks_wanted ## 이을 할 일을 고르려고 한다. 받는 쪽이 tasks를 채운다

var library: Library
var style: Style
var page_view: PageView
var tasks := {} # 할 일 번호 -> 제목. 통로로 들은 것만 안다
var book_id := ""
var page_id := ""
var on_tablet := false # 3D 태블릿 안이면 왼쪽을 접고 창 단추를 바꾼다

var _pens: Array[Dictionary] = []
var _pen := 0
var _clip := {}
var _thumbs := {} # 페이지 번호 -> Texture2D
var _thumb_wait := 0.0
var _waiting := false

var _row: HBoxContainer
var _side: PanelContainer
var _side_forced := 0 # 0 자동, 1 폄, -1 접음
var _book_button: Button
var _search: LineEdit
var _list: VBoxContainer
var _tools: HBoxContainer
var _tool_buttons := {}
var _options: HBoxContainer
var _undo: Button
var _redo: Button
var _title: LineEdit
var _links: HBoxContainer
var _where: Label
var _zoom: Button
var _pick_bar: PanelContainer
var _cover: Control
var _toast: PanelContainer
var _toast_label: Label
var _toast_button: Button
var _toast_action := Callable()
var _toast_left := 0.0


func setup(new_library: Library, look: Theme = null) -> void:
	library = new_library
	style = Style.new(look)
	theme = style.theme()
	for i in InkMath.pens.size():
		var p := InkMath.pens[i]
		_pens.append({"tool": int(p.tool), "width": float(p.widths[1]), "color": Color(_palette(i)[0])})
	_build()
	library.changed.connect(_refresh_side)
	library.trouble.connect(func(m: String) -> void: toast(m))


## 색과 글꼴을 바꾼다. 펼친 페이지와 보던 자리는 그대로 둔다.
func restyle(look: Theme) -> void:
	style = Style.new(look)
	theme = style.theme()
	page_view.get_parent().remove_child(page_view)
	for c in page_view.get_children():
		if c != page_view._editor:
			c.free()
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_tool_buttons = {}
	_build()
	if page_id != "":
		_title.text = library.pages[page_id].title
		_refresh_side()
		_refresh_links()
		_refresh_undo()
		_on_view()


static func _palette(pen: int) -> Array:
	return InkMath.marker_colors if pen == Stroke.Tool.MARKER else InkMath.ink_colors


# ---------- 뼈대 ----------

func _build() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var back := ColorRect.new()
	back.color = style.colors.bg
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	back.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(back)
	_row = HBoxContainer.new()
	_row.set_anchors_preset(Control.PRESET_FULL_RECT)
	_row.add_theme_constant_override(&"separation", 0)
	add_child(_row)
	_side = _build_side()
	_row.add_child(_side)
	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override(&"separation", 0)
	_row.add_child(main)
	main.add_child(_build_tools())
	main.add_child(_build_title())
	var mode := PageView.Mode.PEN
	if page_view == null:
		page_view = PageView.new()
		page_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
		page_view.selection_changed.connect(_refresh_pick_bar)
		page_view.view_changed.connect(_on_view)
		page_view.mode_wanted.connect(set_mode)
		page_view.turn_wanted.connect(turn)
		page_view.writing.connect(func(on: bool) -> void: writing.emit(on))
	else:
		mode = page_view.mode
	main.add_child(page_view)
	page_view.add_child(_build_where())
	_pick_bar = _panel(8)
	_pick_bar.visible = false
	add_child(_pick_bar)
	_cover = Control.new()
	_cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cover.visible = false
	_cover.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			_shut())
	add_child(_cover)
	_build_toast()
	if not resized.is_connected(_fold):
		resized.connect(_fold)
	_fold()
	set_mode(mode)


func _panel(pad := 6) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override(&"panel", style.box(style.colors.surface, 14, Vector2(pad, pad), style.colors.line, 14))
	return p


func _icon_button(name: String, tip: String, action: Callable, tint := Color.TRANSPARENT) -> Button:
	var b := Button.new()
	b.icon = Icons.icon(name, style.colors.text, tint)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.add_theme_constant_override(&"icon_max_width", 24)
	b.theme_type_variation = &"NoteIcon"
	b.custom_minimum_size = Vector2(Style.TARGET, Style.TARGET)
	b.tooltip_text = tip
	b.accessibility_name = tip
	b.focus_mode = Control.FOCUS_ALL
	b.pressed.connect(action)
	return b


func _gap() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return c


func _bar() -> Control:
	var room := MarginContainer.new()
	for side: StringName in [&"margin_left", &"margin_right"]:
		room.add_theme_constant_override(side, 6)
	var c := ColorRect.new()
	c.color = style.colors.line
	c.custom_minimum_size = Vector2(1, 24)
	c.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	room.add_child(c)
	return room


func _build_side() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = SIDE
	var sheet := style.box(style.colors.surface, 0, Vector2(14, 12))
	sheet.border_color = style.colors.line
	sheet.border_width_right = 1
	panel.add_theme_stylebox_override(&"panel", sheet)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 10)
	panel.add_child(col)
	_book_button = Button.new()
	_book_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	_book_button.custom_minimum_size.y = Style.TARGET
	_book_button.clip_text = true
	_book_button.tooltip_text = "노트 바꾸기"
	_book_button.add_theme_font_override(&"font", TextLayout.font("dodum"))
	_book_button.add_theme_font_size_override(&"font_size", 19)
	_book_button.pressed.connect(_open_books)
	col.add_child(_book_button)
	_search = LineEdit.new()
	_search.placeholder_text = "제목과 글 검색"
	_search.right_icon = Icons.icon("search", style.colors.muted)
	_search.icon_expand_mode = LineEdit.EXPAND_MODE_FIT_TO_TEXT
	_search.clear_button_enabled = true
	_search.custom_minimum_size.y = 40
	_search.text_changed.connect(func(_t: String) -> void: _refresh_side())
	col.add_child(_search)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override(&"separation", 12)
	scroll.add_child(_list)
	var add := Button.new()
	add.text = "페이지 추가"
	add.icon = Icons.icon("add", style.colors.on_accent)
	add.alignment = HORIZONTAL_ALIGNMENT_CENTER
	add.custom_minimum_size.y = Style.TARGET
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
		add.add_theme_stylebox_override(state, style.box(style.colors.accent if state != &"hover" else style.colors.accent.lightened(0.08), 12, Vector2(12, 8)))
	for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color", &"font_hover_pressed_color"]:
		add.add_theme_color_override(state, style.colors.on_accent)
	add.pressed.connect(func() -> void: _open_templates(add, true))
	col.add_child(add)
	return panel


func _build_tools() -> Control:
	var panel := PanelContainer.new()
	var sheet := style.box(style.colors.surface, 0, Vector2(8, 4))
	sheet.border_color = style.colors.line
	sheet.border_width_bottom = 1
	panel.add_theme_stylebox_override(&"panel", sheet)
	_tools = HBoxContainer.new()
	_tools.add_theme_constant_override(&"separation", 2)
	panel.add_child(_tools)
	_tools.add_child(_icon_button("side", "페이지 목록", func() -> void:
		_side_forced = -1 if _side.visible else 1
		_fold()))
	_undo = _icon_button("undo", Platform.here().key_text("실행 취소 (Ctrl+Z)"), func() -> void: page_view.undo())
	_redo = _icon_button("redo", Platform.here().key_text("다시 실행 (Ctrl+Shift+Z)"), func() -> void: page_view.redo())
	_tools.add_child(_undo)
	_tools.add_child(_redo)
	_tools.add_child(_bar())
	for i in _pens.size():
		var b := _icon_button(PEN_ICONS[i], "%s (%d)" % [InkMath.pens[i].name, i + 1], pick_pen.bind(i), _pens[i].color)
		b.toggle_mode = true
		_tool_buttons["pen%d" % i] = b
		_tools.add_child(b)
	for t: Array in [["eraser", "지우개 (E)", PageView.Mode.ERASER], ["lasso", "올가미 (L)", PageView.Mode.LASSO], ["text", "글 (T)", PageView.Mode.TEXT]]:
		var b := _icon_button(t[0], t[1], set_mode.bind(t[2]))
		b.toggle_mode = true
		_tool_buttons[t[0]] = b
		_tools.add_child(b)
	_tools.add_child(_bar())
	_options = HBoxContainer.new()
	_options.add_theme_constant_override(&"separation", 2)
	_tools.add_child(_options)
	_tools.add_child(_gap())
	var paper := _icon_button("template", "속지", func() -> void: pass)
	paper.pressed.connect(func() -> void: _open_templates(paper, false))
	_tools.add_child(paper)
	var out := _icon_button("export", "내보내기", func() -> void: pass)
	out.pressed.connect(func() -> void: _open_export(out))
	_tools.add_child(out)
	var full := _icon_button("full", "전체 화면 (F11)", func() -> void: full_wanted.emit())
	_tools.add_child(full)
	_tools.add_child(_icon_button("close", "닫기", func() -> void: close_wanted.emit()))
	return panel


func _build_title() -> Control:
	var margin := MarginContainer.new()
	for side: StringName in [&"margin_left", &"margin_right"]:
		margin.add_theme_constant_override(side, 14)
	margin.add_theme_constant_override(&"margin_top", 8)
	margin.add_theme_constant_override(&"margin_bottom", 2)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	margin.add_child(row)
	_title = LineEdit.new()
	_title.placeholder_text = "제목"
	_title.custom_minimum_size = Vector2(120, 40)
	_title.expand_to_text_length = true
	_title.max_length = 80
	_title.add_theme_font_override(&"font", TextLayout.font("dodum"))
	_title.add_theme_font_size_override(&"font_size", 21)
	_title.add_theme_stylebox_override(&"normal", style.box(Color.TRANSPARENT, 10, Vector2(10, 4)))
	_title.text_submitted.connect(func(_t: String) -> void: page_view.grab_focus())
	_title.focus_exited.connect(func() -> void:
		if page_id != "" and _title.text != library.pages[page_id].title:
			library.edit_page(page_id, {"title": _title.text.strip_edges()}))
	row.add_child(_title)
	_links = HBoxContainer.new()
	_links.add_theme_constant_override(&"separation", 6)
	row.add_child(_links)
	return margin


func _build_where() -> Control:
	var panel := _panel(2)
	panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	panel.offset_right = -18
	panel.offset_bottom = -16
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 0)
	panel.add_child(row)
	row.add_child(_icon_button("prev", "앞 페이지 (PageUp)", turn.bind(-1)))
	_where = Label.new()
	_where.custom_minimum_size.x = 58
	_where.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	row.add_child(_where)
	row.add_child(_icon_button("next", "다음 페이지 (PageDown)", turn.bind(1)))
	row.add_child(_bar())
	_zoom = Button.new()
	_zoom.custom_minimum_size = Vector2(64, Style.TARGET)
	_zoom.tooltip_text = Platform.here().key_text("너비에 맞추기 (Ctrl+0)")
	_zoom.pressed.connect(func() -> void: page_view.fit())
	row.add_child(_zoom)
	return panel


func _build_toast() -> void:
	_toast = PanelContainer.new()
	_toast.add_theme_stylebox_override(&"panel", style.box(style.colors.text, 12, Vector2(16, 8)))
	_toast.visible = false
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	_toast.add_child(row)
	_toast_label = Label.new()
	_toast_label.add_theme_color_override(&"font_color", style.colors.surface)
	row.add_child(_toast_label)
	_toast_button = Button.new()
	for state: StringName in [&"font_color", &"font_hover_color", &"font_pressed_color", &"font_focus_color"]:
		_toast_button.add_theme_color_override(state, Color("#a5caff"))
	_toast_button.add_theme_stylebox_override(&"hover", style.box(Color(1, 1, 1, 0.12), 8, Vector2(10, 6)))
	_toast_button.pressed.connect(func() -> void:
		_toast.visible = false
		_toast_action.call())
	row.add_child(_toast_button)
	add_child(_toast)


func toast(message: String, button := "", action := Callable()) -> void:
	_toast_label.text = message
	_toast_button.visible = button != ""
	_toast_button.text = button
	_toast_action = action
	_toast_left = 6.0 if button != "" else 3.0
	_toast.visible = true
	_toast.reset_size()
	_toast.position = Vector2((size.x - _toast.size.x) * 0.5, size.y - _toast.size.y - 28)


# ---------- 펼치기 ----------

## 처음 열 때. 노트가 없으면 하나 만든다.
func open_last() -> void:
	if library.books.is_empty():
		var b := library.add_book("노트", {"color": BOOK_COLORS[0]})
		library.add_page(b.id)
	if page_id == "" or not library.pages.has(page_id):
		var best := ""
		for id: String in library.pages:
			if best == "" or float(library.pages[id].edited) > float(library.pages[best].edited):
				best = id
		open_page(best)


func open_page(id: String) -> void:
	if not library.pages.has(id):
		return
	_leave_page()
	page_id = id
	book_id = library.book_of(id).id
	library.open(id)
	_waiting = true
	_title.text = library.pages[id].title
	_refresh_side()
	_refresh_links()


func _leave_page() -> void:
	if page_view.doc == null:
		return
	page_view.stop_editing()
	page_view.drop_selection()
	if library.doc != null:
		_take_thumb()
	page_view.show_page(null)


func close_page() -> void:
	_leave_page()
	library.close()
	page_id = ""


func turn(step: int) -> void:
	var list: Array = library.book(book_id).get("pages", [])
	var at := list.find(page_id) + step
	if at >= 0 and at < list.size():
		open_page(list[at])


func _process(delta: float) -> void:
	if library == null:
		return
	if _waiting and library.is_open():
		_waiting = false
		page_view.show_page(library.doc)
		page_view.fit()
		library.doc.history_changed.connect(_refresh_undo)
		library.doc.ink_changed.connect(func(_a: Array[Stroke], _b: Array[Stroke]) -> void: _thumb_wait = 1.5)
		library.doc.blocks_changed.connect(func() -> void: _thumb_wait = 1.5)
		_refresh_undo()
		if not _thumbs.has(page_id):
			_thumb_wait = 0.3
	if _thumb_wait > 0.0:
		_thumb_wait -= delta
		if _thumb_wait <= 0.0 and page_view.doc != null and not page_view.is_editing():
			_take_thumb()
	if _toast_left > 0.0:
		_toast_left -= delta
		if _toast_left <= 0.0:
			_toast.visible = false


func _take_thumb() -> void:
	if page_view.renderer == null:
		return
	var id := page_id
	# 두 배로 찍어 줄이면 가는 획이 끊기지 않는다
	page_view.renderer.snapshot(THUMB.x * 3.0 / page_view.doc.size.x, func(image: Image) -> void:
		if image == null or image.is_empty():
			return
		image.resize(int(THUMB.x * 1.5), int(THUMB.y * 1.5), Image.INTERPOLATE_LANCZOS)
		library.set_thumb(id, image.save_png_to_buffer())
		_thumbs[id] = ImageTexture.create_from_image(image)
		var slot := _list.find_child("thumb-" + id, true, false) as TextureRect
		if slot != null:
			slot.texture = _thumbs[id])


func _thumb(id: String) -> Texture2D:
	if not _thumbs.has(id):
		var image := library.thumb(id)
		if image == null:
			return null
		_thumbs[id] = ImageTexture.create_from_image(image)
	return _thumbs[id]


## 3D 태블릿에 붙이거나 뗄 때 부른다.
func set_on_tablet(on: bool) -> void:
	on_tablet = on
	_side_forced = 0
	_fold()
	page_view.fit.call_deferred()


# ---------- 왼쪽 ----------

func _fold() -> void:
	var narrow := on_tablet or size.x < NARROW
	_side.visible = _side_forced > 0 or (_side_forced == 0 and not narrow)
	var over := size.x < NARROW
	if over != (_side.get_parent() == self):
		_side.get_parent().remove_child(_side)
		if over:
			add_child(_side)
			move_child(_side, 2)
			_side.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
			_side.offset_right = SIDE
			_side.offset_top = 53 # 도구 아래
		else:
			_row.add_child(_side)
			_row.move_child(_side, 0)
	_fit_tools()
	_place_pick_bar()


func _refresh_side() -> void:
	var book := library.book(book_id)
	_book_button.text = book.get("title", "노트")
	_book_button.icon = _swatch(Color(book.get("color", BOOK_COLORS[0])))
	for c in _list.get_children():
		c.queue_free()
		_list.remove_child(c)
	if _search.text.strip_edges() != "":
		_show_results()
	else:
		_show_pages(book)
	_refresh_where()


func _show_pages(book: Dictionary) -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 14)
	grid.add_theme_constant_override(&"v_separation", 12)
	_list.add_child(grid)
	var pages: Array = book.get("pages", [])
	for i in pages.size():
		grid.add_child(_page_card(pages[i], i))


func _page_card(id: String, i: int) -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 5)
	var b := Button.new()
	b.custom_minimum_size = THUMB
	b.tooltip_text = library.title_of(id)
	b.accessibility_name = "%d쪽 %s" % [i + 1, library.title_of(id)]
	var here := id == page_id
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		var frame := style.box(Color("#fffdf8"), 5, Vector2.ZERO, style.colors.accent if here else style.colors.line, 5)
		if here:
			frame.set_border_width_all(2)
		elif state == &"hover":
			frame.border_color = style.colors.outline
		b.add_theme_stylebox_override(state, frame)
	b.pressed.connect(open_page.bind(id))
	b.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
			_open_page_menu(b, id))
	var pic := TextureRect.new()
	pic.name = "thumb-" + id
	pic.texture = _thumb(id)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 3)
	b.add_child(pic)
	col.add_child(b)
	var name := Label.new()
	name.text = "%d  %s" % [i + 1, library.pages[id].title if library.pages[id].title != "" else library.title_of(id)]
	if library.title_of(id) == "%d쪽" % (i + 1):
		name.text = str(i + 1)
	name.custom_minimum_size.x = THUMB.x
	name.clip_text = true
	name.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name.add_theme_font_size_override(&"font_size", 13)
	name.add_theme_color_override(&"font_color", style.colors.accent_text if here else style.colors.muted)
	col.add_child(name)
	return col


func _show_results() -> void:
	var found := library.search(_search.text)
	if found.is_empty():
		var none := Label.new()
		none.text = "검색 결과가 없습니다."
		none.add_theme_color_override(&"font_color", style.colors.muted)
		_list.add_child(none)
		return
	for r in found:
		var b := Button.new()
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(0, 74)
		b.pressed.connect(open_page.bind(r.page))
		var col := VBoxContainer.new()
		col.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 8)
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_theme_constant_override(&"separation", 1)
		b.add_child(col)
		for line: Array in [[r.title, 15, style.colors.text], [r.snippet, 13, style.colors.muted], [r.book_title, 13, style.colors.accent_text]]:
			if line[0] == "":
				continue
			var l := Label.new()
			l.text = line[0]
			l.clip_text = true
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			l.add_theme_font_size_override(&"font_size", line[1])
			l.add_theme_color_override(&"font_color", line[2])
			col.add_child(l)
		_list.add_child(b)


func _refresh_where() -> void:
	var list: Array = library.book(book_id).get("pages", [])
	_where.text = "%d / %d" % [list.find(page_id) + 1, list.size()]


func _refresh_links() -> void:
	for c in _links.get_children():
		c.queue_free()
		_links.remove_child(c)
	if page_id == "":
		return
	for l: Dictionary in library.pages[page_id].links:
		var chip := Button.new()
		var is_day: bool = l.kind == "day"
		chip.text = _day_name(l.date) if is_day else String(tasks.get(l.id, l.get("title", "할 일")))
		chip.icon = Icons.icon("day" if is_day else "task", style.colors.accent_text)
		chip.add_theme_constant_override(&"icon_max_width", 18)
		chip.custom_minimum_size.y = 36
		chip.tooltip_text = "캘린더에서 열기" if is_day else "할 일 열기"
		chip.add_theme_color_override(&"font_color", style.colors.accent_text)
		chip.add_theme_stylebox_override(&"normal", style.box(style.colors.accent_soft, 18, Vector2(12, 4)))
		chip.add_theme_stylebox_override(&"hover", style.box(style.colors.accent_soft.darkened(0.04), 18, Vector2(12, 4)))
		chip.pressed.connect(func() -> void: link_opened.emit(l))
		chip.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
				_menu(chip, [{"text": "연결 해제", "icon": "close", "do": func() -> void:
					library.unlink(page_id, l)
					_refresh_links()}]))
		_links.add_child(chip)
	var add := _icon_button("link", "할 일이나 날짜 연결", func() -> void: pass)
	add.custom_minimum_size = Vector2(40, 40)
	add.pressed.connect(func() -> void: _open_link(add))
	_links.add_child(add)


static func _day_name(date: String) -> String:
	var d := date.split("-")
	return "%d월 %d일" % [int(d[1]), int(d[2])] if d.size() == 3 else date


# ---------- 도구 ----------

func pick_pen(i: int) -> void:
	_pen = i
	page_view.pen = _pens[i]
	set_mode(PageView.Mode.PEN)


func set_mode(mode: PageView.Mode) -> void:
	if mode != PageView.Mode.LASSO:
		page_view.drop_selection()
	page_view.stop_editing()
	page_view.mode = mode
	page_view.pen = _pens[_pen]
	page_view.mouse_default_cursor_shape = Control.CURSOR_IBEAM if mode == PageView.Mode.TEXT else Control.CURSOR_CROSS
	var on := {PageView.Mode.PEN: "pen%d" % _pen, PageView.Mode.ERASER: "eraser", PageView.Mode.LASSO: "lasso", PageView.Mode.TEXT: "text"}
	for k: String in _tool_buttons:
		_tool_buttons[k].set_pressed_no_signal(on.get(mode, "") == k)
	_refresh_options()


## 창이 좁으면 도구 단추의 폭만 줄인다. 높이는 그대로 둔다.
func _fit_tools() -> void:
	for b in _tools.get_children():
		if b is Button:
			b.custom_minimum_size.x = 39 if size.x < 1500.0 else Style.TARGET


func _refresh_options() -> void:
	for c in _options.get_children():
		c.queue_free()
		_options.remove_child(c)
	match page_view.mode:
		PageView.Mode.PEN:
			_add_colors(_options, _pen, func(c: Color) -> void:
				_pens[_pen].color = c
				_tool_buttons["pen%d" % _pen].icon = Icons.icon(PEN_ICONS[_pen], style.colors.text, c)
				_refresh_options())
			_options.add_child(_bar())
			for w: float in InkMath.pens[_pen].widths:
				var b := _width_button(w, w == _pens[_pen].width)
				b.pressed.connect(func() -> void:
					_pens[_pen].width = w
					_refresh_options())
				_options.add_child(b)
		PageView.Mode.ERASER:
			_add_choices(["문지른 곳만", "획 전체"], 1 if page_view.eraser_whole else 0, func(i: int) -> void:
				page_view.eraser_whole = i == 1
				_refresh_options())
			_options.add_child(_bar())
			for w: float in [24.0, 50.0, 110.0]:
				var b := _width_button(w * 0.16, w == page_view.eraser_size, false)
				b.tooltip_text = "지우개 크기 %dmm" % roundi(w / 10.0)
				b.pressed.connect(func() -> void:
					page_view.eraser_size = w
					_refresh_options())
				_options.add_child(b)
		PageView.Mode.LASSO:
			var hint := Label.new()
			hint.text = "둘러싸거나 눌러서 선택합니다."
			hint.add_theme_color_override(&"font_color", style.colors.muted)
			_options.add_child(hint)
		PageView.Mode.TEXT:
			_add_choices(TextLayout.FONT_NAMES.values(), TextLayout.FONT_NAMES.keys().find(page_view.text_font), func(i: int) -> void:
				page_view.text_font = TextLayout.FONT_NAMES.keys()[i]
				_refresh_options())
			_options.add_child(_bar())
			var sizes := [38, 46, 60]
			_add_choices(["작게", "보통", "크게"], sizes.find(page_view.text_size), func(i: int) -> void:
				page_view.text_size = sizes[i]
				_refresh_options())


func _add_choices(names: Array, on: int, done: Callable) -> void:
	for i in names.size():
		var b := Button.new()
		b.text = names[i]
		b.toggle_mode = true
		b.custom_minimum_size.y = 38
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.set_pressed_no_signal(i == on)
		b.pressed.connect(done.bind(i))
		_options.add_child(b)


func _add_colors(row: Container, pen: int, done: Callable, now := Color.TRANSPARENT) -> void:
	if now.a == 0.0:
		now = _pens[pen].color
	for hex: String in _palette(pen):
		var c := Color(hex)
		var b := Button.new()
		b.custom_minimum_size = Vector2(34, 40)
		b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		b.icon = _dot(c, c.is_equal_approx(now))
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.accessibility_name = "색 " + hex
		for state: StringName in [&"normal", &"hover", &"pressed"]:
			b.add_theme_stylebox_override(state, style.box(style.colors.inset if state == &"hover" else Color.TRANSPARENT, 10, Vector2(2, 2)))
		b.pressed.connect(done.bind(c))
		row.add_child(b)


func _dot(c: Color, on: bool) -> Texture2D:
	var ring := '<circle cx="15" cy="15" r="13.2" fill="none" stroke="#%s" stroke-width="2"/>' % style.colors.accent.to_html(false) if on else ""
	var edge := Color(c.darkened(0.18)).to_html(false)
	return _svg("dot%s%s" % [c.to_html(), on], '<svg xmlns="http://www.w3.org/2000/svg" width="30" height="30">%s<circle cx="15" cy="15" r="%s" fill="#%s" stroke="#%s" stroke-width="1"/></svg>' % [ring, "9.2" if on else "10", c.to_html(false), edge])


## 작은 노트 표지.
func _swatch(c: Color) -> Texture2D:
	return _svg("cover" + c.to_html(), '<svg xmlns="http://www.w3.org/2000/svg" width="22" height="24"><rect x="2" y="1" width="18" height="22" rx="3" fill="#%s"/><path d="M5 1h2.500v22H5a3 3 0 0 1-3-3V4a3 3 0 0 1 3-3z" fill="#%s"/></svg>' % [c.to_html(false), c.darkened(0.3).to_html(false)])


## 속지의 작은 그림. 화면에 그리는 것과 같은 목록으로 만든다.
func _template_picture(id: String) -> Texture2D:
	var page := Templates.size_of("a4")
	var d := Templates.drawing(id, page)
	var by := 0.0135
	var body := '<rect x="0.500" y="0.500" width="27.400" height="39.100" rx="2" fill="#fffdf8" stroke="#%s"/>' % style.colors.line.darkened(0.12).to_html(false)
	var last := Vector2(-9, -9)
	for l: Dictionary in d.lines:
		var at := Vector2(l.a) * by
		var axis := 1 if l.a.y == l.b.y else 0
		if l.width < 3.0 and absf(at[axis] - last[axis]) < 3.9:
			continue # 줄이 촘촘하면 뭉개지므로 걸러서 그린다
		last[axis] = at[axis]
		body += '<path d="M%.2f %.2fL%.2f %.2f" stroke="#%s" stroke-width="%.2f"/>' % [clampf(l.a.x * by, 1, 27.4), l.a.y * by, clampf(l.b.x * by, 1, 27.4), l.b.y * by, l.color.darkened(0.1).to_html(false), 1.0 if l.width > 3.0 else 0.7]
	if id == "dot":
		for y in 6:
			for x in 4:
				body += '<circle cx="%d" cy="%d" r="0.800" fill="#8d9cb3"/>' % [5 + x * 6, 5 + y * 6]
	return _svg("paper" + id + style.colors.line.to_html(), '<svg xmlns="http://www.w3.org/2000/svg" width="29" height="41">' + body + "</svg>")


static var _drawn := {}


## 함께 쓰던 그림과 글꼴을 놓는다. 모듈을 내릴 때 한 번 부른다.
static func release() -> void:
	_drawn.clear()
	Icons.release()
	TextLayout.release()
	preload("ink_mesh.gd").release()


static func _svg(key: String, body: String) -> Texture2D:
	if not _drawn.has(key):
		var image := Image.new()
		image.load_svg_from_string(body, 1.0)
		var size := image.get_size()
		image.load_svg_from_string(body, 3.0) # 화면 배율이 높거나 태블릿을 가까이 볼 때도 또렷하게
		image.generate_mipmaps()
		var texture := ImageTexture.create_from_image(image)
		texture.set_size_override(size)
		_drawn[key] = texture
	return _drawn[key]


func _width_button(w: float, on: bool, ink := true) -> Button:
	var b := Button.new()
	b.toggle_mode = true
	b.set_pressed_no_signal(on)
	b.custom_minimum_size = Vector2(38, 40)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.tooltip_text = "굵기 %smm" % String.num(w / 10.0, 1)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# 형광펜은 굵어서 줄여 보여 준다
	var tall := clampf(w * (0.75 if _pen != Stroke.Tool.MARKER or not ink else 0.24), 2.0, 18.0)
	var c: Color = style.colors.text
	if ink:
		b.icon = _svg("line%.2f%s" % [tall, on], '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="22"><path d="M4 11h16" stroke="#%s" stroke-width="%.2f" stroke-linecap="round"/></svg>' % [c.to_html(false), tall])
	else:
		b.icon = _svg("ring%.2f%s" % [tall, on], '<svg xmlns="http://www.w3.org/2000/svg" width="24" height="22"><circle cx="12" cy="11" r="%.2f" fill="#%s"/></svg>' % [maxf(tall * 0.6, 2.5), style.colors.outline.to_html(false)])
	for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed"]:
		var bg: Color = style.colors.accent_soft if state in [&"pressed", &"hover_pressed"] else (style.colors.inset if state == &"hover" else Color.TRANSPARENT)
		b.add_theme_stylebox_override(state, style.box(bg, 10, Vector2(4, 4)))
	return b


func _refresh_undo() -> void:
	_undo.disabled = library.doc == null or not library.doc.can_undo()
	_redo.disabled = library.doc == null or not library.doc.can_redo()


# ---------- 고른 것 ----------

func _refresh_pick_bar() -> void:
	_pick_bar.visible = page_view.has_selection()
	if not _pick_bar.visible:
		return
	for c in _pick_bar.get_children():
		c.queue_free()
		_pick_bar.remove_child(c)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 2)
	_pick_bar.add_child(row)
	var only_marker := not page_view.selected.is_empty() and page_view.selected.all(func(s: Stroke) -> bool: return s.is_marker())
	var now := Color(0, 0, 0, 0.01)
	if page_view.selected.size() > 0:
		now = page_view.selected[0].color
	_add_colors(row, Stroke.Tool.MARKER if only_marker else 0, func(c: Color) -> void: page_view.recolor_selection(c), now)
	row.add_child(_bar())
	row.add_child(_icon_button("double", Platform.here().key_text("복제 (Ctrl+D)"), func() -> void: page_view.paste(page_view.copy_selection())))
	row.add_child(_icon_button("copy", Platform.here().key_text("복사 (Ctrl+C)"), copy))
	row.add_child(_icon_button("cut", Platform.here().key_text("잘라내기 (Ctrl+X)"), func() -> void:
		copy()
		page_view.delete_selection()))
	row.add_child(_icon_button("trash", "삭제 (Delete)", func() -> void: page_view.delete_selection()))
	_pick_bar.reset_size()
	_place_pick_bar()


func copy() -> void:
	if page_view.has_selection():
		_clip = page_view.copy_selection()


func _place_pick_bar() -> void:
	if _pick_bar == null or not _pick_bar.visible:
		return
	var box := page_view._screen_box()
	var base := page_view.global_position - global_position
	var at := base + Vector2(box.get_center().x - _pick_bar.size.x * 0.5, box.position.y - _pick_bar.size.y - 18)
	if at.y < base.y + 6:
		at.y = base.y + minf(box.end.y + 18, page_view.size.y - _pick_bar.size.y - 70)
	at.x = clampf(at.x, base.x + 8, base.x + page_view.size.x - _pick_bar.size.x - 8)
	_pick_bar.position = at


func _on_view() -> void:
	_zoom.text = "%d%%" % roundi(page_view.zoom / 0.4 * 100.0)
	_place_pick_bar()


# ---------- 펼침 목록 ----------

func _menu(at: Control, rows: Array) -> VBoxContainer:
	_shut()
	var panel := _panel(6)
	var col := VBoxContainer.new()
	col.add_theme_constant_override(&"separation", 2)
	panel.add_child(col)
	for r: Dictionary in rows:
		if r.has("head"):
			var l := Label.new()
			l.text = r.head
			l.add_theme_font_size_override(&"font_size", 13)
			l.add_theme_color_override(&"font_color", style.colors.muted)
			var pad := MarginContainer.new()
			pad.add_theme_constant_override(&"margin_left", 10)
			pad.add_theme_constant_override(&"margin_top", 6)
			pad.add_child(l)
			col.add_child(pad)
			continue
		var b := Button.new()
		b.text = r.text
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(r.get("wide", 200), 40)
		if r.has("icon"):
			b.icon = Icons.icon(r.icon, style.colors.muted)
		if r.has("swatch"):
			b.icon = _swatch(Color(r.swatch))
		if r.has("picture"):
			b.icon = r.picture
			b.custom_minimum_size.y = 50
		if r.get("on", false):
			b.add_theme_stylebox_override(&"normal", style.box(style.colors.accent_soft, 10, Vector2(10, 6)))
			b.add_theme_color_override(&"font_color", style.colors.accent_text)
		b.pressed.connect(func() -> void:
			_shut()
			r.do.call())
		col.add_child(b)
	_cover.add_child(panel)
	_cover.visible = true
	panel.reset_size()
	var place := at.global_position - global_position + Vector2(0, at.size.y + 6)
	if place.y + panel.size.y > size.y - 8:
		place.y = maxf(at.global_position.y - global_position.y - panel.size.y - 6, 8)
	panel.position = Vector2(clampf(place.x, 8, size.x - panel.size.x - 8), place.y)
	return col


func _shut() -> void:
	for c in _cover.get_children():
		c.queue_free()
		_cover.remove_child(c)
	_cover.visible = false


func _open_books() -> void:
	var rows := []
	for b: Dictionary in library.books:
		rows.append({"text": b.title, "swatch": b.color, "on": b.id == book_id, "wide": 236, "do": func() -> void:
			if not b.pages.is_empty():
				open_page(b.pages[0])})
	rows.append({"text": "노트 추가", "icon": "add", "wide": 236, "do": func() -> void:
		var b := library.add_book("새 노트", {"color": BOOK_COLORS[library.books.size() % BOOK_COLORS.size()]})
		open_page(library.add_page(b.id))
		_open_book_editor()})
	rows.append({"text": "노트 이름과 색", "icon": "book", "wide": 236, "do": _open_book_editor})
	rows.append({"text": "일지 가져오기", "icon": "import", "wide": 236, "do": _ask_journal})
	if not library.trash.is_empty():
		rows.append({"head": "삭제한 페이지 (30일 보관)"})
		for t: Dictionary in library.trash.slice(-4):
			rows.append({"text": "복원: %s" % (t.info.title if t.info.title != "" else "제목 없음"), "icon": "undo", "wide": 236, "do": func() -> void: library.restore_page(t.page)})
	_menu(_book_button, rows)


func _open_book_editor() -> void:
	var b := library.book(book_id)
	var col := _menu(_book_button, [{"head": "노트 이름"}])
	var line := LineEdit.new()
	line.text = b.title
	line.custom_minimum_size = Vector2(236, 40)
	line.max_length = 40
	line.text_changed.connect(func(t: String) -> void:
		if t.strip_edges() != "":
			library.edit_book(book_id, {"title": t.strip_edges()}))
	line.text_submitted.connect(func(_t: String) -> void: _shut())
	col.add_child(line)
	var row := HBoxContainer.new()
	for hex: String in BOOK_COLORS:
		var c := Button.new()
		c.icon = _swatch(Color(hex))
		c.custom_minimum_size = Vector2(36, 40)
		c.accessibility_name = "표지 색 " + hex
		c.pressed.connect(func() -> void: library.edit_book(book_id, {"color": hex}))
		row.add_child(c)
	col.add_child(row)
	line.grab_focus()
	line.select_all()


func _open_page_menu(at: Control, id: String) -> void:
	var list: Array = library.book_of(id).pages
	var i := list.find(id)
	_menu(at, [
		{"text": "앞으로 옮기기", "icon": "prev", "do": func() -> void: library.move_page(id, i - 1)},
		{"text": "뒤로 옮기기", "icon": "next", "do": func() -> void: library.move_page(id, i + 1)},
		{"text": "삭제", "icon": "trash", "do": remove_page.bind(id)},
	])


func remove_page(id: String) -> void:
	var list: Array = library.book_of(id).pages
	if list.size() < 2:
		toast("마지막 페이지는 삭제할 수 없습니다.")
		return
	if id == page_id:
		var i := list.find(id)
		open_page(list[i + 1] if i + 1 < list.size() else list[i - 1])
	library.remove_page(id)
	toast("페이지를 삭제했습니다.", "실행 취소", func() -> void: library.restore_page(id))


## 새 페이지의 속지를 고르거나, 지금 페이지의 속지를 바꾼다.
func _open_templates(at: Control, is_new: bool) -> void:
	var now := String(library.pages[page_id].template) if page_id != "" else ""
	var rows := [{"head": "속지"}]
	for t: Dictionary in Templates.all():
		rows.append({"text": t.name, "picture": _template_picture(t.id), "on": t.id == now, "do": func() -> void:
			if is_new:
				var list: Array = library.book(book_id).pages
				open_page(library.add_page(book_id, {"template": t.id}, list.find(page_id) + 1))
			else:
				library.edit_page(page_id, {"template": t.id})
				page_view.renderer.draw_paper()
				_thumb_wait = 0.3})
	_menu(at, rows)


func _open_link(at: Control) -> void:
	tasks_wanted.emit()
	var rows := []
	var today := library.today()
	rows.append({"head": "날짜"})
	rows.append({"text": "오늘, " + _day_name(today), "icon": "day", "wide": 260, "do": func() -> void: _link({"kind": "day", "date": today})})
	if not tasks.is_empty():
		rows.append({"head": "할 일"})
		for id: String in tasks.keys().slice(-8):
			rows.append({"text": tasks[id], "icon": "task", "wide": 260, "do": func() -> void: _link({"kind": "task", "id": id, "title": tasks[id]})})
	var col := _menu(at, rows)
	var line := LineEdit.new()
	line.placeholder_text = "다른 날짜 (예: 2026-12-24)"
	line.custom_minimum_size = Vector2(260, 40)
	line.text_submitted.connect(func(t: String) -> void:
		var d := Time.get_datetime_dict_from_datetime_string(t.strip_edges(), false)
		if t.strip_edges().length() == 10 and not d.is_empty() and d.month > 0:
			_shut()
			_link({"kind": "day", "date": t.strip_edges()})
		else:
			toast("날짜를 2026-12-24처럼 입력하세요."))
	col.add_child(line)


func _link(target: Dictionary) -> void:
	library.link(page_id, target)
	_refresh_links()


# ---------- 내보내기와 가져오기 ----------

func _open_export(at: Control) -> void:
	_menu(at, [
		{"text": "PNG로 저장", "icon": "export", "do": func() -> void: _ask_path("png", save_png)},
		{"text": "PDF로 저장", "icon": "export", "do": func() -> void: _ask_path("pdf", save_pdf.bind(false))},
		{"text": "노트 전체를 PDF로 저장", "icon": "export", "do": func() -> void: _ask_path("pdf", save_pdf.bind(true))},
	])


func _ask_path(kind: String, done: Callable) -> void:
	var name := library.title_of(page_id).validate_filename() + "." + kind
	DisplayServer.file_dialog_show("내보내기", OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS), name, false, DisplayServer.FILE_DIALOG_MODE_SAVE_FILE, ["*." + kind], func(ok: bool, paths: PackedStringArray, _filter: int) -> void:
		if ok and not paths.is_empty():
			done.call(paths[0]))


func save_png(path: String) -> void:
	page_view.drop_selection()
	page_view.stop_editing()
	page_view.renderer.snapshot(PNG_SCALE, func(image: Image) -> void:
		var error := image.save_png(path)
		toast("PNG로 저장했습니다." if error == OK else "저장하지 못했습니다. 폴더를 확인하세요."))


func save_pdf(path: String, whole: bool) -> void:
	page_view.stop_editing()
	page_view.drop_selection()
	var pdf := Pdf.new()
	var here := page_id
	if whole:
		page_view.show_page(null)
		for id: String in library.book(book_id).pages:
			pdf.add_page(library.open_now(id))
	else:
		pdf.add_page(library.doc)
	var title: String = library.book(book_id).title if whole else library.title_of(here)
	var bytes := pdf.finish(title)
	var file := FileAccess.open(path, FileAccess.WRITE)
	var saved := file != null and file.store_buffer(bytes)
	if file != null:
		file.close()
	if whole:
		open_page(here)
	toast("PDF로 저장했습니다." if saved else "저장하지 못했습니다. 폴더를 확인하세요.")


func _ask_journal() -> void:
	DisplayServer.file_dialog_show("일지 가져오기", "", "companion.json", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, ["*.json"], func(ok: bool, paths: PackedStringArray, _filter: int) -> void:
		if ok and not paths.is_empty():
			import_journal(paths[0]))


func import_journal(path: String) -> Dictionary:
	var here := page_id
	_leave_page()
	var got := Journal.run(library, path)
	if got.has("error"):
		toast(got.error)
	elif got.added + got.updated == 0:
		toast("새로 가져올 일지가 없습니다.")
	else:
		toast("일지 %d개를 가져왔습니다." % (got.added + got.updated))
	var book := library.book(got.get("book", ""))
	open_page(book.pages[-1] if not book.is_empty() and got.added > 0 else here)
	return got


# ---------- 글쇠 ----------

func _shortcut_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo or page_view.is_editing() or not is_visible_in_tree():
		return
	var focus := get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	var used := true
	if Platform.here().command_held(event):
		match event.keycode:
			KEY_C: copy()
			KEY_X:
				copy()
				page_view.delete_selection()
			KEY_V: page_view.paste(_clip)
			KEY_D:
				if page_view.has_selection():
					page_view.paste(page_view.copy_selection())
			KEY_F:
				_side_forced = 1
				_fold()
				_search.grab_focus()
			_: used = page_view._key(event)
	else:
		match event.keycode:
			KEY_1, KEY_2, KEY_3, KEY_4: pick_pen(event.keycode - KEY_1)
			KEY_E: set_mode(PageView.Mode.ERASER)
			KEY_L: set_mode(PageView.Mode.LASSO)
			KEY_T: set_mode(PageView.Mode.TEXT)
			KEY_F11: full_wanted.emit()
			KEY_SPACE: used = false
			_: used = page_view._key(event)
	if used:
		get_viewport().set_input_as_handled()

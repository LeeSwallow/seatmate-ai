extends Control
## 자세히 보기. 왼쪽은 살아 있는 미리보기, 오른쪽은 설명과 열기. 좁으면 위아래로 놓는다.

signal picked(id: String) # 어울리는 것을 누름

const UI := preload("../../theme/ui.gd")
const Icons := preload("icons.gd")
const Builder := preload("../../theme/theme_builder.gd")
const DragScroll := preload("drag_scroll.gd")

const WAIT := 0.15 # 이보다 빨리 뜨면 '불러오는 중'을 보이지 않는다

var market: Node
var view: Control # 마켓 화면
var entry: Dictionary
var main_button: Button
var undo_button: Button
var stage_box: Panel
var tools: Container
var retry: Button
var _still := TextureRect.new()
var _status: PanelContainer
var _status_text: Label
var _bar: ProgressBar
var _like: Button
var _state_line: Label
var _undo := Callable()
var _said := ""
var _drawn := ""
var _body: BoxContainer
var _info: PanelContainer
var _left: VBoxContainer
var _waited := 0.0


func _init(the_market: Node, the_view: Control, the_entry: Dictionary) -> void:
	market = the_market
	view = the_view
	entry = the_entry
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _ready() -> void:
	_body = BoxContainer.new()
	_body.add_theme_constant_override("separation", 20)
	_body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_body)
	_left = UI.column(12)
	_left.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(_left)
	_build_stage()
	_info = PanelContainer.new()
	_info.theme_type_variation = &"Card"
	_info.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_body.add_child(_info)
	_build_info()
	resized.connect(_place)
	_place()
	market.stage.state_changed.connect(_on_state)
	market.thumbs.want(entry, func(t: Texture2D) -> void: _still.texture = t)
	market.shelf.saw(entry.id, market.now())
	play()


## 미리보기를 시작한다. 다시 시도할 때도 부른다
func play() -> void:
	market.stage.show(entry, stage_box, get_theme_constant("motion", UI.SEAT) != 0)


func close() -> void:
	if market.stage.state_changed.is_connected(_on_state):
		market.stage.state_changed.disconnect(_on_state)
	market.stage.leave()


func _place() -> void:
	var k := UI.scale(self)
	var narrow := size.x < 860.0 * lerpf(1.0, k, 0.6)
	_body.vertical = narrow
	_info.custom_minimum_size.x = 0.0 if narrow else minf(420.0 * lerpf(1.0, k, 0.75), size.x * 0.44)
	_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL if narrow else Control.SIZE_SHRINK_END
	_left.size_flags_stretch_ratio = 1.5 if narrow else 1.0


# ── 왼쪽: 미리보기 ──
func _build_stage() -> void:
	stage_box = Panel.new()
	stage_box.clip_children = CanvasItem.CLIP_CHILDREN_AND_DRAW
	stage_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_box.custom_minimum_size.y = 220
	UI.follow(stage_box, func() -> void: stage_box.add_theme_stylebox_override("panel", Builder.box(UI.color(stage_box, &"inset"), 18)))
	_still.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_still.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_still.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_still.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_box.add_child(_still)
	_left.add_child(stage_box)

	_status_text = UI.label("", &"Small", true)
	_status_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bar = ProgressBar.new()
	_bar.max_value = 1.0
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(220, 6)
	UI.follow(_bar, func() -> void:
		_bar.add_theme_stylebox_override("background", Builder.box(UI.color(_bar, &"line"), 3))
		_bar.add_theme_stylebox_override("fill", Builder.box(UI.color(_bar, &"accent"), 3)))
	retry = UI.button("다시 시도", &"Tonal", play, &"repeat")
	retry.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_status = UI.card(UI.column(10, [_status_text, _bar, retry]), &"Lifted")
	_status.visible = false
	_status.custom_minimum_size.x = 280
	_status.z_index = 1
	stage_box.add_child(_status)
	var center := func() -> void:
		_status.reset_size()
		_status.position = Vector2((stage_box.size.x - _status.size.x) / 2.0, stage_box.size.y - _status.size.y - 20.0)
	stage_box.resized.connect(center)
	_status.visibility_changed.connect(center)
	_status.minimum_size_changed.connect(center)
	tools = UI.flow(18)
	_left.add_child(tools)


func _on_state(state: String, message: String) -> void:
	_waited = 0.0
	_still.visible = state != "shown"
	retry.visible = state == "failed"
	_bar.visible = state == "loading"
	_status_text.text = message if state == "failed" else "불러오는 중"
	_status.visible = state == "failed"
	if state == "shown" and not market.stage.current.controls_changed.is_connected(_draw_tools):
		market.stage.current.controls_changed.connect(_draw_tools)
	_draw_tools()


func _process(dt: float) -> void:
	if market.stage.state == "loading":
		_waited += dt
		_status.visible = _waited > WAIT
		if market.stage.current:
			_bar.value = market.stage.current.progress()


func _draw_tools() -> void:
	var list: Array[Dictionary] = []
	if market.stage.current and market.stage.state == "shown":
		list = market.stage.current.controls()
	# 고른 것만 바뀌었으면 버튼을 새로 만들지 않는다. 초점이 사라지지 않게 한다
	var shape := JSON.stringify(list.map(func(c: Dictionary) -> Array: return [c.id, c.label, c.type, c.get("items", []).map(func(i: Dictionary) -> String: return i.id)]))
	if shape == _drawn:
		for c in list:
			for b: Node in tools.find_children("*", "Button", true, false):
				if b.get_meta(&"control", "") == c.id:
					b.set_pressed_no_signal(b.get_meta(&"value") == c.value if c.type == "choice" else c.get("value", false) == true)
		return
	_drawn = shape
	UI.clear(tools)
	for c in list:
		match c.type:
			"choice":
				var many: bool = c.items.size() > 5
				var row: Container = UI.flow(6) if many else UI.row(6)
				for i: Dictionary in c.items:
					var b: Button = UI.chip(i.label, i.id == c.value, _put.bind(c.id, i.id))
					b.set_meta(&"control", c.id)
					b.set_meta(&"value", i.id)
					if i.has("swatch"):
						b.icon = _dot(Color(i.swatch))
					row.add_child(b)
				var group: VBoxContainer = UI.column(4, [UI.label(c.label, &"Caption"), row])
				group.size_flags_horizontal = Control.SIZE_EXPAND_FILL if many else Control.SIZE_SHRINK_BEGIN
				tools.add_child(group)
			"toggle":
				var b: Button = UI.chip(c.label, c.value)
				b.set_meta(&"control", c.id)
				b.toggled.connect(func(on: bool) -> void: _put(c.id, on))
				tools.add_child(UI.column(4, [UI.label(" ", &"Caption"), b]))
			"action":
				var main: bool = c.get("main", false)
				var b: Button = UI.button(c.label, &"Primary" if main else &"Quiet", _put.bind(c.id, null))
				tools.add_child(b if main else UI.column(4, [UI.label(" ", &"Caption"), b]))


func _put(id: String, value: Variant) -> void:
	if market.stage.current:
		market.stage.current.put(id, value)
	_draw_tools()


static func _dot(c: Color) -> Texture2D:
	var svg := "<svg xmlns='http://www.w3.org/2000/svg' width='18' height='18'><circle cx='9' cy='9' r='7.5' fill='#%s' stroke='#00000055'/></svg>" % c.to_html(false)
	return DPITexture.create_from_string(svg, 1.0)


# ── 오른쪽: 설명과 열기 ──
func _build_info() -> void:
	var item: Dictionary = entry.item
	var kind: Dictionary = market.catalog.kinds[entry.kind]
	var tags: Container = UI.flow(6, [UI.badge(kind.label, &"blue")])
	for c: String in item.get("collections", []):
		if market.catalog.collections.has(c):
			tags.add_child(UI.badge(market.catalog.collections[c].label, &"slate"))
	if not entry.shipped:
		tags.add_child(UI.badge("직접 넣음", &"ochre"))
	var top: VBoxContainer = UI.column(4, [tags, UI.label(item.name, &"Title", true), UI.label(item.summary, &"Body", true)])

	main_button = UI.button("", &"Primary", act)
	main_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.follow(main_button, func() -> void: main_button.add_theme_color_override("font_disabled_color", UI.color(main_button, &"muted"))) # '입는 중'도 읽혀야 한다
	_like = UI.button("", &"IconOnly", func() -> void:
		market.shelf.toggle_like(entry.id)
		refresh())
	_like.toggle_mode = true
	_like.custom_minimum_size = Vector2(44, 44)
	_like.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	Icons.dress(_like, "heart", 22)
	_state_line = UI.label("", &"Small", true)
	undo_button = UI.button("되돌리기", &"Plain", undo, &"undo")
	var act_box: VBoxContainer = UI.column(6, [UI.row(8, [main_button, _like]), UI.row(8, [_state_line, undo_button])])

	var more: VBoxContainer = UI.column(20)
	if str(item.get("description", "")) != "":
		more.add_child(UI.label(item.description, &"Body", true))
	more.add_child(_facts())
	var kin: Array[Dictionary] = market.catalog.related(entry.id, 4)
	if not kin.is_empty():
		var row: Container = UI.flow(10)
		for e in kin:
			row.add_child(_small(e))
		more.add_child(UI.column(8, [UI.label("어울리는 것", &"Strong"), row]))
	more.add_child(_maker())
	if not entry.shipped:
		for w: Dictionary in entry.warnings:
			more.add_child(UI.label(w.message, &"Caption", true))
	_info.add_child(UI.column(16, [top, act_box, DragScroll.on(UI.scroll(UI.pad(more, 0, 0, 10, 8)))]))
	refresh()


func _facts() -> Control:
	var item: Dictionary = entry.item
	var rows: Array = []
	if market.providers.has(entry.kind):
		rows.append_array(market.providers[entry.kind].facts(entry))
	var fits: Variant = item.payload.get("fits")
	if fits is Array and entry.kind == "outfit":
		var names: Array = fits.map(func(id: String) -> String: return market.catalog.get_entry(id).get("item", {}).get("name", id))
		rows.append(["입을 수 있는 캐릭터", "모두" if "*" in fits else ", ".join(names)])
	var bytes: int = market.catalog.bytes_on_disk(entry)
	if bytes > 0: # 내보낸 앱에서는 원본 파일이 없어 잴 수 없는 것이 있다. 그때는 item.json의 size.disk_mb를 쓴다
		rows.append(["크기", "%.1fMB" % (bytes / 1048576.0) if bytes > 104857 else "%dKB" % maxi(1, roundi(bytes / 1024.0))])
	if item.has("released"):
		rows.append(["나온 날", _day(item.released)])
	rows.append(["판", item.version])
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 18)
	grid.add_theme_constant_override("v_separation", 6)
	for r: Array in rows:
		if str(r[1]) != "":
			grid.add_child(UI.label(r[0], &"Small"))
			grid.add_child(UI.label(str(r[1]), &"Body", true))
	return UI.column(8, [UI.label("정보", &"Strong"), grid])


static func _day(text: String) -> String:
	var p := text.split("-")
	return "%s년 %d월 %d일" % [p[0], int(p[1]), int(p[2])]


func _maker() -> Control:
	var item: Dictionary = entry.item
	var box: VBoxContainer = UI.column(6, [UI.label("만든 이와 저작권", &"Strong")])
	for c: Dictionary in item.credits:
		box.add_child(UI.label("%s: %s" % [c.role, c.name], &"Body", true))
	var l: Dictionary = item.license
	var can: Array[String] = []
	for p: Array in [["commercial", "상업 이용"], ["modify", "수정"], ["redistribute", "재배포"]]:
		can.append("%s %s" % [p[1], "무료로만 가능" if l[p[0]] is String else ("가능" if l[p[0]] else "불가")])
	box.add_child(UI.label("조건: %s" % l.name, &"Body", true))
	box.add_child(UI.label(", ".join(can), &"Small", true))
	if str(l.get("note", "")) != "":
		box.add_child(UI.label(l.note, &"Small", true))
	var url: String = l.get("url", l.get("source", ""))
	if url != "":
		var b: Button = UI.button("조건 전문 보기", &"Plain", func() -> void: OS.shell_open(url))
		b.tooltip_text = url
		b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		Icons.dress(b, "link", 18)
		box.add_child(b)
	return box


func _small(e: Dictionary) -> Control:
	var b: Button = view.picture(e, Vector2(84, 105) * lerpf(1.0, UI.scale(view), 0.5), 10)
	b.pressed.connect(func() -> void: picked.emit(e.id))
	var box: VBoxContainer = UI.column(4, [b, UI.line(e.item.name, &"Caption")])
	box.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	box.custom_minimum_size.x = b.custom_minimum_size.x
	return box


## 하나의 버튼이 열기 → 쓰기로 바뀐다
func act() -> void:
	var gate: Dictionary = market.gate.check(entry.id)
	if gate.state == "owned":
		var r: Dictionary = market.use(entry.id)
		if r.get("leave", false):
			view.close()
			return
		_undo = r.undo
		_said = r.message
	elif gate.can_open:
		var r: Dictionary = market.open(entry.id)
		_undo = market.take_back.bind(entry.id)
		_said = r.message
	refresh()


func undo() -> void:
	var back := _undo
	_undo = Callable()
	_said = "되돌렸습니다"
	if back.is_valid():
		back.call()
	main_button.grab_focus()
	refresh()


func refresh() -> void:
	var gate: Dictionary = market.gate.check(entry.id)
	var spec: Dictionary = market.catalog.kinds[entry.kind]
	var using: bool = market.shelf.uses(entry.kind, entry.id)
	main_button.disabled = false
	main_button.theme_type_variation = &"Primary"
	if gate.state != "owned":
		if gate.can_open:
			main_button.text = "무료로 열기" if gate.price == 0 else "%s로 열기" % gate.label
		else:
			main_button.text = "%d포인트 모자람" % gate.short_by
			main_button.disabled = true
	elif using and spec.mode == "one":
		main_button.text = spec.using
		main_button.disabled = true
		main_button.theme_type_variation = &"Quiet"
	elif using:
		main_button.text = "끄기"
		main_button.theme_type_variation = &"Quiet"
	else:
		main_button.text = spec.use
	_state_line.text = _said if _said else {"owned": "연 항목입니다", "open": "누르면 바로 열립니다", "short": "집중하면 포인트가 쌓입니다"}.get(gate.state, "")
	undo_button.visible = _undo.is_valid()
	var liked: bool = market.shelf.likes(entry.id)
	_like.set_pressed_no_signal(liked)
	Icons.change(_like, "heart_on" if liked else "heart")
	_like.tooltip_text = "찜 해제" if liked else "찜"
	_like.accessibility_name = _like.tooltip_text

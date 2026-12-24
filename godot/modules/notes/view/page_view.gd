extends Control
## 종이 한 장을 보여 주고 펜, 마우스, 손가락을 받는다.
##
## 고돗 4.8이 윈도우에서 펜을 건네는 방식에 맞춘 점(docs/modules/notes.md에 근거가 있다):
## - 필압, 기울기, 지우개 꼭지는 움직임 소식에만 있다. 눌림 소식에는 없으므로 앞뒤 움직임에서 가져온다.
## - 소식 모으기(accumulated input)를 켜 두면 가운데 점이 빠지고 필압이 멈춘다. 쓰는 동안만 끈다.
## - 손가락은 device가 -1인 마우스로도 온다. 이것은 버리고 터치 소식만 쓴다.
## - 펜을 쓸 때 get_mouse_position()은 예전 자리를 준다. 소식에 든 자리만 쓴다.

const Platform := preload("../../platform/platform.gd")
const Stroke := preload("../core/stroke.gd")
const InkMath := preload("../core/ink_math.gd")
const Shapes := preload("../core/shapes.gd")
const PageDoc := preload("../core/page_doc.gd")
const Templates := preload("../core/templates.gd")
const TextLayout := preload("../core/text_layout.gd")
const Renderer := preload("page_renderer.gd")
const LiveInk := preload("live_ink.gd")
const InkMesh := preload("ink_mesh.gd")

enum Mode { PEN, ERASER, LASSO, TEXT, HAND }

const HOLD := 0.45 # 이만큼 멈추면 도형으로 다듬는다(초)
const PALM := 500 # 펜을 뗀 뒤 이만큼은 손바닥이 닿아도 모른 체한다(ms)
const HANDLE := 9.0
const ACCENT := Color("#1667d9")

signal writing(active: bool)
signal selection_changed
signal view_changed
signal mode_wanted(mode: Mode)
signal turn_wanted(step: int)

var doc: PageDoc
var renderer: Renderer
var mode := Mode.PEN
var pen := {"tool": Stroke.Tool.BALLPOINT, "color": Color("#1d2430"), "width": 4.5}
var eraser_whole := false
var eraser_size := 50.0 # 지름(0.1mm)
var shape_assist := true
var finger_ink := false # 손가락으로도 쓴다
var text_size := 46
var text_font := "dodum"

var zoom := 0.4 # 종이 0.1mm의 길이(이 칸의 좌표)
var origin := Vector2.ZERO

var live: LiveInk
var selected: Array[Stroke] = []
var selected_blocks: Array[Dictionary] = []
var select_box := Rect2()

var pen_seen := false # 진짜 펜을 본 적이 있는가
var events := 0

## 머문 시간을 재는 시계. ctx.clock처럼 생겼고 ticks_msec()을 가진 것을 주면 그것으로 잰다(시험이 시간을 앞당긴다).
## 없으면 고돗의 시계를 쓴다. 벽시계(now)는 맞추다가 뒤로 갈 수 있어 여기에 쓰지 않는다.
var clock: Object

var _tiles_item: RID
var _live_item: RID
var _over_item: RID
var _active := Mode.HAND
var _down := false
var _button_down := MOUSE_BUTTON_LEFT
var _last := Vector2.ZERO # 이 칸의 좌표
var _last_page := Vector2.ZERO
var _last_time := 0
var _last_frame := 0
var _pressure := 0.0
var _inverted := false
var _pen_at := -10000
var _still_from := 0
var _still_at := Vector2.ZERO
var _was_accumulating := true
var _erase_gone: Dictionary[int, Stroke] = {}
var _erase_came: Dictionary[int, Stroke] = {}
var _loop := PackedVector2Array()
var _grab := ""
var _grab_from := Vector2.ZERO
var _move := Transform2D.IDENTITY
var _lift: RID
var _lift_mesh: RID
var _lift_marker: RID
var _lift_marker_mesh: RID
var _lift_text: RID
var _touches := {}
var _settle := 0.0
var _hover := Vector2(-1000, -1000)
var _space := false
var _editor: TextEdit
var _editing := {}
var _fade := 0
var _letting_go: Array[Renderer] = [] # 넘긴 페이지의 그림. 찍던 작은 그림을 마칠 때까지 여기서 붙든다


func _init() -> void:
	focus_mode = Control.FOCUS_ALL
	clip_contents = true
	mouse_default_cursor_shape = Control.CURSOR_CROSS


func _enter_tree() -> void:
	if not _tiles_item.is_valid():
		var rs := RenderingServer
		_tiles_item = rs.canvas_item_create()
		_live_item = rs.canvas_item_create()
		_over_item = rs.canvas_item_create()
		_lift = rs.canvas_item_create()
		_lift_marker = rs.canvas_item_create()
		_lift_text = rs.canvas_item_create()
		_lift_mesh = rs.mesh_create()
		_lift_marker_mesh = rs.mesh_create()
		rs.canvas_item_set_material(_lift, InkMesh.material(false))
		rs.canvas_item_set_material(_lift_marker, InkMesh.material(true))
		for item: RID in [_tiles_item, _live_item, _over_item]:
			rs.canvas_item_set_parent(item, get_canvas_item())
		for item: RID in [_lift_marker, _lift_text, _lift]:
			rs.canvas_item_set_parent(item, _live_item)
		rs.canvas_item_set_draw_index(_tiles_item, 0)
		rs.canvas_item_set_draw_index(_live_item, 1)
		rs.canvas_item_set_draw_index(_over_item, 2)
	if renderer != null:
		renderer.set_host(get_viewport().get_viewport_rid())


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_PREDELETE:
			# 찍던 그림은 버리고 모두 놓는다. 하나라도 남기고 꺼지면 고돗이 끝날 때 죽는다
			if renderer != null:
				renderer.free_all()
				renderer = null
			for r in _letting_go:
				r.free_all()
			_letting_go.clear()
			if live != null:
				live.free_all()
			for r: RID in [_lift, _lift_marker, _lift_text, _lift_mesh, _lift_marker_mesh, _tiles_item, _live_item, _over_item]:
				if r.is_valid():
					RenderingServer.free_rid(r)
		NOTIFICATION_WM_WINDOW_FOCUS_OUT, NOTIFICATION_VISIBILITY_CHANGED:
			if _down and (what == NOTIFICATION_WM_WINDOW_FOCUS_OUT or not is_visible_in_tree()):
				_finish()
		NOTIFICATION_RESIZED:
			_clamp()


func show_page(new_doc: PageDoc) -> void:
	if _down:
		_finish()
	drop_selection()
	stop_editing()
	if renderer != null:
		if not renderer.let_go():
			_letting_go.append(renderer)
		renderer = null
	doc = new_doc
	queue_redraw()
	if doc == null:
		return
	renderer = Renderer.new(doc, get_viewport().get_viewport_rid())
	renderer.scale = _wanted_scale()


# ---------- 보기 ----------

func _to_px() -> Transform2D:
	return get_viewport().get_final_transform() * get_global_transform_with_canvas()


## 이 칸의 좌표 1이 실제 픽셀 몇 개인가.
func ratio() -> float:
	return _to_px().get_scale().x if is_inside_tree() else 1.0


func _wanted_scale() -> float:
	return zoom * ratio()


func to_page(p: Vector2) -> Vector2:
	return (p - origin) / zoom


func from_page(p: Vector2) -> Vector2:
	return origin + p * zoom


## 너비에 맞춘다. whole이면 한 장이 다 보이게 맞춘다.
func fit(whole := false) -> void:
	if doc == null:
		return
	var room := size - Vector2(64, 56)
	zoom = room.x / doc.size.x
	zoom = minf(zoom, room.y / doc.size.y if whole else 0.62)
	origin = Vector2((size.x - doc.size.x * zoom) * 0.5, 28)
	_clamp()


func zoom_at(at: Vector2, factor: float) -> void:
	var next := clampf(zoom * factor, 0.12, 4.0)
	origin = at - (at - origin) * (next / zoom)
	zoom = next
	_settle = 0.12
	_clamp()


func pan(by: Vector2) -> void:
	origin += by
	_clamp()


func _clamp() -> void:
	if doc == null or size.x <= 0.0:
		return
	var paper := doc.size * zoom
	var edge := Vector2(32, 28)
	for i in 2:
		if paper[i] + edge[i] * 2 <= size[i]:
			origin[i] = (size[i] - paper[i]) * 0.5
		else:
			origin[i] = clampf(origin[i], size[i] - paper[i] - edge[i], edge[i])
	# 조각이 화면 픽셀에 꼭 맞게 놓이도록 한다
	if is_inside_tree():
		var px := _to_px()
		origin = px.affine_inverse() * (px * origin).round()
	_place_editor()
	view_changed.emit()
	queue_redraw()


func visible_page() -> Rect2:
	return Rect2(to_page(Vector2.ZERO), size / zoom)


func _process(delta: float) -> void:
	for i in range(_letting_go.size() - 1, -1, -1):
		if _letting_go[i].is_freed():
			_letting_go.remove_at(i)
	if renderer == null or not is_visible_in_tree():
		return
	if _settle > 0.0:
		_settle -= delta
	if _settle <= 0.0:
		renderer.set_scale(_wanted_scale())
	if _down and _active == Mode.PEN:
		_check_hold()
		if live != null:
			live.draw()
	elif live != null:
		_fade -= 1
		if _fade <= 0:
			live.free_all()
			live = null
	if renderer.update(visible_page()):
		queue_redraw()


func _draw() -> void:
	var rs := RenderingServer
	for item: RID in [_tiles_item, _over_item]:
		rs.canvas_item_clear(item)
	if renderer == null:
		return
	var paper := Rect2(origin, doc.size * zoom)
	# 책상에 놓인 종이의 그림자
	for i in 5:
		var spread := 2.0 + i * i * 1.3
		draw_style_box(_shadow(spread, 0.055 - i * 0.008), Rect2(paper.position + Vector2(0, 2 + i * 1.6), paper.size).grow(spread * 0.4))
	draw_rect(paper, Renderer.PAPER)
	renderer.paint(_tiles_item, origin, zoom)
	# 묶인 쪽의 그늘
	var left := paper.position.x
	var dark := Color(0.25, 0.22, 0.2, 0.13)
	rs.canvas_item_add_polygon(_over_item, [paper.position, Vector2(left + 26, paper.position.y), Vector2(left + 26, paper.end.y), Vector2(left, paper.end.y)], [dark, Color(dark, 0), Color(dark, 0), dark])
	rs.canvas_item_set_transform(_live_item, Transform2D(0.0, Vector2(zoom, zoom), 0.0, origin))
	_draw_overlay()


static func _shadow(spread: float, dark: float) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = Color(0.1, 0.14, 0.25, dark)
	b.set_corner_radius_all(int(spread))
	return b


func _draw_overlay() -> void:
	var rs := RenderingServer
	var inside := Rect2(Vector2.ZERO, size).has_point(_hover)
	if _active == Mode.LASSO and _down and _loop.size() > 1 and _grab == "":
		var ring := PackedVector2Array()
		for p in _loop:
			ring.append(from_page(p))
		ring.append(ring[0])
		rs.canvas_item_add_polyline(_over_item, ring, [ACCENT], 1.5, true)
	if has_selection():
		var box := _screen_box()
		var frame := PackedVector2Array([box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y), box.position])
		rs.canvas_item_add_rect(_over_item, box, Color(ACCENT, 0.05))
		rs.canvas_item_add_polyline(_over_item, frame, [ACCENT], 1.5, true)
		for i in 4:
			rs.canvas_item_add_circle(_over_item, frame[i], HANDLE * 0.62 + 1.6, ACCENT, true)
			rs.canvas_item_add_circle(_over_item, frame[i], HANDLE * 0.62, Color.WHITE, true)
	if (mode == Mode.ERASER or (_down and _active == Mode.ERASER)) and inside:
		var r := maxf(eraser_size * 0.5 * zoom, 4.0)
		rs.canvas_item_add_circle(_over_item, _hover, r, Color(0.45, 0.5, 0.6, 0.16), true)
		var ring := PackedVector2Array()
		for i in 49:
			ring.append(_hover + Vector2.from_angle(TAU * i / 48.0) * r)
		rs.canvas_item_add_polyline(_over_item, ring, [Color(0.35, 0.4, 0.5, 0.8)], 1.2, true)
	elif mode == Mode.PEN and not _down and inside:
		rs.canvas_item_add_circle(_over_item, _hover, maxf(float(pen.width) * 0.5 * zoom, 1.2), Color(pen.color, 0.55), true)


# ---------- 입력 ----------

func _ticks() -> int:
	return clock.ticks_msec() if clock != null and clock.has_method(&"ticks_msec") else Time.get_ticks_msec()


func _gui_input(event: InputEvent) -> void:
	if doc == null:
		return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		_touch(event)
		accept_event()
	elif event is InputEventMouse and event.device == InputEvent.DEVICE_ID_EMULATION and not finger_ink:
		accept_event() # 손가락에서 만들어 낸 마우스
	elif event is InputEventMouseMotion:
		_motion(event)
		accept_event()
	elif event is InputEventMouseButton:
		_button(event)
		accept_event()
	elif event is InputEventPanGesture:
		pan(-event.delta * 24.0)
		accept_event()
	elif event is InputEventMagnifyGesture:
		zoom_at(event.position, event.factor)
		accept_event()
	elif event is InputEventKey and _key(event):
		accept_event()


func _motion(e: InputEventMouseMotion) -> void:
	events += 1
	_hover = e.position
	queue_redraw()
	# 마우스는 누르면 1, 떼면 0만 준다. 그 사이의 값이나 기울기가 오면 진짜 펜이다
	var real := (e.pressure > 0.0 and e.pressure < 1.0) or e.tilt != Vector2.ZERO
	if real or e.pen_inverted:
		pen_seen = true
		_pen_at = _ticks()
	_inverted = e.pen_inverted
	if e.pressure > 0.0:
		_pressure = e.pressure
	if not _down:
		return
	if _active == Mode.PEN and live != null and live.stroke.points.size() <= 1:
		if _inverted: # 지우개 꼭지인 줄 이제 알았다
			Input.use_accumulated_input = _was_accumulating
			live.free_all()
			live = null
			_active = Mode.ERASER
			_erase_gone = {}
			_erase_came = {}
		elif real and live.stroke.pressure.is_empty():
			_restart_with_pressure(e)
		elif real:
			live.fix_first(e.pressure)
	match _active:
		Mode.PEN:
			_ink_to(e)
		Mode.ERASER:
			_erase(_last_page, to_page(e.position))
		Mode.LASSO:
			_lasso_to(to_page(e.position))
		Mode.HAND:
			pan(e.position - _last)
	_last = e.position
	_last_page = to_page(e.position)


func _button(e: InputEventMouseButton) -> void:
	_hover = e.position
	match e.button_index:
		MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT:
			if not e.pressed or _down:
				return
			var way := 1.0 if e.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_LEFT] else -1.0
			way *= e.factor if e.factor > 0.0 else 1.0
			if Platform.here().command_held(e):
				zoom_at(e.position, pow(1.12, way))
			elif e.shift_pressed or e.button_index in [MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]:
				pan(Vector2(way * 70, 0))
			else:
				pan(Vector2(0, way * 70))
		MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE:
			if e.pressed and not _down:
				_begin(e)
			elif not e.pressed and _down and e.button_index == _button_down:
				_finish()


func _begin(e: InputEventMouseButton) -> void:
	grab_focus()
	stop_editing()
	_button_down = e.button_index
	_down = true
	_grab = ""
	_last = e.position
	_last_page = to_page(e.position)
	_active = mode
	if e.button_index == MOUSE_BUTTON_MIDDLE or _space:
		_active = Mode.HAND
	elif e.button_index == MOUSE_BUTTON_RIGHT or (_inverted and _ticks() - _pen_at < 300):
		_active = Mode.ERASER # 펜의 옆 단추와 지우개 꼭지
	if has_selection() and _active != Mode.HAND:
		_grab = _handle_at(e.position)
		if _grab != "":
			_active = Mode.LASSO
			_grab_from = _last_page
			_move = Transform2D.IDENTITY
			return
		drop_selection()
	match _active:
		Mode.PEN:
			_start_ink(e)
		Mode.ERASER:
			_erase_gone = {}
			_erase_came = {}
			_erase(_last_page, _last_page)
		Mode.LASSO:
			_loop = PackedVector2Array([_last_page])
		Mode.TEXT:
			_down = false
			_tap_text(_last_page)


func _finish() -> void:
	_down = false
	match _active:
		Mode.PEN:
			_end_ink()
		Mode.ERASER:
			_end_erase()
		Mode.LASSO:
			if _grab != "":
				_commit_move()
			else:
				_end_lasso()
	_grab = ""
	queue_redraw()


# ---------- 펜 ----------

func _grain(e: InputEvent) -> float:
	# 3D 태블릿을 거쳐 온 소식은 화면 1픽셀이 태블릿에서 차지한 길이를 달고 온다
	return clampf(float(e.get_meta(&"grain", 1.0 / ratio())) / zoom, 0.05, 12.0)


func _start_ink(e: InputEvent) -> void:
	_was_accumulating = Input.use_accumulated_input
	Input.use_accumulated_input = false
	if live != null:
		live.free_all()
	var s := Stroke.new()
	s.tool = pen.tool
	s.color = pen.color
	s.width = pen.width
	s.grain = _grain(e)
	s.started = Time.get_unix_time_from_system()
	live = LiveInk.new(_live_item, s)
	var real := _ticks() - _pen_at < 300
	live.push(to_page(e.position), _pressure if real else -1.0, 0, Vector2.ZERO)
	_last_time = Time.get_ticks_usec()
	_last_frame = Engine.get_process_frames()
	_still_from = _ticks()
	_still_at = e.position
	writing.emit(true)


func _restart_with_pressure(e: InputEventMouseMotion) -> void:
	var was := live.stroke
	live.free_all()
	var s := Stroke.new()
	for key: StringName in [&"tool", &"color", &"width", &"grain", &"started"]:
		s.set(key, was.get(key))
	live = LiveInk.new(_live_item, s)
	live.push(was.points[0], e.pressure, 0, e.tilt)


func _ink_to(e: InputEventMouseMotion) -> void:
	if live == null:
		return
	var at := to_page(e.position)
	# 한 프레임에 여러 점이 몰려 오면 첫 점에만 시간을 준다
	var gap := 0
	if Engine.get_process_frames() != _last_frame:
		var now := Time.get_ticks_usec()
		@warning_ignore("integer_division")
		gap = (now - _last_time) / 100
		_last_time = now
		_last_frame = Engine.get_process_frames()
	live.push(at, e.pressure if not live.stroke.pressure.is_empty() else -1.0, gap, e.tilt)
	var fit: Dictionary = live.stroke.fit
	if e.shift_pressed: # 자를 댄 것처럼. Ctrl을 더하면 15도씩
		var a := live.stroke.points[0]
		var d := at - a
		if e.ctrl_pressed:
			d = Vector2.from_angle(snappedf(d.angle(), PI / 12)) * d.length()
		live.show_fit(Shapes.line(a, a + d, not e.ctrl_pressed))
	elif fit.get("kind", "") == "line":
		live.show_fit(Shapes.line(Vector2(fit.points[0][0], fit.points[0][1]), at, true))
	if e.position.distance_to(_still_at) > 5.0:
		_still_at = e.position
		_still_from = _ticks()


func _check_hold() -> void:
	if live == null or not shape_assist or not live.stroke.fit.is_empty():
		return
	if _ticks() - _still_from > HOLD * 1000.0 and live.stroke.points.size() > 8:
		_still_from = _ticks() + 100000
		var fit := Shapes.recognize(live.stroke.points)
		if not fit.is_empty():
			live.show_fit(fit)


func _end_ink() -> void:
	Input.use_accumulated_input = _was_accumulating
	if live == null:
		return
	var s := live.stroke
	if not s.pressure.is_empty():
		_pen_at = _ticks()
	InkMath.build(s)
	doc.add([s], "획")
	# 조각은 이 프레임에 다시 찍힌다. 반투명한 도구는 겹치면 진해지므로 바로 떼고, 나머지는 한 프레임 더 둔다
	if s.tool == Stroke.Tool.PENCIL or s.is_marker():
		live.free_all()
		live = null
	else:
		_fade = 2
	writing.emit(false)


# ---------- 지우개 ----------

func _erase(a: Vector2, b: Vector2) -> void:
	var reach := eraser_size * 0.5
	var gone: Array[Stroke] = []
	var came: Array[Stroke] = []
	for s in doc.near(Rect2(a, Vector2.ZERO).expand(b).grow(reach + 4.0)):
		if eraser_whole:
			if InkMath.touches(s, a, b, reach):
				gone.append(s)
			continue
		var pieces: Variant = InkMath.split(s, a, b, reach)
		if pieces == null:
			continue
		gone.append(s)
		for p: Stroke in pieces:
			InkMath.build(p)
			came.append(p)
	if gone.is_empty():
		return
	doc.replace_quietly(gone, came)
	for s in gone:
		if _erase_came.has(s.id):
			_erase_came.erase(s.id)
		else:
			_erase_gone[s.id] = s
	for s in came:
		_erase_came[s.id] = s


func _end_erase() -> void:
	var gone: Array[Stroke] = []
	var came: Array[Stroke] = []
	gone.assign(_erase_gone.values())
	came.assign(_erase_came.values())
	doc.remember(gone, came, "지우기")


# ---------- 올가미 ----------

func has_selection() -> bool:
	return not selected.is_empty() or not selected_blocks.is_empty()


func _lasso_to(at: Vector2) -> void:
	if _grab == "":
		if at.distance_to(_loop[-1]) * zoom > 2.0:
			_loop.append(at)
		return
	if _grab == "move":
		_move = Transform2D(0.0, at - _grab_from)
	else:
		var corner := int(_grab)
		var points := [select_box.position, Vector2(select_box.end.x, select_box.position.y), select_box.end, Vector2(select_box.position.x, select_box.end.y)]
		var anchor: Vector2 = points[(corner + 2) % 4]
		var arm: Vector2 = points[corner] - anchor
		var by := clampf((at - anchor).dot(arm) / maxf(arm.length_squared(), 1.0), 0.1, 10.0)
		_move = Transform2D(0.0, Vector2(by, by), 0.0, anchor - anchor * by)
	_show_lift()


func _end_lasso() -> void:
	if _loop.size() < 3:
		_pick_at(_loop[0])
		return
	var area := Rect2(_loop[0], Vector2.ZERO)
	for p in _loop:
		area = area.expand(p)
	var strokes: Array[Stroke] = []
	for s in doc.near(area):
		if InkMath.inside(s, _loop) > 0.5:
			strokes.append(s)
	var blocks: Array[Dictionary] = []
	for b in doc.blocks:
		if Geometry2D.is_point_in_polygon(TextLayout.box(b).get_center(), _loop):
			blocks.append(b)
	select(strokes, blocks)


## 콕 찍으면 그 자리의 획이나 글상자 하나를 고른다.
func _pick_at(at: Vector2) -> void:
	for b in doc.blocks:
		if TextLayout.box(b).has_point(at):
			select([], [b])
			return
	var best: Stroke = null
	var least := 12.0 / zoom
	for s in doc.near(Rect2(at, Vector2.ZERO).grow(least)):
		var d := InkMath.distance(s, at)
		if d < least:
			least = d
			best = s
	if best != null:
		select([best], [])


func select(strokes: Array[Stroke], blocks: Array[Dictionary]) -> void:
	drop_selection()
	selected = strokes
	selected_blocks = blocks
	if not has_selection():
		return
	_measure()
	renderer.hide(selected, selected_blocks)
	InkMesh.fill(_lift_mesh, InkMesh.join(selected.filter(func(s: Stroke) -> bool: return not s.is_marker())))
	InkMesh.fill(_lift_marker_mesh, InkMesh.join(selected.filter(func(s: Stroke) -> bool: return s.is_marker())))
	_move = Transform2D.IDENTITY
	_show_lift()
	selection_changed.emit()


func _measure() -> void:
	var boxes: Array[Rect2] = []
	for s in selected:
		boxes.append(s.box)
	for b in selected_blocks:
		boxes.append(TextLayout.box(b))
	select_box = boxes[0]
	for b in boxes:
		select_box = select_box.merge(b)
	select_box = select_box.grow(8)


func _show_lift() -> void:
	var rs := RenderingServer
	for pair: Array in [[_lift, _lift_mesh], [_lift_marker, _lift_marker_mesh]]:
		rs.canvas_item_clear(pair[0])
		rs.canvas_item_set_transform(pair[0], _move)
		rs.canvas_item_set_custom_rect(pair[0], true, select_box)
		rs.canvas_item_add_mesh(pair[0], pair[1])
	rs.canvas_item_clear(_lift_text)
	rs.canvas_item_set_transform(_lift_text, _move)
	for b in selected_blocks:
		Renderer.put_text(_lift_text, b, _wanted_scale())
	queue_redraw()


func _screen_box() -> Rect2:
	var box := _move * select_box
	return Rect2(from_page(box.position), box.size * zoom)


func _handle_at(p: Vector2) -> String:
	var box := _screen_box()
	var corners := [box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
	for i in 4:
		if p.distance_to(corners[i]) < HANDLE + 9.0:
			return str(i)
	return "move" if box.has_point(p) else ""


func _commit_move() -> void:
	if _move == Transform2D.IDENTITY:
		if selected_blocks.size() == 1 and selected.is_empty() and mode == Mode.TEXT:
			var b := selected_blocks[0]
			drop_selection()
			_edit(b, false)
		return
	var move := _move
	var by := move.get_scale().x
	_change(func(s: Stroke) -> void: s.xf = move * s.xf, func(b: Dictionary) -> void: _move_block(b, move, by), "옮기기")


static func _move_block(b: Dictionary, move: Transform2D, by: float) -> void:
	var at := move * Vector2(b.x, b.y)
	b.x = at.x
	b.y = at.y
	if not is_equal_approx(by, 1.0):
		b.step = TextLayout.step_of(b) * by
		b.w = float(b.w) * by
		b.size = clampi(roundi(float(b.size) * by), 16, 400)


## 고른 것을 모두 바꾸고, 바뀐 것을 다시 고른 채로 둔다.
func _change(ink: Callable, text: Callable, label: String) -> void:
	var gone := selected
	var came: Array[Stroke] = []
	for s in gone:
		var c := s.copy() as Stroke
		ink.call(c)
		InkMath.build(c)
		came.append(c)
	var ids := {}
	for b in selected_blocks:
		ids[b.id] = true
	var next: Array[Dictionary] = []
	var picked: Array[Dictionary] = []
	for b in doc.blocks:
		if ids.has(b.id):
			b = b.duplicate(true)
			text.call(b)
			picked.append(b)
		next.append(b)
	_forget_selection()
	if ids.is_empty():
		doc.replace(gone, came, label)
	else:
		doc.replace_all(gone, came, next, label)
	select(came, picked)


func recolor_selection(color: Color) -> void:
	_change(func(s: Stroke) -> void: s.color = color, func(b: Dictionary) -> void: b.color = "#" + color.to_html(false), "색")


func resize_selection(width: float) -> void:
	_change(func(s: Stroke) -> void: s.width = width / InkMath.scale_of(s.xf), func(_b: Dictionary) -> void: pass, "굵기")


func delete_selection() -> void:
	var gone := selected
	var ids := selected_blocks.map(func(b: Dictionary) -> String: return b.id)
	_forget_selection()
	if ids.is_empty():
		doc.remove(gone)
		return
	var next: Array[Dictionary] = doc.blocks.filter(func(b: Dictionary) -> bool: return not b.id in ids)
	doc.replace_all(gone, [], next, "지우기")


func copy_selection() -> Dictionary:
	return {"strokes": selected.map(func(s: Stroke) -> Stroke: return s.copy()), "blocks": selected_blocks.duplicate(true)}


func paste(clip: Dictionary, shift := Vector2(60, 60)) -> void:
	if clip.is_empty() or doc == null:
		return
	var came: Array[Stroke] = []
	for s: Stroke in clip.strokes:
		var c := s.copy() as Stroke
		c.id = 0
		c.order = doc.next_order() + came.size()
		c.xf = Transform2D(0.0, shift) * c.xf
		InkMath.build(c)
		came.append(c)
	var blocks: Array[Dictionary] = []
	for b: Dictionary in clip.blocks:
		var c := b.duplicate(true)
		c.id = _block_id()
		c.erase("source")
		c.x = float(c.x) + shift.x
		c.y = float(c.y) + shift.y
		blocks.append(c)
	doc.replace_all([], came, doc.blocks + blocks, "붙여넣기")
	mode_wanted.emit(Mode.LASSO)
	select(came, blocks)


func _forget_selection() -> void:
	selected = []
	selected_blocks = []
	_move = Transform2D.IDENTITY
	for item: RID in [_lift, _lift_marker, _lift_text]:
		if item.is_valid():
			RenderingServer.canvas_item_clear(item)
	if renderer != null:
		renderer.unhide()
	selection_changed.emit()
	queue_redraw()


func drop_selection() -> void:
	if has_selection():
		_forget_selection()


# ---------- 글 ----------

static func _block_id() -> String:
	return Crypto.new().generate_random_bytes(4).hex_encode()


func _tap_text(at: Vector2) -> void:
	for b in doc.blocks:
		if TextLayout.box(b).grow(6).has_point(at):
			_edit(b, false)
			return
	if not Rect2(Vector2.ZERO, doc.size).has_point(at):
		return
	# 속지의 줄에 맞춰 놓는다
	var rule := Templates.rule(doc.template, doc.size)
	var line := maxf(ceilf((at.y - rule.first) / rule.step), 0.0)
	var left: float = rule.left if at.x < rule.left + 260.0 else at.x
	var color: Color = pen.color if pen.tool != Stroke.Tool.MARKER else Color("#1d2430")
	_edit({
		"id": _block_id(), "x": left, "y": rule.first + (line - 1.0) * rule.step, "w": maxf(rule.right - left, 300.0),
		"text": "", "size": text_size, "font": text_font, "color": "#" + color.to_html(false), "step": rule.step,
	}, true)


func _edit(b: Dictionary, is_new: bool) -> void:
	_editing = b.duplicate(true)
	if not is_new:
		renderer.hide([], [b])
	_editor = TextEdit.new()
	_editor.text = b.text
	_editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_editor.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_editor.scroll_fit_content_height = true
	_editor.language = TextLayout.KOREAN
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(ACCENT, 0.05)
	frame.border_color = Color(ACCENT, 0.6)
	frame.set_border_width_all(1)
	frame.set_expand_margin_all(5)
	frame.set_corner_radius_all(4)
	for name: StringName in [&"normal", &"focus", &"read_only"]:
		_editor.add_theme_stylebox_override(name, frame)
	_editor.add_theme_font_override(&"font", TextLayout.font(b.get("font", "dodum")))
	_editor.add_theme_color_override(&"font_color", Color(b.get("color", "#1d2430")))
	_editor.add_theme_color_override(&"caret_color", ACCENT)
	_editor.add_theme_color_override(&"selection_color", Color(ACCENT, 0.22))
	_editor.text_changed.connect(_take_typed)
	_editor.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
			accept_event() # 글만 끝낸다. 이 Esc가 바깥 화면까지 닫지 않게 한다
			grab_focus()
			stop_editing())
	add_child(_editor)
	_place_editor()
	_editor.grab_focus()
	var last := _editor.get_line_count() - 1
	_editor.set_caret_line(last)
	_editor.set_caret_column(_editor.get_line(last).length())


func _place_editor() -> void:
	if _editor == null:
		return
	var b := _editing
	var points := maxi(roundi(float(b.size) * zoom), 6)
	var font := TextLayout.font(b.get("font", "dodum"))
	var step := TextLayout.step_of(b) * zoom
	_editor.add_theme_font_size_override(&"font_size", points)
	_editor.add_theme_constant_override(&"line_spacing", roundi(step - font.get_height(points)))
	_editor.position = from_page(Vector2(b.x, b.y)) + Vector2(0, step * TextLayout.SIT - font.get_ascent(points))
	_editor.size = Vector2(float(b.w) * zoom, step)


## 글상자의 글을 문서에 옮긴다. 고돗은 text_changed를 프레임 끝에 미뤄 알리므로
## stop_editing도 이것을 불러, 끝내기 바로 앞에 친 글자까지 담는다.
func _take_typed() -> void:
	if _editor == null or _editor.text == _editing.text:
		return
	_editing.text = _editor.text
	_store_text()


func _store_text() -> void:
	var next: Array[Dictionary] = []
	var found := false
	for b in doc.blocks:
		if b.id != _editing.id:
			next.append(b)
			continue
		found = true
		if _editing.text != "":
			next.append(_editing.duplicate(true))
	if not found and _editing.text != "":
		next.append(_editing.duplicate(true))
	if _editor != null:
		renderer.hidden_blocks[_editing.id] = true
	doc.set_blocks(next, "입력")


func stop_editing() -> void:
	if _editor == null:
		return
	_editor.apply_ime() # 조합하던 한글도 버리지 않는다
	_take_typed()
	var editor := _editor
	editor.text_changed.disconnect(_take_typed) # 미뤄 둔 신호가 놓은 뒤에 와도 듣지 않는다
	_editor = null
	_editing = {}
	editor.queue_free()
	doc.seal()
	renderer.unhide()


func is_editing() -> bool:
	return _editor != null


# ---------- 손가락 ----------

func _touch(e: InputEvent) -> void:
	# 펜을 쓰는 중이거나 막 뗀 참이면 손바닥이다
	var palm := (_down and _active != Mode.HAND) or _ticks() - _pen_at < PALM
	if e is InputEventScreenTouch:
		if e.pressed and not palm:
			_touches[e.index] = e.position
		else:
			_touches.erase(e.index)
		return
	if not _touches.has(e.index) or palm:
		return
	var before := _touches.duplicate()
	_touches[e.index] = e.position
	if _touches.size() == 1 and not finger_ink:
		pan(e.position - before[e.index])
	elif _touches.size() >= 2:
		var ids := _touches.keys()
		var a0: Vector2 = before[ids[0]]
		var b0: Vector2 = before[ids[1]]
		var a1: Vector2 = _touches[ids[0]]
		var b1: Vector2 = _touches[ids[1]]
		pan((a1 + b1 - a0 - b0) * 0.5)
		if a0.distance_to(b0) > 20.0:
			zoom_at((a1 + b1) * 0.5, a1.distance_to(b1) / a0.distance_to(b0))


# ---------- 글쇠 ----------

func undo() -> void:
	if doc != null and not _down:
		drop_selection()
		stop_editing()
		doc.undo()


func redo() -> void:
	if doc != null and not _down:
		drop_selection()
		stop_editing()
		doc.redo()


func _key(e: InputEventKey) -> bool:
	if e.keycode == KEY_SPACE:
		_space = e.pressed
		return true
	if not e.pressed:
		return false
	if Platform.here().command_held(e):
		match e.keycode:
			KEY_Z:
				if e.shift_pressed:
					redo()
				else:
					undo()
			KEY_Y:
				redo()
			KEY_0:
				fit()
			KEY_EQUAL, KEY_KP_ADD:
				zoom_at(size * 0.5, 1.2)
			KEY_MINUS, KEY_KP_SUBTRACT:
				zoom_at(size * 0.5, 1 / 1.2)
			_:
				return false
		return true
	match e.keycode:
		KEY_DELETE, KEY_BACKSPACE:
			if not has_selection():
				return false
			delete_selection()
		KEY_ESCAPE:
			if not has_selection():
				return false
			drop_selection()
		KEY_PAGEUP:
			turn_wanted.emit(-1)
		KEY_PAGEDOWN:
			turn_wanted.emit(1)
		_:
			return false
	return true

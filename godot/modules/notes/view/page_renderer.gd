extends RefCounted
## 페이지 하나를 그림 조각(타일)으로 만들어 둔다. 쓰거나 지우면 닿은 조각만 다시 그린다.
##
## 종이, 형광펜, 글, 펜의 순서로 놓은 화폭(canvas)이 하나 있고, 조각마다 작은 뷰포트가 이 화폭의 자기 자리만 한 번 찍는다.
## 평소에는 다 만든 그림을 붙이기만 하므로 획이 몇천 개여도 프레임마다 드는 일이 같다.

const Stroke := preload("../core/stroke.gd")
const InkMath := preload("../core/ink_math.gd")
const PageDoc := preload("../core/page_doc.gd")
const Templates := preload("../core/templates.gd")
const TextLayout := preload("../core/text_layout.gd")
const InkMesh := preload("ink_mesh.gd")

const TILE := 512 # 픽셀
const PER_FRAME := 6 # 한 프레임에 새로 찍는 조각의 수
const PAPER := Color("#fffdf8")


class Tile extends RefCounted:
	var view: RID
	var stale := true
	var drawn := false
	var used := 0


var doc: PageDoc
var scale := 1.0 # 종이 0.1mm가 차지하는 픽셀
var budget_mb := 64
var hidden := {} # 올가미로 들어 올린 획의 번호
var hidden_blocks := {}
var baked := 0 # 지금까지 찍은 조각의 수(속도 재기용)

var _canvas: RID
var _paper: RID
var _paper_lines: RID
var _marker_root: RID
var _text_root: RID
var _ink_root: RID
var _paper_mesh: RID
var _items: Dictionary[PageDoc.Group, Array] = {} # 묶음 -> [item, mesh]
var _tiles: Dictionary[Vector2i, Tile] = {}
var _old: Dictionary[Vector2i, Tile] = {} # 배율을 바꾸는 동안 대신 보여 줄 조각
var _old_scale := 1.0
var _spare: Array[RID] = []
var _host: RID
var _frame := 0
var _text_scale := 0.0
var _seen: Rect2i
var _leaving := false
var _freed := false
var _shots: Array[Dictionary] = [] # 찍는 중인 그림: { view, done, frames }

## 아직 놓지 않은 것의 수. 앱이 꺼질 때 0이어야 한다. 시험이 센다.
static var alive := 0


func _init(new_doc: PageDoc, host: RID) -> void:
	var rs := RenderingServer
	alive += 1
	doc = new_doc
	_host = host
	_canvas = rs.canvas_create()
	for name: StringName in [&"_paper", &"_marker_root", &"_text_root", &"_ink_root"]:
		var item := rs.canvas_item_create()
		rs.canvas_item_set_parent(item, _canvas)
		set(name, item)
	rs.canvas_item_set_draw_index(_paper, 0)
	rs.canvas_item_set_draw_index(_marker_root, 1)
	rs.canvas_item_set_draw_index(_text_root, 2)
	rs.canvas_item_set_draw_index(_ink_root, 3)
	_paper_lines = rs.canvas_item_create()
	rs.canvas_item_set_parent(_paper_lines, _paper)
	rs.canvas_item_set_material(_paper_lines, InkMesh.material(false))
	_paper_mesh = rs.mesh_create()
	draw_paper()
	doc.ink_changed.connect(_on_ink)
	doc.blocks_changed.connect(_on_blocks)


## 그래픽 카드에 만든 것을 모두 놓는다. 여러 번 불러도 된다. 찍던 그림이 있으면 버리고 done은 부르지 않는다.
## 조각 뷰포트는 창의 뷰포트에 매달려 있어서, 하나라도 놓지 않고 앱이 꺼지면 고돗 4.8이 끝날 때 죽는다.
func free_all() -> void:
	if _freed:
		return
	var rs := RenderingServer
	if rs.frame_post_draw.is_connected(_develop):
		rs.frame_post_draw.disconnect(_develop)
	doc.ink_changed.disconnect(_on_ink)
	doc.blocks_changed.disconnect(_on_blocks)
	_freed = true
	alive -= 1
	_free_each([_paper_lines, _paper, _marker_root, _text_root, _ink_root, _paper_mesh, _canvas], _tiles, _old, _spare, _shots, _items)


func is_freed() -> bool:
	return _freed


func _notification(what: int) -> void:
	# 붙든 곳이 모두 사라졌는데 아직 놓지 않았다면 여기서라도 놓는다. 연결한 신호는 엔진이 끊는다.
	# 이때는 자기 함수를 부르지 못하므로(고돗 4.8의 RefCounted) 필드와 static 함수만 쓴다.
	if what == NOTIFICATION_PREDELETE and not _freed:
		_freed = true
		alive -= 1
		_free_each([_paper_lines, _paper, _marker_root, _text_root, _ink_root, _paper_mesh, _canvas], _tiles, _old, _spare, _shots, _items)


static func _free_each(own: Array, tiles: Dictionary, old: Dictionary, spare: Array[RID], shots: Array[Dictionary], items: Dictionary) -> void:
	var rs := RenderingServer
	for t: Tile in tiles.values() + old.values():
		rs.free_rid(t.view)
	for v in spare:
		rs.free_rid(v)
	for s in shots:
		rs.free_rid(s.view)
	for g in items:
		rs.free_rid(items[g][0])
		rs.free_rid(items[g][1])
	for r in own:
		rs.free_rid(r)
	tiles.clear()
	old.clear()
	spare.clear()
	shots.clear()
	items.clear()


## 찍는 중인 그림이 있으면 다 찍은 뒤에 놓는다. 페이지를 넘길 때 쓴다. 바로 놓았으면 참이다.
## 거짓이면 부른 쪽이 다 찍을 때까지 붙들고 있다가, 그 전에 자기가 없어지면 free_all()을 부른다.
func let_go() -> bool:
	if _shots.is_empty():
		free_all()
	else:
		_leaving = true
	return _freed


func set_host(host: RID) -> void:
	_host = host
	for t: Tile in _tiles.values() + _old.values():
		RenderingServer.viewport_set_parent_viewport(t.view, host)


# ---------- 화폭 ----------

func draw_paper() -> void:
	var rs := RenderingServer
	var d := Templates.drawing(doc.template, doc.size)
	var pts := PackedVector2Array()
	var uv := PackedVector2Array()
	var shape := PackedFloat32Array()
	var colors := PackedColorArray()
	var add := func(path: PackedVector4Array, color: Color, round_end: bool) -> void:
		var m := InkMath.strip(path, color, Stroke.Tool.BALLPOINT, round_end, round_end)
		pts.append_array(m[0])
		uv.append_array(m[1])
		shape.append_array(m[2])
		colors.append_array(m[3])
	for l: Dictionary in d.lines:
		add.call(PackedVector4Array([Vector4(l.a.x, l.a.y, l.width * 0.5, 1), Vector4(l.b.x, l.b.y, l.width * 0.5, 1)]), l.color, false)
	for s: Dictionary in d.dots:
		add.call(PackedVector4Array([Vector4(s.at.x, s.at.y, s.radius, 1)]), s.color, true)
	InkMesh.fill(_paper_mesh, [pts, uv, shape, colors])
	rs.canvas_item_clear(_paper)
	rs.canvas_item_add_rect(_paper, Rect2(Vector2.ZERO, doc.size), PAPER)
	rs.canvas_item_clear(_paper_lines)
	rs.canvas_item_set_custom_rect(_paper_lines, true, Rect2(Vector2.ZERO, doc.size))
	rs.canvas_item_add_mesh(_paper_lines, _paper_mesh)
	_text_scale = 0.0
	stale_all()


## 글은 배율이 바뀔 때마다 그 크기로 다시 새긴다. 줄이 바뀌는 자리는 달라지지 않는다.
func _draw_text() -> void:
	var rs := RenderingServer
	_text_scale = scale
	rs.canvas_item_clear(_text_root)
	for l: Dictionary in Templates.drawing(doc.template, doc.size).labels:
		_put_text({"x": l.at.x, "y": l.at.y, "w": 1200.0, "text": l.text, "size": l.size, "color": "#5d6b82"})
	for b in doc.blocks:
		if hidden_blocks.has(b.id):
			continue
		_put_text(b)
		if b.get("label", "") != "":
			var note := {"x": float(b.x) - 190.0, "y": b.y, "w": 180.0, "text": b.label, "size": 30, "color": "#5d6b82", "step": TextLayout.step_of(b)}
			_put_text(note)


func _put_text(b: Dictionary) -> void:
	put_text(_text_root, b, scale)


static func put_text(item: RID, b: Dictionary, oversampling: float) -> void:
	if String(b.get("text", "")) == "":
		return
	var p := TextLayout.lay(b)
	for i in p.get_line_count():
		var top := TextLayout.baseline(b, i) - p.get_line_ascent(i)
		p.draw_line(item, Vector2(b.x, top), i, Color(b.get("color", "#1d2430")), oversampling)


func _on_blocks() -> void:
	_text_scale = 0.0
	stale_all()


func _on_ink(gone: Array[Stroke], came: Array[Stroke]) -> void:
	for s in gone:
		stale(s.box)
	for s in came:
		stale(s.box)


## 올가미로 든 획을 종이에서 감추거나 되돌린다.
func hide(strokes: Array[Stroke], blocks: Array) -> void:
	var touched := {}
	for s: Stroke in strokes:
		hidden[s.id] = true
		touched[s.id] = s
		stale(s.box)
	for b: Dictionary in blocks:
		hidden_blocks[b.id] = true
	if not blocks.is_empty():
		_on_blocks()
	_refresh(touched)


func unhide() -> void:
	var touched := hidden
	hidden = {}
	if not hidden_blocks.is_empty():
		hidden_blocks = {}
		_on_blocks()
	_refresh(touched)
	for id: int in touched:
		if doc.strokes.has(id):
			stale(doc.strokes[id].box)


func _refresh(ids: Dictionary) -> void:
	for g in doc.groups:
		for s in g.strokes:
			if ids.has(s.id):
				g.fresh = false
				break


## 바뀐 묶음만 다시 올린다.
func _sync_groups() -> void:
	var rs := RenderingServer
	var alive := {}
	var order := 0
	for g in doc.groups:
		alive[g] = true
		if not _items.has(g):
			var item := rs.canvas_item_create()
			rs.canvas_item_set_parent(item, _marker_root if g.marker else _ink_root)
			rs.canvas_item_set_material(item, InkMesh.material(g.marker))
			_items[g] = [item, rs.mesh_create()]
			g.fresh = false
		rs.canvas_item_set_draw_index(_items[g][0], order)
		order += 1
		if g.fresh:
			continue
		InkMesh.fill(_items[g][1], InkMesh.join(g.strokes, hidden))
		rs.canvas_item_clear(_items[g][0])
		rs.canvas_item_set_custom_rect(_items[g][0], true, g.box.grow(4))
		rs.canvas_item_add_mesh(_items[g][0], _items[g][1])
		g.fresh = true
	for g: PageDoc.Group in _items.keys():
		if not alive.has(g):
			rs.free_rid(_items[g][0])
			rs.free_rid(_items[g][1])
			_items.erase(g)


# ---------- 조각 ----------

func stale(area: Rect2) -> void:
	var from := Vector2i((area.position * scale / TILE).floor())
	var to := Vector2i((area.end * scale / TILE).floor())
	for y in range(from.y, to.y + 1):
		for x in range(from.x, to.x + 1):
			var t: Tile = _tiles.get(Vector2i(x, y))
			if t != null:
				t.stale = true


func stale_all() -> void:
	for t: Tile in _tiles.values():
		t.stale = true


## 배율을 바꾼다. 새 조각이 다 찍힐 때까지 예전 조각을 늘려서 보여 준다.
func set_scale(to: float) -> void:
	if is_equal_approx(to, scale):
		return
	if _ready_for(_seen) or _old.is_empty():
		_retire(_old)
		_old = _tiles
		_old_scale = scale
	else:
		_retire(_tiles)
	_tiles = {}
	scale = to


func _retire(tiles: Dictionary[Vector2i, Tile]) -> void:
	for t: Tile in tiles.values():
		_spare.append(t.view)


func _make_view() -> RID:
	if not _spare.is_empty():
		return _spare.pop_back()
	var rs := RenderingServer
	var v := rs.viewport_create()
	rs.viewport_set_size(v, TILE, TILE)
	rs.viewport_set_disable_3d(v, true)
	rs.viewport_set_transparent_background(v, true)
	rs.viewport_set_clear_mode(v, RenderingServer.VIEWPORT_CLEAR_ALWAYS)
	rs.viewport_set_update_mode(v, RenderingServer.VIEWPORT_UPDATE_DISABLED)
	rs.viewport_set_parent_viewport(v, _host)
	rs.viewport_attach_canvas(v, _canvas)
	rs.viewport_set_active(v, true)
	return v


func tiles_in(area: Rect2) -> Rect2i:
	var from := Vector2i((area.position * scale / TILE).floor())
	var to := Vector2i((area.end * scale / TILE).ceil())
	return Rect2i(from, to - from)


func _ready_for(range_: Rect2i) -> bool:
	for y in range(range_.position.y, range_.end.y):
		for x in range(range_.position.x, range_.end.x):
			var t: Tile = _tiles.get(Vector2i(x, y))
			if t == null or not t.drawn:
				return false
	return range_.has_area()


## 보이는 자리의 조각을 준비한다. 한 프레임에 한 번 부른다. 새 조각이 생겨 다시 붙여야 하면 참이다.
func update(visible: Rect2) -> bool:
	_frame += 1
	var rs := RenderingServer
	var area := visible.intersection(Rect2(Vector2.ZERO, doc.size))
	_seen = tiles_in(area) if area.has_area() else Rect2i()
	_sync_groups()
	var left := PER_FRAME
	var news := false
	for y in range(_seen.position.y, _seen.end.y):
		for x in range(_seen.position.x, _seen.end.x):
			var at := Vector2i(x, y)
			var t: Tile = _tiles.get(at)
			if t == null:
				t = Tile.new()
				t.view = _make_view()
				_tiles[at] = t
			t.used = _frame
			if not t.stale:
				continue
			# 이미 그림이 있는 조각은 바로 다시 찍는다. 미루면 방금 쓴 획이 깜박인다
			if left <= 0 and not t.drawn:
				continue
			if _text_scale != scale:
				_draw_text()
			rs.viewport_set_canvas_transform(t.view, _canvas, Transform2D(0.0, Vector2(scale, scale), 0.0, -Vector2(at * TILE)))
			rs.viewport_set_update_mode(t.view, RenderingServer.VIEWPORT_UPDATE_ONCE)
			t.stale = false
			news = news or not t.drawn
			t.drawn = true
			left -= 1
			baked += 1
	if not _old.is_empty() and _ready_for(_seen):
		_retire(_old)
		_old = {}
		news = true
	_trim()
	return news


## 오래 보지 않은 조각을 놓는다.
func _trim() -> void:
	@warning_ignore("integer_division")
	var most := maxi(budget_mb * 1024 * 1024 / (TILE * TILE * 4), _seen.get_area() + 2)
	if _tiles.size() > most:
		var keys := _tiles.keys()
		keys.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return _tiles[a].used < _tiles[b].used)
		for k: Vector2i in keys.slice(0, _tiles.size() - most):
			if _tiles[k].used < _frame:
				_spare.append(_tiles[k].view)
				_tiles.erase(k)
	while _spare.size() > 8:
		RenderingServer.free_rid(_spare.pop_back())


func memory_mb() -> float:
	return (_tiles.size() + _old.size() + _spare.size()) * TILE * TILE * 4 / 1048576.0


## 조각을 화면 항목에 붙인다. origin은 종이의 왼쪽 위, unit은 종이 0.1mm의 길이다(둘 다 그 항목의 좌표).
func paint(item: RID, origin: Vector2, unit: float) -> void:
	if not _old.is_empty():
		_paint(item, _old, origin, unit / _old_scale)
	_paint(item, _tiles, origin, unit / scale)


func _paint(item: RID, tiles: Dictionary[Vector2i, Tile], origin: Vector2, each: float) -> void:
	var size := Vector2.ONE * TILE * each
	for at in tiles:
		var t := tiles[at]
		if t.drawn:
			RenderingServer.canvas_item_add_texture_rect(item, Rect2(origin + Vector2(at) * size, size), RenderingServer.viewport_get_texture(t.view))


# ---------- 통째로 찍기 ----------

## 페이지 전체를 그림 한 장으로 만든다. 다음다음 프레임에 done을 부른다. 썸네일과 PNG가 쓴다.
func snapshot(pixels_per_unit: float, done: Callable) -> void:
	var rs := RenderingServer
	_sync_groups()
	var keep := scale
	scale = maxf(pixels_per_unit, 0.35) # 글자를 내보낼 크기로 새긴다
	_draw_text()
	scale = keep
	var size := Vector2i((doc.size * pixels_per_unit).round())
	var v := rs.viewport_create()
	rs.viewport_set_size(v, size.x, size.y)
	rs.viewport_set_disable_3d(v, true)
	rs.viewport_attach_canvas(v, _canvas)
	rs.viewport_set_canvas_transform(v, _canvas, Transform2D(0.0, Vector2(size) / doc.size, 0.0, Vector2.ZERO))
	rs.viewport_set_update_mode(v, RenderingServer.VIEWPORT_UPDATE_ONCE)
	rs.viewport_set_active(v, true)
	_shots.append({"view": v, "done": done, "frames": 2})
	if not rs.frame_post_draw.is_connected(_develop):
		rs.frame_post_draw.connect(_develop)


## 프레임을 다 그릴 때마다 불린다. 두 번째에 찍은 그림을 꺼내 done에 넘긴다.
## await로 기다리지 않는다. 기다리는 사이에 앱이 꺼지면 이 객체가 조각 뷰포트를 놓지 못한 채 남고,
## 창의 뷰포트에 매달린 그 뷰포트 때문에 고돗 4.8이 끝날 때 죽었다(exit 139). 신호로 받으면 놓을 때 끊기만 하면 된다.
func _develop() -> void:
	var rs := RenderingServer
	var ready: Array[Dictionary] = []
	for shot in _shots:
		shot.frames -= 1
		if shot.frames <= 0:
			ready.append(shot)
	if ready.is_empty():
		return
	var images: Array[Image] = []
	for shot in ready:
		_shots.erase(shot)
		var texture := rs.viewport_get_texture(shot.view)
		images.append(rs.texture_2d_get(texture) if texture.is_valid() else null) # 창 없이 돌 때는 그림이 없다
		rs.free_rid(shot.view)
	_text_scale = 0.0
	if _shots.is_empty():
		rs.frame_post_draw.disconnect(_develop)
		if _leaving:
			free_all()
	# 받는 쪽이 이 객체를 놓거나 다시 찍어도 되도록 맨 끝에 부른다
	for i in ready.size():
		var done: Callable = ready[i].done
		if done.is_valid():
			done.call(images[i])

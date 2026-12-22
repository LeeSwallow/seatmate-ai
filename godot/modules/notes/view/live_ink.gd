extends RefCounted
## 지금 쓰고 있는 획. 굳은 앞부분은 그대로 두고 뒤쪽 몇 점만 다시 만들므로, 아무리 길게 써도 한 프레임의 일이 늘지 않는다.

const Stroke := preload("../core/stroke.gd")
const InkMath := preload("../core/ink_math.gd")
const InkMesh := preload("ink_mesh.gd")

const PART := 64
const TAIL := 6 # 고르기가 앞뒤로 보는 점보다 넉넉한 수

var stroke: Stroke
var item: RID

var _pen: Dictionary
var _pts := PackedVector2Array() # 모은 점
var _w := PackedVector2Array()
var _sum := Vector2.ZERO
var _heavy := Vector2.ZERO
var _count := 0
var _last := Vector2.ZERO
var _force := 0.62
var _moved := 0.0
var _done := 0 # 여기까지는 굳었다
var _meshes: Array[RID] = []
var _tail: RID
var _shape: RID


func _init(parent: RID, new_stroke: Stroke) -> void:
	stroke = new_stroke
	_pen = InkMath.pen(stroke.tool)
	item = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(item, parent)
	RenderingServer.canvas_item_set_material(item, InkMesh.material(stroke.is_marker()))
	_tail = RenderingServer.mesh_create()


func free_all() -> void:
	RenderingServer.free_rid(item)
	RenderingServer.free_rid(_tail)
	for m in _meshes:
		RenderingServer.free_rid(m)
	if _shape.is_valid():
		RenderingServer.free_rid(_shape)


## 점 하나를 더한다. pressure가 음수면 필압이 없는 기기다.
func push(p: Vector2, pressure: float, gap: int, tilt: Vector2) -> void:
	p = Stroke.snap(p)
	var n := stroke.points.size()
	var pressed := pressure >= 0.0
	if n > 0 and p == stroke.points[n - 1] and (not pressed or absf(pressure - stroke.pressure[n - 1]) < 0.004):
		return
	stroke.points.append(p)
	stroke.gaps.append(gap if n > 0 else 0)
	if pressed:
		stroke.pressure.append(pressure)
		stroke.tilt.append(tilt)
		_force = pressure if n == 0 else lerpf(_force, pressure, 0.5)
	elif n > 0 and _pen.speed > 0.0:
		_moved += p.distance_to(stroke.points[n - 1])
		if gap >= InkMath.SAME_MOMENT:
			_force = InkMath.by_speed(_force, _moved, gap, _pen.speed)
			_moved = 0.0
	elif _pen.speed <= 0.0:
		_force = 0.6
	var w := InkMath.weigh(_pen, stroke.width * 0.5, _force, tilt.length() if pressed else 0.0)
	if n == 0:
		_pts.append(p)
		_w.append(w)
		_last = p
		return
	_sum += p
	_heavy += w
	_count += 1
	if p.distance_to(_last) >= InkMath.grain_of(stroke, 1.0) * InkMath.REACH:
		_last = p
		_pts.append(_sum / _count)
		_w.append(_heavy / _count)
		_sum = Vector2.ZERO
		_heavy = Vector2.ZERO
		_count = 0


## 처음 점의 필압은 눌림 소식에 들어 있지 않다. 뒤이어 온 첫 움직임의 값으로 채운다.
func fix_first(pressure: float) -> void:
	if stroke.pressure.size() > 0:
		stroke.pressure[0] = pressure
		_force = pressure
		_w[0] = InkMath.weigh(_pen, stroke.width * 0.5, pressure, stroke.tilt[0].length())


func draw() -> void:
	if not stroke.fit.is_empty():
		return
	while _pts.size() - _done > PART + TAIL * 2:
		var mesh := RenderingServer.mesh_create()
		InkMesh.fill(mesh, _part(_done, _done + PART, false))
		_meshes.append(mesh)
		_done += PART
	InkMesh.fill(_tail, _part(_done, _pts.size(), true))
	RenderingServer.canvas_item_clear(item)
	for m in _meshes:
		RenderingServer.canvas_item_add_mesh(item, m)
	RenderingServer.canvas_item_add_mesh(item, _tail)


func _part(from: int, to: int, tail: bool) -> Array:
	var lead := maxi(from - TAIL, 0)
	var pts := _pts.slice(lead, _pts.size() if tail else to + TAIL)
	var w := _w.slice(lead, _pts.size() if tail else to + TAIL)
	if tail and (_count > 0 or pts.size() == 1):
		pts.append(stroke.points[-1])
		w.append(InkMath.weigh(_pen, stroke.width * 0.5, _force, stroke.tilt[-1].length() if not stroke.tilt.is_empty() else 0.0))
		if pts.size() == 2 and pts[0] == pts[1]:
			pts.resize(1)
			w.resize(1)
	var smooth := InkMath.smooth(pts, InkMath.grain_of(stroke, 1.0))
	var path := InkMath.trim(InkMath.bend(smooth, w, from - lead, pts.size() - 1 if tail else to - lead), InkMath.TRIM_ERROR)
	return InkMath.strip(path, stroke.color, stroke.tool, from == 0, tail)


## 도형으로 다듬은 모습을 보여 준다.
func show_fit(fit: Dictionary) -> void:
	stroke.fit = fit
	InkMath.build(stroke)
	if not _shape.is_valid():
		_shape = RenderingServer.mesh_create()
	InkMesh.fill(_shape, [stroke.mesh_points, stroke.mesh_uv, stroke.mesh_shape, stroke.mesh_colors])
	RenderingServer.canvas_item_clear(item)
	RenderingServer.canvas_item_add_mesh(item, _shape)

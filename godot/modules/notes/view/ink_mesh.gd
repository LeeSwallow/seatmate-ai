extends RefCounted
## 획의 모양을 그래픽 카드로 올린다. 화면과 페이지 그림이 함께 쓴다.

const Stroke := preload("../core/stroke.gd")
const INK := preload("../shaders/ink.gdshader")
const MARKER := preload("../shaders/marker.gdshader")
const FORMAT := RenderingServer.ARRAY_FLAG_USE_2D_VERTICES | (RenderingServer.ARRAY_CUSTOM_RGBA_FLOAT << RenderingServer.ARRAY_FORMAT_CUSTOM0_SHIFT)

static var _ink: ShaderMaterial
static var _marker: ShaderMaterial


static func material(marker: bool) -> RID:
	if _ink == null:
		_ink = ShaderMaterial.new()
		_ink.shader = INK
		_marker = ShaderMaterial.new()
		_marker.shader = MARKER
	return _marker.get_rid() if marker else _ink.get_rid()


static func release() -> void:
	_ink = null
	_marker = null


## 획 여럿을 하나로 잇는다. 이어 붙이는 일은 엔진 안에서 하므로 획의 수에만 비례한다.
static func join(strokes: Array[Stroke], skip := {}) -> Array:
	var pts := PackedVector2Array()
	var uv := PackedVector2Array()
	var shape := PackedFloat32Array()
	var colors := PackedColorArray()
	for s in strokes:
		if skip.has(s.id):
			continue
		pts.append_array(s.mesh_points)
		uv.append_array(s.mesh_uv)
		shape.append_array(s.mesh_shape)
		colors.append_array(s.mesh_colors)
	return [pts, uv, shape, colors]


static func fill(mesh: RID, parts: Array) -> void:
	RenderingServer.mesh_clear(mesh)
	if parts[0].size() < 3:
		return
	var a := []
	a.resize(RenderingServer.ARRAY_MAX)
	a[RenderingServer.ARRAY_VERTEX] = parts[0]
	a[RenderingServer.ARRAY_TEX_UV] = parts[1]
	a[RenderingServer.ARRAY_CUSTOM0] = parts[2]
	a[RenderingServer.ARRAY_COLOR] = parts[3]
	RenderingServer.mesh_add_surface_from_arrays(mesh, RenderingServer.PRIMITIVE_TRIANGLE_STRIP, a, [], {}, FORMAT)

extends Node3D
## 전구 줄. 전구는 MultiMesh 하나, 번짐은 또 하나, 전선은 가는 관 하나로 그린다. 몇 개를 달아도 그리는 횟수는 셋이다.

const WARM := ["#ffc98a", "#ffd9a3", "#ffc07a"]

var count := 0
var _bulbs := ShaderMaterial.new()
var _halos := ShaderMaterial.new()
var _power := 1.0
var _still := false
var _calm := false
var _on := 0.0
var _want := 1.0


## points: 전구가 달릴 자리(이 노드 기준). size: 크기 배율. chained: 전선을 그릴지
func build(points: PackedVector3Array, spec: Dictionary, wire: PackedVector3Array = PackedVector3Array()) -> void:
	count = points.size()
	_power = float(spec.get("power", 1.0))
	var size: float = spec.get("size", 1.0)
	_bulbs.shader = preload("../shaders/bulbs.gdshader")
	_halos.shader = preload("../shaders/halo.gdshader")
	_halos.set_shader_parameter("size", 0.062 * size)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1224
	var list: Array = spec.get("colors", WARM)
	var glass := _multi(_bulb_mesh(size), points)
	var glow := _multi(QuadMesh.new(), points)
	for i in points.size():
		var c := Color(str(list[i % list.size()])).srgb_to_linear()
		var data := Color(rng.randf(), rng.randf(), rng.randf(), rng.randf())
		# 전구는 조금씩 다른 쪽으로 처진다
		var lean := Basis(Vector3(rng.randf_range(-1, 1), 0.2, rng.randf_range(-1, 1)).normalized(), rng.randf_range(0.0, 0.55))
		glass.set_instance_transform(i, Transform3D(lean, points[i]))
		glow.set_instance_transform(i, Transform3D(Basis.IDENTITY, points[i] + lean * Vector3(0, -0.014 * size, 0)))
		for m: MultiMesh in [glass, glow]:
			m.set_instance_color(i, c)
			m.set_instance_custom_data(i, data)
	_show(glass, _bulbs)
	_show(glow, _halos)
	if not wire.is_empty():
		var line := MeshInstance3D.new()
		line.mesh = tube(wire, 0.0011 * maxf(size, 0.6), 5)
		var skin := StandardMaterial3D.new()
		skin.albedo_color = Color(spec.get("wire", "#33463b") if spec.get("wire", "") is String and spec.get("wire", "") != "" else "#33463b")
		skin.roughness = 0.55
		line.material_override = skin
		line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(line)
	_apply()


func _multi(mesh: Mesh, points: PackedVector3Array) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.use_custom_data = true
	m.mesh = mesh
	m.instance_count = points.size()
	return m


func _show(m: MultiMesh, skin: Material) -> void:
	var node := MultiMeshInstance3D.new()
	node.multimesh = m
	node.material_override = skin
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.extra_cull_margin = 0.1
	add_child(node)


# 소켓과 물방울 꼴의 유리. UV.x가 1인 곳이 유리다
static func _bulb_mesh(size: float) -> ArrayMesh:
	var rings := [[0.0, 0.0026, 0], [-0.0075, 0.0032, 0], [-0.0076, 0.0030, 1], [-0.0115, 0.0060, 1], [-0.0165, 0.0068, 1], [-0.0215, 0.0048, 1], [-0.0245, 0.0008, 1]]
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 8
	for r in rings.size():
		var up: float = rings[maxi(r - 1, 0)][1] - rings[mini(r + 1, rings.size() - 1)][1]
		var run: float = rings[maxi(r - 1, 0)][0] - rings[mini(r + 1, rings.size() - 1)][0]
		for s in sides + 1:
			var a := TAU * s / sides
			var out := Vector3(cos(a), 0, sin(a))
			t.set_normal((out * run - Vector3.UP * up).normalized())
			t.set_uv(Vector2(rings[r][2], 0))
			t.add_vertex((out * rings[r][1] + Vector3.UP * rings[r][0]) * size)
	for r in rings.size() - 1:
		for s in sides:
			var a := r * (sides + 1) + s
			var b := a + sides + 1
			for k: int in [a, a + 1, b, a + 1, b + 1, b]:
				t.add_index(k)
	return t.commit()


## 점들을 잇는 가는 관
static func tube(points: PackedVector3Array, radius: float, sides := 5) -> ArrayMesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in points.size():
		var dir := (points[mini(i + 1, points.size() - 1)] - points[maxi(i - 1, 0)]).normalized()
		var side := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
		var up := side.cross(dir)
		for s in sides + 1:
			var a := TAU * s / sides
			var n := side * cos(a) + up * sin(a)
			t.set_normal(n)
			t.set_uv(Vector2(float(s) / sides, i))
			t.add_vertex(points[i] + n * radius)
	for i in points.size() - 1:
		for s in sides:
			var a := i * (sides + 1) + s
			var b := a + sides + 1
			for k: int in [a, a + 1, b, a + 1, b + 1, b]:
				t.add_index(k)
	return t.commit()


## 못에 걸려 처진 줄. nails 사이마다 sag만큼 처진다. { line: 전선, bulbs: 전구 자리 }
static func swags(nails: Array, sag: float, every: float) -> Dictionary:
	var line := PackedVector3Array()
	for i in nails.size() - 1:
		var a: Vector3 = nails[i]
		var b: Vector3 = nails[i + 1]
		var steps := 14
		for k in steps + (1 if i == nails.size() - 2 else 0):
			var t := float(k) / steps
			line.append(a.lerp(b, t) - Vector3.UP * sag * 4.0 * t * (1.0 - t))
	return {line = line, bulbs = along(line, every)}


static func along(line: PackedVector3Array, every: float) -> PackedVector3Array:
	var out := PackedVector3Array()
	var left := every * 0.5
	for i in line.size() - 1:
		var gap := line[i].distance_to(line[i + 1])
		var at := left
		while at < gap:
			out.append(line[i].lerp(line[i + 1], at / gap))
			at += every
		left = at - gap
	return out


# ---------- 바뀌는 것 ----------
func motion(on: bool) -> void:
	_still = not on
	_apply()


func mood(air: Dictionary) -> void:
	_calm = air.calm
	var night: float = air.night
	_bulbs.set_shader_parameter("power", _power * lerpf(1.6, 3.4, night) * (0.72 if _calm else 1.0))
	_halos.set_shader_parameter("power", _power * lerpf(0.05, 0.30, night) * (0.6 if _calm else 1.0))
	_apply()


func switch_on(on: bool) -> void:
	_want = 1.0 if on else 0.0


func tick(dt: float) -> void:
	if not is_equal_approx(_on, _want):
		_on = move_toward(_on, _want, dt * 1.6)
		_apply()


func _apply() -> void:
	for m: ShaderMaterial in [_bulbs, _halos]:
		m.set_shader_parameter("twinkle", 0.0 if _still or _calm else 1.0)
		m.set_shader_parameter("on", _on)

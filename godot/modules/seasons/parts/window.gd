extends Node3D
## 창에 달린 것과 창밖: 성에, 종이 눈송이, 내리는 눈, 쌓인 눈. 자리는 anchors의 window.glass에서 읽는다.

const Lights := preload("string_lights.gd")

var _frost := ShaderMaterial.new()
var _snow := ShaderMaterial.new()
var _cap := ShaderMaterial.new()
var _flakes: MultiMesh
var _fall_node: MultiMeshInstance3D
var _papers: Array[Node3D] = []
var _clock := 0.0
var _moving := true
var _calm := false
var _amount := 0.0
var _most := 700
var _pile := 0.0
var _pile_want := 0.0
var _behind := Vector3.ONE * 0.4


## glass: { left, right, pane, bottom, bar, top, z }  창의 크기. 모두 방 좌표의 미터
func frost(glass: Dictionary, map: Texture2D, amount: float) -> void:
	_frost.shader = preload("../shaders/frost.gdshader")
	_frost.set_shader_parameter("frost_map", map)
	_frost.set_shader_parameter("amount", amount)
	var edge := 0.03
	var n := 0
	var x: float = glass.left
	while x < glass.right - 0.1:
		for row: Array in [[glass.bottom, glass.bar], [glass.bar, glass.top]]:
			var w: float = glass.pane - edge * 2
			var h: float = row[1] - row[0] - edge * 2
			var node := MeshInstance3D.new()
			var quad := QuadMesh.new()
			quad.size = Vector2(w, h)
			node.mesh = quad
			node.material_override = _frost
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			node.position = Vector3(x + glass.pane / 2.0, (row[0] + row[1]) / 2.0, glass.z + 0.004)
			# 칸마다 뒤집어 같은 그림이 되풀이되어 보이지 않게 한다
			var flip := n % 2 == 1
			node.set_instance_shader_parameter("part", Vector4(1.0 if flip else 0.0, 0.0, -1.0 if flip else 1.0, 1.0))
			add_child(node)
			n += 1
		x += glass.pane


## 종이 눈송이. cell: 그림 안의 자리 [u0, v0, u1, v1](아래가 0)
func papers(list: Array, skin: Material, cells: Array, top: float) -> void:
	for i: int in list.size():
		var p: Dictionary = list[i]
		var at := Vector3(p.at[0], p.at[1], p.at[2])
		var pivot := Node3D.new()
		pivot.position = Vector3(at.x, top, at.z)
		add_child(pivot)
		var size: float = p.get("size", 0.14)
		var flake := MeshInstance3D.new()
		flake.mesh = _folded(size, cells[int(p.get("cut", i)) % cells.size()])
		flake.material_override = skin
		flake.position = Vector3(0, at.y - top, 0)
		flake.rotation = Vector3(0, deg_to_rad(p.get("turn", 0.0)), deg_to_rad(p.get("spin", i * 17.0)))
		pivot.add_child(flake)
		var thread := MeshInstance3D.new()
		thread.mesh = Lights.tube(PackedVector3Array([Vector3.ZERO, Vector3(0, at.y - top + size * 0.44, 0)]), 0.0005, 3)
		var white := StandardMaterial3D.new()
		white.albedo_color = Color("#e9e6df")
		thread.material_override = white
		thread.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pivot.add_child(thread)
		_papers.append(pivot)


# 접었다 편 종이라 여섯 갈래가 번갈아 솟았다 꺼진다
static func _folded(size: float, cell: Array) -> ArrayMesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 12
	var uv := func(p: Vector2) -> Vector2:
		return Vector2(lerpf(cell[0], cell[2], p.x + 0.5), 1.0 - lerpf(cell[1], cell[3], p.y + 0.5))
	t.set_color(Color.WHITE)
	t.set_uv2(Vector2(0, 0.5))
	t.set_uv(uv.call(Vector2.ZERO))
	t.add_vertex(Vector3.ZERO)
	for i in n:
		var a := TAU * i / n
		var p := Vector2(cos(a), sin(a)) * 0.495
		t.set_uv(uv.call(p))
		t.add_vertex(Vector3(p.x * size, p.y * size, (0.05 if i % 2 == 0 else -0.05) * size))
	for i in n:
		for k: int in [0, 1 + (i + 1) % n, 1 + i]:
			t.add_index(k)
	t.generate_normals()
	t.generate_tangents()
	return t.commit()


## 창밖에 내리는 눈. area: { at, size } 방 좌표
func snowfall(area: Dictionary, amount: float) -> void:
	_amount = amount
	_snow.shader = preload("../shaders/snowfall.gdshader")
	var size := Vector3(area.size[0], area.size[1], area.size[2])
	_snow.set_shader_parameter("box", size)
	_flakes = MultiMesh.new()
	_flakes.transform_format = MultiMesh.TRANSFORM_3D
	_flakes.use_custom_data = true
	_flakes.mesh = QuadMesh.new()
	_flakes.custom_aabb = AABB(Vector3(-size.x / 2, 0, -size.z / 2), size)
	_flakes.instance_count = _most
	var rng := RandomNumberGenerator.new()
	rng.seed = 25
	for i in _most:
		_flakes.set_instance_transform(i, Transform3D.IDENTITY)
		_flakes.set_instance_custom_data(i, Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	_fall_node = MultiMeshInstance3D.new()
	_fall_node.multimesh = _flakes
	_fall_node.material_override = _snow
	_fall_node.position = Vector3(area.at[0], area.at[1], area.at[2])
	_fall_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_fall_node)
	_count()


## 쌓인 눈. ledges: [{ at, length, depth, high }]  at은 가운데 아래
func snowcaps(ledges: Array, amount: float, already: bool) -> void:
	_cap.shader = preload("../shaders/snowcap.gdshader")
	for l: Dictionary in ledges:
		var node := MeshInstance3D.new()
		node.mesh = _bank(l.length, l.depth, l.get("high", 0.05))
		node.material_override = _cap
		node.position = Vector3(l.at[0], l.at[1], l.at[2])
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(node)
	_pile_want = amount
	_pile = amount if already else 0.0
	_cap.set_shader_parameter("amount", _pile)


# 둥그스름한 둑. 가로로 잘게 나눠 셰이더가 울퉁불퉁하게 만든다
static func _bank(length: float, depth: float, high: float) -> ArrayMesh:
	var t := SurfaceTool.new()
	t.begin(Mesh.PRIMITIVE_TRIANGLES)
	var along := maxi(4, int(length / 0.05))
	var across := 6
	for i in along + 1:
		var x := length * (float(i) / along - 0.5)
		var end := clampf(minf(i, along - i) / 2.0, 0.0, 1.0)
		for k in across + 1:
			var a := PI * k / across
			var p := Vector3(x, sin(a) * high * sqrt(end), -cos(a) * depth / 2.0)
			t.set_normal(Vector3(0, sin(a) * depth, -cos(a) * high * 2.0).normalized())
			t.set_uv(Vector2(x + 10.0, p.z + 10.0))
			t.add_vertex(p)
	for i in along:
		for k in across:
			var a := i * (across + 1) + k
			var b := a + across + 1
			for n: int in [a, b, a + 1, a + 1, b, b + 1]:
				t.add_index(n)
	return t.commit()


# ---------- 바뀌는 것 ----------
func motion(on: bool) -> void:
	_moving = on
	_count()
	if not on:
		for p in _papers:
			p.rotation = Vector3.ZERO


func mood(air: Dictionary) -> void:
	_calm = air.calm
	_behind = air.outside
	_frost.set_shader_parameter("behind", _behind)
	# 눈은 창에서 새어 나간 빛을 받는다. 밤에도 하늘보다 조금 밝다
	_snow.set_shader_parameter("tint", (_behind * 1.1 + Vector3(0.16, 0.18, 0.22)).clamp(Vector3.ZERO, Vector3.ONE * 1.2))
	_count()


## 눈의 세기와 쌓인 정도를 바꾼다(0~1)
func weather(amount: float, pile: float) -> void:
	_amount = amount
	_pile_want = pile
	_count()


func _count() -> void:
	if _flakes:
		_flakes.visible_instance_count = int(_most * _amount * (0.45 if _calm else 1.0))
		_fall_node.visible = _moving and _amount > 0.0 # 움직임을 줄이면 내리는 눈은 숨기고 쌓인 눈만 남긴다


func tick(dt: float) -> void:
	if _pile != _pile_want:
		_pile = move_toward(_pile, _pile_want, dt * 0.01) # 천천히 쌓인다. 다 쌓이는 데 1분 반쯤
		_cap.set_shader_parameter("amount", _pile)
	if not _moving:
		return
	_clock += dt * (0.7 if _calm else 1.0)
	if _flakes and _fall_node.visible:
		_snow.set_shader_parameter("clock", fmod(_clock, 100000.0))
	if not _calm:
		for i in _papers.size():
			_papers[i].rotation = Vector3(sin(_clock * 0.55 + i) * 0.010, sin(_clock * 0.23 + i * 2.1) * 0.20, sin(_clock * 0.42 + i * 1.3) * 0.014)

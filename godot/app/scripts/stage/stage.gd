extends Node3D
## 스파이크용 세미나실. 좌표와 빛은 웹 room.ts와 같고, 책상과 태블릿은 블렌더에서 만든 GLB다.
## 방의 모양(벽, 창틀, 바닥)은 자리만 잡아 둔 것이다. 완성품은 블렌더에서 다시 만든다.

const Look := preload("res://modules/look/look.gd")

const WINDOW := { z = -1.6, bottom = 0.92, top = 2.45, left = -4.2, right = 3.8, pane = 1.0 }
const DESK := 0.745
const BELOW := 2 # 책상 아래의 물건이 놓이는 층. 책상에 비치는 그림에서는 뺀다
const MINE := Vector3(-1.42, DESK, 0.36) # 내 태블릿이 서 있는 자리
const HERS := Vector3(0, DESK, 0.56)
const HAND_AREA := Rect2(-0.5, 0.17, 1.0, 0.5) # 손이 닿는 책상의 자리(자리 좌표의 x, z)
const VIEW := 155.0 # 인물에서 보는 사람 쪽으로 가는 방위(도). 모든 구도가 이 언저리에 있다

var seat := Node3D.new() # 앞이 +z, 우리 쪽이 -x
var chair := Node3D.new()
var rig := Look.Rig.new() # 인물의 주광
var contact := Look.Contact.new(Look.Contact.HANDS, HAND_AREA.size) # 책상에 얹은 손의 그늘
var sun := DirectionalLight3D.new()
var fill := DirectionalLight3D.new()
var lamp := OmniLight3D.new()
var backlight := OmniLight3D.new()
var probe := ReflectionProbe.new()
var environment := Environment.new()
var tops: Array[MeshInstance3D] = [] # 비치는 책상
var hulls: Array[MeshInstance3D] = []
var light: Dictionary
var my_tablet: Node3D
var her_tablet: Node3D

var _sky := ShaderMaterial.new()
var _outside := ShaderMaterial.new()
var _shaft := ShaderMaterial.new()
var _layers: Array[Array] = []
var _hull: ShaderMaterial = ShaderMaterial.new()

func _init() -> void:
	_hull.shader = preload("res://app/shaders/hull.gdshader")
	add_child(seat)
	seat.rotation.y = PI / 2
	_build_room()
	_build_seats()
	_build_outside()
	_build_light()

func _paint(color: String, rough := 0.75, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(color)
	m.roughness = rough
	m.metallic = metal
	return m

func _box(size: Vector3, at: Vector3, material: Material, layer := 1, parent: Node3D = self) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = at
	node.layers = layer
	parent.add_child(node)
	return node

func _build_room() -> void:
	var noise := FastNoiseLite.new()
	noise.frequency = 0.02
	noise.fractal_octaves = 5
	var plaster := NoiseTexture2D.new()
	plaster.noise = noise
	plaster.seamless = true
	plaster.as_normal_map = true
	plaster.bump_strength = 3.0
	plaster.generate_mipmaps = true
	var wall := _paint("#efece6", 0.9)
	wall.normal_enabled = true
	wall.normal_texture = plaster
	wall.normal_scale = 0.35
	wall.uv1_triplanar = true
	wall.uv1_scale = Vector3.ONE * 1.4
	var trim := _paint("#fbfaf8", 0.6)
	var sash := _paint("#c8cdd5", 0.4, 0.5)
	var floor_mat := _wood().duplicate() as StandardMaterial3D
	floor_mat.albedo_color = Color("#cdb7a4")
	floor_mat.uv1_triplanar = true
	floor_mat.uv1_scale = Vector3(1.2, 1.2, 0.9)
	floor_mat.roughness = 0.6
	_box(Vector3(11, 0.06, 6), Vector3(-0.4, -0.031, 0.6), floor_mat, BELOW)
	_box(Vector3(11, 0.06, 2), Vector3(-0.4, -0.031, 4.6), floor_mat, BELOW) # 가로로 긴 화면에서는 뒤쪽 바닥의 끝까지 보인다
	var w := WINDOW
	_box(Vector3(11, w.bottom, 0.12), Vector3(-0.4, w.bottom / 2, w.z), wall, BELOW)
	_box(Vector3(11, 0.9, 0.12), Vector3(-0.4, w.top + 0.45, w.z), wall)
	_box(Vector3(11, 0.06, 6), Vector3(-0.4, 3.3, 1.4), trim)
	_box(Vector3(8.4, 0.05, 0.26), Vector3(-0.2, w.bottom + 0.02, w.z + 0.1), trim)
	var x: float = w.left
	while x <= w.right + 0.01:
		_box(Vector3(0.05, w.top - w.bottom, 0.08), Vector3(x, (w.top + w.bottom) / 2, w.z), sash)
		x += w.pane
	_box(Vector3(8.1, 0.035, 0.07), Vector3(-0.2, 2.02, w.z), sash)
	_box(Vector3(0.12, 3.4, 6), Vector3(3.9, 1.65, 1.4), wall)
	_box(Vector3(0.12, 3.4, 6), Vector3(-4.3, 1.65, 1.4), wall)
	# 방열기
	var enamel := _paint("#f2f3f1", 0.4)
	for i in 24:
		_box(Vector3(0.05, 0.56, 0.1), Vector3(-0.5 + (i - 11.5) * 0.062, 0.4, w.z + 0.17), enamel, BELOW)

func _wood() -> StandardMaterial3D:
	var desk: Node = preload("res://assets/props/lecture_desk.glb").instantiate()
	var m: StandardMaterial3D = (desk.get_child(0) as MeshInstance3D).mesh.surface_get_material(0)
	desk.free()
	return m

func _build_seats() -> void:
	for spot in [Vector3(0.36, 0, 0.5), Vector3(-1.5, 0, 0.5), Vector3(0.36, 0, -1.3)]:
		var desk: Node3D = preload("res://assets/props/lecture_desk.glb").instantiate()
		desk.position = spot
		seat.add_child(desk)
		var board := desk.get_child(0) as MeshInstance3D
		board.layers = BELOW
		tops.append(board)
		_outline(board, 0.0012)
	# 의자는 자리만 잡아 둔다
	seat.add_child(chair)
	var ply := _paint("#dcb586", 0.42)
	var steel := _paint("#aeb5c0", 0.35, 0.6)
	_box(Vector3(0.41, 0.014, 0.4), Vector3(0, 0.446, -0.02), ply, BELOW, chair)
	var back := _box(Vector3(0.4, 0.25, 0.013), Vector3(0, 0.79, -0.235), ply, 1, chair)
	back.rotation.x = -0.14
	for s in [-1, 1]:
		_box(Vector3(0.022, 0.9, 0.022), Vector3(s * 0.185, 0.45, -0.24), steel, BELOW, chair)
		_box(Vector3(0.022, 0.43, 0.022), Vector3(s * 0.19, 0.215, 0.17), steel, BELOW, chair)
	her_tablet = _place(preload("res://assets/props/tablet.glb"), HERS, PI)
	my_tablet = _place(preload("res://assets/props/tablet.glb"), MINE, PI)
	# 받아 온 가구(furniture.glb)도 같은 재질과 외곽선으로 놓인다
	var set: Node3D = preload("res://assets/furniture.glb").instantiate()
	for spec in [["dresser", Vector3(2.3, 0, -1.25), 0.0, 0.72], ["frame", Vector3(2.05, 0.822, -1.25), 0.2, 1.0]]:
		var piece: MeshInstance3D = set.find_child(spec[0]).duplicate()
		add_child(piece)
		piece.position = spec[1]
		piece.rotation.y = spec[2]
		piece.scale = Vector3.ONE * spec[3]
		for i in piece.mesh.get_surface_count():
			if piece.mesh.surface_get_material(i).resource_name.begins_with("picture"):
				continue
			piece.set_surface_override_material(i, _paint("#f3f1ed" if spec[0] == "dresser" and i == 0 else "#c9a97f", 0.65))
		_outline(piece, 0.0014 / spec[3])
	set.free()

func _place(scene: PackedScene, at: Vector3, turn: float) -> Node3D:
	var node: Node3D = scene.instantiate()
	seat.add_child(node)
	node.position = at
	node.rotation.y = turn
	_outline(node.find_child("*body"), 0.0007)
	return node

## 부풀린 껍질을 덧그린다. 재질의 next_pass 대신 따로 두면 한꺼번에 끄고 잴 수 있다
func _outline(source: MeshInstance3D, width: float) -> void:
	var shell := MeshInstance3D.new()
	var m := _hull.duplicate() as ShaderMaterial
	m.set_shader_parameter("width", width)
	shell.mesh = source.mesh
	shell.material_override = m
	shell.layers = source.layers
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	source.add_child(shell)
	hulls.append(shell)

func _build_outside() -> void:
	_outside.shader = preload("res://app/shaders/outside.gdshader")
	var sky := MeshInstance3D.new()
	var plane := QuadMesh.new()
	plane.size = Vector2(52, 14)
	sky.mesh = plane
	sky.material_override = _outside
	sky.position = Vector3(0, 2.5, -11)
	sky.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sky)
	for i in 2:
		var pair: Array[StandardMaterial3D] = []
		for kind in ["body", "lights"]:
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_texture = load("res://assets/stage/campus_%d_%s.png" % [i, kind])
			m.uv1_scale = Vector3(2, 1, 1)
			# 나무와 건물은 잘라 내기로 그린다. 투명으로 두면 배경 흐림이 깊이를 못 읽어 또렷하게 남는다
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR if kind == "body" else BaseMaterial3D.TRANSPARENCY_ALPHA
			m.alpha_scissor_threshold = 0.5
			m.render_priority = i
			var node := MeshInstance3D.new()
			var quad := QuadMesh.new()
			quad.size = Vector2(44, 5.5)
			node.mesh = quad
			node.material_override = m
			node.position = Vector3(i * 1.5, 0.55 if i else 0.85, (-7 if i else -9) + (0.02 if kind == "lights" else 0.0))
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(node)
			pair.append(m)
		_layers.append(pair)
	# 빛줄기
	_shaft.shader = preload("res://app/shaders/shaft.gdshader")
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 0
	var x: float = WINDOW.left
	while x < WINDOW.right - 0.1:
		for layer in 5:
			for uv in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 1)]:
				tool.set_uv(uv)
				tool.add_vertex(Vector3(x + 0.04 + uv.x * 0.92, WINDOW.bottom + 0.18 + layer * 0.3, WINDOW.z))
			for k in [0, 1, 2, 1, 3, 2]:
				tool.add_index(n + k)
			n += 4
		x += WINDOW.pane
	var shafts := MeshInstance3D.new()
	shafts.mesh = tool.commit()
	shafts.material_override = _shaft
	shafts.extra_cull_margin = 5
	shafts.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(shafts)

func _build_light() -> void:
	add_child(rig)
	contact.position = Vector3(HAND_AREA.get_center().x, DESK + contact.lift, HAND_AREA.get_center().y)
	contact.layers = BELOW # 책상에 비치는 그림에는 넣지 않는다
	seat.add_child(contact)
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 7.0
	sun.shadow_bias = 0.02
	sun.shadow_normal_bias = 0.8
	sun.shadow_blur = 1.2
	add_child(sun)
	fill.light_color = Color("#fff4ea")
	fill.light_specular = 0.0
	add_child(fill)
	fill.look_at_from_position(Vector3(-1.6, 1.9, 2.4), Vector3.ZERO)
	# 자리 기준 (0.74, 책상+0.37, 0.8)
	for spec in [[lamp, "#ffbf7a", Vector3(0.74, DESK + 0.37, 0.8), 3.2, 1.6], [backlight, "#eef3ff", MINE + Vector3(0, 0.3, 1.9), 3.4, 1.4]]:
		var l: OmniLight3D = spec[0]
		l.light_color = Color(spec[1])
		l.position = spec[2]
		l.omni_range = spec[3]
		l.omni_attenuation = spec[4]
		seat.add_child(l)
	backlight.light_energy = 2.2 / PI
	backlight.light_specular = 0.0
	probe.size = Vector3(8.4, 3.4, 5.6)
	probe.position = Vector3(-0.2, 1.65, 1.2)
	probe.origin_offset = Vector3(0.4, -0.5, -0.7)
	probe.box_projection = true
	probe.interior = false
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	probe.visible = false
	add_child(probe)
	_sky.shader = preload("res://app/shaders/room_sky.gdshader")
	var sky := Sky.new()
	sky.sky_material = _sky
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	environment.sky = sky
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color.BLACK
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.reflected_light_source = Environment.REFLECTION_SOURCE_SKY

static func _v(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)

## three.js의 세기를 그대로 쓰려면 π로 나눈다. 고도의 빛 1은 three.js의 빛 π와 같다
func apply(next: Dictionary) -> void:
	light = next
	var high := deg_to_rad(light.sunHigh)
	var side: float = light.sunSide * 0.75
	var dir := Vector3(-sin(side) * cos(high), -sin(high), cos(side) * cos(high)).normalized()
	sun.look_at_from_position(Vector3(0.1, 0.8, 0.1) - dir * 6, Vector3(0.1, 0.8, 0.1))
	sun.light_color = light.sun.linear_to_srgb()
	sun.light_energy = light.sunPower / PI
	fill.light_energy = light.fill / PI
	rig.back = -dir
	rig.light(light, VIEW)
	lamp.light_energy = light.lamp * 0.55 / PI
	var day := minf(1, light.sunPower / 6)
	_sky.set_shader_parameter("room", _v(light.room) * light.roomPower / PI)
	_sky.set_shader_parameter("wall", _v(light.room) * 0.42 * 0.5 * (0.35 + day * 0.65))
	_sky.set_shader_parameter("pane_low", _v(light.bottom) * 0.42 * 2.2 * (0.25 + day))
	_sky.set_shader_parameter("pane_high", _v(light.top.lerp(light.bottom, 0.4)) * 0.42 * 2.2 * (0.25 + day))
	_sky.set_shader_parameter("lamp", _v(Color("#ffb469").srgb_to_linear()) * light.lamp * 5.0 * 0.42)
	_outside.set_shader_parameter("top", _v(light.top))
	_outside.set_shader_parameter("bottom", _v(light.bottom))
	_outside.set_shader_parameter("night", light.night)
	_outside.set_shader_parameter("glow", _v(light.sun) * minf(0.5, 0.12 + light.shaft * 0.5))
	_outside.set_shader_parameter("sun_at", Vector2(0.5 + light.sunSide * 0.06, 0.42 + light.sunHigh * 0.0105))
	_shaft.set_shader_parameter("dir", dir)
	_shaft.set_shader_parameter("color", _v(light.sun))
	_shaft.set_shader_parameter("power", light.shaft)
	for i in 2:
		var base: Color = light.city.lerp(light.bottom, 0.0 if i else 0.45)
		_layers[i][0].albedo_color = base.lerp(Color.WHITE, (0.55 if i else 0.2) * (1 - light.night)).linear_to_srgb()
		_layers[i][1].albedo_color = Color(1, 1, 1, light.night)
		_layers[i][1].emission_enabled = false

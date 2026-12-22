extends Node3D
## 시험용 세미나실. assets/campus의 배치표를 읽어 진짜 자리에 진짜 모델을 놓는다.
## 본 앱의 방이 아니다. 계절 소품이 방, 하린과 어울리는지 보려고 만든 무대다.
## 에셋은 res://assets에만 연결한다. 같은 폴더를 다른 자리에 또 연결하면 가져올 때마다 저장소의 .import가 바뀐다.

const COLORS := ["top", "bottom", "city", "sun", "room"]
const Blend := preload("res://modules/seasons/core/light_preset.gd")

var layout: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/campus/layout.json"))
var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://outside/light.json"))
var sun := DirectionalLight3D.new()
var fill := DirectionalLight3D.new()
var lamp := OmniLight3D.new()
var strips: Array[OmniLight3D] = []
var env := Environment.new()
var light: Dictionary
var hour := 14.0
var season_light: Dictionary = {}

var _sky := ShaderMaterial.new()
var _town: Array = []
var _made: Dictionary = {}


func _init() -> void:
	_shell()
	for p: Dictionary in layout.props:
		_put(p.prop, _v(p.at), p.get("turn", 0.0))
	for s: Dictionary in layout.slats:
		for i in int(s.count):
			_put("blind_slat", Vector3(lerpf(s.from, s.to, i / float(s.count - 1)), layout.slat_height, layout.slat_z), s.turn)
	_desk()
	_outside()
	_lights()


static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])


func _put(name: String, at: Vector3, turn: float, folder := "campus") -> Node3D:
	var path := "res://assets/%s/models/%s.glb" % [folder, name]
	if not ResourceLoader.exists(path):
		return null
	var node: Node3D = (load(path) as PackedScene).instantiate()
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		m.visible = not m.name.contains("LOD1")
		if folder == "desk":
			m.material_override = _desk_look(name, m.name)
	node.position = at
	node.rotation.y = deg_to_rad(turn)
	add_child(node)
	return node


func _look(file: String, folder := "campus", tile := 0.0) -> StandardMaterial3D:
	if _made.has(file):
		return _made[file]
	var m := StandardMaterial3D.new()
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var base := "res://assets/%s/textures/%s_" % [folder, file]
	m.albedo_texture = load(base + "albedo.png")
	if ResourceLoader.exists(base + "normal.png"):
		m.normal_enabled = true
		m.normal_texture = load(base + "normal.png")
	if ResourceLoader.exists(base + "orm.png"):
		m.roughness_texture = load(base + "orm.png")
		m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.ao_enabled = true
		m.ao_texture = m.roughness_texture
	if tile > 0.0:
		m.uv1_triplanar = true
		m.uv1_scale = Vector3.ONE * tile
	_made[file] = m
	return m


func _shell() -> void:
	var node := _put("room_shell", Vector3.ZERO, 0)
	if node == null:
		return
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		for i in m.mesh.get_surface_count():
			var name := m.mesh.surface_get_material(i).resource_name
			if name == "campus_trim":
				var trim := StandardMaterial3D.new()
				trim.albedo_color = Color("#f1efea")
				trim.roughness = 0.7
				m.set_surface_override_material(i, trim)
			else:
				m.set_surface_override_material(i, _look(name, "campus", 0.6))


func _desk() -> void:
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://assets/desk/layout.json"))
	for i: Dictionary in data.sets.campus.items:
		if not i.has("at"):
			continue
		var at: Array = i.at
		var lift: float = at[1] if at.size() > 2 else 0.0
		var node := _put(i.prop, Vector3(at[-1], data.desk_height + lift, -at[0]), 90.0 + 180.0 + i.get("turn", 0.0), "desk")
		if node and i.prop == "tablet":
			node.set_meta("owner", i.get("owner", "mine"))


func _desk_look(name: String, part: String) -> Material:
	if name == "tablet" and part.begins_with("screen"):
		var glass := StandardMaterial3D.new()
		glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glass.albedo_color = Color("#eef1f4") * 0.8
		return glass
	var sheet := "desk_tablet" if name == "tablet" else "desk_props"
	if name in ["notebook_harin", "notebook_mine", "thesis_draft", "thesis_page", "handout", "textbook_numbers", "textbook_observe", "textbook_writing", "student_id", "note_folded", "sticky_pad", "ring_binder"]:
		sheet = "desk_paper"
	if sheet == "desk_tablet":
		var m := StandardMaterial3D.new()
		m.albedo_texture = load("res://assets/desk/textures/desk_tablet_mine_albedo.png")
		return m
	return _look(sheet, "desk")


func _outside() -> void:
	_sky.shader = load("res://outside/outside.gdshader")
	var sky := MeshInstance3D.new()
	sky.mesh = QuadMesh.new()
	sky.mesh.size = Vector2(52, 14)
	sky.material_override = _sky
	sky.position = Vector3(0, 2.5, -11)
	add_child(sky)
	for i in 2:
		for kind in ["body", "lights"]:
			var m := StandardMaterial3D.new()
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.albedo_texture = load("res://outside/campus_%d_%s.png" % [i, kind])
			m.uv1_scale = Vector3(2, 1, 1)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR if kind == "body" else BaseMaterial3D.TRANSPARENCY_ALPHA
			m.render_priority = i - 2
			var node := MeshInstance3D.new()
			node.mesh = QuadMesh.new()
			node.mesh.size = Vector2(44, 5.5)
			node.material_override = m
			node.position = Vector3(i * 1.5, 0.55 if i else 0.85, (-7.0 if i else -9.0) + (0.02 if kind == "lights" else 0.0))
			add_child(node)
			_town.append([m, kind, i])


func _lights() -> void:
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 8.0
	sun.shadow_bias = 0.02
	sun.shadow_normal_bias = 0.8
	add_child(sun)
	fill.light_specular = 0.0
	add_child(fill)
	fill.look_at_from_position(Vector3(-1.6, 1.9, 2.4), Vector3.ZERO)
	lamp.light_color = Color("#ffbf7a")
	lamp.position = Vector3(0.8, 0.745 + 0.42, -0.74)
	lamp.omni_range = 3.2
	lamp.omni_attenuation = 1.6
	add_child(lamp)
	for l: Dictionary in layout.lights.lines:
		for x: float in [-2.6, 0.2, 2.6]:
			var o := OmniLight3D.new()
			o.position = Vector3(x, 3.1, l.at[2])
			o.omni_range = 4.5
			o.omni_attenuation = 1.2
			o.light_color = Color("#fff3e2")
			add_child(o)
			strips.append(o)
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color.BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.ssao_radius = 0.35
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.1


static func daylight(all: Array, h: float) -> Dictionary:
	for i in range(1, all.size()):
		if all[i].hour > h:
			var a: Dictionary = all[i - 1]
			var b: Dictionary = all[i]
			var t: float = (h - a.hour) / (b.hour - a.hour)
			var out := {}
			for k: String in a:
				out[k] = Color(a[k]).srgb_to_linear().lerp(Color(b[k]).srgb_to_linear(), t) if k in COLORS else lerpf(a[k], b[k], t)
			return out
	var last: Dictionary = all[-1].duplicate()
	for c: String in COLORS:
		last[c] = Color(last[c]).srgb_to_linear()
	return last


func set_hour(h: float) -> void:
	hour = h
	light = Blend.over(daylight(rows, h), season_light)
	var high := deg_to_rad(light.sunHigh)
	var side: float = light.sunSide * 0.75
	var dir := Vector3(-sin(side) * cos(high), -sin(high), cos(side) * cos(high)).normalized()
	sun.look_at_from_position(-dir * 6, Vector3.ZERO)
	sun.light_color = light.sun.linear_to_srgb()
	sun.light_energy = light.sunPower / PI
	fill.light_energy = light.fill / PI
	lamp.light_energy = light.lamp * 0.55 / PI
	for s in strips:
		s.light_energy = 0.16 * light.roomPower * (0.4 + 0.6 * light.night)
		s.light_color = (light.room as Color).lerp(Color.WHITE, 0.55).linear_to_srgb()
	env.ambient_light_color = light.room.linear_to_srgb()
	env.ambient_light_energy = light.roomPower * 0.52
	env.glow_intensity = lerpf(0.25, 0.6, light.night)
	_sky.set_shader_parameter("top", _c(light.top))
	_sky.set_shader_parameter("bottom", _c(light.bottom))
	_sky.set_shader_parameter("night", light.night)
	_sky.set_shader_parameter("glow", _c(light.sun) * minf(0.5, 0.12 + light.shaft * 0.5))
	_sky.set_shader_parameter("sun_at", Vector2(0.5 + light.sunSide * 0.06, 0.42 + light.sunHigh * 0.0105))
	for t: Array in _town:
		var m: StandardMaterial3D = t[0]
		if t[1] == "body":
			m.albedo_color = (light.city.lerp(light.bottom, 0.0 if t[2] else 0.45) as Color).lerp(Color.WHITE, (0.55 if t[2] else 0.2) * (1 - light.night)).linear_to_srgb()
		else:
			m.albedo_color = Color(1, 1, 1, light.night)


static func _c(c: Color) -> Vector3:
	return Vector3(c.r, c.g, c.b)

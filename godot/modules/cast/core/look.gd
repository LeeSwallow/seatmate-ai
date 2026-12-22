extends RefCounted
## 인물의 재질을 하린과 같은 빛, 같은 그늘, 같은 외곽선으로 맞춘다.
## 재질은 이 인물만 쓰는 사본에 걸어서, 같은 모델을 다른 곳에서 써도 섞이지 않는다.

var profile: Dictionary
var _tones: Array[Dictionary] = []
var _tint: Dictionary[String, Color] = {} # 재질 이름 → 옷 색을 바꿀 때 곱하는 색
var _exposure := 1.0
var _sun := Color.WHITE


func _init(data: Dictionary) -> void:
	profile = data


static func kind_of(name: String, kinds: Dictionary) -> String:
	var low := name.to_lower()
	for k: String in kinds:
		for m: String in kinds[k].match:
			if low.contains(m):
				return k
	return "cloth"


func apply(avatar: Node) -> void:
	_tones.clear()
	var made: Dictionary[Material, ShaderMaterial] = {}
	for m: MeshInstance3D in avatar.find_children("*", "MeshInstance3D", true, false):
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var source := m.mesh.surface_get_material(i) as ShaderMaterial
			if source == null:
				continue
			if not made.has(source):
				var copy := source.duplicate() as ShaderMaterial
				if copy.next_pass:
					copy.next_pass = copy.next_pass.duplicate()
				made[source] = copy
				_tone(copy, source.resource_name)
			m.set_surface_override_material(i, made[source])
	_expose_all()


## VRM 1.0식 값(toony, shift)을 이 셰이더의 0.x식 값으로 바꾼다(godot-vrm 이슈 156의 식)
func _tone(m: ShaderMaterial, name: String) -> void:
	var k: Dictionary = profile.kinds[kind_of(name, profile.kinds)]
	if not k.get("keep", false):
		var toony := float(k.toony)
		var shift := float(k.shift)
		m.set_shader_parameter("_ShadeColor", Color(k.shade))
		m.set_shader_parameter("_ShadeShift", -1 + toony - shift)
		m.set_shader_parameter("_ShadeToony", (toony + shift) / (2 - toony + shift))
		m.set_shader_parameter("_RimColor", Color(k.rim))
		m.set_shader_parameter("_RimFresnelPower", float(k.rim_power))
		m.set_shader_parameter("_RimLift", 0.02)
		m.set_shader_parameter("_RimLightingMix", 1.0)
		m.set_shader_parameter("_ReceiveShadowRate", float(k.get("shadow", 1.0)))
	var line := m.next_pass as ShaderMaterial
	if line:
		line.set_shader_parameter("_OutlineWidth", float(profile.outline))
	var shade: Variant = m.get_shader_parameter("_ShadeColor")
	var base: Variant = m.get_shader_parameter("_Color")
	_tones.append({
		material = m, name = name, warm = float(k.warm), level = float(k.level),
		color = (base as Color if base is Color else Color.WHITE).srgb_to_linear(),
		shade = (shade as Color if shade is Color else Color.WHITE).srgb_to_linear(),
	})


## 무대의 빛 묶음(game/data/light.json을 섞은 값)을 받는다. 본 앱이 하린의 재질에 하는 계산과 같다
func expose(light: Dictionary) -> void:
	_exposure = minf(0.95, 1.85 / (float(light.sunPower) * 0.42 + float(light.roomPower) + float(light.fill) + float(light.lamp) * 0.15))
	_sun = light.sun
	_expose_all()


## 옷 색을 바꾼다. { 재질 이름: 색 }. 비우면 원래 색이다
func tint(colors: Dictionary) -> void:
	_tint.clear()
	for n: String in colors:
		_tint[n] = Color(colors[n])
	_expose_all()


func _expose_all() -> void:
	var bright := maxf(_sun.r, maxf(_sun.g, _sun.b))
	for t in _tones:
		var warm: float = t.warm
		var b := Color((_sun.r / bright) ** warm, (_sun.g / bright) ** warm, (_sun.b / bright) ** warm)
		var level: float = _exposure * float(t.level) / b.g
		var c := Color(b.r * level, b.g * level, b.b * level, 1.0)
		if _tint.has(t.name):
			c *= _tint[t.name].srgb_to_linear()
			c.a = 1.0
		(t.material as ShaderMaterial).set_shader_parameter("_Color", (t.color * c).linear_to_srgb())
		(t.material as ShaderMaterial).set_shader_parameter("_ShadeColor", (t.shade * c).linear_to_srgb())


func materials() -> int:
	return _tones.size()

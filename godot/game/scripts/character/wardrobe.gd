## 옷과 머리 색, 그리고 만화풍 재질의 빛. (웹 wardrobe/*.ts, stage/exposure.ts)
## 옷은 웹의 화가 함수를 미리 돌려 구운 그림이다. 실행 중에는 그림만 바꿔 낀다.

const Data := preload("../core/data.gd")

const DIR := "res://assets/character/outfits/"

var _materials := {} # 재질 이름 → [ShaderMaterial]
var _original := {} # 재질 이름 → [그림, 그늘 그림]
var _tones: Array[Dictionary] = []
var _list: Dictionary = Data.of("wardrobe")

func _init(model: Node3D) -> void:
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in node.mesh.get_surface_count():
			var m := node.mesh.surface_get_material(i) as ShaderMaterial
			if m == null:
				continue
			if not _materials.has(m.resource_name):
				_materials[m.resource_name] = []
				_original[m.resource_name] = [m.get_shader_parameter("_MainTex"), m.get_shader_parameter("_ShadeTexture")]
			if m not in _materials[m.resource_name]:
				_materials[m.resource_name].append(m)
				_tone(m)

func wear(outfit: String, hair := "brown") -> void:
	for name: String in _materials:
		_put([name], _original[name][0], _original[name][1])
	for part: Dictionary in _list.outfits.get(outfit, []) + _list.hair.get(hair, []):
		var t: Texture2D = load(DIR + part.file)
		_put(part.materials, t, t)

func _put(names: Array, main: Texture2D, shade: Texture2D) -> void:
	for name: String in names:
		for m: ShaderMaterial in _materials.get(name, []):
			for pass_: ShaderMaterial in [m, m.next_pass]:
				if pass_:
					pass_.set_shader_parameter("_MainTex", main)
					pass_.set_shader_parameter("_ShadeTexture", shade)

## 웹이 쓰는 VRM 1.0식 값(toony, shift)을 이 셰이더의 0.x식 값으로 바꾼다. godot-vrm 이슈 156의 식
static func _shading(m: ShaderMaterial, toony: float, shift: float) -> void:
	m.set_shader_parameter("_ShadeShift", -1 + toony - shift)
	m.set_shader_parameter("_ShadeToony", (toony + shift) / (2 - toony + shift))

func _tone(m: ShaderMaterial) -> void:
	var n := m.resource_name.to_lower()
	var hair := "hair" in n
	var skin := "skin" in n or "face" in n
	var eye := "eye" in n
	var shade: Color = m.get_shader_parameter("_ShadeColor")
	if not eye:
		shade = Color("#8a6f86") if hair else Color("#f3c4b4") if skin else Color("#c8b3b8")
		_shading(m, 0.7 if hair else 0.85, 0.5 if "face" in n else 0.15 if skin else -0.05)
		m.set_shader_parameter("_RimColor", Color("#5a4438") if hair else Color("#2c2420"))
		m.set_shader_parameter("_RimFresnelPower", 3.2 if hair else 5.0)
		m.set_shader_parameter("_RimLift", 0.02)
		m.set_shader_parameter("_RimLightingMix", 1.0)
	_tones.append({ material = m, color = Color(m.get_shader_parameter("_Color")).srgb_to_linear(), shade = shade.srgb_to_linear(), skin = skin })

## 만화풍 재질은 밝은 빛에서 하얗게 날아가므로, 빛이 셀수록 사진기처럼 노출을 줄인다
func expose(light: Dictionary) -> void:
	var exposure := minf(0.95, 1.85 / (light.sunPower * 0.42 + light.roomPower + light.fill + light.lamp * 0.15))
	var sun: Color = light.sun
	var bright := maxf(sun.r, maxf(sun.g, sun.b))
	for t in _tones:
		var power := -0.36 if t.skin else -0.12
		var level := exposure * (1.15 if t.skin else 1.0)
		var balance := Color((sun.r / bright) ** power, (sun.g / bright) ** power, (sun.b / bright) ** power)
		var k := Color(balance.r, balance.g, balance.b) * (level / balance.g)
		k.a = 1
		t.material.set_shader_parameter("_Color", (t.color * k).linear_to_srgb())
		t.material.set_shader_parameter("_ShadeColor", (t.shade * k).linear_to_srgb())

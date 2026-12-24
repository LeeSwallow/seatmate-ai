## 옷과 머리 색. (웹 wardrobe/*.ts) 재질의 톤과 노출은 모두가 함께 쓰는 modules/look이 맡는다.
## 옷은 웹의 화가 함수를 미리 돌려 구운 그림이다. 실행 중에는 그림만 바꿔 낀다.

const Data := preload("../core/data.gd")
const Look := preload("res://modules/look/look.gd")

const DIR := "res://assets/character/outfits/"

var _materials := {} # 재질 이름 → [ShaderMaterial]
var _original := {} # 재질 이름 → [그림, 그늘 그림]
var _list: Dictionary = Data.of("wardrobe")

var coat: Look.Coat

func _init(model: Node3D) -> void:
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in node.mesh.get_surface_count():
			var m := node.mesh.surface_get_material(i) as ShaderMaterial
			if m == null:
				continue
			if not _materials.has(m.resource_name):
				_materials[m.resource_name] = []
				if not m.has_meta(&"plain"): # 재질은 앱 전체가 함께 쓴다. 칠하기 전의 그림을 적어 둔다(modules/wardrobe, modules/market도 이것을 읽는다)
					m.set_meta(&"plain", [m.get_shader_parameter("_MainTex"), m.get_shader_parameter("_ShadeTexture")])
				_original[m.resource_name] = m.get_meta(&"plain")
			if m not in _materials[m.resource_name]:
				_materials[m.resource_name].append(m)
	coat = Look.Coat.new(model, false) # 그림을 재질째로 갈아 끼우므로 가져온 재질을 그대로 고친다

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

## air: 무대의 rig.air. 빛의 세기에 맞춘 노출과 주광의 자리가 들어 있다
func expose(air: Dictionary) -> void:
	coat.expose(air)

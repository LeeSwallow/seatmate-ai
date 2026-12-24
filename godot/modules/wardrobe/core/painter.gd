extends RefCounted
## 모델의 옷 그림만 갈아 끼우는 옷(대학생룩, 오피스룩 같은 그림 옷)을 칠한다.
## 칠하기 전의 그림을 기억해 두었다가 restore()로 되돌린다.

var _slots: Array[Dictionary] = [] # { name, material, main, shade }


func _init(model: Node) -> void:
	var seen := {}
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if node.mesh == null:
			continue
		for i in node.mesh.get_surface_count():
			var m := node.mesh.surface_get_material(i)
			if not m is ShaderMaterial or seen.has(m):
				continue
			seen[m] = true
			if not m.has_meta(&"plain"): # 이 재질은 앱 전체가 함께 쓴다. 칠하기 전의 그림을 적어 두어야 마켓의 인형이 지금 입은 옷을 원래 옷으로 알지 않는다
				m.set_meta(&"plain", [m.get_shader_parameter("_MainTex"), m.get_shader_parameter("_ShadeTexture")])
			_slots.append({ name = m.resource_name, material = m, main = m.get_meta(&"plain")[0], shade = m.get_meta(&"plain")[1] })


## textures: { 재질 이름에 든 글자: Texture2D }. 칠한 재질의 수를 돌려준다
func paint(textures: Dictionary) -> int:
	var hit := 0
	for s in _slots:
		for key: String in textures:
			if textures[key] is Texture2D and (s.name as String).contains(key):
				_put(s.material, textures[key], textures[key])
				hit += 1
	return hit


func restore() -> void:
	for s in _slots:
		_put(s.material, s.main, s.shade)


func painted() -> bool:
	for s in _slots:
		if (s.material as ShaderMaterial).get_shader_parameter("_MainTex") != s.main:
			return true
	return false


static func _put(m: Material, main: Variant, shade: Variant) -> void:
	for layer: Material in [m, m.next_pass]:
		if layer is ShaderMaterial:
			layer.set_shader_parameter("_MainTex", main)
			layer.set_shader_parameter("_ShadeTexture", shade)

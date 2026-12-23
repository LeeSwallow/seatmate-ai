extends RefCounted
## 인물 한 명의 재질을 한꺼번에 다룬다. 본 앱의 하린, 다른 인물(cast), 시험 무대가 모두 이것을 쓴다.
##   var coat := Coat.new(model)        재질을 이 인물만 쓰는 사본으로 바꾸고 톤을 입힌다
##   coat.expose(rig.air)               빛이 바뀔 때마다
##   coat.dye({ "재질 이름": 색 })       옷 색을 바꾼다. 비우면 원래 색
## own이 false면 사본을 만들지 않고 가져온 재질을 그대로 고친다. 그림을 재질째로 갈아 끼우는 본 앱의 옷장이 쓴다.

const Tone := preload("tone.gd")

var air := Tone.still()
var _tones: Array[Dictionary] = []
var _dye := {} # 재질 이름 → 곱하는 색(선형)


func _init(model: Node, own := true) -> void:
	var made := {}
	for node: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		if node.mesh == null:
			continue
		for i in node.mesh.get_surface_count():
			var source := node.mesh.surface_get_material(i) as ShaderMaterial
			if source == null:
				continue
			if not made.has(source):
				var m := source
				if own:
					m = source.duplicate()
					m.resource_name = source.resource_name
					if source.next_pass:
						m.next_pass = source.next_pass.duplicate()
				made[source] = m
				_tones.append(Tone.paint(m, source.resource_name))
			if own:
				node.set_surface_override_material(i, made[source])
	Tone.mark(model)
	expose(air)


func expose(next: Dictionary) -> void:
	air = next
	for t in _tones:
		Tone.expose(t, air, _dye.get(t.name, Color.WHITE))


func dye(colors: Dictionary) -> void:
	_dye.clear()
	for n: String in colors:
		_dye[n] = Color(colors[n]).srgb_to_linear()
	expose(air)


func materials() -> Array[ShaderMaterial]:
	var out: Array[ShaderMaterial] = []
	for t in _tones:
		out.append(t.material)
	return out

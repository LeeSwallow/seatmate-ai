extends RefCounted
## 인물의 재질을 하린과 같은 빛, 같은 그늘, 같은 외곽선으로 맞춘다. 톤은 모두가 함께 쓰는 modules/look 하나뿐이다.
## 재질은 이 인물만 쓰는 사본에 걸어서, 같은 모델을 다른 곳에서 써도 섞이지 않는다.

const Look := preload("res://modules/look/look.gd")

var profile: Dictionary
var coat: Look.Coat


func _init(data: Dictionary) -> void:
	profile = data


func apply(avatar: Node) -> void:
	coat = Look.Coat.new(avatar)
	for m in coat.materials():
		if m.next_pass:
			(m.next_pass as ShaderMaterial).set_shader_parameter("_OutlineWidth", float(profile.outline))


## 무대의 rig.air를 받는다. 본 앱이 하린에게 하는 것과 같다
func expose(air: Dictionary) -> void:
	coat.expose(air)


## 옷 색을 바꾼다. { 재질 이름: 색 }. 비우면 원래 색이다
func tint(colors: Dictionary) -> void:
	coat.dye(colors)


func materials() -> int:
	return coat.materials().size()

extends Node3D
## 선물과 접은 쪽지. 누르면 조금 들썩인다. 펴고 뜯는 이야기는 이벤트가 맡는다.

var _body: Node3D
var _moving := true
var _tween: Tween


func build(body: Node3D, _spec: Dictionary) -> void:
	_body = body


func touch() -> Dictionary:
	if _moving and is_inside_tree() and (_tween == null or not _tween.is_running()):
		var y := _body.position.y
		_tween = create_tween()
		_tween.tween_property(_body, "position:y", y + 0.012, 0.12).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		_tween.tween_property(_body, "position:y", y, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	return {}


func motion(on: bool) -> void:
	_moving = on

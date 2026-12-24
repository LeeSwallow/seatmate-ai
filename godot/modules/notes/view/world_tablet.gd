extends Node
## 3D 태블릿의 화면에 노트를 띄우고, 카메라로 본 자리의 펜과 마우스를 화면 안의 자리로 바꿔 넘긴다.
##
## 태블릿이 어떤 모델이든 상관없다. "화면의 한 점(0~1, 왼쪽 위가 0)이 세계의 어디인가"를 답하는 함수만 받는다.
##   tablet.attach(rig.world_at)          assets/desk의 TabletRig
##   rig.set_page(tablet.texture())

const PIXELS := Vector2i(1632, 1020) # 16:10. 글씨는 촘촘해야 해서 보통 화면(1280x800)보다 크게 잡는다
const AWAKE := 1.0 # 손을 뗀 뒤 이만큼만 매 프레임 그린다(초)

var viewport := SubViewport.new()

var _world_at: Callable
var _inside := false
var _held := 0 # 누르고 있는 단추. 화면 밖으로 나가도 뗄 때까지 넘긴다
var _touching := {}
var _awake := 0.0
var _nap := 0.0
var _camera: Camera3D


func _init() -> void:
	viewport.size = PIXELS
	viewport.disable_3d = true
	viewport.gui_embed_subwindows = true
	viewport.transparent_bg = false
	viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(viewport)


func attach(world_at: Callable) -> void:
	_world_at = world_at


func texture() -> ViewportTexture:
	return viewport.get_texture()


func show_screen(screen: Control) -> void:
	if screen.get_parent() != null:
		screen.get_parent().remove_child(screen)
	viewport.add_child(screen)
	screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	wake()


func wake() -> void:
	_awake = AWAKE


## 화면의 가로, 세로, 앞쪽을 축으로 삼은 틀. 태블릿이 움직여도 맞도록 그때그때 만든다.
func _frame() -> Transform3D:
	var corner: Vector3 = _world_at.call(Vector2.ZERO)
	var u: Vector3 = _world_at.call(Vector2(1, 0)) - corner
	var v: Vector3 = _world_at.call(Vector2(0, 1)) - corner
	return Transform3D(Basis(u, v, u.cross(v).normalized()), corner)


## 카메라 화면의 한 점이 가리키는 태블릿 화면의 픽셀. 화면 밖이어도 값을 준다. 뒤를 보고 있으면 null
func locate(camera: Camera3D, point: Vector2) -> Variant:
	var into := _frame().affine_inverse()
	var from := into * camera.project_ray_origin(point)
	var way := into.basis * camera.project_ray_normal(point)
	if absf(way.z) < 1e-7 or -from.z / way.z < 0.0:
		return null
	var hit := from - way * (from.z / way.z)
	return Vector2(hit.x, hit.y) * Vector2(viewport.size)


## 태블릿 화면의 픽셀이 카메라 화면의 어디에 보이는가.
func seen_at(camera: Camera3D, pixel: Vector2) -> Vector2:
	var at := pixel / Vector2(viewport.size)
	return camera.unproject_position(_frame() * Vector3(at.x, at.y, 0))


## 본 앱의 _unhandled_input에서 부른다. 태블릿이 받았으면 참이다.
func forward(event: InputEvent, camera: Camera3D) -> bool:
	_camera = camera
	if event is InputEventKey:
		if viewport.gui_get_focus_owner() == null:
			return false
		wake()
		viewport.push_input(event, true)
		return viewport.is_input_handled()
	if not (event is InputEventMouse or event is InputEventScreenTouch or event is InputEventScreenDrag):
		return false
	var at: Variant = locate(camera, event.position)
	var room := Rect2(Vector2.ZERO, viewport.size)
	var is_finger := not event is InputEventMouse
	var busy: bool = _touching.has(event.index) if is_finger else _held != 0
	if at == null or not (busy or room.has_point(at)):
		if _inside and not is_finger:
			_inside = false
			viewport.notify_mouse_exited()
		return false
	if not _inside and not is_finger:
		_inside = true
		viewport.notify_mouse_entered()
	wake()
	if event is InputEventMouseButton and event.button_index <= MOUSE_BUTTON_MIDDLE:
		_held = event.button_index if event.pressed else 0
	elif event is InputEventScreenTouch:
		if event.pressed:
			_touching[event.index] = true
		else:
			_touching.erase(event.index)
	# 필압, 기울기, 지우개 꼭지는 복사본에 그대로 남는다
	var copy := event.duplicate() as InputEvent
	copy.position = at
	if event is InputEventMouse:
		copy.global_position = at
	if event is InputEventMouseMotion or event is InputEventScreenDrag:
		var before: Variant = locate(camera, event.position - event.relative)
		copy.relative = at - before if before != null else Vector2.ZERO
	copy.set_meta(&"grain", grain(camera, event.position))
	viewport.push_input(copy, true)
	return true


## 카메라 화면의 1픽셀이 태블릿 화면에서 차지하는 길이. 글씨를 고르게 다듬는 정도를 여기에 맞춘다.
func grain(camera: Camera3D, point: Vector2) -> float:
	var at: Variant = locate(camera, point)
	var right: Variant = locate(camera, point + Vector2(1, 0))
	var down: Variant = locate(camera, point + Vector2(0, 1))
	if at == null or right == null or down == null:
		return 1.0
	return maxf(at.distance_to(right), at.distance_to(down))


func _process(delta: float) -> void:
	if _awake > 0.0:
		_awake -= delta
		viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS if _awake > 0.0 else SubViewport.UPDATE_ONCE
	else:
		_nap += delta
		if _nap > 0.5: # 알림이 사라지는 것 같은 느린 변화는 0.5초마다 따라간다
			_nap = 0.0
			viewport.render_target_update_mode = SubViewport.UPDATE_ONCE
	_place_ime()


## 한글은 글자칸 안에서 조합되지만 한자 목록은 따로 뜬다. 그 자리를 실제로 보이는 커서 옆으로 옮긴다.
func _place_ime() -> void:
	if not DisplayServer.has_feature(DisplayServer.FEATURE_IME):
		return
	var field := viewport.gui_get_focus_owner()
	if field == null or not is_instance_valid(_camera) or not (field is TextEdit or field is LineEdit):
		return
	var caret: Vector2 = field.get_caret_draw_pos() if field is TextEdit else Vector2(8, field.size.y)
	var seen := get_window().get_final_transform() * seen_at(_camera, field.get_global_transform_with_canvas() * caret)
	DisplayServer.window_set_ime_position(Vector2i(seen), get_window().get_window_id())

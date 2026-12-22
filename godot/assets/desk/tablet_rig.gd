class_name TabletRig
extends Node3D
## 태블릿 한 대. 덮개의 접힘, 화면 그림, 펜과 손가락이 닿은 자리를 맡는다.
##
## 원점은 책상 위, 세웠을 때 화면 아래 모서리가 닿는 곳이다. 앞(+Z)이 앉은 사람 쪽.
## 덮개는 세 변의 길이가 정해진 삼각형이라 pose 하나로 다리, 화면의 자리와 각도가 모두 정해진다.
##   pose 0: 세움(타자). 화면이 수직에서 24도 뒤로 기운다
##   pose 1: 눕힘(필기). 화면이 책상에서 27도 들리고 글쇠를 덮는다

signal pose_changed(pose: float)

const SCREEN := Vector2(0.272, 0.170) ## 켜지는 부분의 크기(미터). 16:10
const PIXELS := Vector2i(1280, 800) ## 화면 그림의 권장 크기. 손글씨처럼 촘촘해야 하면 1632x1020
const BODY := Vector3(0.289, 0.187, 0.0059)
# 삼각형의 변(미터). tools/blender/desk/spec.py와 같은 값이어야 한다
const CREASE := 0.096
const LEG := 0.101
const SHEET := 0.0022
const REST_Y := 0.0040
const HINGE_Y := 0.0023
const LEAN := 24.0
const GAP_WRITE := 0.1765

## 0 세움, 1 눕힘. 사이 값은 접히는 중간이다
var pose := 0.0:
	set(value):
		pose = clampf(value, 0.0, 1.0)
		_fold()
## 화면 밝기. 0이면 꺼진 화면
var power := 0.9:
	set(value):
		power = value
		_glass.set_shader_parameter("power", power)
var screen: MeshInstance3D
var model: Node3D

var _panel: Node3D
var _leg: Node3D
var _pen_loop: Node3D
var _glass := ShaderMaterial.new()
var _stand := gap_for(LEAN)
var _move: Tween

## 불러온 tablet.glb를 받는다. 모델이 없으면(불러오기 실패) 밋밋한 판으로 대신해 화면은 계속 쓸 수 있다
func setup(scene: PackedScene, shader: Shader) -> void:
	_glass.shader = shader
	_glass.set_shader_parameter("power", power)
	model = scene.instantiate() if scene else _plain()
	add_child(model)
	_panel = model.find_child("panel", true, false)
	_leg = model.find_child("leg", true, false)
	_pen_loop = model.find_child("socket_pen_loop", true, false)
	screen = model.find_child("screen", true, false)
	screen.material_override = _glass
	screen.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_fold()

## 화면에 보일 그림. SubViewport.get_texture()나 불러온 그림
func set_page(texture: Texture2D) -> void:
	_glass.set_shader_parameter("page", texture)
	_glass.set_shader_parameter("mipmapped", texture is CompressedTexture2D)

## 덮개를 천천히 접는다. 끝나면 pose_changed가 나온다
func fold_to(target: float, seconds := 0.9) -> void:
	if _move:
		_move.kill()
	_move = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_move.tween_property(self, "pose", target, maxf(seconds, 0.01))
	_move.tween_callback(func() -> void: pose_changed.emit(pose))

## 펜을 덮개 옆 고리에 꽂는다
func stow_pen(pen: Node3D) -> void:
	if _pen_loop == null:
		return
	if pen.get_parent():
		pen.get_parent().remove_child(pen)
	_pen_loop.add_child(pen)
	pen.transform = Transform3D.IDENTITY

# ---------- 화면과 세계 사이의 자리 ----------
## 화면의 한 점(0~1, 왼쪽 위가 0)이 세계의 어디인가. lift는 유리에서 뜬 높이(미터)
func world_at(uv: Vector2, lift := 0.0) -> Vector3:
	return screen.global_transform * Vector3((uv.x - 0.5) * SCREEN.x, BODY.y / 2 + (0.5 - uv.y) * SCREEN.y, BODY.z + lift)

## 광선이 닿은 화면의 자리(0~1). 화면 밖이거나 뒤에서 오면 (-1, -1)
func uv_at(from: Vector3, way: Vector3) -> Vector2:
	var into := screen.global_transform.affine_inverse()
	var a := into * from
	var d := into.basis * way
	if d.z >= -1e-6:
		return -Vector2.ONE
	var t := (BODY.z - a.z) / d.z
	var hit := a + d * t
	var uv := Vector2(hit.x / SCREEN.x + 0.5, 0.5 - (hit.y - BODY.y / 2) / SCREEN.y)
	return uv if t > 0 and Rect2(0, 0, 1, 1).has_point(uv) else -Vector2.ONE

## 마우스나 펜이 가리키는 화면의 자리(0~1)
func uv_from(camera: Camera3D, point: Vector2) -> Vector2:
	return uv_at(camera.project_ray_origin(point), camera.project_ray_normal(point))

## 화면을 바로 마주 보는 카메라. fill은 화면이 차지할 높이의 비율, low는 아래로 옮길 거리(미터), tip은 사람 쪽으로 더 숙일 각도
func view(fov: float, fill := 0.6, low := 0.0, tip := 0.0) -> Transform3D:
	var face := screen.global_transform.basis.orthonormalized()
	var center := world_at(Vector2(0.5, 0.5)) - face.y * low
	var out := face.z.rotated(face.x, deg_to_rad(tip))
	var far := SCREEN.y / fill / 2 / tan(deg_to_rad(fov) / 2)
	return Transform3D(Basis.IDENTITY, center + out * far).looking_at(center, Vector3.UP)

# ---------- 접힘 ----------
## 기운 각도(수직에서, 도)에 맞는 화면 아래 모서리와 경첩 사이의 거리
static func gap_for(lean: float) -> float:
	var c := _crease(lean)
	var drop := c.y + REST_Y - HINGE_Y
	return c.x + sqrt(maxf(0.0, LEG * LEG - drop * drop))

## 접히는 줄의 자리. 화면 아래 모서리에서 (뒤로, 위로)
static func _crease(lean: float) -> Vector2:
	var a := deg_to_rad(lean)
	return Vector2(CREASE * sin(a) + SHEET / 2 * cos(a), CREASE * cos(a) - SHEET / 2 * sin(a))

static func lean_for(gap: float) -> float:
	var lo := 5.0
	var hi := 88.0
	for i in 40:
		var mid := (lo + hi) / 2
		if gap_for(mid) < gap:
			lo = mid
		else:
			hi = mid
	return lo

## 지금 화면이 수직에서 기운 각도
func lean() -> float:
	return lean_for(lerpf(_stand, GAP_WRITE, pose))

func _fold() -> void:
	if _panel == null:
		return
	var gap := lerpf(_stand, GAP_WRITE, pose)
	var tilt := lean_for(gap)
	var c := _crease(tilt)
	_panel.position = Vector3(0, REST_Y, gap - _stand)
	_panel.rotation = Vector3(-deg_to_rad(tilt), 0, 0)
	if _leg:
		_leg.position = Vector3(0, HINGE_Y, -_stand)
		_leg.rotation = Vector3(atan2(gap - c.x, c.y + REST_Y - HINGE_Y), 0, 0)

# ---------- 모델을 못 불러왔을 때 ----------
func _plain() -> Node3D:
	var root := Node3D.new()
	var panel := Node3D.new()
	panel.name = "panel"
	root.add_child(panel)
	var body := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = BODY
	body.mesh = box
	body.position = Vector3(0, BODY.y / 2, BODY.z / 2 - 0.0002)
	panel.add_child(body)
	var face := MeshInstance3D.new()
	face.name = "screen"
	var quad := QuadMesh.new()
	quad.size = SCREEN
	quad.center_offset = Vector3(0, BODY.y / 2, BODY.z)
	face.mesh = quad
	panel.add_child(face)
	return root

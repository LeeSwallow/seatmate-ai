extends Camera3D
## 구도를 옮기는 사람. 구도 표는 data/camera.json이다. (웹 stage/camera.ts)

const Data := preload("../core/data.gd")
const Machine := preload("../core/machine.gd")
const Spring := preload("../core/spring.gd")

var shot := "seat"
var near_by := 0.0 # 몸짓에 따라 다가가는 정도
var focus := 1.5 # 초점까지의 거리
var lift := 0.0 # 휴대폰 자판이 가린 만큼 그림을 올린다. 화면 높이를 1로 센다
var shots: Dictionary = Data.of("camera").shots.duplicate(true)
var machine: Machine
var _config: Dictionary = Data.of("camera").camera
var _aimed := Vector3.ZERO
var _zoom := Spring.new()
var _jump := true
var _pointer := Vector2.ZERO

func _init() -> void:
	near = 0.05
	far = 30
	fov = 36
	keep_aspect = Camera3D.KEEP_HEIGHT
	machine = Machine.new("camera", "카메라", "steady", {
		steady = { label = "멈춤", on = { MOVE = "moving" } },
		moving = { label = "옮기는 중", on = { MOVE = "moving" }, after = { time = _config.travel, to = "steady" } },
	})

func set_shot(name: String, instant := false) -> void:
	shot = name
	_jump = instant
	machine.send("MOVE")

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_pointer = event.position / Vector2(get_viewport().get_visible_rect().size) - Vector2(0.5, 0.5)

func _process(dt: float) -> void:
	machine.update(dt)
	var s: Dictionary = shots[shot]
	var aim := Data.v3(s.to)
	var at := Data.v3(s.from)
	if shot != "monitor":
		var zoom := _zoom.to(near_by, _config.zoom.speed, dt)
		aim.y += zoom * _config.zoom.up
		var sway: float = minf(1, s.fov / 36.0)
		at += Vector3(_pointer.x * _config.sway.x, -_pointer.y * _config.sway.y, 0) * sway
		at = at.lerp(aim, zoom * _config.zoom.near)
	var speed: float = _config.follow * (minf(1, machine.time / 0.45) if machine.state == "moving" else 1.0)
	var k := 1.0 if _jump else 1 - exp(-dt * speed)
	_jump = false
	position = position.lerp(at, k)
	_aimed = _aimed.lerp(aim, k)
	fov = lerpf(fov, s.fov, k)
	look_at(_aimed)
	focus = position.distance_to(_aimed)
	v_offset = lerpf(v_offset, -lift * _tall(), 1 - exp(-dt * 10.0))

## 초점 거리에서 화면에 들어오는 높이(m)
func _tall() -> float:
	return 2.0 * focus * tan(deg_to_rad(fov) / 2)

## 지금 얼마나 올라가 있는지
func lifted() -> float:
	return -v_offset / _tall()

## 적고 있는 줄이 자판 위 남은 곳의 가운데에 오려면 얼마나 올려야 하는지
##   at: 올리지 않았을 때 그 줄의 높이(위 0, 아래 1), keyboard: 자판이 차지한 높이(0~1)
static func lift_for(at: float, keyboard: float) -> float:
	return clampf(at - (1.0 - keyboard) * 0.55, 0.0, 0.8) if keyboard > 0.0 else 0.0

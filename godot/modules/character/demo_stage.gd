extends Node3D
## 시연과 촬영에 쓰는 책상, 의자, 화면. 본 앱의 방과 크기만 같은 단순한 상자들이다. 원점은 의자 아래 바닥, 앞이 +Z

const DESK := 0.745
# 웹 앱의 구도를 자리 기준으로 옮긴 것 [카메라, 보는 곳, 화각]
const SHOTS := {
	seat = [Vector3(-1.32, 1.14, 0.5), Vector3(0, 0.98, 0.1), 36.0],
	front = [Vector3(-1.02, 1.2, 0.94), Vector3(0, 0.97, 0.16), 40.0],
	close = [Vector3(-0.98, 1.13, 0.36), Vector3(0, 1.07, 0.05), 25.0],
	portrait = [Vector3(-0.72, 1.15, 0.27), Vector3(-0.03, 1.13, 0.017), 19.0],
	face = [Vector3(0, 1.12, 0.95), Vector3(0, 1.1, 0), 26.0],
	ahead = [Vector3(0, 1.38, 1.3), Vector3(0, 0.93, 0.08), 40.0],
	side = [Vector3(-1.5, 1.05, 0.3), Vector3(0, 0.9, 0.15), 38.0],
	left = [Vector3(1.5, 1.05, 0.3), Vector3(0, 0.9, 0.15), 38.0],
	desk = [Vector3(-0.35, 1.45, 0.75), Vector3(-0.02, 0.8, 0.22), 38.0],
	stand = [Vector3(-1.9, 1.15, 1.5), Vector3(0, 0.85, 0), 40.0],
	wide = [Vector3(-2.7, 1.5, -0.75), Vector3(0, 0.9, 0.35), 40.0],
}

var chair := Node3D.new()
var screen: Node3D
var notebook: Node3D
var sun := DirectionalLight3D.new()


func _init() -> void:
	name = "Stage"
	_box(Vector3(1.9, 0.034, 0.8), Vector3(0.36, DESK - 0.017, 0.5), "#c89a6a")
	for x: float in [-0.53, 1.25]:
		_box(Vector3(0.045, 0.71, 0.7), Vector3(x, 0.355, 0.5), "#f3e9dc")
	_box(Vector3(8, 0.02, 8), Vector3(0, -0.01, 0), "#b79c84")
	add_child(chair)
	_box(Vector3(0.46, 0.05, 0.44), Vector3(0, 0.47, -0.02), "#8496b4", chair)
	_box(Vector3(0.44, 0.5, 0.04), Vector3(0, 0.83, -0.26), "#f3f4f6", chair)
	_box(Vector3(0.05, 0.42, 0.05), Vector3(0, 0.23, -0.02), "#c3c8d1", chair)
	screen = Node3D.new() # 받침에 세운 태블릿
	add_child(screen)
	screen.position = Vector3(0, DESK + 0.115, 0.62)
	screen.rotation_degrees.x = 12
	_box(Vector3(0.342, 0.222, 0.0075), Vector3.ZERO, "#e6e9ef", screen)
	_box(Vector3(0.32, 0.2, 0.001), Vector3(0, 0, -0.0042), "#dfeaf0", screen)
	_box(Vector3(0.342, 0.005, 0.13), Vector3(0, DESK + 0.0025, 0.66), "#2f5d62")
	notebook = Node3D.new()
	add_child(notebook)
	notebook.position = Vector3(-0.02, DESK, 0.30)
	_box(Vector3(0.36, 0.008, 0.25), Vector3(0, 0.004, 0), "#fbfaf4", notebook)
	_box(Vector3(0.004, 0.0085, 0.25), Vector3(0, 0.0043, 0), "#c9b9a5", notebook)
	for i in 7:
		_box(Vector3(0.15, 0.0002, 0.0012), Vector3(0.09, 0.0082, -0.08 + i * 0.026), "#b8c4d6", notebook)
		_box(Vector3(0.15, 0.0002, 0.0012), Vector3(-0.09, 0.0082, -0.08 + i * 0.026), "#b8c4d6", notebook)
	notebook.visible = false
	sun.rotation_degrees = Vector3(-38, 160, 0)
	sun.light_energy = 0.62
	sun.shadow_enabled = true
	add_child(sun)
	var world := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#dfe6ee")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#fff6ea")
	env.ambient_light_energy = 0.42
	world.environment = env
	add_child(world)


func _box(size: Vector3, at: Vector3, color: String, parent: Node3D = self) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	m.mesh = box
	var paint := StandardMaterial3D.new()
	paint.albedo_color = Color(color)
	paint.roughness = 0.8
	m.material_override = paint
	m.position = at
	parent.add_child(m)
	return m


static func place(camera: Camera3D, shot: String) -> void:
	var s: Array = SHOTS[shot]
	camera.fov = s[2]
	camera.near = 0.05
	camera.look_at_from_position(s[0], s[1])

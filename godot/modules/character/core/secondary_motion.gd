extends RefCounted
## 머리카락과 끈의 흔들림. VRM에 적힌 값을 읽어 Godot의 SpringBoneSimulator3D(엔진 안에서 도는 C++)로 옮긴다.
## VRM 애드온이 붙여 둔 GDScript 계산(secondary 노드)은 이때 끈다. 값이 없으면 애드온 것을 그대로 둔다.

var simulator: SpringBoneSimulator3D
var chains := 0
var _base: Array[Dictionary] = []


func setup(avatar: Node, skeleton: Skeleton3D) -> bool:
	var secondary := _find_secondary(avatar)
	if secondary == null or (secondary.get("spring_bones") as Array).is_empty():
		return false
	simulator = SpringBoneSimulator3D.new()
	simulator.name = "HairSpring"
	skeleton.add_child(simulator)
	var paths: Dictionary = {} # 부딪힘 구슬은 여러 가닥이 함께 쓴다
	for sb: Resource in secondary.get("spring_bones"):
		var joints: Array[String] = []
		for j: String in sb.joint_nodes:
			if j != "" and skeleton.find_bone(j) >= 0:
				joints.append(j)
		if joints.is_empty():
			continue
		var i := simulator.setting_count
		simulator.setting_count = i + 1
		simulator.set_root_bone_name(i, joints[0])
		simulator.set_end_bone_name(i, joints[-1])
		if (sb.joint_nodes as PackedStringArray)[-1] == "": # VRM 0.x는 마지막 마디 뒤에 7cm짜리 끝이 있다고 본다
			simulator.set_extend_end_bone(i, true)
			simulator.set_end_bone_length(i, 0.07)
		simulator.set_enable_all_child_collisions(i, false)
		var base := {
			stiffness = float(sb.stiffness_scale), drag = float(sb.drag_force_scale), gravity = float(sb.gravity_scale),
			radius = float(sb.hit_radius_scale), dir = sb.gravity_dir_default as Vector3,
		}
		_base.append(base)
		var mine: Array[NodePath] = []
		for group: Resource in sb.collider_groups:
			for c: Resource in group.colliders:
				if not paths.has(c):
					paths[c] = _collision(c, skeleton)
				mine.append(paths[c])
		simulator.set_collision_count(i, mine.size())
		for k in mine.size():
			simulator.set_collision_path(i, k, mine[k])
	chains = simulator.setting_count
	tune({})
	_silence(secondary)
	return true


static func _find_secondary(avatar: Node) -> Node:
	for n in avatar.find_children("*", "Node3D", true, false):
		if n.get("spring_bones") is Array and n.has_method("do_process"):
			return n
	return null


func _collision(c: Resource, skeleton: Skeleton3D) -> NodePath:
	var ball: SpringBoneCollision3D
	if c.is_capsule:
		var capsule := SpringBoneCollisionCapsule3D.new()
		capsule.radius = c.radius
		capsule.height = (c.tail - c.offset).length() + c.radius * 2
		ball = capsule
	else:
		var sphere := SpringBoneCollisionSphere3D.new()
		sphere.radius = c.radius
		ball = sphere
	ball.name = "Ball%d" % simulator.get_child_count()
	simulator.add_child(ball)
	ball.bone_name = c.bone
	ball.position_offset = (c.offset + c.tail) * 0.5 if c.is_capsule else c.offset
	if c.is_capsule and not (c.tail - c.offset).is_zero_approx():
		ball.rotation_offset = Quaternion(Vector3.UP, (c.tail - c.offset).normalized())
	return simulator.get_path_to(ball)


## 애드온의 계산을 멈춘다. 안 쪽에 만든 수정 노드도 함께 끈다
func _silence(secondary: Node) -> void:
	secondary.set_process(false)
	secondary.set_physics_process(false)
	var inner: Variant = secondary.get("internal_modifier_node")
	if inner is SkeletonModifier3D:
		inner.active = false


## 설정: stiffness, drag, gravity, radius는 원래 값에 곱하는 배수, wind는 바람(Vector3, m/s²), on은 켜고 끄기
func tune(s: Dictionary) -> void:
	if simulator == null:
		return
	simulator.active = s.get("on", true)
	simulator.external_force = s.get("wind", Vector3.ZERO)
	for i in _base.size():
		var b := _base[i]
		simulator.set_stiffness(i, b.stiffness * float(s.get("stiffness", 1.0)))
		simulator.set_drag(i, clampf(b.drag * float(s.get("drag", 1.0)), 0, 1))
		simulator.set_gravity(i, b.gravity * float(s.get("gravity", 1.0)))
		simulator.set_gravity_direction(i, b.dir)
		simulator.set_radius(i, b.radius * float(s.get("radius", 1.0)))


func reset() -> void:
	if simulator:
		simulator.reset()

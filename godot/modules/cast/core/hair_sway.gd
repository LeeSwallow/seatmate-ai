extends RefCounted
## 머리카락과 끈의 흔들림. VRM에 적힌 값을 읽어 엔진의 SpringBoneSimulator3D로 옮긴다.
## 애드온이 GDScript로 하던 계산은 끈다. 멀리 있는 사람은 통째로 멈춘다.

var simulator: SpringBoneSimulator3D
var chains := 0


func start(avatar: Node, sk: Skeleton3D, options := {}) -> bool:
	var source := _source(avatar)
	if source == null:
		return false
	source.set_process(false)
	source.set_physics_process(false)
	var inner: Variant = source.get("internal_modifier_node")
	if inner is SkeletonModifier3D:
		inner.active = false
	if (source.get("spring_bones") as Array).is_empty():
		return false
	simulator = SpringBoneSimulator3D.new()
	simulator.name = "HairSway"
	sk.add_child(simulator)
	var balls: Dictionary[Resource, NodePath] = {}
	for sb: Resource in source.get("spring_bones"):
		var joints: Array[String] = []
		for j: String in sb.joint_nodes:
			if j != "" and sk.find_bone(j) >= 0:
				joints.append(j)
		if joints.size() < 2:
			continue
		var i := simulator.setting_count
		simulator.setting_count = i + 1
		simulator.set_root_bone_name(i, joints[0])
		simulator.set_end_bone_name(i, joints[-1])
		simulator.set_enable_all_child_collisions(i, false)
		var k: Dictionary = options.get(String(sb.comment) if sb.get("comment") else "", {})
		simulator.set_stiffness(i, float(sb.stiffness_scale) * float(k.get("stiffness", 1.0)))
		simulator.set_drag(i, clampf(float(sb.drag_force_scale) * float(k.get("drag", 1.0)), 0, 1))
		simulator.set_gravity(i, float(sb.gravity_scale) * float(k.get("gravity", 1.0)))
		simulator.set_gravity_direction(i, sb.gravity_dir_default)
		simulator.set_radius(i, float(sb.hit_radius_scale) * float(k.get("radius", 1.0)))
		if not (sb.stiffness_force as PackedFloat64Array).is_empty(): # 마디마다 값이 다른 가닥
			simulator.set_individual_config(i, true)
			for j in simulator.get_joint_count(i):
				simulator.set_joint_stiffness(i, j, _of(sb.stiffness_force, j) * float(sb.stiffness_scale) * float(k.get("stiffness", 1.0)))
				simulator.set_joint_gravity(i, j, _of(sb.gravity_power, j) * float(sb.gravity_scale) * float(k.get("gravity", 1.0)))
				simulator.set_joint_gravity_direction(i, j, sb.gravity_dir_default)
				simulator.set_joint_drag(i, j, clampf(_of(sb.drag_force, j) * float(sb.drag_force_scale) * float(k.get("drag", 1.0)), 0, 1))
				simulator.set_joint_radius(i, j, _of(sb.hit_radius, j) * float(sb.hit_radius_scale) * float(k.get("radius", 1.0)))
		var mine: Array[NodePath] = []
		for group: Resource in sb.collider_groups:
			for c: Resource in group.colliders:
				if not balls.has(c):
					balls[c] = _ball(c)
				mine.append(balls[c])
		simulator.set_collision_count(i, mine.size())
		for n in mine.size():
			simulator.set_collision_path(i, n, mine[n])
	chains = simulator.setting_count
	return true


static func _of(list: PackedFloat64Array, i: int) -> float:
	return 1.0 if list.is_empty() else list[mini(i, list.size() - 1)]


static func _source(avatar: Node) -> Node:
	for n in avatar.find_children("*", "Node3D", true, false):
		if n.get("spring_bones") is Array and n.has_method("do_process"):
			return n
	return null


func _ball(c: Resource) -> NodePath:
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
	simulator.add_child(ball)
	ball.bone_name = c.bone
	ball.position_offset = (c.offset + c.tail) * 0.5 if c.is_capsule else c.offset
	if c.is_capsule and not (c.tail - c.offset).is_zero_approx():
		ball.rotation_offset = Quaternion(Vector3.UP, (c.tail - c.offset).normalized())
	return simulator.get_path_to(ball)


func run(on: bool) -> void:
	if simulator and simulator.active != on:
		simulator.active = on
		if on:
			simulator.reset()


## 자리를 크게 옮긴 뒤에 부른다. 부르지 않으면 머리카락이 끌려온다
func settle() -> void:
	if simulator:
		simulator.reset()


func wind(force: Vector3) -> void:
	if simulator:
		simulator.external_force = force

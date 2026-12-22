extends SceneTree
const Person := preload("res://modules/cast/core/person.gd")
const Probe := preload("res://modules/cast/core/skin_probe.gd")
func _init() -> void: _run.call_deferred()
static func read(p: String) -> Dictionary: return JSON.parse_string(FileAccess.get_file_as_string(p))
func _run() -> void:
	var tables := { postures = read("res://modules/cast/data/postures.json"), faces = read("res://modules/cast/data/faces.json"), look = read("res://modules/cast/data/look.json") }
	for mode in ["none", "as is", "no gravity", "no collision", "stiff0"]:
		var p := Person.new(); p.auto_detail = false; p.setup("cha_doyeon", read("res://modules/cast/people/cha_doyeon/manifest.json"), tables); root.add_child(p)
		p.wear_body(load("res://assets/cast/cha_doyeon/cha_doyeon.vrm"))
		p.pose("stand_desk", false); p.target = Vector3(0,1.3,2.2)
		var s := p.sway.simulator
		if mode == "as is":
			for i in s.setting_count: print(s.get_root_bone_name(i), "→", s.get_end_bone_name(i), " joints ", s.get_joint_count(i), " g ", s.get_gravity(i), s.get_gravity_direction(i), " st ", s.get_stiffness(i), " d ", s.get_drag(i), " r ", s.get_radius(i), " c ", s.get_collision_count(i))
		for i in s.setting_count:
			if mode == "no gravity": s.set_gravity(i, 0)
			if mode == "no collision": s.set_collision_count(i, 0)
			if mode == "stiff0": s.set_stiffness(i, 0.0)
		if mode == "none": s.active = false
		var probe := Probe.new(); p.human.sk.add_child(probe)
		for i in 150: await process_frame
		var o := ""
		for b in p.human.sk.get_bone_count():
			if p.human.sk.get_bone_name(b).to_lower().begins_with("tail") or p.human.sk.get_bone_name(b) == "Head": o += "%s %s  " % [p.human.sk.get_bone_name(b), probe.poses[b].origin.snapped(Vector3.ONE*0.001)]
		print(mode, ": ", o)
		p.queue_free(); await process_frame
	quit()

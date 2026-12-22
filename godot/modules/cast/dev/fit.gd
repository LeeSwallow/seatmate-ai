extends SceneTree
const Human := preload("res://modules/cast/core/human.gd")
const Rig := preload("res://modules/cast/core/person_rig.gd")
const Probe := preload("res://modules/cast/core/skin_probe.gd")
func _init() -> void: _run.call_deferred()
func _run() -> void:
	var who := OS.get_cmdline_user_args()[0]
	var p: Node3D = load("res://assets/cast/%s/%s.vrm" % [who, who]).instantiate(); root.add_child(p)
	for x: AnimationPlayer in p.find_children("*", "AnimationPlayer", true, false): x.active = false
	var sk: Skeleton3D = p.find_children("*", "Skeleton3D", true, false)[0]
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://modules/cast/data/postures.json"))
	var rig := Rig.new(); sk.add_child(rig); sk.move_child(rig, 0); rig.start(Human.new(sk), data, {}, {breath=0,sway=0})
	var probe := Probe.new(); sk.add_child(probe)
	for id: String in data.postures:
		rig.stand_or_sit(id, false)
		for i in 4: await process_frame
		var c := probe.contacts(p.find_children("*", "MeshInstance3D", true, false), rig.place)
		var o := ""
		for k in c: o += "%s %.1fmm  " % [k, c[k] * 1000]
		print(id, ": ", o)
	quit()

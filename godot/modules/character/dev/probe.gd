extends "res://modules/character/tests/run.gd"
## 동작 하나를 한 장씩 재며 어느 때 어느 뼈가 튀는지 적는다. -- --ids=shrug,cheer


func _run() -> void:
	home = "res://modules/character"
	var ids: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--ids="):
			ids = a.trim_prefix("--ids=").split(",")
	var rig := _rig()
	if rig.secondary.simulator:
		rig.secondary.simulator.active = false
	rig.look("ahead")
	var names := {}
	for n: StringName in rig.body.index:
		names[rig.body.index[n]] = n
	var head: int = rig.body.index[&"Head"]
	for id in ids:
		var info: Dictionary = rig.library.manifest.motions[id]
		_load(rig, [id, "sit_rest"])
		for layer: String in ["upper", "hands", "head", "additive"]:
			rig.player.stop(layer, "", 0.01)
		rig._act_left = 1e9
		rig.player.play("sit_rest", { force = true })
		_step(rig, 1.2)
		rig.player.play(id, { force = true })
		var last := _face.duplicate()
		var jumps: Array = []
		var folds := {}
		var near := {}
		for i in int((float(info.length) + 0.6) / FRAME):
			_step(rig, FRAME)
			for b in _face:
				var d: float = last[b].angle_to(_face[b])
				if d > 0.25:
					jumps.append("%.2f:%s=%.2f" % [i * FRAME, names[b], d])
			for arm in Humanoid.ARMS:
				var r := rig.modifier.rigs[arm]
				var e := _spot[r.lower]
				var deg := rad_to_deg((_spot[r.upper] - e).angle_to(_spot[r.hand] - e))
				if i % 12 == 0 and deg < 40:
					folds["%s %.1f" % [arm, i * FRAME]] = "%.0f w=%s" % [deg, _spot[r.hand].snapped(Vector3.ONE * 0.01)]
				var f := (_spot[r.tip] - _spot[head] - _face[head] * Vector3(0, 0.075, 0)).length()
				if f < 0.075 and i % 6 == 0:
					near["%s %.1f" % [arm, i * FRAME]] = "%.0fmm" % (f * 1000)
			last = _face.duplicate()
		print(id, "\n  튐 ", " ".join(jumps.slice(0, 24)), "\n  접힘 ", folds, "\n  머리 ", near)
	quit()

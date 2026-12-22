extends SceneTree
## 우리 동작을 VRMA로 내보낸다. 다른 VRM 도구나 Blender에서 열어 고친 뒤 import_clip.gd로 다시 들여올 수 있다.
## 사용: godot --headless --path dev -s res://modules/character/tools/export_vrma.gd -- --only=wave --out=res://export

const Humanoid := preload("../core/humanoid.gd")
const Importer := preload("../core/clip_importer.gd")
const Glb := preload("../core/glb.gd")


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := { only = "", out = "res://export", avatar = "res://avatar/character.vrm" }
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=", true, 1)
		args[p[0]] = p[1] if p.size() > 1 else "1"
	var home := (get_script() as Script).resource_path.get_base_dir().get_base_dir()
	var model: Node = (load(args.avatar) as PackedScene).instantiate()
	root.add_child(model)
	var body := Humanoid.new(model.find_children("*", "Skeleton3D", true, false)[0])
	DirAccess.make_dir_recursive_absolute(args.out)
	for id: String in (args.only as String).split(",", false):
		var anim := load("%s/motions/%s.res" % [home, id]) as Animation
		if anim == null:
			printerr("없는 동작: ", id)
			quit(1)
			return
		var out := "%s/%s.vrma" % [args.out, id]
		var err := write(anim, body, out)
		print(out, " ", error_string(err))
	quit()


## 처음 자세의 회전을 모두 0으로 둔 뼈대로 쓴다. VRMA 규격이 말하는 T자 자세다
static func write(anim: Animation, body: Humanoid, path: String) -> Error:
	var nodes: Array[Dictionary] = []
	var human := {}
	var number: Dictionary[int, int] = {}
	var order := body.index.values()
	order.sort()
	var names: Dictionary[int, StringName] = {}
	for name: StringName in body.index:
		names[body.index[name]] = name
	var sk := body.skeleton
	for b: int in order:
		if names[b] in [&"LeftEye", &"RightEye"]: # 규격에서 눈은 lookAt으로만 적는다
			continue
		var up := sk.get_bone_parent(b)
		while up >= 0 and not number.has(up):
			up = sk.get_bone_parent(up)
		var at := sk.get_bone_global_rest(b).origin - (sk.get_bone_global_rest(up).origin if up >= 0 else Vector3.ZERO)
		number[b] = nodes.size()
		nodes.append({ name = String(names[b]), translation = [at.x, at.y, at.z], children = [] })
		if up >= 0:
			nodes[number[up]].children.append(number[b])
		var bone := String(names[b])
		human[bone.left(1).to_lower() + bone.substr(1)] = { node = number[b] }
	var tables: Array[Dictionary] = []
	var samplers: Array[Dictionary] = []
	var channels: Array[Dictionary] = []
	var times := PackedFloat32Array()
	for k in int(floor(anim.length * Importer.FPS + 0.01)) + 1:
		times.append(k / Importer.FPS)
	tables.append({ type = "SCALAR", values = times })
	for i in anim.get_track_count():
		var name := StringName(anim.track_get_path(i).get_concatenated_subnames())
		if String(anim.track_get_path(i)).begins_with("IK:") or not number.has(body.index.get(name, -1)):
			continue
		var b := body.index[name]
		var values := PackedFloat32Array()
		var moves := anim.track_get_type(i) == Animation.TYPE_POSITION_3D
		for t in times:
			if moves:
				var p := anim.position_track_interpolate(i, t) * sk.motion_scale
				values.append_array([p.x, p.y, p.z])
			else:
				var q := body.turn_from_pose(b, anim.rotation_track_interpolate(i, t))
				values.append_array([q.x, q.y, q.z, q.w])
		channels.append({ sampler = samplers.size(), target = { node = number[b], path = "translation" if moves else "rotation" } })
		samplers.append({ input = 0, output = tables.size(), interpolation = "LINEAR" })
		tables.append({ type = "VEC3" if moves else "VEC4", values = values })
	var preset := {}
	for e: Dictionary in (anim.get_meta(&"info", {}) as Dictionary).get("events", []):
		var name: Variant = Importer.FACES.find_key(e.get("face", ""))
		if name == null or preset.has(name):
			continue
		var values := PackedFloat32Array()
		for t in times:
			var x := float(e.get("weight", 1.0)) if t >= float(e.at) and t <= float(e.at) + float(e.get("hold", 1.0)) else 0.0
			values.append_array([x, 0.0, 0.0])
		preset[name] = { node = nodes.size() }
		channels.append({ sampler = samplers.size(), target = { node = nodes.size(), path = "translation" } })
		nodes.append({ name = "expression_" + name })
		samplers.append({ input = 0, output = tables.size(), interpolation = "LINEAR" })
		tables.append({ type = "VEC3", values = values })
	var roots: Array[int] = [0]
	for name: String in preset:
		roots.append(preset[name].node)
	for n in nodes:
		if n.get("children", [0]).is_empty():
			n.erase("children")
	var extension := { specVersion = "1.0", humanoid = { humanBones = human } }
	if not preset.is_empty():
		extension.expressions = { preset = preset }
	var doc := {
		asset = { version = "2.0", generator = "SeatMate character module" },
		extensionsUsed = ["VRMC_vrm_animation"],
		extensions = { VRMC_vrm_animation = extension },
		scene = 0, scenes = [{ nodes = roots }], nodes = nodes,
		animations = [{ name = String(anim.resource_name), channels = channels, samplers = samplers }],
	}
	return Glb.save(path, doc, tables)

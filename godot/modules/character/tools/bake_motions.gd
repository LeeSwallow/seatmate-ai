extends SceneTree
## 원본(motions_src/*.json)을 동작 파일(motions/*.res)로 굽고 목록을 다시 만든다.
## 사용: godot --headless --path dev -s res://modules/character/tools/bake_motions.gd [-- --only=wave,nod --avatar=res://avatar/character.vrm]

const Baker := preload("baker.gd")
const Manifest := preload("build_manifest.gd")


func _init() -> void:
	_run.call_deferred() # 뼈대는 장면 안에 들어가야 자세를 다시 계산한다


func _run() -> void:
	var only: PackedStringArray = []
	var avatar := "res://avatar/character.vrm"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=").split(",")
		if a.begins_with("--avatar="):
			avatar = a.trim_prefix("--avatar=")
	var home := (get_script() as Script).resource_path.get_base_dir().get_base_dir()
	var model: Node = (load(avatar) as PackedScene).instantiate()
	root.add_child(model)
	var skeleton: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	var baker := Baker.new(skeleton, home + "/motions_src", home + "/clips_src/mesh2motion_retargeted.json")
	var failed := 0
	for file in DirAccess.get_files_at(home + "/motions_src"):
		if file.begins_with("_") or not file.ends_with(".json"):
			continue
		var id := file.get_basename()
		if not only.is_empty() and not only.has(id):
			continue
		var src: Variant = JSON.parse_string(FileAccess.get_file_as_string("%s/motions_src/%s" % [home, file]))
		if not src is Dictionary or src.get("id") != id:
			printerr("읽을 수 없는 원본: ", file)
			failed += 1
			continue
		var began := Time.get_ticks_msec()
		var anim := baker.bake(src)
		anim.resource_name = id
		anim.set_meta(&"info", Manifest.info_from_source(src))
		var raw := _keys(anim)
		anim.compress(8192, 120, 4.0)
		var out := "%s/motions/%s.res" % [home, id]
		var err := ResourceSaver.save(anim, out, ResourceSaver.FLAG_COMPRESS)
		if err:
			printerr("저장 실패: ", out, " ", error_string(err))
			failed += 1
			continue
		print("%-16s %5.2f초 %6d키 %6.1fKB %5dms" % [id, anim.length, raw, FileAccess.get_file_as_bytes(out).size() / 1024.0, Time.get_ticks_msec() - began])
	for note in baker.notes:
		printerr(note)
	Manifest.build(home)
	quit(1 if failed or not baker.notes.is_empty() else 0)


func _keys(anim: Animation) -> int:
	var n := 0
	for i in anim.get_track_count():
		n += anim.track_get_key_count(i)
	return n

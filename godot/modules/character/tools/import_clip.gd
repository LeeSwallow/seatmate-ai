extends SceneTree
## 밖에서 만든 동작(GLB, VRMA)을 들여와 목록에 넣는다.
## 1) inbox 폴더에 파일을 넣는다. 설명을 적고 싶으면 같은 이름의 .json을 둔다(예: jump.vrma + jump.json)
## 2) 돌린다: godot --headless --path dev -s res://modules/character/tools/import_clip.gd
##    한 파일만: -- --file=C:/내려받은것/jump.glb --id=jump --label=폴짝 --layer=full --posture=standing --loop
## 3) motions/jump.res가 생기고 data/manifest.json에 나타난다. 원본은 inbox/done으로 옮긴다.

const Importer := preload("../core/clip_importer.gd")
const Manifest := preload("build_manifest.gd")


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=", true, 1)
		args[p[0]] = p[1] if p.size() > 1 else true
	var home := (get_script() as Script).resource_path.get_base_dir().get_base_dir()
	var model: Node = (load(args.get("avatar", "res://avatar/character.vrm")) as PackedScene).instantiate()
	root.add_child(model)
	var importer := Importer.new(model.find_children("*", "Skeleton3D", true, false)[0])
	var files: Array[String] = []
	if args.has("file"):
		files.append(String(args.file).replace("\\", "/"))
	else:
		for f in DirAccess.get_files_at(home + "/inbox"):
			if f.get_extension().to_lower() in ["glb", "vrma"]:
				files.append(home + "/inbox/" + f)
	if files.is_empty():
		print("inbox 폴더에 .glb나 .vrma 파일이 없다")
	var failed := 0
	for path in files:
		var options := args.duplicate()
		var side := path.get_basename() + ".json"
		if FileAccess.file_exists(side):
			var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(side))
			if data is Dictionary:
				options.merge(data)
			else:
				printerr("설명 파일을 읽을 수 없다: ", side)
		for k in ["tags", "emotions", "parts"]:
			if options.has(k) and options[k] is String:
				options[k] = Array((options[k] as String).split(",", false))
		options.id = Importer.safe_id(str(options.get("id", path.get_file().get_basename())))
		if options.id == "":
			printerr(path.get_file(), ": 이름에 영어 소문자나 숫자가 하나는 있어야 한다. --id=이름을 붙인다")
			failed += 1
			continue
		if FileAccess.file_exists("%s/motions_src/%s.json" % [home, options.id]) or (FileAccess.file_exists("%s/motions/%s.res" % [home, options.id]) and not options.has("replace")):
			printerr("%s: 이미 있는 이름이다. --id=다른이름 이나 --replace를 붙인다" % options.id)
			failed += 1
			continue
		options.source = options.get("source", path.get_file())
		var anim := importer.convert_file(path, options)
		if anim == null:
			printerr("%s: %s" % [path.get_file(), ", ".join(importer.notes)])
			failed += 1
			continue
		anim.resource_name = options.id
		var err := Importer.save(anim, "%s/motions/%s.res" % [home, options.id])
		if err:
			printerr("저장 실패: ", error_string(err))
			failed += 1
			continue
		print("%s → motions/%s.res (%.2f초, 뼈 %d개)" % [path.get_file(), options.id, anim.length, anim.get_track_count()])
		if path.begins_with(home + "/inbox/"):
			DirAccess.make_dir_recursive_absolute(home + "/inbox/done")
			for f: String in [path, side]:
				if FileAccess.file_exists(f):
					DirAccess.rename_absolute(ProjectSettings.globalize_path(f), ProjectSettings.globalize_path(home + "/inbox/done/" + f.get_file()))
	if not Manifest.build(home):
		failed += 1
	quit(1 if failed else 0)

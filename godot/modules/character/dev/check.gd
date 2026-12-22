extends SceneTree
func _init() -> void:
	var bad := 0
	for dir: String in ["core", "tools", "tests", ""]:
		var d := "res://modules/character/" + dir
		for f in DirAccess.get_files_at(d):
			if f.ends_with(".gd"):
				var s := load(d.path_join(f)) as GDScript
				if s == null or not s.can_instantiate(): bad += 1; print("BAD ", f)
	print("bad=", bad); quit(bad)

extends SceneTree
## 모든 스크립트가 읽히는지 본다.
func _init() -> void:
	var bad := 0
	for folder: String in ["", "core/", "ui/", "tests/"]:
		for name in DirAccess.get_files_at("res://modules/diagnostics/" + folder):
			if name.ends_with(".gd"):
				var s := load("res://modules/diagnostics/" + folder + name) as Script
				if s == null or not s.can_instantiate():
					print("BAD ", folder, name)
					bad += 1
	print("compiled, bad=", bad)
	quit(bad)

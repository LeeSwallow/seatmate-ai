extends SceneTree
## 항목 폴더를 살피는 명령. 고칠 것이 있으면 1로 끝난다.
##   godot_console --headless --path modules/market/dev -s res://modules/market/schema/validate.gd -- <폴더> [<폴더> ...]
## 폴더를 적지 않으면 앱이 찾는 곳을 모두 살핀다. --user를 붙이면 사용자가 직접 넣은 폴더로 보고 더 엄하게 살핀다.

const Validator := preload("validator.gd")


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var shipped := not "--user" in args
	var folders: Array[String] = []
	for a in args:
		if not a.begins_with("--"):
			_collect(a.replace("\\", "/").rstrip("/"), folders)
	if folders.is_empty() and args.is_empty():
		for root: String in (load("res://modules/market/core/catalog.gd") as Script).new().find_folders():
			folders.append(root)
	var bad := 0
	for f in folders:
		var result := Validator.check_folder(f, shipped)
		print(Validator.describe(result))
		if not result.ok:
			bad += 1
	print("\n항목 %d개를 살폈고 고칠 것이 있는 항목은 %d개입니다." % [folders.size(), bad])
	quit(1 if bad or folders.is_empty() else 0)


func _collect(path: String, out: Array[String]) -> void:
	if FileAccess.file_exists(path.path_join(Validator.MANIFEST)):
		out.append(path)
		return
	var before := out.size()
	for sub in DirAccess.get_directories_at(path):
		_collect(path.path_join(sub), out)
	if out.size() == before and out.is_empty():
		out.append(path)

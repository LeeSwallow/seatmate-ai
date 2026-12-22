extends SceneTree
## 진짜로 죽는 앱. -- --folder=<폴더> --how=crash|cut
const Diagnostics := preload("../diagnostics.gd")
const FakeCtx := preload("fake_ctx.gd")


func _initialize() -> void:
	var folder := ""
	var how := "crash"
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--folder="):
			folder = arg.trim_prefix("--folder=")
		if arg.begins_with("--how="):
			how = arg.trim_prefix("--how=")
	var ctx := FakeCtx.make()
	ctx.settings = { diagnostics = { folder = folder, ui = false, version = "1.0.0", engine_log = folder.path_join("engine/godot.log") } }
	var diag := Diagnostics.new()
	root.add_child(diag)
	diag.setup(ctx)
	print("하린: 오늘 일기에 비밀번호 적어 뒀지?") # 엔진 기록에 대화가 섞이는 상황
	await create_timer(0.3).timeout
	if how == "crash":
		_fall()
	else:
		OS.kill(OS.get_process_id())


func _fall() -> void:
	OS.crash("비밀 일기 때문에 꺼짐")

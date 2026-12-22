extends SceneTree
## 창을 띄워 확인하는 스크립트의 바탕. 오류가 나거나 시간이 넘으면 창을 바로 닫는다. 이어받아 go()를 채운다.

const Watcher := preload("watcher.gd")
const OUT := "res://.out/"

var limit := 90.0
var _watcher := Watcher.new()


func _init() -> void:
	OS.add_logger(_watcher)
	DirAccess.make_dir_recursive_absolute(OUT)
	_start.call_deferred()


func _start() -> void:
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED # 본 앱의 프로젝트는 화면을 늘려 그린다. 시험은 창 크기 그대로 잰다
	await process_frame
	await go()
	await process_frame
	await process_frame
	quit(1 if _watcher.errors > 0 else 0)


func go() -> void:
	pass


func _process(delta: float) -> bool:
	limit -= delta
	if limit < 0.0:
		printerr("시간이 넘어 끝냅니다.")
	elif _watcher.errors > 0:
		printerr("오류가 나서 끝냅니다.")
	else:
		return false
	quit(1)
	return true


func wait(seconds: float) -> void:
	await create_timer(seconds).timeout
	await RenderingServer.frame_post_draw


func shot(name: String, after := 0.35) -> void:
	await wait(after)
	root.get_texture().get_image().save_png(OUT + "shot-%s.png" % name)


func fresh_demo() -> Node:
	for f in DirAccess.get_files_at(OUT + "store-demo"):
		DirAccess.remove_absolute(OUT + "store-demo/" + f)
	var demo: Node = load("res://modules/notes/demo.tscn").instantiate()
	root.add_child(demo)
	return demo

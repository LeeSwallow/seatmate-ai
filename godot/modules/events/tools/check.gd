extends SceneTree
## 이벤트와 미니게임이 제대로 적혔는지 검사해 한국어로 알려 준다. 고쳐야 할 것이 있으면 1로 끝난다.
##   godot --headless --path <프로젝트> -s res://modules/events/tools/check.gd
##   뒤에 -- 파일.json 을 붙이면 그 파일만 본다

const Book := preload("../core/book.gd")
const Checker := preload("../core/checker.gd")


func _initialize() -> void:
	var issues: Array[Dictionary] = []
	var count := 0
	var only := OS.get_cmdline_user_args()
	if only.size() > 0:
		for path in only:
			var c := Checker.new()
			var got := c.read(path)
			c.together(got)
			count += got.size()
			issues.append_array(c.issues)
	else:
		for place in ["campus", "office"]:
			var book := Book.new()
			book.open(place)
			count += book.events.size()
			issues.append_array(book.issues)
		var games := (get_script() as Script).resource_path.get_base_dir().path_join("../../minigames/core/registry.gd").simplify_path()
		if ResourceLoader.exists(games):
			var r: RefCounted = load(games).new()
			r.scan()
			print("미니게임 %d개" % r.games.size())
			issues.append_array(r.issues)
	var bad := 0
	var shown := {}
	for i in issues:
		var line := Checker.say(i)
		if not shown.has(line):
			shown[line] = true
			bad += int(i.level == "error")
			print(line)
	print("이벤트 %d개, 고쳐야 할 것 %d개, 확인할 것 %d개" % [count, bad, shown.size() - bad])
	quit(1 if bad else 0)

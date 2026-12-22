extends SceneTree
## 문장이 어떻게 읽히는지 손으로 보는 도구.
##   godot --headless --path dev -s res://modules/memory/tests/probe.gd -- "토익 시험 금요일이야"
const Capture := preload("../parts/capture.gd")
const When := preload("../parts/when.gd")

func _init() -> void:
	var lines := OS.get_cmdline_user_args()
	if lines.size() == 1 and FileAccess.file_exists(lines[0]):
		lines = FileAccess.get_file_as_string(lines[0]).split("\n", false)
	for line in lines:
		var got := Capture.from_chat({text = line, at = When.unix_of("2026-12-22", "10:00"), scope = "harin"})
		print("> ", line)
		for c: Dictionary in got.items:
			print("   [%s/%s/%s] %s   slot=%s value=%s when=%s about=%s %s" % [c.kind, c.get("attr", ""), c.topic, c.text, c.get("slot", ""), c.get("value", ""), c.get("when", ""), c.get("about", ""), c.get("op", "")])
		if not got.command.is_empty():
			print("   명령 ", got.command)
		if not got.blocked.is_empty():
			print("   막음 ", got.blocked)
	quit()

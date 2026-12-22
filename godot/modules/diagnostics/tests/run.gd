extends SceneTree
## godot_console --headless --path modules/diagnostics/dev -s res://modules/diagnostics/tests/run.gd [-- 이름]
## 화면에 찍히는 ERROR는 일부러 낸 것이다. 마지막 줄과 끝나는 값을 본다.

const Kit := preload("kit.gd")
const PARTS := {
	"가리기": "test_privacy.gd",
	"기록과 문제": "test_records.gd",
	"되돌리기 규칙": "test_rules.gd",
	"진짜 프로세스": "test_processes.gd",
	"저장과 갑자기 꺼짐": "test_saves.gd",
	"화면과 점검": "test_screens.gd",
}


func _initialize() -> void:
	var kit := Kit.new(self)
	var only := OS.get_cmdline_user_args()
	for title: String in PARTS:
		if only.is_empty() or title in only:
			var code := load((get_script() as Script).resource_path.get_base_dir().path_join(PARTS[title])) as Script
			if code == null or not code.can_instantiate():
				kit.enter(title)
				kit.ok("시험 파일을 읽을 수 있다", false, PARTS[title])
				continue
			var part: RefCounted = code.new()
			part.kit = kit
			for method in code.get_script_method_list():
				if str(method.name).begins_with("test_"):
					kit.enter(method.name)
					await part.call(method.name)
	kit.finish()
	print("\n통과 %d, 실패 %d" % [kit.passed, kit.failures.size()])
	for f in kit.failures:
		print("  실패: ", f)
	quit(1 if kit.failures else 0)

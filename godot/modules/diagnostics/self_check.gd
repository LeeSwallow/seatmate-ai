extends SceneTree
## 켜기 전에 확인하는 명령. 화면 없이 돌고, 문제가 있으면 0이 아닌 값으로 끝난다.
##
##   godot_console --headless --path godot -s res://modules/diagnostics/self_check.gd -- [옵션]
##     --deep             모듈을 가짜 자료로 한 번씩 열고 닫아 본다
##     --saves=<폴더>     저장 파일이 읽히는지 본다(고치지 않는다)
##     --need=llm,voice   이 서버가 켜져 있지 않으면 실패로 친다
##     --llm=<주소> --voice=<주소>
##     --json             결과를 JSON으로 찍는다
##
## 끝나는 값: 0 괜찮음, 1 실패가 있음. 스크립트를 읽지 못하면 엔진이 1로 끝낸다.
## 내보낸 앱에서는 -s를 쓸 수 없다. 본 앱의 첫 화면에서 run_in_app()을 부르면 '-- --self-check'로 같은 일을 한다.

const Checkup := preload("core/checkup.gd")
const MachineCheck := preload("core/machine_check.gd")
const EngineLogger := preload("core/engine_logger.gd")
const FakeCtx := preload("core/blank_ctx.gd")


func _initialize() -> void:
	quit(await run(root, OS.get_cmdline_user_args()))


## 본 앱의 첫 화면에서: if SelfCheck.wanted(): get_tree().quit(await SelfCheck.run(get_window(), OS.get_cmdline_user_args()))
static func wanted() -> bool:
	return "--self-check" in OS.get_cmdline_user_args()


static func run(parent: Node, args: PackedStringArray) -> int:
	var here := (Checkup as Script).resource_path.get_base_dir().get_base_dir()
	var logger := EngineLogger.new()
	OS.add_logger(logger)
	var check := Checkup.new()
	check.engine()
	check.user_folder("user://diagnostics")
	check.machine(MachineCheck.measure_now("user://"))
	check.engine_log()
	check.own_data(here)
	check.saves(_value(args, "saves"))
	if "--deep" in args:
		check.modules(here.get_base_dir(), parent, FakeCtx.make(), logger)
	else:
		check.modules(here.get_base_dir())
	var need := _value(args, "need").split(",", false)
	var table: Dictionary = Checkup._read(here.path_join("data/services.json")).services
	for id: String in table:
		var url := _value(args, id)
		await check.service(id, url if url else str(table[id].url), str(table[id].health), parent, id in need)
	OS.remove_logger(logger)
	if "--json" in args:
		print(_ascii(JSON.stringify({ ok = check.failed() == 0, failed = check.failed(), rows = check.rows })))
	else:
		for r in check.rows:
			print("%s  %s%s" % [{ &"ok": "[괜찮음]", &"warn": "[살펴볼 것]", &"fail": "[실패]" }[r.result], r.title, " — " + r.text if r.text else ""])
		print("모두 괜찮아요." if check.failed() == 0 else "실패 %d가지가 있어요." % check.failed())
	return 1 if check.failed() > 0 else 0


## Windows에서는 다른 프로그램이 받을 때 한글이 깨져 JSON까지 못 읽게 된다. 한글을 \\uXXXX로 바꿔 찍는다.
static func _ascii(text: String) -> String:
	var out := ""
	for i in text.length():
		var c := text.unicode_at(i)
		out += text[i] if c < 128 else "\\u%04x" % c if c < 0x10000 else "\\u%04x\\u%04x" % [0xD800 + ((c - 0x10000) >> 10), 0xDC00 + ((c - 0x10000) & 0x3FF)]
	return out


static func _value(args: PackedStringArray, name: String) -> String:
	for arg in args:
		if arg.begins_with("--%s=" % name):
			return arg.get_slice("=", 1) if arg.count("=") == 1 else arg.substr(name.length() + 3)
	return ""

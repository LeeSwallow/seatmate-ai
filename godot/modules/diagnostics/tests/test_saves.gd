extends RefCounted
## 깨진 저장 파일, 앱이 갑자기 꺼짐, 가볍게 열기, 망가진 모듈.

const Kit := preload("kit.gd")
const SaveGuard := preload("../core/save_guard.gd")
const SessionMark := preload("../core/session_mark.gd")
const ModuleGuard := preload("../core/module_guard.gd")

var kit: Kit


func test_save_guard() -> void:
	var where := kit.here("saves")
	kit.ok("쓰고 읽는다", SaveGuard.write(where, "tasks", { version = 1, n = 1 }) == OK and SaveGuard.read(where, "tasks").data.n == 1)
	SaveGuard.write(where, "tasks", { version = 1, n = 2 })
	kit.put(where.path_join("tasks.json"), "{\"version\":1,\"n\":")
	var got := SaveGuard.read(where, "tasks")
	kit.ok("쓰다 만 파일을 되살린다", got.from == &"bak" and got.data.n == 1, got)
	kit.ok("깨진 파일은 남겨 둔다", kit.files(where).any(func(n: String) -> bool: return n.contains(".broken-")))
	kit.ok("되살린 뒤에는 멀쩡하다", SaveGuard.read(where, "tasks").from == &"main")
	kit.put(where.path_join("tasks.json"), "")
	SaveGuard.write(where, "tasks", { version = 1, n = 3 })
	kit.ok("깨진 것이 사본을 덮지 않는다", SaveGuard.inspect(where.path_join("tasks.json.bak")) == &"ok")
	kit.ok("처음이면 빈 것", SaveGuard.read(where, "nothing").from == &"none")
	# 임시 파일 자리를 폴더가 막고 있어서 못 쓰는 경우
	DirAccess.make_dir_recursive_absolute(where.path_join("tasks.json.tmp/x"))
	kit.ok("못 쓰면 알려 주고 앞의 것은 그대로", SaveGuard.write(where, "tasks", { version = 1, n = 4 }) != OK and SaveGuard.read(where, "tasks").data.n == 3)
	# 두 번 쓰면 앞의 내용이 어디에도 남지 않는다(장기 기억의 '잊기')
	for text: String in ["우울한 날", "", ""]:
		SaveGuard.write(where, "memory", { version = 1, text = text })
	kit.ok("두 번 쓰면 잊은 것이 남지 않는다", not kit.all_files(where).contains("우울한"))


func test_restore_on_start() -> void:
	var where := kit.here("saves")
	kit.put(where.path_join("notes.json"), "깨짐 우울한")
	kit.put(where.path_join("notes.json.bak"), "{\"version\":1,\"title\":\"우울한 날\"}")
	kit.put(where.path_join("calendar.json"), "깨짐")
	kit.put(where.path_join("memory_view.json"), "깨짐 우울한 기억")
	kit.put(where.path_join("memory_view.json.bak"), "{\"version\":1}")
	var diag := kit.start({ save_folder = where })
	kit.ok("켤 때 되살린다", "SAVE.RESTORED" in kit.codes(diag) and SaveGuard.inspect(where.path_join("notes.json")) == &"ok", kit.codes(diag))
	kit.ok("못 살린 것도 알린다", kit.find(diag, "SAVE.LOST").get("module") == "calendar" and diag.health.saves == &"lost" and diag.overall() == &"care")
	kit.ok("다른 모듈에 알린다", kit.sent(diag, &"save.restored").any(func(d: Dictionary) -> bool: return d.id == "notes" and d.from == &"bak"))
	diag._ctx.bus.publish(&"memory.forgotten", { ids = [1] })
	kit.ok("잊으면 깨진 사본도 지운다", not kit.files(where).any(func(n: String) -> bool: return n.begins_with("memory_view.broken")), kit.files(where))
	kit.ok("다른 모듈의 깨진 사본은 둔다", kit.files(where).any(func(n: String) -> bool: return n.begins_with("notes.broken")), kit.files(where))
	diag._ctx.bus.publish(&"save.failed", { module = "tasks", id = "tasks", text = "우울한" })
	kit.ok("저장 실패를 적는다", kit.find(diag, "SAVE.WRITE_FAILED").get("module") == "tasks")
	await kit.stop(diag)
	kit.ok("저장 내용이 기록에 없다", kit.leaks(kit.all_files(kit.here("logs"))).is_empty())


## 앱을 진짜로 하나 켜서 죽인다.
func _run_child(folder: String, how: String) -> String:
	var log := folder.path_join("engine/godot2026-12-22T16.00.00.log")
	DirAccess.make_dir_recursive_absolute(log.get_base_dir())
	OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--log-file", log, "-s", "res://modules/diagnostics/tests/crash_child.gd", "--", "--folder=" + folder, "--how=" + how])
	return log


func test_crash() -> void:
	var folder := kit.here("crash")
	var log := _run_child(folder, "crash")
	kit.ok("(확인) 엔진 기록에는 대화가 남아 있다", FileAccess.get_file_as_string(log).contains("비밀번호"))
	var settings := { folder = folder, engine_log = folder.path_join("engine/godot.log") }
	var diag := kit.start(settings, Kit.FakeCtx.make())
	var p := kit.find(diag, "APP.CRASHED")
	kit.ok("갑자기 꺼진 것을 안다", not p.is_empty(), kit.codes(diag))
	kit.ok("어디서 죽었는지 안다", p.get("where") == "res://modules/diagnostics/tests/crash_child.gd:_fall" and p.sample.line > 0, p)
	kit.ok("대화가 섞인 엔진 기록을 지운다", not FileAccess.file_exists(log))
	await kit.stop(diag)
	kit.ok("남은 기록에 대화가 없다", kit.leaks(kit.all_files(folder)).is_empty(), kit.leaks(kit.all_files(folder)))
	diag = kit.start(settings, Kit.FakeCtx.make())
	kit.ok("제대로 끄면 다시 말하지 않는다", not "APP.CRASHED" in kit.codes(diag) and not "APP.CUT_OFF" in kit.codes(diag), kit.codes(diag))
	await kit.stop(diag)

	folder = kit.here("cut")
	_run_child(folder, "cut")
	diag = kit.start({ folder = folder, engine_log = folder.path_join("engine/godot.log") }, Kit.FakeCtx.make())
	kit.ok("강제로 끈 것은 따로 부른다", "APP.CUT_OFF" in kit.codes(diag) and not "APP.CRASHED" in kit.codes(diag), kit.codes(diag))
	await kit.stop(diag)


func test_safe_mode() -> void:
	for i in 3:
		var mark := SessionMark.new()
		mark.begin(kit.here("session"), "1.0.0", 1000.0 + i * 1000)
		mark.beat(1010.0 + i * 1000) # 10초 만에 죽었다. finish를 부르지 않는다
	var diag := kit.start({ services = { llm = { url = "http://127.0.0.1:18601", probe_timeout = 0.3 } } })
	kit.ok("세 번 이어서 죽으면 가볍게 연다", diag.safe_mode and "APP.SAFE_MODE" in kit.codes(diag) and diag.overall() == &"safe")
	kit.ok("여는 동안에는 알리지 않는다(아직 듣는 모듈이 없다)", kit.sent(diag, &"diagnostics.safe_mode").is_empty())
	await kit.until(func() -> bool: return not kit.sent(diag, &"diagnostics.safe_mode").is_empty(), 2)
	kit.ok("모두 열린 뒤에 한 번 알린다", kit.sent(diag, &"diagnostics.safe_mode") == [{ on = true }])
	diag._ctx.bus.publish(&"service.wanted", { service = "llm", on = true })
	kit.ok("AI를 저절로 켜지 않는다", diag.hosts.llm.watch.state == &"off" and diag.instead.get("llm") == "scripted")
	diag._ctx.bus.publish(&"diagnostics.retry", { service = "llm" })
	kit.ok("사람이 누르면 켠다", diag.hosts.llm.watch.state == &"starting")
	await kit.stop(diag)
	diag = kit.start()
	kit.ok("한 번 제대로 끄면 평소로", not diag.safe_mode)
	await kit.stop(diag)
	var long := SessionMark.new()
	long.begin(kit.here("long"), "1", 0.0)
	long.beat(500.0)
	kit.ok("오래 쓰다 죽은 것은 세지 않는다", SessionMark.new().begin(kit.here("long"), "1", 900.0).streak == 0)


func test_broken_modules() -> void:
	var where := kit.here("modules")
	var info := '{"id":"%s","version":"1.0.0","entry":"main.gd"}'
	var body := "extends Node\nfunc setup(_ctx: Dictionary) -> void:\n\t%s\nfunc teardown() -> void:\n\tpass\n"
	kit.put(where.path_join("fine/module.json"), info % "fine")
	kit.put(where.path_join("fine/main.gd"), body % "pass")
	kit.put(where.path_join("trips/module.json"), info % "trips")
	kit.put(where.path_join("trips/main.gd"), body % "var d := {}\n\tprint(d[\"우울한 날\"])")
	kit.put(where.path_join("typo/module.json"), info % "typo")
	kit.put(where.path_join("typo/main.gd"), "extends Node\nfunc setup(:\n")
	kit.put(where.path_join("nojson/module.json"), "{깨짐")
	kit.put(where.path_join("shape/module.json"), info % "shape")
	kit.put(where.path_join("shape/main.gd"), "extends Node\n")
	var diag := kit.start()
	var opened := {}
	for folder in ModuleGuard.list(where):
		var r := ModuleGuard.open(folder, diag._ctx, diag.logger, kit.tree.root)
		opened[folder.get_file()] = r
		if r.node == null:
			diag._ctx.bus.publish(&"module.failed", { module = folder.get_file(), stage = r.stage })
	kit.ok("멀쩡한 모듈은 열린다", opened.fine.node != null)
	kit.ok("여는 중에 넘어진 모듈은 닫는다", opened.trips.node == null and opened.trips.stage == &"setup", opened.trips)
	kit.ok("깨진 스크립트", opened.typo.node == null and opened.typo.stage == &"script", opened.typo)
	kit.ok("깨진 목록 파일", opened.nojson.stage == &"info")
	kit.ok("모양이 다른 모듈", opened.shape.stage == &"shape", opened.shape)
	kit.ok("문제로 적는다", kit.codes(diag).count("MODULE.SETUP_FAILED") == 1 and kit.codes(diag).count("MODULE.BROKEN") == 3, kit.codes(diag))
	if opened.fine.node:
		opened.fine.node.free()
	await kit.stop(diag)
	kit.ok("새지 않는다", kit.leaks(kit.all_files(kit.here("logs"))).is_empty())

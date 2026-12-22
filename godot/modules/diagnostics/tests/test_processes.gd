extends RefCounted
## 진짜 프로세스를 켜서 죽이고, 멈추게 하고, 되돌아오는지 본다. fake_server.gd가 서버 흉내를 낸다.

const Kit := preload("kit.gd")
const Host := preload("../core/service_host.gd")

var kit: Kit


func _server(port: int, mode: String, more: PackedStringArray = []) -> Dictionary:
	return {
		url = "http://127.0.0.1:%d" % port, command = OS.get_executable_path(), probe_timeout = 0.6,
		args = Array(PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"), "-s", "res://modules/diagnostics/tests/fake_server.gd", "--", "--port=%d" % port, "--mode=" + mode]) + more),
		probe_every = 0.3, probe_starting = 0.2, fails_allowed = 2, start_limit = 15.0, backoff = [0.3, 0.5, 0.7], probe_gave_up = 1.0,
	}


func test_crash_and_restart() -> void:
	var diag := kit.start({ services = { llm = _server(18571, "crash", ["--after=0.6", "--once=" + kit.here("once")]) } })
	var llm: Host = diag.hosts.llm
	diag._ctx.bus.publish(&"service.wanted", { service = "llm", on = true })
	kit.ok("켜진다", await kit.until(func() -> bool: return llm.watch.state == &"ok", 12), llm.watch.state)
	var first := llm.pid
	kit.ok("죽으면 준비된 대사로 바꾼다", await kit.until(func() -> bool: return diag.instead.get("llm") == "scripted", 6), diag.instead)
	kit.ok("다시 켜서 되돌린다", await kit.until(func() -> bool: return llm.watch.state == &"ok" and llm.pid != first, 12), llm.watch.state)
	kit.ok("평소로 돌아왔다고 알린다", kit.sent(diag, &"diagnostics.fallback").back() == { service = "llm", mode = "normal" }, kit.sent(diag, &"diagnostics.fallback"))
	kit.ok("한 번만 다시 켰다", llm.watch.attempts.size() == 1, llm.watch.attempts)
	kit.ok("스스로 되돌린 횟수가 남는다", kit.find(diag, "LLM.EXITED").get("recovered") == 1, kit.find(diag, "LLM.EXITED"))
	var pid := llm.pid
	diag._ctx.bus.publish(&"service.wanted", { service = "llm", on = false })
	kit.ok("끄면 프로세스가 사라진다", await kit.until(func() -> bool: return not OS.is_process_running(pid), 6))
	await kit.stop(diag)
	var kept := kit.all_files(kit.here("logs")) + JSON.stringify(diag.book.to_data())
	kit.ok("서버가 찍은 대화가 기록에 없다", kit.leaks(kept).is_empty(), kit.leaks(kept))


func test_hang() -> void:
	var diag := kit.start({ services = { voice = _server(18572, "hang", ["--after=0.8"]) } })
	var voice: Host = diag.hosts.voice
	diag.want_service("voice", true)
	await kit.until(func() -> bool: return voice.watch.state == &"ok", 12)
	var hung := voice.pid
	kit.ok("멈춘 것을 알아챈다", await kit.until(func() -> bool: return "VOICE.NO_ANSWER" in kit.codes(diag), 10), kit.codes(diag))
	kit.ok("소리 대신 글자로", diag.instead.get("voice") == "silent")
	kit.ok("멈춘 프로세스를 끈다", await kit.until(func() -> bool: return not OS.is_process_running(hung), 6))
	kit.ok("정한 만큼만 다시 켠다", await kit.until(func() -> bool: return voice.watch.state == &"gave_up", 40) and voice.watch.attempts.size() == 3, [voice.watch.state, voice.watch.attempts.size()])
	await kit.stop(diag)


func test_out_of_memory() -> void:
	var options := _server(18573, "oom")
	options.args_low = options.args + ["--low"]
	var diag := kit.start({ services = { llm = options } })
	var llm: Host = diag.hosts.llm
	diag.want_service("llm", true)
	kit.ok("메모리 부족을 알아본다", await kit.until(func() -> bool: return llm.watch.state == &"gave_up", 20) and "LLM.MEMORY" in kit.codes(diag), kit.codes(diag))
	kit.ok("작게 한 번만 더 켠다", llm.watch.attempts.size() == 1 and llm.watch.low_memory)
	await kit.stop(diag)


func test_port_taken() -> void:
	var other := TCPServer.new()
	other.listen(18574, "127.0.0.1")
	var diag := kit.start({ services = { llm = _server(18574, "ok") } })
	diag.want_service("llm", true)
	kit.ok("자리가 겹친 것을 알아본다", await kit.until(func() -> bool: return "LLM.PORT" in kit.codes(diag), 20) and diag.hosts.llm.watch.state == &"gave_up", kit.codes(diag))
	other.stop()
	await kit.stop(diag)


func test_already_running() -> void:
	var outside := _server(18575, "ok")
	var pid := OS.create_process(outside.command, outside.args)
	await kit.wait(2.0)
	var diag := kit.start({ services = { llm = outside } })
	diag.want_service("llm", true)
	await kit.until(func() -> bool: return diag.hosts.llm.watch.state == &"ok", 6)
	kit.ok("켜져 있는 것을 쓴다", diag.hosts.llm.adopted and diag.hosts.llm.pid == 0)
	await kit.stop(diag)
	kit.ok("우리가 켜지 않은 것은 끄지 않는다", OS.is_process_running(pid))
	OS.kill(pid)


func test_refuse_to_start() -> void:
	var diag := kit.start({ services = {
		llm = { url = "http://127.0.0.1:18576", command = OS.get_executable_path(), args = ["-m", "x.gguf", "--log-prompts-dir", "c:/x"], probe_timeout = 0.5 },
		voice = { url = "http://127.0.0.1:18577", command = "C:/none/none.exe", probe_timeout = 0.5 },
	} })
	diag.want_service("llm", true)
	diag.want_service("voice", true)
	await kit.until(func() -> bool: return "LLM.LEAKY" in kit.codes(diag) and "VOICE.NO_PROGRAM" in kit.codes(diag), 8)
	kit.ok("대화를 남기는 옵션으로는 켜지 않는다", "LLM.LEAKY" in kit.codes(diag) and diag.hosts.llm.pid == 0, kit.codes(diag))
	kit.ok("프로그램이 없으면 바로 알린다", "VOICE.NO_PROGRAM" in kit.codes(diag) and diag.hosts.voice.watch.state == &"gave_up", kit.codes(diag))
	kit.ok("한눈에 보는 상태가 바뀐다", diag.overall() == &"partly")
	await kit.stop(diag)


## 켜는 명령을 모르면 직접 켜지 않고 소식으로 부탁한다.
func test_ask_by_bus() -> void:
	var diag := kit.start()
	var bus: Object = diag._ctx.bus
	bus.publish(&"service.configured", { service = "llm", url = "http://127.0.0.1:18578", probe_timeout = 0.4, probe_starting = 0.2 })
	bus.publish(&"service.wanted", { service = "llm" })
	kit.ok("켜 달라고 부탁한다", await kit.until(func() -> bool: return kit.sent(diag, &"diagnostics.restart_service").size() == 1, 5), kit.sent(diag, &"diagnostics.restart_service"))
	bus.publish(&"service.used", { service = "llm", ok = true, first_ms = 420, total_ms = 1800, text = "우울한 대답" })
	bus.publish(&"service.used", { service = "llm", ok = false, reason = "slow", total_ms = 11000 })
	kit.ok("걸린 시간을 안다", diag.latency.llm.first_ms == 420.0 and "LLM.BAD_REPLY" in kit.codes(diag))
	await kit.stop(diag)


## 앱이 갑자기 꺼지면 서버만 남아 그래픽 메모리를 붙잡는다.
func test_orphans() -> void:
	var left := OS.create_process(OS.get_executable_path(), _server(18581, "ok").args)
	await kit.wait(1.0)
	kit.ok("이름이 다르면 끄지 않는다", Host.end_orphans([{ pid = left, exe = "llama-server.exe" }]) == 0 and OS.is_process_running(left))
	kit.ok("지난번에 남은 우리 서버를 끈다", Host.end_orphans([{ pid = left, exe = OS.get_executable_path().get_file() }]) == 1)
	kit.ok("정말 꺼졌다", await kit.until(func() -> bool: return not OS.is_process_running(left), 5))
	kit.ok("이상한 자료는 지나간다", Host.end_orphans([null, 3, {}, { pid = 4, exe = "" }, { pid = -5, exe = "x" }]) == 0)

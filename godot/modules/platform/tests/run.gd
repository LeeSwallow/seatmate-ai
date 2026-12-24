extends SceneTree
## 플랫폼 시험. 하나라도 틀리면 1로 끝난다. 다른 OS의 어댑터도 여기서 글을 읽는 부분까지는 확인한다.

const Platform := preload("../platform.gd")
const Module := preload("../platform_module.gd")
const Base := preload("../core/adapter.gd")
const UnixProcess := preload("../core/unix_process.gd")
const Nvidia := preload("../core/gpu/nvidia.gd")
const Counters := preload("../core/gpu/windows_counters.gd")
const Drm := preload("../core/gpu/linux_drm.gd")
const Windows := preload("../adapters/windows.gd")
const Mac := preload("../adapters/macos.gd")

const VM_STAT := """Mach Virtual Memory Statistics: (page size of 16384 bytes)
Pages free:                                     7839.
Pages active:                                 213623.
Pages inactive:                               212818.
Pages speculative:                               416.
Pages purgeable:                                 628.
"""
const IOREG := '"PerformanceStatistics" = {"In use system memory (driver)"=0,"Alloc system memory"=5557911552,"In use system memory"=751353856,"Device Utilization %"=39}'

var _bad := 0
var _count := 0


func ok(yes: bool, what: String) -> void:
	_count += 1
	if not yes:
		_bad += 1
		printerr("  틀림: ", what)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_contract()
	_picking()
	_reading()
	_keys()
	_secrets()
	_real_machine()
	await _real_process()
	print("플랫폼 시험 %d개 중 %d개 틀림" % [_count, _bad])
	quit(1 if _bad else 0)


# 모든 어댑터가 약속한 함수를 다 받는다. 이름을 잘못 적은 함수는 기본 어댑터에 없으므로 드러난다
func _contract() -> void:
	var promised := {}
	for m in Base.new().get_method_list():
		promised[m.name] = m.args.size()
	for os: String in Platform.ADAPTERS:
		var adapter: Base = Platform.pick(os)
		ok(adapter.id() != &"unknown", os + " 이름")
		for m in adapter.get_script().get_script_method_list():
			var helper: bool = m.flags & METHOD_FLAG_STATIC != 0
			ok(helper or promised.has(m.name), "%s에만 있는 함수: %s" % [os, m.name])
			ok(helper or promised.get(m.name, -1) == m.args.size(), "%s %s의 인자 수" % [os, m.name])
	var module := Module.new()
	module.setup({})
	module.teardown()
	module.free()


func _picking() -> void:
	ok(Platform.pick("macOS").id() == &"macos" and Platform.pick("Windows").id() == &"windows", "OS 이름으로 고른다")
	var none := Platform.pick("BeOS")
	ok(none.id() == &"unknown" and not none.can(Platform.SERVERS) and none.gpu().is_empty() and not none.reveal("user://"), "모르는 OS에서는 못 한다고 답하고 멈추지 않는다")
	none.end_tree(1)
	ok(none.program_of(1) == "", "모르는 OS에서는 프로세스를 건드리지 않는다")
	var phone := Platform.pick("Android")
	ok(phone.touch_first() and not phone.can(Platform.SERVERS), "Android는 손가락이 먼저이고 서버를 켜지 못한다")
	ok(phone.render_height() > 0 and phone.quality() == &"low" and phone.ui_scale(420, 1.0) == 1.7 and phone.ui_scale(280, 1.48) == 1.0, "Android는 무거운 효과를 끈다")
	Platform.pretend(phone)
	ok(Platform.here() == phone, "시험에서 다른 OS인 척한다")
	Platform.pretend(null)
	ok(Platform.here().id() == Platform.pick(OS.get_name()).id(), "다시 진짜 OS를 본다")


func _reading() -> void:
	ok(Windows.name_in("\"llama-server.exe\",\"1234\",\"Console\"") == "llama-server.exe", "tasklist에서 이름을 읽는다")
	ok(Windows.name_in("정보: 조건에 맞는 작업이 없습니다.") == "" and Windows.name_in("") == "", "없는 번호는 빈 이름")
	ok(Mac.read_free(VM_STAT) == (7839 + 212818 + 416 + 628) * 16384 / 1048576, "vm_stat에서 쓸 수 있는 메모리를 읽는다")
	ok(Mac.read_free("모르는 글") == -1, "모르는 글은 -1")
	var gpu := Mac.read_gpu(IOREG, 16384, 3000)
	ok(gpu.get("gpu_used_mb") == 716 and gpu.get("gpu_busy") == 39, "ioreg에서 괄호가 붙은 비슷한 이름과 헷갈리지 않는다")
	ok(gpu.get("gpu_free_mb") == 3000, "남은 그래픽 메모리는 실제로 빈 메모리를 넘지 않는다")
	ok(Mac.read_gpu("", 16384, 3000).is_empty() and Mac.read_gpu(IOREG, 0, 0).is_empty(), "읽지 못하면 비어 있다")
	_graphics()
	var tree := UnixProcess.children_in("  10     1\n  11    10\n  12    11\n  13     1\n글자 줄\n")
	ok(UnixProcess.family(10, tree) == ([10, 11, 12] as Array[int]), "자손을 모두 찾고 남의 것은 넣지 않는다")
	ok(UnixProcess.family(5, { 5: [6], 6: [5] }) == ([5, 6] as Array[int]), "번호가 돌고 돌아도 멈춘다")


# NVIDIA가 아닌 그래픽도 잰다. 숫자는 바이트로 온다
func _graphics() -> void:
	ok(Nvidia.read("9500, 16303, 41\r\n").get("gpu_free_mb") == 6803 and Nvidia.read("[N/A], [N/A], 3").is_empty(), "nvidia-smi를 읽는다")
	ok(not Nvidia.read("100, 200, [N/A]").has("gpu_busy"), "모르는 칸은 0이 아니라 비워 둔다")
	var gb := 1073741824
	ok(Counters.read("%d,%d,%d,37\r\n" % [3 * gb, 16 * gb, gb], false, 32768, 20000) == { gpu_used_mb = 3072, gpu_total_mb = 16384, gpu_free_mb = 13312, gpu_busy = 37 }, "Windows의 Radeon과 Arc")
	ok(Counters.read("%d,%d,%d,5" % [gb / 8, gb / 8, gb], true, 16384, 6000) == { gpu_used_mb = 1152, gpu_total_mb = 8192, gpu_free_mb = 6000, gpu_busy = 5 }, "Windows의 내장 그래픽은 컴퓨터 메모리로 셈한다")
	ok(Counters.read("-1,0,-1,-1", false, 16384, 6000).is_empty() and Counters.read("", false, 16384, 6000).is_empty(), "카운터가 없으면 모르는 것")
	var two := "%d,%d,%d,2\n%d,%d,0,80\n" % [gb / 4, gb / 2, gb / 4, 2 * gb, 12 * gb]
	ok(Drm.read(two, false, 32768, 20000) == { gpu_used_mb = 2048, gpu_total_mb = 12288, gpu_free_mb = 10240, gpu_busy = 80 }, "Linux의 Radeon. 둘이면 큰 카드")
	ok(Drm.read(two, true, 32768, 20000).get("gpu_used_mb") == 512, "Linux의 AMD 내장 그래픽")
	var intel := Drm.read("", true, 16384, 5000)
	ok(intel.get("gpu_free_mb") == 5000 and not intel.has("gpu_used_mb"), "Linux의 Intel 내장 그래픽은 남은 양만 안다")
	ok(Drm.read("", false, 16384, 5000).is_empty(), "모르는 카드는 비어 있다")
	var radeon_mac := Mac.read_gpu('{"vramUsedBytes"=%d,"vramFreeBytes"=%d,"In use system memory"=1,"Device Utilization %%"=7}' % [gb, 3 * gb], 32768, 9000)
	ok(radeon_mac == { gpu_used_mb = 1024, gpu_total_mb = 4096, gpu_free_mb = 3072, gpu_busy = 7 }, "Radeon이 달린 Intel Mac")


func _keys() -> void:
	var ev := InputEventKey.new()
	for os: String in Platform.ADAPTERS:
		var adapter := Platform.pick(os)
		ev.ctrl_pressed = false
		ev.meta_pressed = false
		ok(not adapter.command_held(ev), os + "에서 아무것도 안 누름")
		adapter.hold_command(ev)
		ok(adapter.command_held(ev) and ev.meta_pressed == (os == "macOS"), os + "의 기본 글쇠")
		adapter.hold_command(ev, false)
		ok(not adapter.command_held(ev), os + "에서 뗀다")
	ok(Platform.pick("macOS").key_text("실행 취소 (Ctrl+Z)") == "실행 취소 (Cmd+Z)" and Platform.pick("Windows").key_text("Ctrl+Z") == "Ctrl+Z", "안내도 그 OS의 글쇠로 적는다")


func _secrets() -> void:
	var path := "user://test_secrets.cfg"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	ok(Platform.Secrets.recall("a", path) == "", "없으면 빈 글")
	ok(Platform.Secrets.keep("a", "아무도-모르는-값", path) and Platform.Secrets.keep("b", "둘", path), "적는다")
	ok(Platform.Secrets.recall("a", path) == "아무도-모르는-값" and Platform.Secrets.recall("b", path) == "둘", "다시 읽는다")
	ok(not "아무도-모르는-값".to_utf8_buffer().hex_encode() in FileAccess.get_file_as_bytes(path).hex_encode(), "파일에 그대로 적히지 않는다")
	Platform.Secrets.keep("a", "", path)
	ok(Platform.Secrets.recall("a", path) == "" and Platform.Secrets.recall("b", path) == "둘", "하나만 지운다")
	var broken := FileAccess.open(path, FileAccess.WRITE)
	broken.store_string("깨진 파일")
	broken.close()
	ok(Platform.Secrets.recall("b", path) == "" and Platform.Secrets.keep("b", "새로", path) and Platform.Secrets.recall("b", path) == "새로", "깨진 파일이면 새로 쓴다")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _real_machine() -> void:
	var here := Platform.here()
	ok(here.ram_free_mb() > 0, "이 컴퓨터의 빈 메모리를 잰다")
	if here.id() == &"macos":
		var gpu := here.gpu()
		ok(gpu.get("gpu_total_mb", 0) > 0 and gpu.gpu_free_mb >= 0, "이 Mac의 그래픽 메모리를 잰다: %s" % gpu)
	ok(not here.reveal("user://없는-폴더"), "없는 폴더는 열지 않는다")


# 셸이 켠 자식까지 함께 끝나는지 진짜 프로세스로 본다
func _real_process() -> void:
	var here := Platform.here()
	if here.id() not in [&"macos", &"linux"]:
		return
	var pid := OS.create_process("/bin/sh", ["-c", "sleep 47 & sleep 47; true"])
	var kids: Array = []
	for i in 40:
		await create_timer(0.05).timeout
		kids = _children(pid)
		if kids.size() == 2:
			break
	ok(kids.size() == 2, "자식 둘을 켰다: %s" % [kids])
	ok(here.program_of(pid) != "" and here.program_of(kids[0] if kids else 0) == "sleep", "번호로 프로그램 이름을 안다")
	here.end_tree(pid)
	var left := 99
	for i in 40:
		await create_timer(0.05).timeout
		left = kids.filter(func(k: int) -> bool: return here.program_of(k) == "sleep").size()
		if left == 0 and not OS.is_process_running(pid):
			break
	ok(left == 0 and not OS.is_process_running(pid), "자식까지 끝났다")
	ok(here.program_of(-1) == "" and here.program_of(0) == "", "이상한 번호")
	here.end_tree(0)
	here.end_tree(-1)


func _children(pid: int) -> Array:
	var out: Array = []
	OS.execute("/bin/ps", ["-axo", "pid=,ppid="], out)
	return UnixProcess.children_in(str(out[0])).get(pid, [])

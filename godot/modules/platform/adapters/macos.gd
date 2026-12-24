extends "../core/adapter.gd"
## Apple 칩은 그래픽과 프로그램이 메모리 하나를 나눠 쓴다. 그래서 그래픽 메모리도 남은 메모리로 셈한다.

const Gpu := preload("../core/gpu/gpu.gd")
const UnixProcess := preload("../core/unix_process.gd")

## 그래픽이 쓸 수 있는 몫. 메모리가 36GB를 넘는 Mac은 더 많이 내준다
const SHARE := 0.67
const BIG_SHARE := 0.75
const BIG_MB := 36 * 1024


func id() -> StringName:
	return &"macos"


func can(what: StringName) -> bool:
	return what in [SERVERS, FOLDERS, GPU_MEMORY]


func program_of(pid: int) -> String:
	var out: Array = []
	if pid <= 0 or OS.execute("/bin/ps", ["-p", str(pid), "-o", "comm="], out) != 0:
		return ""
	return str(out[0]).strip_edges().get_file()


func end_tree(pid: int, _wait := false) -> void:
	UnixProcess.end_tree(pid)


func gpu() -> Dictionary:
	var out: Array = []
	if OS.execute("/usr/sbin/ioreg", ["-r", "-d", "1", "-w", "0", "-c", "IOAccelerator"], out) != 0:
		return {}
	return read_gpu(str(out[0]), Gpu.physical_mb(), ram_free_mb())


## ioreg의 글에서 쓰는 양을 찾는다. Intel Mac의 Radeon처럼 전용 메모리가 있으면 카드로 셈한다
static func read_gpu(text: String, physical_mb: int, free_mb: int) -> Dictionary:
	var busy := _number(text, "Device Utilization %")
	var vram_used := _number(text, "vramUsedBytes")
	var vram_free := _number(text, "vramFreeBytes")
	if vram_used >= 0 and vram_free >= 0 and vram_used + vram_free > 0:
		return Gpu.card(vram_used / 1048576, (vram_used + vram_free) / 1048576, busy)
	var used := _number(text, "In use system memory")
	if used < 0:
		return {}
	return Gpu.shared(used / 1048576, physical_mb, free_mb, busy, BIG_SHARE if physical_mb > BIG_MB else SHARE)


static func _number(text: String, name: String) -> int:
	var m := RegEx.create_from_string("\"%s\"\\s*=\\s*(\\d+)" % name).search(text)
	return m.get_string(1).to_int() if m else -1


## Godot은 완전히 빈 쪽만 센다. macOS는 빈 메모리를 파일 캐시로 채워 두므로, 바로 돌려받을 수 있는 것까지 더한다
func ram_free_mb() -> int:
	var out: Array = []
	if OS.execute("/usr/bin/vm_stat", [], out) != 0:
		return super()
	return read_free(str(out[0]))


static func read_free(text: String) -> int:
	var page := RegEx.create_from_string("page size of (\\d+) bytes").search(text)
	if page == null:
		return -1
	var pages := 0
	for name: String in ["Pages free", "Pages inactive", "Pages speculative", "Pages purgeable"]:
		var m := RegEx.create_from_string(name + ":\\s+(\\d+)").search(text)
		pages += m.get_string(1).to_int() if m else 0
	return pages * page.get_string(1).to_int() / 1048576


## Ctrl+화살표는 macOS가 화면을 바꾸는 데 쓰고, Ctrl+휠은 화면을 키운다. 앱의 단축키는 ⌘다
func command_held(event: InputEventWithModifiers) -> bool:
	return event.meta_pressed


func hold_command(event: InputEventWithModifiers, on := true) -> void:
	event.meta_pressed = on


func key_text(text: String) -> String:
	return text.replace("Ctrl", "Cmd").replace("Enter", "Return")


## Retina 화면의 화소를 모두 그리면 방이 무거워진다. 글자와 태블릿은 이 제한을 받지 않는다
func render_height() -> int:
	return 1440

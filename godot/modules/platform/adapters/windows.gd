extends "../core/adapter.gd"

const Nvidia := preload("../core/gpu/nvidia.gd")
const Counters := preload("../core/gpu/windows_counters.gd")


func id() -> StringName:
	return &"windows"


func can(what: StringName) -> bool:
	return what in [SERVERS, FOLDERS, GPU_MEMORY]


func program_of(pid: int) -> String:
	if pid <= 0:
		return ""
	var out: Array = []
	OS.execute("tasklist", ["/FI", "PID eq %d" % pid, "/FO", "CSV", "/NH"], out)
	return name_in(str(out[0]) if out else "")


## tasklist의 CSV 첫 칸. 없는 번호면 따옴표 없는 안내 글이 온다
static func name_in(text: String) -> String:
	var first := text.strip_edges()
	return first.get_slice("\"", 1) if first.begins_with("\"") else ""


func end_tree(pid: int, wait := false) -> void:
	if pid <= 0:
		return
	var args := ["/PID", str(pid), "/T", "/F"]
	if wait:
		OS.execute("taskkill", args)
	else:
		OS.create_process("taskkill", args)


func gpu() -> Dictionary:
	var fast := Nvidia.measure()
	return fast if fast else Counters.measure(ram_free_mb())


func private_variables() -> PackedStringArray:
	return ["USERPROFILE", "HOME", "HOMEPATH", "APPDATA", "LOCALAPPDATA", "OneDrive", "USERNAME", "USER", "LOGNAME", "COMPUTERNAME", "HOSTNAME"]

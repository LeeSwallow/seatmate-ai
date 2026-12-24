extends "../core/adapter.gd"

const Nvidia := preload("../core/gpu/nvidia.gd")
const Drm := preload("../core/gpu/linux_drm.gd")
const UnixProcess := preload("../core/unix_process.gd")


func id() -> StringName:
	return &"linux"


func can(what: StringName) -> bool:
	return what in [SERVERS, FOLDERS, GPU_MEMORY]


## ps의 이름은 15글자에서 잘리므로 실행 파일의 자리를 직접 읽는다
func program_of(pid: int) -> String:
	var out: Array = []
	if pid <= 0 or OS.execute("readlink", ["/proc/%d/exe" % pid], out) != 0:
		return ""
	return str(out[0]).strip_edges().trim_suffix(" (deleted)").get_file()


func end_tree(pid: int, _wait := false) -> void:
	UnixProcess.end_tree(pid)


func gpu() -> Dictionary:
	var fast := Nvidia.measure()
	return fast if fast else Drm.measure(ram_free_mb())

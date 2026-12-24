extends RefCounted
## 그래픽 메모리와 저장 공간을 잰다. 재는 일은 다른 스레드에서 하고, 판단은 judge() 한 곳에서 한다.

const Platform := preload("../../platform/platform.gd")

const LIMITS := {
	gpu_low_mb = 900, # 이보다 적게 남으면 캐시를 비워 달라고 한다
	gpu_full_mb = 350,
	disk_low_mb = 1024,
	disk_full_mb = 150,
}

var last: Dictionary = {} # { gpu_used_mb, gpu_total_mb, gpu_free_mb, gpu_busy, disk_free_mb, ram_free_mb }
var measure := Callable(measure_now) # 시험할 때 바꾼다

var _task := -1
var _made: Dictionary = {}


## 재기 시작한다. 끝나면 poll()이 결과를 준다.
func start(folder: String) -> void:
	if _task < 0:
		_task = WorkerThreadPool.add_task(func() -> void: _made = measure.call(folder), false, "machine_check")


func poll() -> Dictionary:
	if _task < 0 or not WorkerThreadPool.is_task_completed(_task):
		return {}
	WorkerThreadPool.wait_for_task_completion(_task)
	_task = -1
	last = _made
	return last


func finish() -> void:
	if _task >= 0:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1


static func measure_now(folder: String) -> Dictionary:
	var out := { ram_free_mb = Platform.here().ram_free_mb() }
	var dir := DirAccess.open(folder)
	if dir:
		out.disk_free_mb = dir.get_space_left() / 1048576
	# 다른 프로그램(LLM, 음성)이 쓰는 것까지 본다. 재는 법은 OS마다 다르고, 잴 수 없으면 비어 있다
	out.merge(Platform.here().gpu())
	return out


## 잰 값으로 무엇이 모자란지 정한다. { gpu: "ok|low|full|unknown", disk: ... }
static func judge(sample: Dictionary, limits: Dictionary = LIMITS) -> Dictionary:
	var out := {}
	for name: String in ["gpu", "disk"]:
		var free: Variant = sample.get(name + "_free_mb")
		if free == null:
			out[name] = &"unknown"
		elif free < limits[name + "_full_mb"]:
			out[name] = &"full"
		elif free < limits[name + "_low_mb"]:
			out[name] = &"low"
		else:
			out[name] = &"ok"
	return out

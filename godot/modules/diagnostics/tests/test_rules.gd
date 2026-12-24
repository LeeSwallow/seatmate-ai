extends RefCounted
## 다시 켜기 규칙, 그래픽 메모리, 화면 속도. 시간을 흉내 내서 하루치를 금방 돌린다.

const Kit := preload("kit.gd")
const Watch := preload("../core/service_watch.gd")
const MachineCheck := preload("../core/machine_check.gd")
const Nvidia := preload("../../platform/core/gpu/nvidia.gd")
const FrameWatch := preload("../core/frame_watch.gd")
const LogBook := preload("../core/log_book.gd")

var kit: Kit


## 서버 흉내. answer는 물었을 때의 답, dies는 켠 뒤 몇 초에 죽는지(음수면 안 죽음)
func _play(watch: Watch, seconds: float, answer: Callable, dies := -1.0, why := &"exited", from := 0.0) -> Dictionary:
	var out := { starts = 0, problems = [], stops = 0, fallback = null, recovered = 0 }
	var t := from
	var died_at := INF
	while t < from + seconds:
		for job in watch.tick(t):
			match job.do:
				"probe": watch.answered(answer.call(t), 5.0, t)
				"start":
					out.starts += 1
					if dies >= 0.0:
						died_at = t + dies
				"stop": out.stops += 1
				"problem": out.problems.append(job)
				"fallback": out.fallback = job.on
				"recovered": out.recovered += 1
		if t >= died_at:
			died_at = INF
			watch.exited(why, t)
		t += 0.25
	return out


func _new() -> Watch:
	var w := Watch.new()
	w.want(true, 0.0)
	return w


func test_restart_rules() -> void:
	var none := func(_t: float) -> StringName: return &"none"
	var fine := func(_t: float) -> StringName: return &"ok"
	var w := _new()
	var r := _play(w, 60.0, func(t: float) -> StringName: return &"ok" if t > 20.0 else &"loading")
	kit.ok("모델을 읽는 동안 기다린다", w.state == &"ok" and r.starts == 1 and r.problems.is_empty() and r.fallback == false, r)

	w = _new()
	r = _play(w, 7200.0, none, 5.0)
	kit.ok("계속 죽으면 네 번 켜고 그만둔다(두 시간)", r.starts == 4 and w.state == &"gave_up", r)
	kit.ok("간격이 늘어난다", r.problems.map(func(p: Dictionary) -> Variant: return p.get("wait_s")) == [2.0, 8.0, 30.0, null], r.problems)
	kit.ok("그만둔 뒤에는 대신하는 것을 쓴다", r.fallback == true)
	w.retry(7200.0)
	kit.ok("사람이 누르면 다시 켠다", w.state == &"starting" and w.attempts.is_empty())

	# 켜졌다가 곧 죽는 것이 가장 나쁘다. 잘 된 줄 알고 끝없이 다시 켜기 쉽다
	w = _new()
	r = _play(w, 86400.0, func(_t: float) -> StringName: return &"ok" if w.state != &"gave_up" else &"none", 3.0)
	kit.ok("켜졌다 죽기를 되풀이해도 하루에 네 번뿐", r.starts == 4 and w.state == &"gave_up", [r.starts, w.state])

	w = _new()
	r = _play(w, 400.0, func(t: float) -> StringName: return &"none" if t > 100.0 and t < 130.0 else &"ok")
	kit.ok("멈추면 다시 켜서 되돌린다", w.state == &"ok" and r.starts == 2 and r.recovered == 1 and r.problems[0].reason == &"no_answer" and r.fallback == false, r)

	w = _new()
	r = _play(w, 300.0, func(t: float) -> StringName: return &"none" if t > 109.0 and t < 111.0 else &"ok")
	kit.ok("한 번 놓친 것으로는 다시 켜지 않는다", r.starts == 1 and r.problems.is_empty() and w.state == &"ok", r)

	w = _new()
	r = _play(w, 600.0, none, 1.0, &"memory")
	kit.ok("메모리가 모자라면 작게 한 번만 더", r.starts == 2 and w.low_memory and w.state == &"gave_up", r)

	for why: StringName in [&"port", &"no_model", &"no_program", &"leaky"]:
		w = _new()
		r = _play(w, 600.0, none, 1.0, why)
		kit.ok("다시 켜도 소용없는 것(%s)은 바로 그만둔다" % why, r.starts == 1 and w.state == &"gave_up", r)

	w = _new()
	r = _play(w, 1500.0, func(_t: float) -> StringName: return &"loading")
	kit.ok("끝없이 읽기만 하면 그만둔다", r.starts <= 5 and r.problems[0].reason == &"slow_start", r)

	w = _new()
	r = _play(w, 1000.0, func(t: float) -> StringName: return &"ok" if t > 500.0 else &"none", 1.0, &"port")
	kit.ok("다른 곳에서 켜 주면 알아본다", w.state == &"ok" and r.recovered == 1 and r.starts == 1, r)

	w.want(false, 1000.0)
	r = _play(w, 100.0, fine, -1.0, &"exited", 1000.0)
	kit.ok("끄면 묻지도 켜지도 않는다", w.state == &"off" and r.starts == 0 and r.stops == 1 and r.fallback == null, r)


func test_graphics_memory_and_disk() -> void:
	kit.ok("드라이버의 답을 읽는다", Nvidia.read("9500, 16303, 41\r\n") == { gpu_used_mb = 9500, gpu_total_mb = 16303, gpu_free_mb = 6803, gpu_busy = 41 })
	kit.ok("이상한 답은 모르는 것", Nvidia.read("[N/A], [N/A], 3").is_empty() and MachineCheck.judge({}).gpu == &"unknown")
	var real := MachineCheck.measure_now("user://")
	kit.ok("이 컴퓨터의 저장 공간을 잰다", int(real.get("disk_free_mb", 0)) > 0, real)
	var diag := kit.start()
	var voice: Watch = diag.hosts.voice.watch
	voice.want(true, 0.0)
	voice.tick(0.0)
	voice.answered(&"ok", 5.0, 0.0)
	var low := { gpu_free_mb = 600, gpu_total_mb = 16000, disk_free_mb = 50000 }
	var full := { gpu_free_mb = 100, gpu_total_mb = 16000, disk_free_mb = 50000 }
	diag._on_machine(low, 100.0)
	diag._on_machine(low, 110.0)
	kit.ok("조금 모자라면 캐시만 비운다", kit.sent(diag, &"diagnostics.free_memory") == [{ step = "cache" }] and "GPU.LOW" in kit.codes(diag), kit.sent(diag, &"diagnostics.free_memory"))
	diag._on_machine(full, 120.0)
	kit.ok("가득 차면 그래픽을 가볍게", kit.sent(diag, &"diagnostics.lighter_graphics") == [{ reason = "memory" }] and "GPU.FULL" in kit.codes(diag))
	diag._on_machine(full, 130.0)
	kit.ok("그래도 가득하면 목소리를 멈춘다", voice.state == &"gave_up" and voice.reason == &"memory", [voice.state, voice.reason])
	await kit.until(func() -> bool: return not kit.sent(diag, &"diagnostics.fallback").is_empty(), 2)
	kit.ok("목소리 대신 글자로 바꾼다", kit.sent(diag, &"diagnostics.fallback").back() == { service = "voice", mode = "silent" }, kit.sent(diag, &"diagnostics.fallback"))
	diag._on_machine(full, 140.0)
	kit.ok("더는 되풀이하지 않는다", kit.sent(diag, &"diagnostics.free_memory").size() == 3)
	diag._on_machine({ gpu_free_mb = 9000, disk_free_mb = 600 }, 400.0)
	kit.ok("저장 공간이 적으면 알린다", "DISK.LOW" in kit.codes(diag))
	diag._on_machine({ gpu_free_mb = 9000, disk_free_mb = 50 }, 410.0)
	kit.ok("저장 공간이 없으면 기록을 줄인다", "DISK.FULL" in kit.codes(diag) and diag.log_book.least == LogBook.Level.WARN)
	diag._on_machine({ gpu_free_mb = 9000, disk_free_mb = 50000 }, 420.0)
	kit.ok("자리가 생기면 기록을 되돌린다", diag.log_book.least == LogBook.Level.INFO, diag.log_book.least)
	await kit.stop(diag)


func test_frames() -> void:
	var f := FrameWatch.new()
	var found: Array = []
	var t := 0.0
	for i in 2500:
		var ms := 400.0 if i % 300 == 299 else 16.0
		f.busy = "outfit" if ms > 100.0 else ""
		t += ms / 1000.0
		found.append_array(f.push(ms, t))
	kit.ok("멈칫한 것을 모아서 알린다", found.size() >= 3 and found.size() <= 6 and found.all(func(x: Dictionary) -> bool: return x.code == "PERF.HITCH"), found)
	kit.ok("무엇을 하다 그랬는지 안다", found[0].data.during == "outfit" and found[0].data.worst_ms == 400.0, found[0])
	f = FrameWatch.new()
	found = []
	for i in 2000:
		found.append_array(f.push(45.0, i * 0.045))
	kit.ok("줄곧 느리면 한 번만 알린다", found.size() == 1 and found[0].code == "PERF.SLOW", found)
	f = FrameWatch.new()
	found = []
	for i in 2000:
		found.append_array(f.push(500.0, i * 0.5, false))
	kit.ok("다른 창을 보는 동안은 세지 않는다", found.is_empty())
	kit.ok("요약", absf(f.summary().fps - 2.0) < 0.01 and f.summary().worst == 500.0)

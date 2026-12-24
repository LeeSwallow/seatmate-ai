extends Node
## 시험을 돌리고 끝낸다: godot --path godot res://app/tests/run.tscn -- shots out=폴더 ...
const MAIN := preload("res://app/main.tscn")
const Data := preload("../scripts/core/data.gd")
const Ctx := preload("../scripts/core/ctx.gd")
const Character := preload("../scripts/character/character.gd")
const TabletScreen := preload("../scripts/ui/tablet_screen.gd")
var args := {}
var main: Node3D
var view: Viewport # 1920×1080으로 그리는 곳
var out := "res://tools/godot/out"

func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	out = args.get("out", ProjectSettings.globalize_path(out))
	DirAccess.make_dir_recursive_absolute(out)
	# 화면이 작은 컴퓨터(원격 세션)에서도 늘 1920×1080으로 그린다
	var window := get_window()
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	var want: PackedStringArray = args.get("size", "1920x1080").split("x")
	window.content_scale_size = Vector2i(int(want[0]), int(want[1]))
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	seed(5)
	main = MAIN.instantiate()
	main.ctx = Ctx.make("user://run-%d" % Time.get_ticks_usec()) # 쓰는 사람의 할 일과 옷을 건드리지 않는다
	add_child(main)
	view = get_viewport()
	await frames(5)
	print("[env] ", DisplayServer.get_name(), " / ", RenderingServer.get_current_rendering_driver_name(), " / ", RenderingServer.get_video_adapter_name(), " / view ", view.get_texture().get_size(), " / 켜는 데 ", Time.get_ticks_msec(), " ms")
	print("[face] missing ", main.harin.face.missing)
	for job in ["memory", "shots", "features", "act", "ui", "mouth", "bench", "stay", "ime"]:
		if args.has(job):
			await call(job)
	get_tree().quit()

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(out.path_join(name + ".png"))
	print("[shot] %s  동작 %s, 표정 %s" % [name, main.harin.gestures.current, main.harin.emotion])

func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func shots() -> void:
	main.set_hour(float(args.get("hour", "14")), args.get("theme", "auto"))
	for s: String in args.get("list", "seat,front,close,profile,wide,desk,window,monitor,tablet").split(","):
		main.rig.set_shot(s, true)
		await wait(1.6)
		await snap("%s%s" % [args.get("tag", ""), s])

## 몸짓, 표정, 눈 깜빡임
func act() -> void:
	var h: Character = main.harin
	main.rig.set_shot(args.get("shot", "seat"), true)
	await wait(1.5)
	var sway := []
	var bone := h.skeleton.find_bone("RightHand")
	for g: String in args.get("gestures", "wave,cheer,clap,chin").split(","):
		if not Data.of("poses").gestures.has(g):
			print("[act] 없는 몸짓 ", g)
			continue
		h.play(g, true)
		var low := Vector3.INF
		var high := -Vector3.INF
		for k in 3:
			var until := Time.get_ticks_msec() + 500
			while Time.get_ticks_msec() < until:
				await frames(1)
				var at := h.skeleton.get_bone_global_pose(bone).origin
				if k > 0: # 손을 올리는 동안은 뺀다
					low = low.min(at)
					high = high.max(at)
			if k == 1: await snap("act_%s" % g)
		print("[act] %s 오른손 움직인 폭 %.3f m" % [g, (high - low).length()])
		h.gestures.machine.send("STOP")
		await wait(1.0)
	main.rig.set_shot("close", true)
	for e: String in Data.of("emotions"):
		h.emotion = e
		await wait(1.0)
		await snap("face_%s" % e)
	h.emotion = "neutral"
	var shut := 0.0
	var lids := func() -> float: return h.face._mesh.get_blend_shape_value(h.face._shape.eye_close)
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < 9000:
		await frames(1)
		shut = maxf(shut, lids.call())
		if lids.call() > 0.9:
			await snap("face_blink")
			break
	print("[act] 눈 깜빡임 최댓값 %.2f, %.1f초 만에" % [shut, (Time.get_ticks_msec() - began) / 1000.0])

# ---------- 태블릿 ----------
## 창에 들어온 입력과 같은 길로 보낸다: 창 좌표 → 본 화면 → 광선 → 태블릿 화면
func click(tablet: TabletScreen, pixel: Vector2) -> void:
	var at: Vector2 = main.rig.unproject_position(tablet.world_of(pixel))
	var there := get_window().get_final_transform() * at
	for down in [null, true, false]:
		var e: InputEventMouse = InputEventMouseMotion.new() if down == null else InputEventMouseButton.new()
		if e is InputEventMouseButton:
			e.button_index = MOUSE_BUTTON_LEFT
			e.button_mask = MOUSE_BUTTON_MASK_LEFT if down else 0
			e.pressed = down
		e.position = there
		e.global_position = there
		Input.parse_input_event(e)
		await frames(3)

func center(c: Control) -> Vector2:
	return c.get_global_rect().get_center()

func type(text: String) -> void:
	for ch in text:
		for down in [true, false]:
			var e := InputEventKey.new()
			e.unicode = ch.unicode_at(0) if down else 0
			e.keycode = KEY_UNKNOWN
			e.pressed = down
			Input.parse_input_event(e)
		await frames(1)

func press(key: Key) -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = key
		e.physical_keycode = key
		e.pressed = down
		Input.parse_input_event(e)
	await frames(2)

func check(what: String, ok: bool) -> void:
	print("[ui] %s %s" % ["통과" if ok else "실패", what])

func ui() -> void:
	var t: TabletScreen = main.mine
	var book: RefCounted = main.modules.tasks.book
	for one in ["논문 서론 쓰기", "세미나 발표 자료 만들기", "중앙도서관 책 반납"]:
		book.add(one, { state = "next" })
	await frames(2)
	for shot in ["tablet", "monitor"]:
		main.rig.set_shot(shot, true)
		await wait(0.4)
		var worst := 0.0
		for p in [Vector2(20, 20), Vector2(1260, 20), Vector2(640, 435), Vector2(20, 850), Vector2(1260, 850)]:
			var hit: Variant = t.locate(main.rig, main.rig.unproject_position(t.world_of(p)))
			worst = maxf(worst, 1e9 if hit == null else p.distance_to(hit))
		check("%s 구도: 화면 좌표를 되돌린 오차 %.3f화소" % [shot, worst], worst < 0.5)
		var before := t.clicks
		await click(t, center(t.start))
		check("%s 구도: 집중 단추를 눌렀다 → %s" % [shot, main.session.mode], t.clicks == before + 1)
		var done: int = book.tasks.filter(func(one: Dictionary) -> bool: return one.done != null).size()
		await click(t, center(t.tasks.get_child(0)))
		await frames(2)
		check("%s 구도: 할 일에 표시했다" % shot, book.tasks.filter(func(one: Dictionary) -> bool: return one.done != null).size() == done + 1)
	await click(t, center(t.entry))
	check("입력 칸에 초점이 갔다", t.entry.has_focus())
	await type("졸업 논문 목차 정리하기 뷁쀍")
	check("한글이 들어갔다: " + t.entry.text, t.entry.text == "졸업 논문 목차 정리하기 뷁쀍")
	await press(KEY_BACKSPACE)
	await press(KEY_BACKSPACE)
	await press(KEY_BACKSPACE)
	check("지우기: " + t.entry.text, t.entry.text == "졸업 논문 목차 정리하기")
	await press(KEY_ENTER)
	await frames(2)
	check("엔터로 할 일이 늘었다", t.tasks.get_child_count() == 4 and t.entry.text == "")
	await click(t, center(t.memo))
	await type("오늘은 세미나실에서 하린이랑 참고 문헌을 정리했다. 다음 주까지 서론을 고쳐야 한다.")
	await press(KEY_ENTER)
	await type("영어 mixed 123, 이모지 😀, 한자 論文도 섞어 본다.")
	check("여러 줄: %d줄, 줄바꿈 뒤 화면에서는 %d줄" % [t.memo.get_line_count(), t.memo.get_total_visible_line_count()], t.memo.get_line_count() == 2)
	await snap("ui_typed")
	main.say("오늘은 여기까지 할까? 그래도 꽤 많이 했네.")
	main.rig.set_shot("seat", true)
	await wait(1.2)
	await snap("ui_line")
	main.say("")

# ---------- 입 모양 ----------
func mouth() -> void:
	var path: String = args.get("wav", "")
	main.voice.stream = AudioStreamWAV.load_from_file(path)
	main.rig.set_shot("close", true)
	await wait(1.2)
	print("[mouth] 소리 장치 ", AudioServer.get_driver_name(), " / ", AudioServer.output_device, " / 길이 %.2f초" % main.voice.stream.get_length())
	main.harin.activity.send("SPEAK")
	main.voice.play()
	var h: Character = main.harin
	var rows := []
	var top := 0.0
	while main.voice.playing:
		await frames(1)
		var m := h.mouth
		rows.append([main.voice.get_playback_position(), m.level, m.aa, m.ih])
		if m.aa > top + 0.12:
			top = m.aa
			await snap("mouth_open")
	var step := maxi(1, rows.size() / 24)
	for i in range(0, rows.size(), step):
		var r: Array = rows[i]
		print("[mouth] %.2f초 크기 %.2f 아 %.2f 이 %.2f %s" % [r[0], r[1], r[2], r[3], "#".repeat(int(r[2] * 40))])
	await wait(0.5)
	print("[mouth] 끝난 뒤 아 %.3f" % h.mouth.aa)

# ---------- 재기 ----------
var _rids := {}

func measure(name: String, seconds := 1.6) -> Dictionary:
	if _rids.is_empty():
		_rids = { main = view.get_viewport_rid(), gloss = main.gloss.get_viewport_rid(), tablet = main.mine.get_viewport_rid() }
		for k in _rids: RenderingServer.viewport_set_measure_render_time(_rids[k], true)
	await wait(0.7)
	var sums := { cpu = 0.0, gpu = 0.0, gloss = 0.0, tablet = 0.0, draws = 0.0, tris = 0.0 }
	var times: Array[float] = []
	var began := Time.get_ticks_usec()
	var last := began
	while Time.get_ticks_usec() - began < seconds * 1e6:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		times.append((now - last) / 1000.0)
		last = now
		sums.cpu += RenderingServer.viewport_get_measured_render_time_cpu(_rids.main) + RenderingServer.get_frame_setup_time_cpu()
		sums.gpu += RenderingServer.viewport_get_measured_render_time_gpu(_rids.main)
		sums.gloss += RenderingServer.viewport_get_measured_render_time_gpu(_rids.gloss)
		sums.tablet += RenderingServer.viewport_get_measured_render_time_gpu(_rids.tablet)
		sums.draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		sums.tris += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	var n := times.size()
	times.sort()
	for k in sums: sums[k] = snappedf(sums[k] / n, 0.001)
	sums.frame = snappedf(times[n / 2], 0.001)
	sums.p99 = snappedf(times[int(n * 0.99)], 0.001)
	sums.vram = roundi(RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0)
	sums.pose_us = roundi(main.harin.cost_us)
	print("[bench] %-22s 한 장 %.2f ms (99%% %.2f) | GPU %.2f + 거울 %.2f + 태블릿 %.2f | CPU %.2f | 자세 %d us | 그리기 %d | 삼각형 %d | VRAM %d MB" % [name, sums.frame, sums.p99, sums.gpu, sums.gloss, sums.tablet, sums.cpu, sums.pose_us, sums.draws, sums.tris, sums.vram])
	return sums

func bench() -> void:
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = 0
	var table := {}
	for s: String in ["seat", "close", "front", "wide", "desk", "window", "monitor", "tablet"]:
		main.rig.set_shot(s, true)
		table[s] = await measure(s)
		if args.has("quick"):
			for q in [RenderingServer.DOF_BLUR_QUALITY_MEDIUM, RenderingServer.DOF_BLUR_QUALITY_LOW]:
				RenderingServer.camera_attributes_set_dof_blur_quality(q, true)
				await measure("seat 흐림 품질 %d" % q)
				await snap("dof_q%d_%s" % [q, args.get("size", "")])
			main.feature("dof", false)
			await measure("seat 흐림 끔")
			return
	main.rig.set_shot("seat", true)
	main.set_hour(22, "night")
	table.night = await measure("seat 밤")
	main.set_hour(14)
	table.base = await measure("기준 seat")
	for f: String in main.FEATURES:
		var was: bool = main.on[f]
		main.feature(f, not was)
		table[f + ("-" if was else "+")] = await measure("%s %s" % [f, "끔" if was else "켬"])
		main.feature(f, was)
	for m in [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_8X]:
		view.msaa_3d = m
		table["msaa%d" % (1 << m)] = await measure("MSAA %d" % (1 << m))
	view.msaa_3d = Viewport.MSAA_4X
	main.harin.set_process(false)
	table.nopose = await measure("자세 멈춤")
	main.harin.set_process(true)
	main.harin._spring_bones.process_mode = Node.PROCESS_MODE_DISABLED
	table.nospring = await measure("머리카락 흔들림 끔")
	main.harin._spring_bones.process_mode = Node.PROCESS_MODE_INHERIT
	main.harin.visible = false
	table.nochar = await measure("하린 숨김")
	main.harin.visible = true
	var f := FileAccess.open(out.path_join("bench_%s.json" % RenderingServer.get_current_rendering_driver_name()), FileAccess.WRITE)
	f.store_string(JSON.stringify(table, "\t"))
	f.close()
	if args.has("hold"): # 바깥에서 VRAM을 잴 동안 기다린다
		print("[hold] pid ", OS.get_process_id())
		await wait(float(args.hold))

## 효과를 하나씩 바꿔 찍는다
func features() -> void:
	main.rig.set_shot(args.get("shot", "front"), true)
	await wait(1.5)
	await snap("fx_base")
	for f: String in main.FEATURES:
		if f == "tablet": continue
		var was: bool = main.on[f]
		main.feature(f, not was)
		await wait(0.5)
		await snap("fx_%s_%s" % [f, "off" if was else "on"])
		main.feature(f, was)
	main.feature("gloss", false)
	main.feature("ssr", true)
	await wait(0.5)
	await snap("fx_ssr_only")
	main.feature("ssr", false)
	main.feature("probe", true)
	await wait(0.8)
	await snap("fx_probe_only")

## 그림이 어디에 얼마나 쓰이는지, 머리카락 흔들림을 푸는 데 얼마나 걸리는지
func memory() -> void:
	await wait(1.0)
	var info := func(what: int) -> int: return roundi(RenderingServer.get_rendering_info(what) / 1048576.0)
	print("[memory] 그림 %d MB, 버퍼 %d MB, 모두 %d MB" % [info.call(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED), info.call(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED), info.call(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)])
	var seen := {}
	var total := 0
	for node: MeshInstance3D in main.find_children("*", "MeshInstance3D", true, false):
		var list: Array[Material] = [node.material_override]
		for i in node.get_surface_override_material_count():
			list.append(node.get_active_material(i))
		for m in list:
			while m:
				for p in m.get_property_list():
					var t: Variant = m.get(p.name)
					if t is Texture2D and not t is ViewportTexture and not seen.has(t):
						var image: Image = t.get_image()
						var size := image.get_data_size()
						seen[t] = size
						total += size
						if size > 3000000:
							print("[memory] %5.1f MB %dx%d %s %s / %s" % [size / 1048576.0, t.get_width(), t.get_height(), image.get_format(), node.name, m.resource_name])
				m = m.next_pass
	print("[memory] 재질에 붙은 그림 %d장 %d MB" % [seen.size(), total / 1048576])
	var springs: Node = main.harin._spring_bones
	var began := Time.get_ticks_usec()
	for i in 300: springs.tick_spring_bones(1.0 / 60)
	print("[cost] 흔들림 뼈 한 번 %.0f us" % [(Time.get_ticks_usec() - began) / 300.0])
	began = Time.get_ticks_usec()
	for i in 300: main.harin._solve(1.0 / 60)
	print("[cost] 자세 한 번 %.0f us" % [(Time.get_ticks_usec() - began) / 300.0])

## 바깥에서 재는 동안 켜 둔다
func stay() -> void:
	print("[stay] pid ", OS.get_process_id())
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = int(args.get("fps", "0"))
	await wait(float(args.stay))

## 바깥(tools/godot/ime)에서 보내는 글자와 조합을 받는다. 입력 칸에 초점을 두고 바뀔 때마다 적는다
func ime() -> void:
	var t: TabletScreen = main.mine
	main.rig.set_shot("monitor", true)
	await wait(0.5)
	await click(t, center(t.memo if args.ime == "memo" else t.entry))
	var box: Control = t.memo if args.ime == "memo" else t.entry
	print("[ime] hwnd ", DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE), " pid ", OS.get_process_id(), " 초점 ", box.has_focus(), " IME 기능 ", DisplayServer.has_feature(DisplayServer.FEATURE_IME))
	var seen := ""
	var began := Time.get_ticks_msec()
	while Time.get_ticks_msec() - began < float(args.get("seconds", "8")) * 1000:
		await frames(1)
		var now := "글 [%s] 조합 [%s] 자리 %s" % [box.text, DisplayServer.ime_get_text(), DisplayServer.ime_get_selection()]
		if now != seen:
			seen = now
			print("[ime] ", now)
			if DisplayServer.ime_get_text().length() > 0:
				await snap("ime_compose")

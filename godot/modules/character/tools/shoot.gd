extends SceneTree
## 동작이나 표정을 여러 시각에 찍어 한 장에 늘어놓는다. 눈으로 확인하는 데 쓴다. 화면이 필요해 --headless로는 돌지 않는다.
## 사용: godot --path dev -s res://modules/character/tools/shoot.gd -- --only=wave,nod --views=seat,ahead --count=6 --out=res://shots
##   --expr 를 붙이면 표정을 찍는다. --look=user|ahead, --size=300, --base=sit_type, --blend(쉬는 자세에서 스며드는 과정부터)

const Rig := preload("../core/character_rig.gd")
const Stage := preload("../demo_stage.gd")

var args := { views = "seat,ahead", count = "6", out = "res://shots", size = "300", look = "ahead", only = "", base = "" }
var rig: Rig
var skeleton: Skeleton3D
var views: Array[SubViewport] = []


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		var p := a.trim_prefix("--").split("=")
		args[p[0]] = p[1] if p.size() > 1 else "1"
	root.size = Vector2i(200, 60)
	root.position = Vector2i(20, 20)
	var home := (get_script() as Script).resource_path.get_base_dir().get_base_dir()
	var stage := Stage.new()
	root.add_child(stage)
	var avatar: Node3D = (load("res://avatar/character.vrm") as PackedScene).instantiate()
	root.add_child(avatar)
	rig = Rig.new()
	root.add_child(rig)
	var eye := Camera3D.new()
	root.add_child(eye)
	Stage.place(eye, "seat")
	eye.current = false
	assert(rig.attach(avatar, home, { camera = eye, chair = stage.chair, user_dir = "" }))
	rig.set_process(false)
	rig.modifier.gaze.rng.seed = 5
	rig.blink.rng.seed = 5
	skeleton = rig.body.skeleton
	skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	for v: String in args.views.split(","):
		var s := SubViewport.new()
		s.size = Vector2i(int(args.size), int(args.size))
		s.msaa_3d = Viewport.MSAA_4X
		s.world_3d = root.world_3d
		s.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(s)
		var cam := Camera3D.new()
		s.add_child(cam)
		Stage.place(cam, v)
		views.append(s)
	DirAccess.make_dir_recursive_absolute(args.out)
	stage.screen.visible = args.has("screen")
	_step(0.1)
	await _grab() # 새로 만든 얼굴은 첫 프레임에 나오지 않는다
	if args.has("expr"):
		await _expressions()
	else:
		await _motions(stage)
	rig.detach()
	quit()


func _step(seconds: float) -> void:
	var n := int(round(seconds * 60))
	for i in n:
		rig._process(1.0 / 60)
		skeleton.advance(1.0 / 60)
		skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON) # 미루지 않고 바로 계산하게 한다


func _grab() -> Image:
	await process_frame
	await RenderingServer.frame_post_draw
	var s := int(args.size)
	var strip := Image.create(s, s * views.size(), false, Image.FORMAT_RGB8)
	for i in views.size():
		var img := views[i].get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		strip.blit_rect(img, Rect2i(0, 0, s, s), Vector2i(0, i * s))
	return strip


func _motions(stage: Stage) -> void:
	var ids: PackedStringArray = args.only.split(",", false) if args.only != "" else PackedStringArray(rig.library.manifest.motions.keys())
	rig.look(args.look)
	for id in ids:
		var key := rig.Library.key_of("motion", id)
		var info: Dictionary = rig.library.info(key)
		if info.is_empty():
			print("없는 동작: ", id)
			continue
		stage.chair.visible = info.get("posture", "") != "standing"
		stage.notebook.visible = info.get("tags", []).has("notebook") or args.has("notebook")
		rig.library.want_now(key)
		rig.player.stop("upper", "", 0.01)
		rig.player.stop("head", "", 0.01)
		rig.player.stop("hands", "", 0.01)
		rig.player.stop("additive", "", 0.01)
		rig.library.want_now(rig.Library.key_of("motion", "sit_rest"))
		if args.base != "":
			rig.library.want_now(rig.Library.key_of("motion", args.base))
		rig.player.posture = "standing" if info.get("posture", "") == "standing" else "seated"
		rig.player.play(args.base if args.base != "" else ("stand_idle" if rig.player.posture == "standing" else "sit_rest"), { force = true })
		rig._act_left = 1e9
		_step(1.5)
		if not rig.player.is_playing(id):
			rig.player.play(id, { force = true })
		var count := int(args.count)
		var s := int(args.size)
		var sheet := Image.create(s * count, s * views.size(), false, Image.FORMAT_RGB8)
		var length: float = info.length
		var done := 0.0
		for i in count:
			var at := (i + 0.5) / count * length
			if args.has("at"):
				at = float(args.at.split(",")[i])
			_step(at - done)
			done = at
			sheet.blit_rect(await _grab(), Rect2i(0, 0, s, s * views.size()), Vector2i(i * s, 0))
		sheet.save_png("%s/%s.png" % [args.out, id])
		print("찍음: ", id)
		_step(maxf(0, length - done) + 1.0)


func _expressions() -> void:
	var ids: PackedStringArray = args.only.split(",", false) if args.only != "" else PackedStringArray(rig.library.manifest.expressions.keys())
	rig.look(args.look)
	rig._act_left = 1e9
	var s := int(args.size)
	var per := int(args.count)
	for page in ceili(float(ids.size()) / per):
		var sheet := Image.create(s * per, s * views.size(), false, Image.FORMAT_RGB8)
		for i in per:
			var k := page * per + i
			if k >= ids.size():
				break
			rig.library.want_now(rig.Library.key_of("expression", ids[k]))
			rig.library.want_now(rig.Library.key_of("expression", "neutral"))
			rig.express("neutral", 1, 0.05)
			_step(0.8)
			rig.express(ids[k], 1, -1.0, 9.0 if rig.library.manifest.expressions[ids[k]].kind == "micro" else 0.0)
			rig._micro_wait = 99
			_step(0.2)
			rig.blink._wait = 99
			_step(1.0)
			sheet.blit_rect(await _grab(), Rect2i(0, 0, s, s * views.size()), Vector2i(i * s, 0))
		sheet.save_png("%s/expr_%d.png" % [args.out, page])
		print("찍음: ", " ".join(ids.slice(page * per, page * per + per)))

extends SceneTree
## 캐릭터 모듈의 시험. 하나라도 틀리면 1로 끝난다.
## godot --headless --path dev -s res://tests/run.gd [-- --only=목록,캐시]
## 캐릭터 파일이 없으면 몸이 필요한 시험은 건너뛰고 그 사실을 적는다.

const Library := preload("../core/motion_library.gd")
const Rig := preload("../core/character_rig.gd")
const Module := preload("../character_module.gd")
const Humanoid := preload("../core/humanoid.gd")
const Importer := preload("../core/clip_importer.gd")
const Exporter := preload("../tools/export_vrma.gd")
const Glb := preload("../core/glb.gd")
const Fake := preload("fake_ctx.gd")
const AVATARS := ["res://avatar/character.vrm", "res://assets/character/character.vrm"]
const RULES := "D:/Workspace/Projects/Study-Companion/shared/rules.ts"
const EMOTIONS := ["neutral", "smirk", "happy", "laugh", "pout", "surprised", "flustered", "shy", "serious", "sleepy", "sulky", "proud", "huffy", "firm", "curious", "touched"]
const GESTURES := ["none", "wave", "chin_rest", "giggle", "lean_in", "stretch", "slump", "hide_face", "nod", "shake", "scratch", "clap", "thumbs_up"]
const FRAME := 1.0 / 60.0
const TEMP := "user://character_test"

var home := ""
var checks := 0
var wrong: PackedStringArray = []
var skipped: PackedStringArray = []
var _now := ""
# 엔진은 화면에 그린 뒤 뼈를 원래대로 되돌린다. 그래서 몸을 다 움직인 바로 그때 적어 두고 잰다
var _spot: Dictionary[int, Vector3] = {}
var _face: Dictionary[int, Quaternion] = {}


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	home = (Library as Script).resource_path.get_base_dir().get_base_dir()
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=").split(",")
	var tests: Array = [["이름", _names], ["목록", _manifest], ["늦게 부르기", _lazy], ["캐시", _cache], ["깨진 파일", _broken], ["GLB 읽기", _glb],
		["끼어들기", _rules], ["모든 동작", _every_motion], ["표정", _faces], ["입", _mouth], ["시선", _gaze], ["물건", _props], ["들여오기", _import], ["모듈", _module], ["속도", _speed]]
	for t: Array in tests:
		if not only.is_empty() and not only.has(t[0]):
			continue
		_now = t[0]
		var before := wrong.size()
		var began := Time.get_ticks_msec()
		await (t[1] as Callable).call()
		print("%s %s (%dms)" % ["통과" if wrong.size() == before else "실패", _now, Time.get_ticks_msec() - began])
	_clean(TEMP)
	for s in skipped:
		print("건너뜀: ", s)
	for w in wrong:
		printerr("틀림: ", w)
	print("확인 %d개, 틀림 %d개, 건너뜀 %d개" % [checks, wrong.size(), skipped.size()])
	quit(1 if not wrong.is_empty() else 0)


func ok(good: bool, what: String) -> void:
	checks += 1
	if not good:
		wrong.append("[%s] %s" % [_now, what])


func _avatar() -> Node3D:
	for path: String in AVATARS:
		if ResourceLoader.exists(path):
			return (load(path) as PackedScene).instantiate()
	if skipped.is_empty() or not skipped[-1].begins_with(_now):
		skipped.append("%s: 캐릭터 파일이 없다" % _now)
	return null


func _rig(options := {}) -> Rig:
	var avatar := _avatar()
	if avatar == null:
		return null
	root.add_child(avatar)
	var rig := Rig.new()
	root.add_child(rig)
	options.merge({ user_dir = "" })
	ok(rig.attach(avatar, home, options), "캐릭터를 잇는다")
	rig.set_meta(&"avatar", avatar)
	var body := rig.body
	var seen: Array[int] = [body.index[&"Head"], body.index[&"Spine"]]
	for arm in Humanoid.ARMS:
		var r := rig.modifier.rigs[arm]
		seen.append_array([r.upper, r.lower, r.hand, r.tip])
	_spot.clear()
	_face.clear()
	rig.modifier.modification_processed.connect(func() -> void:
		for b in seen:
			_spot[b] = body.spot(b)
			_face[b] = body.facing(b))
	rig.set_process(false)
	rig.fidgets = false
	rig.gaze.rng.seed = 3
	rig._rng.seed = 3
	rig.body.skeleton.modifier_callback_mode_process = Skeleton3D.MODIFIER_CALLBACK_MODE_PROCESS_MANUAL
	return rig


func _drop(rig: Rig) -> void:
	rig.detach()
	(rig.get_meta(&"avatar") as Node).free()
	rig.free()


func _step(rig: Rig, seconds: float, dt := FRAME) -> void:
	for i in maxi(int(round(seconds / dt)), 1):
		rig._process(dt)
		rig.body.skeleton.advance(dt)
		rig.body.skeleton.notification(Skeleton3D.NOTIFICATION_UPDATE_SKELETON)


func _clean(dir: String) -> void:
	if not DirAccess.dir_exists_absolute(dir):
		return
	for d in DirAccess.get_directories_at(dir):
		_clean(dir.path_join(d))
	for f in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(f))
	DirAccess.remove_absolute(dir)


func _open() -> Library:
	var lib := Library.new()
	lib.open(home)
	return lib


# ---- 파일과 목록 ----

func _names() -> void:
	var emotions: Array = EMOTIONS
	var gestures: Array = GESTURES
	if FileAccess.file_exists(RULES): # 웹 앱의 이름이 바뀌었으면 여기서 알 수 있다
		var text := FileAccess.get_file_as_string(RULES)
		emotions = _list(text, "EMOTION_NAMES")
		gestures = _list(text, "GESTURE_NAMES")
		ok(emotions.size() >= 16 and gestures.size() >= 13, "rules.ts를 읽는다(%d, %d)" % [emotions.size(), gestures.size()])
	else:
		skipped.append("이름: rules.ts가 없어 적어 둔 목록으로 견줬다")
	var lib := _open()
	for e: String in emotions:
		ok(lib.manifest.emotions.has(e) and lib.manifest.expressions.has(e), "감정 %s의 표정" % e)
	for g: String in gestures:
		ok(g == "none" or (lib.manifest.gestures.has(g) and lib.manifest.motions.has(lib.manifest.gestures.get(g, ""))), "몸짓 %s의 동작" % g)
	for a: String in lib.manifest.aliases:
		ok(lib.manifest.motions.has(lib.manifest.aliases[a]), "다른 이름 %s" % a)
	lib.close()


func _list(text: String, name: String) -> Array:
	var r := RegEx.create_from_string("%s[^=]*= \\[([^\\]]*)\\]" % name).search(text)
	var out: Array = []
	if r:
		for m in RegEx.create_from_string("['\"]([a-z_]+)['\"]").search_all(r.get_string(1)):
			out.append(m.get_string(1))
	return out


func _json(path: String) -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(home + path))


func _manifest() -> void:
	var lib := _open()
	var m := lib.manifest
	var props := _json("/data/props.json")
	var looks := _json("/data/looks.json")
	var tuning := _json("/data/tuning.json")
	ok(m.motions.size() >= 40, "동작이 40개 넘게 있다")
	ok(m.expressions.size() >= 30, "표정이 30개 넘게 있다")
	for id: String in m.motions:
		var e: Dictionary = m.motions[id]
		var anim := ResourceLoader.load(home.path_join(e.file), "Animation", ResourceLoader.CACHE_MODE_IGNORE) as Animation
		ok(anim != null, "%s 파일" % id)
		if anim == null:
			continue
		ok(absf(anim.length - float(e.length)) < 0.01 and (anim.loop_mode != Animation.LOOP_NONE) == bool(e.loop), "%s 길이와 되풀이" % id)
		ok(e.layer in ["full", "upper", "hands", "head", "additive"], "%s 층" % id)
		ok(e.get("posture", "") in ["seated", "standing", "any"], "%s 자세" % id)
		ok(e.get("label", "") != "", "%s 한국어 이름" % id)
		ok(e.has("tags") and e.has("priority") and e.has("emotions"), "%s 꼬리표, 순위, 감정" % id)
		ok(int(e.size) == FileAccess.get_file_as_bytes(home.path_join(e.file)).size(), "%s 크기를 다시 재야 한다" % id)
		ok(int(e.size) < 60000, "%s 크기 %d" % [id, e.size])
		if e.has("hold"):
			ok(float(e.hold) < float(e.length), "%s 버티는 시각" % id)
		for x: String in e.get("emotions", []):
			ok(m.emotions.has(x), "%s의 감정 %s" % [id, x])
		for x: String in e.get("next", []):
			ok(m.motions.has(x), "%s 다음 동작 %s" % [id, x])
		for x: Dictionary in e.get("events", []):
			ok(float(x.get("at", 0)) < float(e.length), "%s 일이 끝나기 전에 일어난다" % id)
			ok(not x.has("face") or m.expressions.has(x.get("face", "")), "%s의 표정 %s" % [id, x.get("face")])
			ok(not x.has("prop") or props.has(x.get("prop", "")), "%s의 물건 %s" % [id, x.get("prop")])
			ok(not x.has("look") or looks.has(x.get("look", "")), "%s의 시선 %s" % [id, x.get("look")])
		var finite := true
		for i in anim.get_track_count(): # 압축이 회전을 망가뜨리지 않았는가
			if anim.track_get_type(i) == Animation.TYPE_ROTATION_3D:
				var q := anim.rotation_track_interpolate(i, anim.length * 0.5)
				finite = finite and q.is_finite() and absf(q.length() - 1.0) < 0.01
		ok(finite, "%s의 회전 값" % id)
	for id: String in m.expressions:
		var e: Dictionary = m.expressions[id]
		ok(ResourceLoader.exists(home.path_join(e.file)), "%s 파일" % id)
		ok(e.kind in ["emotion", "blend", "micro"] and e.label != "", "%s 종류와 이름" % id)
		var res := ResourceLoader.load(home.path_join(e.file), "", ResourceLoader.CACHE_MODE_IGNORE)
		for x: String in res.motions:
			ok(m.motions.has(x), "표정 %s에 어울리는 동작 %s" % [id, x])
		for x: String in res.micro:
			ok(m.expressions.has(x), "표정 %s의 스치는 표정 %s" % [id, x])
	for name: String in tuning.activities:
		for a: Dictionary in tuning.activities[name]:
			ok(m.motions.has(a.motion) and m.motions[a.motion].layer == "full", "%s의 바탕 자세 %s" % [name, a.motion])
			ok(not a.has("look") or a.look == "typing" or looks.has(a.look), "%s의 시선" % name)
	for name: String in tuning.fidgets:
		for id: String in tuning.fidgets[name].motions:
			ok(m.motions.has(id), "%s의 작은 몸짓 %s" % [name, id])
	ok(m.motions.has(m.fallback.motion) and m.expressions.has(m.fallback.expression), "넘어갈 기본값")
	lib.close()


# ---- 창고 ----

func _wait(lib: Library, key: StringName, seconds := 3.0) -> Resource:
	var began := Time.get_ticks_msec()
	while not lib.has(key) and not lib.is_bad(key) and Time.get_ticks_msec() - began < seconds * 1000:
		lib.poll()
		await process_frame
	return lib.touch(key) if lib.has(key) else null


func _lazy() -> void:
	var lib := _open()
	ok(lib.held().is_empty() and lib.stats.loads == 0, "켤 때는 아무 동작도 읽지 않는다")
	var cached := 0
	for id: String in lib.manifest.motions:
		cached += int(ResourceLoader.has_cached(lib.manifest.motions[id].path))
	ok(cached == 0, "엔진에도 읽어 둔 동작이 없다(%d개 있음)" % cached)
	var key := Library.key_of("motion", "wave")
	ok(lib.want(key) == null, "부르자마자 주지 않고 뒤에서 읽는다")
	ok(lib.is_loading(key), "읽는 중으로 적는다")
	var got := await _wait(lib, key)
	ok(got is Animation, "다 읽으면 준다")
	ok(lib.held().size() == 1 and lib.stats.loads == 1, "부른 것만 읽는다")
	ok(lib.want(key) == got and lib.stats.hits == 1, "들고 있으면 바로 준다")
	lib.prefetch([Library.key_of("motion", "nod"), Library.key_of("motion", "없는것")])
	ok(await _wait(lib, Library.key_of("motion", "nod")) != null and lib.stats.prefetches == 1, "미리 부른다. 없는 이름은 넘긴다")
	lib.close()
	ok(lib.held().is_empty(), "닫으면 놓는다")


func _cache() -> void:
	var lib := _open()
	lib.limit_count = 4
	var ids := ["wave", "nod", "clap", "shake", "giggle", "yawn"]
	var kept := Library.key_of("motion", "wave")
	lib.want(kept)
	await _wait(lib, kept)
	lib.pin(kept)
	for id: String in ids.slice(1):
		lib.want(Library.key_of("motion", id))
		await _wait(lib, Library.key_of("motion", id))
	ok(lib.held().size() == 4, "정한 수만 들고 있다(%d)" % lib.held().size())
	ok(lib.has(kept), "쓰는 중인 것은 놓지 않는다")
	ok(not lib.has(Library.key_of("motion", "nod")) and lib.has(Library.key_of("motion", "yawn")), "오래된 것부터 놓는다")
	ok(not ResourceLoader.has_cached(lib.info(Library.key_of("motion", "nod")).path), "놓은 것은 메모리에서도 사라진다")
	# 다시 쓴 것은 새것으로 친다. 지금 순서는 (붙든 wave), shake, giggle, yawn
	lib.want(Library.key_of("motion", "shake"))
	lib.want(Library.key_of("motion", "clap"))
	await _wait(lib, Library.key_of("motion", "clap"))
	ok(lib.has(Library.key_of("motion", "shake")) and not lib.has(Library.key_of("motion", "giggle")), "방금 다시 쓴 것보다 오래 안 쓴 것을 놓는다")
	lib.unpin(kept)
	lib.limit_count = 50
	lib.limit_bytes = 20000
	for id: String in ids:
		lib.want(Library.key_of("motion", id))
		await _wait(lib, Library.key_of("motion", id))
	ok(lib.bytes() <= 20000, "정한 크기만 들고 있다(%d)" % lib.bytes())
	ok(lib.stats.evicted > 0, "놓은 수를 센다")
	lib.close()


## 깨진 파일, 다른 형식, 없는 파일을 목록에 넣어 본다. 사람이 잘못된 파일을 넣은 것과 같다
func _bad_dir() -> void:
	_clean(TEMP)
	DirAccess.make_dir_recursive_absolute(TEMP + "/motions")
	var junk := FileAccess.open(TEMP + "/motions/junk.res", FileAccess.WRITE)
	junk.store_buffer(PackedByteArray([82, 83, 82, 67, 9, 9, 9, 9, 0, 1, 2, 3, 255, 255, 255, 255, 7, 7]))
	junk.close()
	ResourceSaver.save(Gradient.new(), TEMP + "/motions/other.res")
	var list := { version = 1, motions = {}, expressions = {} }
	for id: String in ["junk", "other", "gone", "bad_base"]:
		list.motions[id] = { label = id, file = "motions/%s.res" % ("junk" if id == "bad_base" else id), layer = "full" if id == "bad_base" else "upper", posture = "any", length = 1.0, loop = false, priority = 50, size = 10 }
	list.motions.wave = { label = "덮어쓰기", file = "motions/junk.res", layer = "upper", length = 1.0, loop = false, size = 10 }
	var f := FileAccess.open(TEMP + "/manifest.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(list))
	f.close()


func _broken() -> void:
	_bad_dir()
	print("(아래 오류 줄은 깨진 파일을 일부러 읽어서 나온다)")
	var lib := Library.new()
	lib.open(home, TEMP)
	ok(lib.info(&"motion/wave").label != "덮어쓰기", "사람이 넣은 것이 원래 동작을 덮지 않는다")
	var failed: Array = []
	lib.failed.connect(func(key: StringName, _why: String) -> void: failed.append(key))
	for id: String in ["junk", "other", "gone"]:
		ok(lib.want(Library.key_of("motion", id)) == null, "%s는 주지 않는다" % id)
		await _wait(lib, Library.key_of("motion", id))
	await process_frame
	ok(failed.size() == 3, "실패를 한 번씩 알린다(%d)" % failed.size())
	lib.want(&"motion/junk")
	await _frames(2)
	ok(failed.size() == 4 and lib.stats.failed == 3, "다시 불러도 파일을 또 읽지 않고 바로 알린다")
	lib.close()
	var none := Library.new()
	ok(not none.open(TEMP + "/nowhere") and none.info(&"motion/wave").is_empty(), "목록이 없어도 멈추지 않는다")

	var rig := _rig({ user_dir = TEMP })
	if rig == null:
		return
	_step(rig, 0.3)
	var refused: Array = []
	rig.motion_rejected.connect(func(id: String, _why: String) -> void: refused.append(id))
	rig.play("junk")
	rig.player.play("bad_base", { force = true })
	for i in 30:
		await process_frame
		_step(rig, FRAME)
	ok(refused.has("junk") and refused.has("bad_base"), "깨진 동작은 하지 않고 알린다")
	ok(rig.player.current("full") != null and rig.player.current("full").id == "sit_rest", "바탕 자세는 쉬는 자세로 남는다")
	ok(not rig.play("junk") and not rig.play("이런동작없음"), "없는 동작은 바로 거절한다")
	rig.express("이런표정없음")
	_step(rig, 0.1)
	ok(rig.expression == "neutral", "없는 표정은 평소 얼굴로 둔다")
	_drop(rig)


func _glb() -> void:
	DirAccess.make_dir_recursive_absolute(TEMP)
	for bytes: PackedByteArray in [PackedByteArray(), "그냥 글이다. 그냥 글이다.".to_utf8_buffer(), PackedByteArray([0x67, 0x6C, 0x54, 0x46, 2, 0, 0, 0, 255, 255, 0, 0, 255, 255, 255, 127, 0x4A, 0x53, 0x4F, 0x4E, 1, 2])]:
		var f := FileAccess.open(TEMP + "/bad.glb", FileAccess.WRITE)
		f.store_buffer(bytes)
		f.close()
		var g := Glb.new()
		ok(not g.open(TEMP + "/bad.glb") and g.error != "", "망가진 GLB를 거절한다")
	var curve := { times = PackedFloat32Array([0, 1, 2]), values = PackedFloat32Array([0, 0, 0, 2, 0, 0, 4, 0, 0]), how = "LINEAR" }
	ok(is_equal_approx((Glb.sample(curve, "translation", 1.5) as Vector3).x, 3.0), "사이 값을 잇는다")
	ok(is_equal_approx((Glb.sample(curve, "translation", 9.0) as Vector3).x, 4.0) and is_equal_approx((Glb.sample(curve, "translation", -1.0) as Vector3).x, 0.0), "앞뒤로 넘치면 끝 값에 머문다")
	curve.how = "STEP"
	ok(is_equal_approx((Glb.sample(curve, "translation", 1.5) as Vector3).x, 2.0), "계단처럼 바뀌는 값")
	for row: Array in [["mixamorig:LeftForeArm", "LeftLowerArm"], ["J_Bip_R_Hand", "RightHand"], ["upperarm_l", "LeftUpperArm"], ["DEF-thigh.R", "RightUpperLeg"], ["mixamorig:RightHandPinky2", "RightLittleIntermediate"],
			["J_Bip_C_Chest", "Chest"], ["index_01_l", "LeftIndexProximal"], ["mixamorig:Spine2", "UpperChest"], ["pelvis", "Hips"], ["J_Sec_Hair1_01", ""]]:
		var got := Importer.alias_of(row[0])
		ok(String(got) == row[1], "뼈 이름 %s → %s (나온 값 %s)" % [row[0], row[1], got])


# ---- 몸 ----

func _load(rig: Rig, ids: Array) -> void:
	for id: String in ids:
		rig.library.want_now(Library.key_of("motion", id))


func _rules() -> void:
	var rig := _rig()
	if rig == null:
		return
	_load(rig, ["wave", "nod_off", "wake_up", "chin_rest", "head_tilt", "drum_fingers", "giggle", "desk_nap", "sit_write", "stand_idle"])
	_step(rig, 0.5)
	var ended: Dictionary = {}
	rig.motion_finished.connect(func(id: String, whole: bool) -> void: ended[id] = whole)
	ok(rig.play("wave", { force = true }) and rig.player.is_playing("wave"), "손 흔들기 시작")
	_step(rig, 0.6)
	ok(not rig.play("nod_off", { priority = 1 }), "덜 중요한 동작은 끼어들지 못한다")
	ok(rig.play("wake_up", { priority = 99 }), "더 중요한 동작은 끼어든다")
	_step(rig, 1.0)
	ok(rig.player.current("upper") != null and rig.player.current("upper").id == "wake_up" and ended.get("wave", true) == false, "앞의 동작은 스며 나가고 도중에 끝났다고 알린다")
	ok(rig.play("head_tilt") and rig.player.is_playing("wake_up") and rig.player.is_playing("head_tilt"), "다른 층은 함께 한다")
	_step(rig, 5.0)
	ok(ended.get("wake_up", false) == true and rig.player.current("upper") == null, "끝까지 한 동작은 스스로 물러난다")
	var long: float = rig.library.manifest.motions.chin_rest.length
	ok(rig.play("chin_rest", { hold = true, force = true }), "턱 괴기")
	_step(rig, long + 2.0)
	ok(rig.player.is_playing("chin_rest"), "버티라고 하면 길이를 넘겨도 버틴다")
	rig.release("chin_rest")
	_step(rig, long)
	ok(not rig.player.is_playing("chin_rest"), "놓아 주면 끝난다")
	var group: String = rig.library.manifest.motions.giggle.get("cooldown", "")
	ok(group != "" and rig.play("giggle", { force = true }), "몸짓에 쉬는 시간이 있다")
	_step(rig, float(rig.library.manifest.motions.giggle.length) + 0.5)
	ok(not rig.play("giggle"), "비슷한 손짓을 바로 또 하지 않는다")
	ok(rig.play("giggle", { force = true }), "꼭 필요하면 할 수 있다")
	_step(rig, 0.2)
	ended.erase("wave")
	ok(rig.play("wake_up", { priority = 1, queue = true }) and not rig.player.is_playing("wake_up"), "기다리게 할 수 있다")
	ended.erase("wake_up")
	_step(rig, 5.0)
	ok(rig.player.is_playing("wake_up") or ended.has("wake_up"), "차례가 오면 한다")
	rig.set_activity("stand")
	_step(rig, 1.0)
	ok(rig.player.posture == "standing" and not rig.play("desk_nap") or rig.activity == "nap", "서 있을 때는 앉은 동작을 하지 않는다")
	rig.set_activity("stand")
	_step(rig, 1.0)
	ok(not rig.play("desk_tap"), "서 있을 때는 책상을 두드리지 않는다")
	rig.set_activity("idle")
	ok(rig.play("nap") and rig.activity == "nap", "다른 이름으로도 부르고, 바탕 자세는 하는 일이 된다")
	ok(rig.play("none") and rig.activity == "nap", "none은 몸짓만 멈춘다")
	rig.set_activity("idle")
	_step(rig, 1.5)
	# 준비가 너무 늦으면 때를 놓친 몸짓을 하지 않는다
	var late: Array = []
	rig.motion_rejected.connect(func(id: String, _why: String) -> void: late.append(id))
	rig.player.stop("upper", "", 0.01)
	_step(rig, 0.1)
	rig.play("bow", { force = true })
	rig.player.clock += 2.0
	await _wait(rig.library, &"motion/bow")
	ok(late.has("bow") and not rig.player.is_playing("bow"), "늦게 준비된 몸짓은 버린다")
	_drop(rig)


## 모든 동작을 쉬는 자세에서 처음부터 끝까지 틀어 팔꿈치, 책상, 머리와 부딪히는지, 갑자기 튀는지 잰다
func _every_motion() -> void:
	var rig := _rig()
	if rig == null:
		return
	if rig.secondary.simulator:
		rig.secondary.simulator.active = false
	rig.look("ahead")
	var body := rig.body
	var head: int = body.index[&"Head"]
	var watch: Array[StringName] = [&"RightUpperArm", &"RightLowerArm", &"RightHand", &"LeftUpperArm", &"LeftLowerArm", &"LeftHand", &"Head", &"Spine"]
	var worst := { elbow = [180.0, ""], sink = [0.0, ""], jump = [0.0, ""], face = [1.0, ""] }
	for id: String in rig.library.manifest.motions:
		var info: Dictionary = rig.library.manifest.motions[id]
		var stand: bool = info.posture == "standing"
		var base := "stand_idle" if stand else "sit_rest"
		_load(rig, [id, base])
		rig.player.posture = "standing" if stand else "seated"
		for layer: String in ["upper", "hands", "head", "additive"]:
			rig.player.stop(layer, "", 0.01)
		rig._act_left = 1e9
		rig.player.play(base, { force = true })
		_step(rig, 1.2)
		if id != base:
			ok(rig.player.play(id, { force = true }), "%s 시작" % id)
		var last: Dictionary[StringName, Quaternion] = {}
		var elbow := 180.0
		var sink := 0.0
		var jump := 0.0
		var face := 1.0
		for i in int((float(info.length) + 0.6) / FRAME):
			_step(rig, FRAME)
			for arm in Humanoid.ARMS:
				var r := rig.modifier.rigs[arm]
				var e := _spot[r.lower]
				var hand := _spot[r.hand]
				var tip := _spot[r.tip]
				elbow = minf(elbow, rad_to_deg((_spot[r.upper] - e).angle_to(hand - e)))
				if not stand and minf(hand.z, tip.z) > 0.1:
					sink = maxf(sink, float(rig.tuning.desk) - minf(hand.y, tip.y))
				face = minf(face, (tip - _spot[head] - _face[head] * Vector3(0, 0.075, 0)).length()) # 머리통 가운데에서 손끝까지
			for name in watch:
				var q := _face[body.index[name]]
				if last.has(name):
					jump = maxf(jump, last[name].angle_to(q))
				last[name] = q
		ok(elbow > 25.0, "%s 팔꿈치가 너무 접힌다(%.0f도)" % [id, elbow])
		ok(sink < 0.012, "%s 손이 책상에 %.0fmm 파묻힌다" % [id, sink * 1000])
		ok(jump < 0.42, "%s 한 프레임에 %.2f라디안 튄다" % [id, jump])
		ok(elbow < 170.0, "%s 팔이 자세를 잡지 못한다" % id) # 재는 때를 놓치면 T자가 나온다
		ok(face > 0.06, "%s 손끝이 머리에 파묻힌다(가운데에서 %.0fmm)" % [id, face * 1000])
		for row: Array in [["elbow", elbow, -1], ["sink", sink, 1], ["jump", jump, 1], ["face", face, -1]]:
			if row[1] * row[2] > worst[row[0]][0] * row[2]:
				worst[row[0]] = [row[1], id]
	print("  가장 접힌 팔꿈치 %.0f도(%s), 책상에 파묻힌 깊이 %.1fmm(%s), 가장 빠른 움직임 %.2f라디안/프레임(%s), 머리 가운데에 가장 가까운 손끝 %.0fmm(%s)" % [worst.elbow[0], worst.elbow[1], worst.sink[0] * 1000, worst.sink[1], worst.jump[0], worst.jump[1], worst.face[0] * 1000, worst.face[1]])
	_drop(rig)


func _shape(rig: Rig, name: String) -> float:
	var list: Array = rig.face.targets.get(name.to_lower(), [])
	return -1.0 if list.is_empty() else (list[0][0] as MeshInstance3D).get_blend_shape_value(list[0][1])


func _faces() -> void:
	var rig := _rig()
	if rig == null:
		return
	rig.blink._wait = 1e9
	for id: String in rig.library.manifest.expressions:
		var x := rig.library.want_now(Library.key_of("expression", id))
		ok(x != null, "%s를 읽는다" % id)
		if x == null:
			continue
		var parts := rig.face.resolve(x)
		for p: String in x.parts:
			ok(rig.face.targets.has(p.to_lower()), "%s의 모양 %s가 모델에 있다" % [id, p])
		ok(id == "neutral" or not parts.is_empty() or x.lids > 0 or x.blush > 0, "%s는 얼굴을 바꾼다" % id)
	rig.express("laugh")
	_step(rig, 1.0)
	ok(maxf(_shape(rig, "ALL_Joy"), _shape(rig, "EYE_Joy")) > 0.5, "웃으면 모양이 바뀐다")
	rig.blink.now(true)
	_step(rig, 0.08)
	ok(_shape(rig, "EYE_Close") < 0.05, "웃는 눈에 깜빡임을 겹치지 않는다")
	rig.express("smirk")
	rig._micro_wait = 1e9
	_step(rig, 1.2)
	var sides := [_shape(rig, "MTH_Fun_l"), _shape(rig, "MTH_Fun_r")]
	ok(_shape(rig, "ALL_Joy") < 0.05 and absf(sides[0] - sides[1]) > 0.2, "한쪽 입꼬리만 올린다(%.2f, %.2f)" % sides)
	rig.express("wink", 1.0, -1.0, 0.4)
	_step(rig, 0.35)
	var winking := maxf(maxf(_shape(rig, "EYE_Joy_L"), _shape(rig, "EYE_Close_L")), maxf(_shape(rig, "EYE_Joy_R"), _shape(rig, "EYE_Close_R")))
	ok(winking > 0.5, "찡긋(%.2f)" % winking)
	_step(rig, 1.4)
	winking = maxf(maxf(_shape(rig, "EYE_Joy_L"), _shape(rig, "EYE_Close_L")), maxf(_shape(rig, "EYE_Joy_R"), _shape(rig, "EYE_Close_R")))
	ok(rig.expression == "smirk" and winking < 0.2, "스치는 표정이 끝나면 앞의 표정으로 돌아온다")
	rig.express("neutral")
	rig._micro_wait = 1e9
	_step(rig, 2.0)
	rig.blink.now(false)
	var peak := 0.0
	for i in 15:
		_step(rig, FRAME)
		peak = maxf(peak, _shape(rig, "EYE_Close"))
	ok(peak > 0.9 and _shape(rig, "EYE_Close") < 0.05, "깜빡이고 다시 뜬다(%.2f)" % peak)
	ok(rig._faces.size() == 1, "지난 표정은 치운다(%d)" % rig._faces.size())
	# 세부 모양의 이름이 다른 모델에서는 VRM 표준 표정으로 대신한다
	var happy := rig.library.want_now(&"expression/happy")
	var kept := rig.face.targets
	rig.face.targets = {} as Dictionary[String, Array]
	ok(not rig.face.resolve(happy).is_empty(), "세부 모양이 없는 모델에서도 표준 표정을 쓴다")
	rig.face.targets = kept
	_drop(rig)


func _mouth() -> void:
	var rig := _rig()
	if rig == null:
		return
	rig.express("neutral")
	_step(rig, 0.3)
	for i in 20:
		rig.hear(0.6)
		_step(rig, FRAME)
	ok(_shape(rig, "MTH_A") > 0.1, "소리가 크면 입이 열린다")
	ok(rig.talking(), "말하는 중으로 안다")
	_step(rig, 1.0)
	ok(_shape(rig, "MTH_A") < 0.03, "소리가 끊기면 닫힌다")
	var seconds := rig.say("오늘은 어디까지 할까?")
	ok(seconds > 1.0 and seconds < 4.0, "글의 길이만큼 말한다(%.1f초)" % seconds)
	var used := {}
	while seconds > 0:
		_step(rig, FRAME * 2)
		seconds -= FRAME * 2
		for v: String in ["MTH_A", "MTH_I", "MTH_U", "MTH_E", "MTH_O"]:
			if _shape(rig, v) > 0.15:
				used[v] = true
	ok(used.size() >= 3, "모음에 따라 입 모양이 달라진다(%d가지)" % used.size())
	_step(rig, 1.0)
	ok(not rig.talking(), "다 말하면 멈춘다")
	_drop(rig)


func _gaze() -> void:
	var eye := Node3D.new()
	root.add_child(eye)
	eye.position = Vector3(-1.32, 1.14, 0.5)
	var rig := _rig({ camera = eye })
	if rig == null:
		eye.free()
		return
	var head: int = rig.body.index[&"Head"]
	var toward := func(at: Vector3) -> float: # 얼굴이 보는 쪽과 물체의 각도
		return rad_to_deg((_face[head] * Vector3.BACK).angle_to(at - _spot[head]))
	rig.look("user")
	_step(rig, 2.0)
	var to_me: float = toward.call(eye.position)
	ok(to_me < 25, "나를 본다(%.0f도)" % to_me)
	rig.look("window")
	_step(rig, 2.0)
	ok(toward.call(eye.position) > 60, "창밖을 보면 나를 보지 않는다(%.0f도)" % toward.call(eye.position))
	var ball := Node3D.new()
	root.add_child(ball)
	ball.position = Vector3(0.6, 0.8, 1.0)
	rig.look(ball)
	_step(rig, 2.0)
	ok(toward.call(ball.position) < 32, "물체를 따라 본다(%.0f도)" % toward.call(ball.position))
	rig.look(null)
	rig.set_activity("focus")
	_step(rig, 3.0)
	ok(toward.call(eye.position) > 45, "집중할 때는 자기 화면을 본다(%.0f도)" % toward.call(eye.position))
	# 고개와 몸을 돌려도 책상에 얹은 손은 책상에 있다
	rig.set_activity("idle")
	rig.look("user")
	_step(rig, 2.5)
	for arm in Humanoid.ARMS:
		var at := _spot[rig.modifier.rigs[arm].hand]
		ok(at.y > 0.755 and at.y < 0.82, "나를 볼 때 %s 손목 높이 %.3f" % [arm, at.y])
	ok(absf(rig.modifier.chair_yaw) > 0.2, "의자도 따라 돈다")
	_drop(rig)
	eye.free()
	ball.free()


func _props() -> void:
	var rig := _rig()
	if rig == null:
		return
	_load(rig, ["sit_write", "read_along", "pen_tap", "sip"])
	var seen: Array = []
	rig.prop_changed.connect(func(id: String, _hand: String, on: bool) -> void: seen.append([id, on]))
	rig.set_activity("write")
	rig.player.play("sit_write", { force = true })
	rig._act_left = 99.0
	_step(rig, 1.0)
	ok(rig.props.holding().has("right/pen"), "쓸 때 펜을 든다")
	rig.play("pen_tap", { force = true })
	_step(rig, float(rig.library.manifest.motions.pen_tap.length) + 1.0)
	ok(rig.props.holding().has("right/pen"), "펜을 톡톡 하고 나서도 쓰던 펜은 남는다")
	rig.play("sip", { force = true })
	var drank := false
	for i in int((float(rig.library.manifest.motions.sip.length) + 1.0) / FRAME):
		_step(rig, FRAME)
		drank = drank or rig.props.holding().any(func(k: String) -> bool: return k.ends_with("/mug"))
	ok(drank, "마실 때 잔을 든다")
	ok(not rig.props.holding().any(func(k: String) -> bool: return k.ends_with("/mug")) and seen.has(["mug", true]) and seen.has(["mug", false]), "내려놓고 알린다")
	rig.set_activity("idle")
	_step(rig, 1.5)
	ok(rig.props.holding().is_empty(), "하던 일을 멈추면 손이 빈다")
	_drop(rig)


# ---- 들여오기 ----

func _import() -> void:
	var avatar := _avatar()
	if avatar == null:
		return
	root.add_child(avatar)
	DirAccess.make_dir_recursive_absolute(TEMP)
	var body := Humanoid.new(avatar.find_children("*", "Skeleton3D", true, false)[0])
	var importer := Importer.new(body.skeleton)
	for id: String in ["wave", "stretch_side"]:
		var anim := load("%s/motions/%s.res" % [home, id]) as Animation
		var parts: Array = anim.get_meta(&"info").get("parts", Humanoid.PARTS.upper)
		var path := "%s/%s.vrma" % [TEMP, id]
		ok(Exporter.write(anim, body, path) == OK, "%s를 VRMA로 내보낸다" % id)
		_same(importer.convert_file(path, { layer = "upper", parts = parts }), anim, id + " VRMA")
		ok(importer.notes.is_empty(), "문제가 없으면 말도 없다")
		# 같은 움직임을 Mixamo식 이름, 팔을 내린 처음 자세(A자), 뒤를 보는 뼈대로 바꿔 본다
		_disguise(path, TEMP + "/%s_mixamo.glb" % id)
		_same(importer.convert_file(TEMP + "/%s_mixamo.glb" % id, { layer = "upper", parts = parts }), anim, id + " A자")
	# 앱 안에서 넣기
	var user := TEMP + "/user"
	var new_id := importer.add_to_user(TEMP + "/wave.vrma", { id = "My Wave", label = "내 손짓" }, user)
	ok(new_id == "my_wave", "이름을 안전하게 바꾼다(%s)" % new_id)
	var f := FileAccess.open(TEMP + "/bad.glb", FileAccess.WRITE)
	f.store_string("이것은 동작이 아니다. 이것은 동작이 아니다.")
	f.close()
	ok(importer.add_to_user(TEMP + "/bad.glb", { id = "x" }, user) == "" and not importer.notes.is_empty(), "망가진 파일은 까닭을 적고 넣지 않는다")
	avatar.free()
	var rig := _rig({ user_dir = user })
	ok(rig.library.manifest.motions.has("my_wave") and not rig.library.manifest.motions.has("x"), "넣은 동작이 목록에 나타난다")
	_load(rig, ["my_wave"])
	ok(rig.play("my_wave", { force = true }), "넣은 동작을 한다")
	_step(rig, 1.0)
	ok(_spot[rig.modifier.rigs[&"right"].hand].y > 0.9, "손이 올라간다")
	_drop(rig)


func _same(got: Animation, want: Animation, what: String) -> void:
	ok(got != null, "%s 들여오기" % what)
	if got == null:
		return
	var worst := 0.0
	var where := ""
	for i in want.get_track_count():
		var path := want.track_get_path(i)
		if String(path).begins_with("IK:") or want.track_get_type(i) != Animation.TYPE_ROTATION_3D:
			continue
		var j := got.find_track(path, Animation.TYPE_ROTATION_3D)
		if j < 0:
			ok(false, "%s에 %s가 없다" % [what, path])
			continue
		for k in 12:
			var t := want.length * k / 11.0
			var d := want.rotation_track_interpolate(i, t).angle_to(got.rotation_track_interpolate(j, t))
			if d > worst:
				worst = d
				where = String(path)
	print("  %s: 원래 동작과 가장 큰 차이 %.2f도 (%s)" % [what, rad_to_deg(worst), where])
	ok(worst < 0.05, "%s: 원래와 %.1f도 다르다(%s)" % [what, rad_to_deg(worst), where])


## VRMA를 Mixamo처럼 바꾼다. 이름을 바꾸고, 처음 자세의 팔을 45도 내리고, 전체를 뒤로 돌린다
func _disguise(from: String, to: String) -> void:
	var data := FileAccess.get_file_as_bytes(from)
	var size := data.decode_u32(12)
	var doc: Dictionary = JSON.parse_string(data.slice(20, 20 + size).get_string_from_utf8())
	doc.erase("extensions")
	doc.erase("extensionsUsed")
	var names := { "UpperArm": "Arm", "LowerArm": "ForeArm", "UpperLeg": "UpLeg", "LowerLeg": "Leg", "Toes": "ToeBase", "UpperChest": "Spine2", "Chest": "Spine1", "ThumbMetacarpal": "HandThumb1", "ThumbProximal": "HandThumb2", "ThumbDistal": "HandThumb3" }
	for finger: String in ["Index", "Middle", "Ring", "Little"]:
		for j in 3:
			names[finger + ["Proximal", "Intermediate", "Distal"][j]] = "Hand%s%d" % ["Pinky" if finger == "Little" else finger, j + 1]
	for n: Dictionary in doc.nodes:
		var side := "Left" if (n.name as String).begins_with("Left") else ("Right" if (n.name as String).begins_with("Right") else "")
		var bone := (n.name as String).trim_prefix(side)
		n.name = "mixamorig:" + side + names.get(bone, bone)
		if bone == "UpperArm": # 움직임의 값은 그대로 두고 처음 자세만 내린다
			var q := Quaternion(Vector3.BACK, -0.785 if side == "Left" else 0.785)
			n.rotation = [q.x, q.y, q.z, q.w]
	doc.nodes.append({ name = "Armature", rotation = [0, 1, 0, 0], children = [0] })
	doc.scenes = [{ nodes = [doc.nodes.size() - 1] }]
	var text := JSON.stringify(doc).to_utf8_buffer()
	while text.size() % 4:
		text.append(0x20)
	var rest := data.slice(20 + size)
	var out := FileAccess.open(to, FileAccess.WRITE)
	for x: int in [Glb.MAGIC, 2, 20 + text.size() + rest.size(), text.size(), 0x4E4F534A]:
		out.store_32(x)
	out.store_buffer(text)
	out.store_buffer(rest)
	out.close()


# ---- 규약 ----

func _module() -> void:
	var spec := _json("/module.json")
	for k: String in ["id", "version", "entry", "depends", "emits", "listens", "data_version"]:
		ok(spec.has(k), "module.json의 %s" % k)
	ok(ResourceLoader.exists(home.path_join(spec.entry)), "진입 파일")
	var ctx := Fake.make()
	var module := Module.new()
	root.add_child(module)
	module.setup(ctx)
	for name: StringName in ctx.bus.heard:
		ok((spec.listens as Array).has(String(name)), "듣는 소식 %s를 module.json에 적었다" % name)
	ok(ctx.bus.heard.size() == spec.listens.size(), "적은 소식을 모두 듣는다")
	ctx.bus.publish(&"character.play", { motion = "wave" })
	ctx.bus.publish(&"dialogue.say", { text = "안녕", emotion = "happy", motion = "wave" })
	ok(true, "캐릭터가 없어도 소식을 받고 멈추지 않는다")
	var avatar := _avatar()
	if avatar:
		root.add_child(avatar)
		var skeleton: Skeleton3D = avatar.find_children("*", "Skeleton3D", true, false)[0]
		ok(module.attach_avatar(avatar, { user_dir = "" }), "캐릭터를 잇는다")
		module.rig.fidgets = false
		await _frames(4)
		ok(ctx.bus.names().has(&"character.ready"), "준비됐다고 알린다")
		ctx.bus.publish(&"dialogue.say", { text = "잘했어! 정말 잘했어!", emotion = "proud", motion = "thumbs_up" })
		await _until(func() -> bool: return module.rig.player.current("upper") != null and module.rig.expression == "proud")
		ok(module.rig.expression == "proud" and module.rig.player.is_playing("thumbs_up") and module.rig.talking(), "대사 하나로 표정, 몸짓, 입이 함께 움직인다")
		ok(ctx.bus.names().has(&"character.motion_started"), "시작을 알린다")
		ctx.bus.publish(&"focus.started", { minutes = 25, task_id = "" })
		ok(module.rig.activity == "focus", "집중이 시작되면 함께 공부한다")
		ctx.bus.publish(&"focus.finished", { minutes = 25, task_id = "" })
		ok(module.rig.activity == "idle", "집중이 끝나면 쉰다")
		ctx.settings.character = { focus_activity = "write", reduce_motion = true }
		ctx.bus.publish(&"character.settings_changed", {})
		ctx.bus.publish(&"focus.started", {})
		ok(module.rig.activity == "write" and module.rig.modifier.still, "설정을 따른다")
		ctx.bus.publish(&"character.look", { target = "window" })
		ctx.bus.publish(&"character.express", { expression = "wink", hold = 0.5 })
		ctx.bus.publish(&"character.mouth", { level = 0.5 })
		ctx.bus.publish(&"character.pet", { press = 0.5 })
		await _frames(3)
		for name: StringName in ctx.bus.names():
			ok(not String(name).begins_with("character.") or (spec.emits as Array).has(String(name)) or (spec.listens as Array).has(String(name)), "보낸 소식 %s를 module.json에 적었다" % name)
		module.teardown()
		await _frames(3)
		ok(not skeleton.get_children().any(func(n: Node) -> bool: return n.name.begins_with("HarinBody") or n.name.begins_with("Prop_")), "붙인 것을 떼어 낸다")
		avatar.free()
	else:
		module.teardown()
	ok(ctx.bus.heard.values().all(func(a: Array) -> bool: return a.is_empty()), "듣던 것을 그만둔다")
	module.free()
	await _frames(2)
	var cached: PackedStringArray = []
	var lib := _open()
	for id: String in lib.manifest.motions:
		if ResourceLoader.has_cached(lib.manifest.motions[id].path):
			cached.append(id)
	ok(cached.is_empty(), "동작을 모두 놓는다(남은 것: %s)" % ", ".join(cached))


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _until(done: Callable, seconds := 3.0) -> void:
	var began := Time.get_ticks_msec()
	while not done.call() and Time.get_ticks_msec() - began < seconds * 1000:
		await process_frame


func _speed() -> void:
	var began := Time.get_ticks_usec()
	var lib := _open()
	var opened := (Time.get_ticks_usec() - began) / 1000.0
	ok(opened < 50, "목록 읽기 %.1fms" % opened)
	lib.close()
	var rig := _rig()
	if rig == null:
		return
	_load(rig, ["wave", "sit_type"])
	rig.set_activity("focus")
	rig.play("wave", { force = true })
	var sum := 0
	for i in 180:
		_step(rig, FRAME)
		sum += rig.modifier.spent
	var each := sum / 180.0
	ok(each < 2000, "몸 계산 %.0f마이크로초" % each)
	print("  목록 읽기 %.1fms, 얼굴 만들기 %dms, 몸 계산 한 번에 %.0f마이크로초, 들고 있는 것 %d개 %.0fKB" % [opened, rig.face.built_ms, each, rig.library.held().size(), rig.library.bytes() / 1024.0])
	_drop(rig)

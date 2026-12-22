extends Node
## 캐릭터 하나를 움직이는 곳. 바깥에서는 이 파일의 함수만 부른다.
##   play(동작), express(표정), look(시선), set_activity(하는 일), say(글), hear(소리 크기), pet(쓰다듬기)

signal motion_started(id: String)
signal motion_finished(id: String, whole: bool)
signal motion_rejected(id: String, reason: String)
signal prop_changed(id: String, hand: String, on: bool) # 책상 위의 같은 물건을 숨기거나 다시 보일 때
signal cue(id: String, name: String) # 종이 넘기는 소리처럼 동작에 맞춰 낼 소리
signal expression_changed(id: String)

const Humanoid := preload("humanoid.gd")
const Library := preload("motion_library.gd")
const Player := preload("motion_player.gd")
const Body := preload("body_modifier.gd")
const Gaze := preload("gaze.gd")
const Blink := preload("blink.gd")
const Mouth := preload("mouth.gd")
const FaceRig := preload("face_rig.gd")
const Secondary := preload("secondary_motion.gd")
const Props := preload("props.gd")

# 한쪽만 움직이는 모양을 만들어 둘 것들
const HALVES: PackedStringArray = ["MTH_Fun", "MTH_Down", "MTH_Up", "MTH_Angry", "BRW_Fun", "BRW_Joy", "BRW_Angry", "BRW_Sorrow", "BRW_Surprised", "EYE_Fun", "EYE_Sorrow", "EYE_Angry"]
const ALWAYS: PackedStringArray = ["mth_a", "mth_i", "mth_u", "mth_e", "mth_o", "eye_close", "eye_close_l", "eye_close_r"]

var library := Library.new()
var body: Humanoid
var player: Player
var modifier: Body
var gaze: Gaze
var blink: Blink
var mouth: Mouth
var face := FaceRig.new()
var secondary := Secondary.new()
var props: Props
var tuning: Dictionary = {}
var home := ""
var expression := "" # 지금 짓고 있는 표정
var activity := "idle"
var chair: Node3D # 이어 두면 의자가 몸과 함께 돈다

var _faces: Array[Dictionary] = [] # { id, res, parts, weight, want, speed, until }
var _face_weight := 1.0
var _waiting_face: Dictionary[StringName, Dictionary] = {}
var _micro_wait := 6.0
var _blush := 0.0
var _act: Dictionary = {}
var _act_left := 0.0
var fidgets := true # 가만히 있을 때 스스로 하는 작은 몸짓
var _fidget_wait := 40.0
var _prefetched := ""
var _counts: Dictionary = {} # 앞 동작 → 다음 동작을 부른 횟수. 자주 이어지는 것을 미리 부른다
var _last_motion := ""
var _rng := RandomNumberGenerator.new()


## 캐릭터를 잇는다. options: camera(나의 눈), chair, user_dir(사람이 넣은 동작), native_springs(기본 true), keep_shapes(true면 모양을 빼지 않는다)
func attach(avatar: Node3D, module_dir: String, options := {}) -> bool:
	home = module_dir
	var found := avatar.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		push_error("뼈대가 없는 캐릭터다")
		return false
	var skeleton: Skeleton3D = found[0]
	tuning = _read(home + "/data/tuning.json")
	library.limit_count = int(tuning.cache.count)
	library.limit_bytes = int(tuning.cache.bytes)
	library.open(home, options.get("user_dir", "user://character"))
	body = Humanoid.new(skeleton)
	for need: StringName in [&"Hips", &"Spine", &"Head", &"RightHand", &"LeftHand"]:
		if not body.has(need):
			push_error("사람 뼈대가 아니다. 없는 뼈: %s" % need)
			return false
	player = Player.new(library, body)
	player.cooldown_seconds = float(tuning.cooldown)
	player.started.connect(_on_started)
	player.finished.connect(func(id: String, whole: bool) -> void: motion_finished.emit(id, whole))
	player.rejected.connect(func(id: String, reason: String) -> void: motion_rejected.emit(id, reason))
	player.event.connect(_on_event)
	library.ready_now.connect(_on_loaded)
	library.failed.connect(_on_failed)
	gaze = Gaze.new(_read(home + "/data/looks.json"), tuning)
	blink = Blink.new(tuning.blink)
	mouth = Mouth.new(tuning.mouth)
	props = Props.new(body, home + "/data/props.json")
	chair = options.get("chair")

	modifier = Body.new()
	modifier.name = "HarinBody"
	skeleton.add_child(modifier)
	skeleton.move_child(modifier, 0) # 머리카락보다 먼저 계산한다
	modifier.start(player, gaze, body, tuning)
	modifier.camera = options.get("camera")
	if options.get("native_springs", true):
		secondary.setup(avatar, skeleton)
	var keep: PackedStringArray = []
	if not options.get("keep_shapes", false):
		keep = _shapes_used()
	face.setup(avatar, skeleton, HALVES, keep)
	_stop_presets(avatar)

	library.want_now(Library.key_of("motion", "sit_rest")) # 첫 화면에 필요한 하나만 기다린다
	set_activity("idle")
	express("neutral", 1.0, 0.0)
	return true


static func _read(path: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return data if data is Dictionary else {}


## 애드온이 넣은 표준 표정 애니메이션이 같은 모양을 덮어쓰지 않게 한다
func _stop_presets(avatar: Node) -> void:
	for p: AnimationPlayer in avatar.find_children("*", "AnimationPlayer", true, false):
		p.stop(true)
		p.active = false


func _shapes_used() -> PackedStringArray:
	var out := ALWAYS.duplicate()
	for id: String in library.manifest.expressions:
		for shape: String in library.manifest.expressions[id].shapes:
			out.append(shape.to_lower())
	# 표준 표정으로 대신할 때 쓰는 모양
	for shape: String in ["all_joy", "all_angry", "all_sorrow", "all_fun", "all_surprised"]:
		out.append(shape)
	return out


# ---- 동작 ----

func play(id: String, options := {}) -> bool:
	if id == "none": # 대본의 'none'은 하던 몸짓을 멈추라는 뜻이다. 바탕 자세는 그대로 둔다
		player.stop("upper")
		player.stop("hands")
		return true
	id = library.manifest.get("aliases", {}).get(id, id)
	id = library.manifest.gestures.get(id, id) # 대본에 적힌 몸짓 이름도 받는다
	if library.info(Library.key_of("motion", id)).get("layer", "") == "full":
		for name: String in tuning.activities: # 바탕 자세를 부르면 그 자세를 쓰는 일로 바꾼다
			if tuning.activities[name][0].motion == id:
				set_activity(name)
				return true
		_act_left = 120.0
	return player.play(id, options)


func stop(layer := "upper", fade := -1.0) -> void:
	player.stop(layer, "", fade)


func release(id := "") -> void:
	player.release(id)


## 하는 일. data/tuning.json의 activities에 적힌 바탕 자세를 돌아가며 쓴다
func set_activity(name: String) -> void:
	if not tuning.activities.has(name):
		return
	activity = name
	if working():
		player.stop("upper")
		player.stop("hands")
	_fidget_wait = _rng.randf_range(20, 40)
	_next_base()


func _next_base() -> void:
	var list: Array = tuning.activities[activity]
	var total := 0.0
	for a: Dictionary in list:
		total += float(a.get("chance", 1))
	var roll := _rng.randf() * total
	_act = list[0]
	for a: Dictionary in list:
		roll -= float(a.get("chance", 1))
		if roll < 0:
			_act = a
			break
	_act_left = _rng.randf_range(_act.time[0], _act.time[1])
	# 앉아 있는지 서 있는지는 바탕 자세가 정한다. 앉아서만 하는 몸짓은 서 있을 때 받아들이지 않는다
	player.posture = library.info(Library.key_of("motion", _act.motion)).get("posture", player.posture)
	var now := player.current("full")
	if now == null or now.id != _act.motion:
		player.play(_act.motion, { force = true })


func working() -> bool:
	return not (tuning.free as Array).has(activity)


func talking() -> bool:
	return mouth.moving()


## 말도 몸짓도 없이 시간이 흐르면 하는 일에 어울리는 작은 몸짓을 스스로 한다
func _fidget(dt: float) -> void:
	var table: Dictionary = tuning.fidgets.get(activity, {})
	if not fidgets or modifier.still or table.is_empty() or player.busy() or talking():
		return
	_fidget_wait -= dt
	if _fidget_wait > 0:
		return
	_fidget_wait = _rng.randf_range(table.every[0], table.every[1])
	player.play(table.motions[_rng.randi() % table.motions.size()], { priority = 10 })


## 말하기 시작하거나 멈춘다. 소리가 없을 때 입을 움직이는 데 쓴다
func talk(on: bool) -> void:
	mouth.talking = on
	if not on:
		mouth.quiet()


func say(text: String, seconds := 0.0) -> float:
	return mouth.read(text, seconds)


func hear(level: float) -> void:
	mouth.hear(level)


func pet(press: float, sway := 0.0) -> void:
	modifier.pet = { press = clampf(press, 0, 1), sway = clampf(sway, -1, 1) }


## target: data/looks.json의 이름, 자리 기준 위치(Vector3), 물체(Node3D), 빈 글이면 습관대로 본다
func look(target: Variant) -> void:
	gaze.directed = null if target == null or (target is String and (target == "" or not gaze.looks.has(target))) else target


# ---- 표정 ----

## hold(초)가 0보다 크면 그만큼 머물고 앞의 표정으로 돌아간다. fade가 0보다 작으면 표정에 적힌 빠르기를 쓴다
func express(id: String, weight := 1.0, fade := -1.0, hold := 0.0) -> void:
	var key := Library.key_of("expression", id)
	var info := library.info(key)
	if info.is_empty() or library.is_bad(key):
		id = library.manifest.fallback.get("expression", "neutral") # 없는 표정이면 평소 얼굴로 둔다
		key = Library.key_of("expression", id)
		info = library.info(key)
		if info.is_empty() or library.is_bad(key):
			return
	if hold <= 0:
		hold = float(info.get("hold", 0.0))
	var ask := { id = id, weight = weight, fade = fade, hold = hold }
	for other: StringName in _waiting_face.keys(): # 늦게 온 앞의 부탁이 새 표정을 덮지 않게 한다
		if (_waiting_face[other].hold > 0) == (hold > 0):
			_waiting_face.erase(other)
	var res := library.want(key)
	if res:
		_put_on(res, ask)
	else:
		_waiting_face[key] = ask


func _put_on(res: Resource, ask: Dictionary) -> void:
	var brief: bool = ask.hold > 0
	for f in _faces:
		if f.brief == brief or not brief:
			f.want = 0.0
			f.speed = float(res.speed)
	var speed: float = res.speed if ask.fade < 0 else 3.0 / maxf(ask.fade, 0.02)
	_faces.append({ id = ask.id, key = Library.key_of("expression", ask.id), res = res, parts = face.resolve(res), weight = 0.0, want = ask.weight, speed = speed, brief = brief, until = ask.hold })
	library.pin(_faces[-1].key)
	if brief:
		return
	expression = ask.id
	_micro_wait = _rng.randf_range(res.micro_every.x, res.micro_every.y)
	expression_changed.emit(ask.id)
	var soon: Array[StringName] = []
	for id: String in res.motions:
		soon.append(Library.key_of("motion", id))
	for id: String in res.micro:
		soon.append(Library.key_of("expression", id))
	library.prefetch(soon)


func _on_loaded(key: StringName, res: Resource) -> void:
	if _waiting_face.has(key):
		var ask := _waiting_face[key]
		_waiting_face.erase(key)
		_put_on(res, ask)


func _on_failed(key: StringName, _reason: String) -> void:
	if _waiting_face.has(key):
		var ask := _waiting_face[key]
		_waiting_face.erase(key)
		if not ask.hold > 0:
			express("neutral", 1.0, ask.fade)


func mood() -> Resource:
	for i in range(_faces.size() - 1, -1, -1):
		if not _faces[i].brief:
			return _faces[i].res
	return null


# ---- 매 프레임 ----

func _on_started(id: String) -> void:
	if _last_motion != "":
		var row: Dictionary = _counts.get_or_add(_last_motion, {})
		row[id] = row.get(id, 0) + 1
	_last_motion = id
	var row: Dictionary = _counts.get(id, {})
	var best := ""
	for next: String in row:
		if best == "" or row[next] > row[best]:
			best = next
	if best != "" and row[best] >= 2:
		library.prefetch([Library.key_of("motion", best)])
	motion_started.emit(id)


func _on_event(id: String, e: Dictionary, on: bool) -> void:
	if e.has("face") and on:
		express(e.face, float(e.get("weight", 1.0)), -1.0, float(e.get("hold", 1.0)))
	if e.has("look"):
		gaze.motion_look = e.look if on else null
	if e.has("prop"):
		if on:
			props.hold(e.prop, e.get("hand", "right"))
		else:
			props.drop(e.prop, e.get("hand", "right"))
		prop_changed.emit(e.prop, e.get("hand", "right"), props.holding().has("%s/%s" % [e.get("hand", "right"), e.prop]))
	if e.has("cue") and on:
		cue.emit(id, e.cue)
	if e.has("blink") and on:
		blink.now(true)


func _process(dt: float) -> void:
	if modifier == null:
		return
	library.poll()
	dt = minf(dt, 0.1)
	_act_left -= dt
	if _act_left <= 0:
		_next_base()
	_fidget(dt)
	var now := mood()
	var busy := player.busy() or talking()
	var typing := player.is_playing("sit_type")
	var work_look: String = _act.get("look", "work")
	if work_look == "typing": # 글쇠를 보다가 화면을 본다
		work_look = "keys" if typing and fmod(modifier.clock, 9.0) < 5.5 else "work"
	modifier.gaze_input = { working = working(), busy = busy, shy = now != null and now.away > 0.4, look = work_look }
	modifier.mood = { tilt = 0.0, nod = 0.0, lean = 0.0 } if now == null or working() and not talking() else { tilt = now.tilt * _face_weight, nod = now.nod * _face_weight, lean = now.lean * _face_weight }
	var upper := player.current("upper")
	var base := player.current("full")
	modifier.look_weight = minf(float(upper.info.get("gaze", 1.0)) if upper else 1.0, float(base.info.get("gaze", 1.0)) if base else 1.0)
	_talk_layer()
	_update_face(dt, now)
	if chair:
		chair.rotation.y = modifier.chair_yaw


## 말하는 동안만 고갯짓을 더한다. 몸짓을 하고 있으면 겹치지 않게 뺀다
func _talk_layer() -> void:
	var want := talking() and player.current("upper") == null
	var lively: bool = expression in ["happy", "laugh", "smirk", "proud"] and library.manifest.motions.has("add_chat")
	var id := "add_chat" if lively else "add_talk"
	if not library.manifest.motions.has(id):
		return
	if want and not player.is_playing(id):
		player.stop("additive", "add_talk" if lively else "add_chat")
		player.play(id)
	elif not want:
		player.stop("additive", "add_talk")
		player.stop("additive", "add_chat")


func _update_face(dt: float, now: Resource) -> void:
	_micro_wait -= dt
	if now != null and _micro_wait <= 0 and not (now.micro as PackedStringArray).is_empty():
		_micro_wait = _rng.randf_range(now.micro_every.x, now.micro_every.y)
		express(now.micro[_rng.randi() % now.micro.size()], _rng.randf_range(0.6, 1.0))
	var sum: Dictionary[String, float] = {}
	var blush := 0.0
	var brief := 0.0
	for i in range(_faces.size() - 1, -1, -1):
		var f := _faces[i]
		if f.brief and f.want > 0:
			f.until -= dt
			if f.until <= 0:
				f.want = 0.0
		f.weight += (f.want - f.weight) * (1 - exp(-dt * f.speed))
		if f.want <= 0 and f.weight < 0.004:
			library.unpin(f.key)
			_faces.remove_at(i)
			continue
		if f.brief:
			brief = maxf(brief, f.weight)
	for f in _faces:
		var k: float = f.weight if f.brief else f.weight * (1 - brief * 0.75) # 스치는 표정이 나올 때 앞의 표정은 물러난다
		for part: String in f.parts:
			sum[part] = minf(sum.get(part, 0.0) + f.parts[part] * k, 1.0)
		blush = maxf(blush, f.res.blush * f.weight)
	# 눈꺼풀. 웃는 눈과 깜빡임이 겹치면 눈이 깨져 보인다
	var reading := working() and not talking()
	var shut := blink.update(dt, "talk" if talking() else ("read" if reading else "rest"), now.blink_rate if now else 1.0, gaze.turned)
	var smiling := maxf(sum.get("all_joy", 0.0), sum.get("eye_joy", 0.0))
	var lids := maxf(sum.get("eye_close", 0.0), maxf(shut, _lids(now)))
	sum["eye_close"] = lids * clampf(1.0 - maxf(smiling, maxf(sum.get("eye_close_l", 0.0), sum.get("eye_close_r", 0.0))) * 1.6, 0, 1)
	for v: String in Mouth.SHAPES:
		var part: String = String(Mouth.SHAPES[v]).to_lower()
		sum[part] = maxf(sum.get(part, 0.0), mouth.weights[v])
	mouth.update(dt)
	for part in face.values:
		face.values[part] = 0.0
	for part in sum:
		face.set_value(part, sum[part])
	face.apply()
	blush = maxf(blush, modifier.pet.press * tuning.pet.blush)
	_blush += (blush - _blush) * (1 - exp(-dt * tuning.blush_speed))
	face.set_blush(_blush)


func _lids(now: Resource) -> float:
	return now.lids if now else 0.0


## 불러온 것을 모두 놓고 캐릭터를 원래대로 돌려놓는다
func detach() -> void:
	if modifier == null:
		return
	player.close()
	props.drop_all()
	library.close()
	_faces.clear()
	modifier.queue_free()
	modifier = null
	if secondary.simulator:
		secondary.simulator.queue_free()
		secondary.simulator = null

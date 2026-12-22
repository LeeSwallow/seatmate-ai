extends RefCounted
## 동작을 층으로 쌓아 섞는다.
##   full(바탕 자세) → upper(상체 몸짓) → hands(손만) → head(고개만) → additive(더하는 움직임)
## 같은 층에서 새 동작이 오면 앞의 동작 위로 스며들고, 끝나면 스며 나가 아래 층이 다시 보인다.

signal started(id: String)
signal finished(id: String, whole: bool)
signal rejected(id: String, reason: String)
signal event(id: String, what: Dictionary, on: bool)

const Humanoid := preload("humanoid.gd")
const Library := preload("motion_library.gd")
const LAYERS: Array[String] = ["full", "upper", "hands", "head", "additive"]
const PATIENCE := 1.2 # 부른 동작이 이보다 늦게 준비되면 버린다. 때를 놓친 몸짓은 어색하다
const SAFE_HIPS := Vector3(0, 0.605, -0.0134)
const FADE := { full = [0.55, 0.55], upper = [0.28, 0.4], hands = [0.2, 0.3], head = [0.12, 0.2], additive = [0.5, 0.6] }

class Voice:
	var id: String
	var key: StringName
	var info: Dictionary
	var anim: Animation
	var layer: String
	var priority: int
	var time := 0.0
	var speed := 1.0
	var weight := 0.0
	var rise := 1.0 # 초당 늘거나 주는 양
	var leaving := false
	var hold := false # hold로 정한 시각에서 멈춰 기다린다
	var turns: PackedInt32Array = [] # [뼈, 트랙]을 번갈아 적는다
	var hips := -1
	var arms: Dictionary[StringName, bool] = {}
	var pins: Dictionary[StringName, PackedInt32Array] = {} # 이름 → [자리, 방향, 세기]
	var fired: Dictionary[int, bool] = {}

	func eased() -> float:
		return smoothstep(0.0, 1.0, weight)

var library: Library
var body: Humanoid
var posture := "seated"
var cooldown_seconds := 60.0
var clock := 0.0
## 뼈마다 섞은 결과. 몸을 움직이는 쪽(body_modifier.gd)이 읽어 간다
var pose: Array[Quaternion] = []
var hips := Vector3.ZERO
var covered := false # 바탕 자세가 하나라도 있는가

var _voices: Dictionary[String, Array] = {}
var _waiting: Dictionary[StringName, Dictionary] = {}
var _cooldowns: Dictionary[String, float] = {}
var _queue: Array[Dictionary] = []


func _init(lib: Library, humanoid: Humanoid) -> void:
	library = lib
	body = humanoid
	for layer in LAYERS:
		_voices[layer] = []
	pose.resize(body.skeleton.get_bone_count())
	for i in pose.size():
		pose[i] = body.skeleton.get_bone_rest(i).basis.get_rotation_quaternion()
	library.ready_now.connect(_on_ready)
	library.failed.connect(_on_failed)


## 동작을 부른다. 받아들이면 true.
## options: priority(정수), fade(초), hold(true면 놓아 줄 때까지 버틴다), force(쉬는 시간 무시), queue(지금 안 되면 기다린다), speed
func play(id: String, options := {}) -> bool:
	var key := Library.key_of("motion", id)
	var info := library.info(key)
	if info.is_empty():
		return _reject(id, "없는 동작")
	if library.is_bad(key):
		return _reject(id, "읽지 못한 동작")
	if not info.get("posture", "any") in ["any", posture]:
		return _reject(id, "지금 자세에서 할 수 없다")
	var group: String = info.get("cooldown", "")
	if group != "" and not options.get("force", false) and clock - _cooldowns.get(group, -INF) < cooldown_seconds:
		return _reject(id, "방금 비슷한 손짓을 했다")
	var priority := int(options.get("priority", info.get("priority", 0)))
	var now := current(info.layer)
	if now != null and info.layer != "additive" and not _may_interrupt(now, priority, options.get("force", false)):
		if options.get("queue", false) and _queue.size() < 4:
			_queue.append({ id = id, options = options, until = clock + 6.0 })
			return true
		return _reject(id, "더 중요한 동작을 하고 있다")
	if group != "":
		_cooldowns[group] = clock
	# 같은 층에서 아직 읽는 중인 동작은 새 부탁이 대신한다
	for other: StringName in _waiting.keys():
		if _waiting[other].info.layer == info.layer and info.layer != "additive":
			_waiting.erase(other)
	var ask := { id = id, info = info, options = options, priority = priority, since = clock }
	var anim := library.want(key) as Animation
	if anim != null:
		_begin(key, anim, ask)
	else:
		_waiting[key] = ask
	return true


## 더 중요하면 바로, 같으면 조금 보여 준 뒤에, 덜 중요하면 끝날 때까지 끼어들지 못한다. 끝나 가는 동작은 누구나 바꿀 수 있다
func _may_interrupt(now: Voice, priority: int, force: bool) -> bool:
	if force or now.leaving or now.layer == "full" or priority > now.priority:
		return true
	if priority < now.priority:
		return false
	return now.hold or now.time >= float(now.info.get("min_play", 0.35))


func _reject(id: String, reason: String) -> bool:
	rejected.emit(id, reason)
	return false


## 층의 맨 위에서 지금 보이는 동작
func current(layer: String) -> Voice:
	var list: Array = _voices[layer]
	for i in range(list.size() - 1, -1, -1):
		if not (list[i] as Voice).leaving:
			return list[i]
	return null


func is_playing(id: String) -> bool:
	for layer in LAYERS:
		for v: Voice in _voices[layer]:
			if v.id == id and not v.leaving:
				return true
	return _waiting.has(Library.key_of("motion", id))


func busy() -> bool:
	return current("upper") != null or current("hands") != null or current("head") != null


## 층을 비운다. 이름을 주면 그 동작만 멈춘다
func stop(layer: String, id := "", fade := -1.0) -> void:
	for v: Voice in _voices[layer]:
		if not v.leaving and (id == "" or v.id == id):
			_leave(v, fade)
	for key: StringName in _waiting.keys():
		if _waiting[key].info.layer == layer and (id == "" or _waiting[key].id == id):
			_waiting.erase(key)


## 버티고 있는 동작(hold)을 놓아 끝까지 가게 한다
func release(id := "") -> void:
	for layer in LAYERS:
		for v: Voice in _voices[layer]:
			if id == "" or v.id == id:
				v.hold = false


func _leave(v: Voice, fade := -1.0) -> void:
	v.leaving = true
	v.rise = -1.0 / maxf(fade if fade >= 0 else float(v.info.get("fade_out", FADE[v.layer][1])), 0.01)


func _begin(key: StringName, anim: Animation, ask: Dictionary) -> void:
	var v := Voice.new()
	v.id = ask.id
	v.key = key
	v.info = ask.info
	v.anim = anim
	v.layer = v.info.layer
	v.priority = ask.priority
	v.speed = float(ask.options.get("speed", 1.0))
	v.hold = bool(ask.options.get("hold", false)) and v.info.has("hold")
	var fade := float(ask.options.get("fade", v.info.get("fade_in", FADE[v.layer][0])))
	var list: Array = _voices[v.layer]
	if v.layer == "full" and list.is_empty() and _is_first():
		v.weight = 1.0
	v.rise = 1.0 / maxf(fade, 0.01)
	_map(v)
	library.pin(key)
	# 새 상체 동작이 쓰는 팔을 손 층이 붙들고 있으면 놓게 한다
	if v.layer == "upper":
		for other: Voice in _voices["hands"]:
			for arm in v.arms:
				if other.arms.has(arm) and other.priority <= v.priority:
					_leave(other)
	if v.layer == "additive":
		for other: Voice in list:
			if other.id == v.id and not other.leaving:
				library.unpin(key)
				return
	elif v.layer != "full": # 바탕 자세는 새것이 다 덮으면 저절로 치워진다
		for other: Voice in list:
			if not other.leaving:
				_leave(other, fade * 1.6)
	list.append(v)
	started.emit(v.id)
	var next: Array[StringName] = []
	for id: String in v.info.get("next", []):
		next.append(Library.key_of("motion", id))
	library.prefetch(next)


func _is_first() -> bool:
	return not covered


func _map(v: Voice) -> void:
	for i in v.anim.get_track_count():
		var path := v.anim.track_get_path(i)
		var name := StringName(path.get_concatenated_subnames())
		if String(path).begins_with("IK:"):
			var p := v.pins.get(name, PackedInt32Array([-1, -1, -1])) as PackedInt32Array
			p[{ Animation.TYPE_POSITION_3D: 0, Animation.TYPE_ROTATION_3D: 1, Animation.TYPE_BLEND_SHAPE: 2 }[v.anim.track_get_type(i)]] = i
			v.pins[name] = p
			continue
		var b := body.skeleton.find_bone(name)
		if b < 0:
			continue
		match v.anim.track_get_type(i):
			Animation.TYPE_ROTATION_3D:
				v.turns.append(b)
				v.turns.append(i)
				if name == &"RightUpperArm":
					v.arms[&"right"] = true
				elif name == &"LeftUpperArm":
					v.arms[&"left"] = true
			Animation.TYPE_POSITION_3D:
				if name == &"Hips":
					v.hips = i


func _on_ready(key: StringName, res: Resource) -> void:
	if not _waiting.has(key):
		return
	var ask := _waiting[key]
	_waiting.erase(key)
	if ask.info.layer != "full" and clock - float(ask.since) > PATIENCE:
		_reject(ask.id, "너무 늦게 준비됐다")
		return
	_begin(key, res as Animation, ask)


func _on_failed(key: StringName, reason: String) -> void:
	if not _waiting.has(key):
		return
	var ask := _waiting[key]
	_waiting.erase(key)
	_reject(ask.id, reason)
	# 바탕 자세를 읽지 못하면 정해 둔 자세로 넘어간다. 몸짓이면 하던 대로 둔다
	var fallback: String = library.manifest.get("fallback", {}).get("motion", "")
	if ask.info.layer == "full" and fallback != "" and ask.id != fallback:
		play(fallback, { force = true })


func advance(dt: float) -> void:
	clock += dt
	for layer in LAYERS:
		var list: Array = _voices[layer]
		var solid := -1 # 이 아래는 가려져 보이지 않는다
		for i in list.size():
			var v: Voice = list[i]
			v.weight = clampf(v.weight + v.rise * dt, 0.0, 1.0)
			var before := v.time
			v.time += dt * v.speed
			var stay := float(v.info.get("hold", 0.0))
			if v.hold and v.time > stay:
				v.time = stay
			_fire(v, before)
			if v.anim.loop_mode == Animation.LOOP_NONE and not v.leaving:
				var out := float(v.info.get("fade_out", FADE[layer][1]))
				if v.time >= v.anim.length - out:
					_leave(v)
					v.fired[-1] = true # 끝까지 보여 준 동작
			if v.weight >= 1.0 and not v.leaving and layer == "full":
				solid = i
		for i in range(list.size() - 1, -1, -1):
			var v: Voice = list[i]
			if (v.leaving and v.weight <= 0.0) or i < solid:
				list.remove_at(i)
				_end(v)
	if not _queue.is_empty():
		var ask := _queue[0]
		if clock > float(ask.until):
			_queue.pop_front()
			_reject(ask.id, "기다리다 때를 놓쳤다")
		else:
			var now := current(library.info(Library.key_of("motion", ask.id)).layer)
			if now == null:
				_queue.pop_front()
				var options: Dictionary = (ask.options as Dictionary).duplicate()
				options.queue = false
				play(ask.id, options)


func _end(v: Voice) -> void:
	for i: int in v.fired:
		if i >= 0 and v.fired[i]:
			event.emit(v.id, v.info.events[i], false)
	library.unpin(v.key)
	finished.emit(v.id, v.fired.has(-1))


## 동작에 적힌 일(물건 들기, 표정, 시선, 소리)을 그 시각에 알린다. fired는 true면 켜 둔 일, false면 끝난 일이다
func _fire(v: Voice, before: float) -> void:
	var events: Array = v.info.get("events", [])
	if events.is_empty():
		return
	var loops := v.anim.loop_mode != Animation.LOOP_NONE
	var again := loops and floorf(before / v.anim.length) != floorf(v.time / v.anim.length)
	for i in events.size():
		var e: Dictionary = events[i]
		if again and v.fired.get(i, true) == false:
			v.fired.erase(i) # 되풀이할 때마다 다시 알린다
		if not v.fired.has(i):
			if not v.leaving and (fmod(v.time, v.anim.length) if loops else v.time) >= float(e.get("at", 0.0)):
				v.fired[i] = e.has("until") or e.has("prop") or e.has("look")
				event.emit(v.id, e, true)
		elif v.fired[i] and ((e.has("until") and v.time >= float(e.until)) or (v.leaving and v.weight < 0.5)):
			v.fired[i] = false
			event.emit(v.id, e, false)


## 층을 차례로 쌓아 pose에 적는다. pins에는 손이 붙들려 있어야 할 자리를 모은다
func evaluate(pins: Dictionary) -> void:
	for arm in Humanoid.ARMS:
		pins[arm] = []
	if _voices["full"].is_empty(): # 바탕 자세를 하나도 읽지 못했을 때. 두 팔을 벌리고 서 있지 않게 한다
		_safe_pose()
	for layer in LAYERS:
		for v: Voice in _voices[layer]:
			var w := v.eased()
			if w <= 0.0:
				continue
			var t := v.time
			if v.anim.loop_mode != Animation.LOOP_NONE:
				t = fposmod(t, v.anim.length)
			else:
				t = minf(t, v.anim.length)
			var turns := v.turns
			if layer == "additive":
				for i in range(0, turns.size(), 2):
					var b := turns[i]
					pose[b] = pose[b] * Quaternion.IDENTITY.slerp(v.anim.rotation_track_interpolate(turns[i + 1], t), w)
				continue
			if w >= 1.0:
				for i in range(0, turns.size(), 2):
					pose[turns[i]] = v.anim.rotation_track_interpolate(turns[i + 1], t)
			else:
				for i in range(0, turns.size(), 2):
					var b := turns[i]
					pose[b] = pose[b].slerp(v.anim.rotation_track_interpolate(turns[i + 1], t), w)
			if v.hips >= 0:
				var at := v.anim.position_track_interpolate(v.hips, t) * body.skeleton.motion_scale
				hips = at if not covered else hips.lerp(at, w)
			if layer == "full":
				covered = true
			for arm: StringName in v.arms:
				pins[arm].append(_pin(v, arm, t, w))


func _pin(v: Voice, arm: StringName, t: float, w: float) -> Dictionary:
	var out := { weight = w, desk = 0.0, head = 0.0 }
	for space: String in ["desk", "head"]:
		var p := v.pins.get(StringName("%s_%s" % [arm, space]), PackedInt32Array()) as PackedInt32Array
		if p.is_empty():
			continue
		out[space] = v.anim.blend_shape_track_interpolate(p[2], t)
		if out[space] > 0.004:
			out[space + "_at"] = v.anim.position_track_interpolate(p[0], t)
			out[space + "_turn"] = v.anim.rotation_track_interpolate(p[1], t)
	return out


## 파일 없이도 앉아 있게 하는 자세
func _safe_pose() -> void:
	hips = SAFE_HIPS
	for name: StringName in body.index:
		var turn := Quaternion.IDENTITY
		match name:
			&"LeftUpperLeg", &"RightUpperLeg": turn = Humanoid.euler(-1.4)
			&"LeftLowerLeg", &"RightLowerLeg": turn = Humanoid.euler(1.4)
			&"RightUpperArm": turn = Humanoid.euler(0, 0, 1.2)
			&"LeftUpperArm": turn = Humanoid.euler(0, 0, -1.2)
			&"RightLowerArm": turn = Humanoid.euler(0, 1.1)
			&"LeftLowerArm": turn = Humanoid.euler(0, -1.1)
		var b := body.index[name]
		pose[b] = body.pose_from_turn(b, turn)


func close() -> void:
	for layer in LAYERS:
		for v: Voice in _voices[layer]:
			library.unpin(v.key)
		_voices[layer].clear()
	_waiting.clear()
	_queue.clear()


## 시험과 디버그 화면에서 본다
func snapshot() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for layer in LAYERS:
		for v: Voice in _voices[layer]:
			out.append({ id = v.id, layer = layer, time = v.time, weight = v.weight, leaving = v.leaving, priority = v.priority })
	return out

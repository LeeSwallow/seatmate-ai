extends Node
## 본 앱이 부르는 진입점. 통로(bus)로 온 소식을 캐릭터의 몸과 얼굴로 옮긴다.
## 캐릭터는 본 앱이 만든다. ctx.avatar로 주거나 나중에 attach_avatar()로 잇는다.

const Rig := preload("core/character_rig.gd")

var rig: Rig
var ctx: Dictionary = {}
var _subscribed: Array = []


func setup(context: Dictionary) -> void:
	ctx = context
	var bus: Variant = ctx.get("bus")
	if bus != null:
		_listen(&"character.play", func(d: Dictionary) -> void: _play(d))
		_listen(&"character.stop", func(d: Dictionary) -> void: if rig: rig.stop(d.get("layer", "upper"), float(d.get("fade", -1))))
		_listen(&"character.release", func(d: Dictionary) -> void: if rig: rig.release(d.get("motion", "")))
		_listen(&"character.express", func(d: Dictionary) -> void: if rig: rig.express(d.get("expression", "neutral"), float(d.get("weight", 1)), float(d.get("fade", -1)), float(d.get("hold", 0))))
		_listen(&"character.look", func(d: Dictionary) -> void: if rig: rig.look(d.get("target")))
		_listen(&"character.activity", func(d: Dictionary) -> void: if rig: rig.set_activity(d.get("name", "idle")))
		_listen(&"character.talk", func(d: Dictionary) -> void: if rig: rig.talk(d.get("on", false)))
		_listen(&"character.mouth", _mouth)
		_listen(&"character.pet", func(d: Dictionary) -> void: if rig: rig.pet(float(d.get("press", 0)), float(d.get("sway", 0))))
		_listen(&"character.settings_changed", func(_d: Dictionary) -> void: apply_settings())
		_listen(&"dialogue.say", _say)
		_listen(&"focus.started", func(_d: Dictionary) -> void: if rig: rig.set_activity(_setting("focus_activity", "focus")))
		_listen(&"focus.finished", func(_d: Dictionary) -> void: if rig: rig.set_activity("idle"))
	if ctx.get("avatar") is Node3D:
		attach_avatar(ctx.avatar, { camera = ctx.get("camera"), chair = ctx.get("chair") })


## 캐릭터를 잇는다. 옷이나 캐릭터를 바꾸면 다시 부른다
func attach_avatar(avatar: Node3D, options := {}) -> bool:
	if rig:
		rig.detach()
		rig.queue_free()
	rig = Rig.new()
	rig.name = "CharacterRig"
	add_child(rig)
	if not rig.attach(avatar, (get_script() as Script).resource_path.get_base_dir(), options):
		rig.queue_free()
		rig = null
		return false
	rig.motion_started.connect(func(id: String) -> void: _tell(&"character.motion_started", { motion = id }))
	rig.motion_finished.connect(func(id: String, whole: bool) -> void: _tell(&"character.motion_finished", { motion = id, whole = whole }))
	rig.motion_rejected.connect(func(id: String, reason: String) -> void: _tell(&"character.motion_rejected", { motion = id, reason = reason }))
	rig.prop_changed.connect(func(id: String, hand: String, on: bool) -> void: _tell(&"character.prop", { prop = id, hand = hand, on = on }))
	rig.cue.connect(func(id: String, name: String) -> void: _tell(&"character.cue", { motion = id, cue = name }))
	apply_settings()
	_announce(rig)
	return true


## 새로 만든 얼굴은 첫 프레임에 그려지지 않는다. 두 프레임 뒤에 알리니, 본 앱은 이 소식을 듣고 가림막을 걷는다
func _announce(made: Rig) -> void:
	for i in 2:
		await get_tree().process_frame
	if rig != made or not is_instance_valid(made):
		return
	_tell(&"character.ready", { motions = rig.library.manifest.motions.size(), expressions = rig.library.manifest.expressions.size() })


## 설정(ctx.settings.character)이 바뀌면 다시 읽는다. reduce_motion, fidgets, focus_activity, desk_height, seat_height, hair
func apply_settings() -> void:
	var s: Variant = ctx.get("settings")
	if rig == null or not s is Dictionary:
		return
	var mine: Dictionary = s.get("character", {})
	rig.modifier.still = mine.get("reduce_motion", false)
	rig.fidgets = mine.get("fidgets", true)
	rig.modifier.desk_offset = float(mine.get("desk_height", rig.tuning.desk)) - float(rig.tuning.desk)
	rig.modifier.seat_offset = float(mine.get("seat_height", rig.tuning.seat)) - float(rig.tuning.seat)
	rig.secondary.tune(mine.get("hair", {}))


func _setting(name: String, fallback: Variant) -> Variant:
	var s: Variant = ctx.get("settings")
	return (s.get("character", {}) as Dictionary).get(name, fallback) if s is Dictionary else fallback


func _play(d: Dictionary) -> void:
	if rig == null:
		return
	var options := {}
	for k: String in ["priority", "fade", "hold", "force", "queue", "speed"]:
		if d.has(k):
			options[k] = d[k]
	rig.play(String(d.get("motion", "")), options)


func _mouth(d: Dictionary) -> void:
	if rig == null:
		return
	if d.has("level"):
		rig.hear(float(d.level))
	if d.has("visemes"):
		rig.mouth.shape(d.visemes)
	if d.has("text"):
		rig.say(d.text, float(d.get("seconds", 0)))


func _say(d: Dictionary) -> void:
	if rig == null:
		return
	if d.has("emotion"):
		rig.express(d.emotion)
	if String(d.get("motion", "none")) != "none":
		rig.play(d.motion)
	if d.get("text", "") != "":
		rig.say(d.text, float(d.get("seconds", 0)))


func _listen(name: StringName, to: Callable) -> void:
	ctx.bus.subscribe(name, to)
	_subscribed.append([name, to])


func _tell(name: StringName, data: Dictionary) -> void:
	if ctx.get("bus") != null:
		ctx.bus.publish(name, data)


func teardown() -> void:
	if ctx.get("bus") != null and ctx.bus.has_method("unsubscribe"):
		for s: Array in _subscribed:
			ctx.bus.unsubscribe(s[0], s[1])
	_subscribed.clear()
	if rig:
		rig.detach()
		rig.queue_free()
		rig = null

extends Node
## 앉을 때, 집중을 시작하고 끝낼 때처럼 정해진 순간에 하린이 하는 한마디. 이 문구만 소리가 난다.
##   bus.publish(&"voice.cue", { when = "arrive" })  → dialogue.say { text, emotion, motion, clip }
## 소리는 scripts/voice-clips.ts로 미리 만들어 clips/에 넣어 둔다. 앱은 소리를 만들지 않으므로 음성 모델이 필요 없다.
## 설정에서 목소리를 끄면 clip이 빈 채로 나가고, 글과 표정은 그대로 나온다.

const TABLE := preload("data/phrases.json")

var on := true
var _ctx: Dictionary = {}
var _last := {} # when → 바로 앞에 한 말


func setup(ctx: Dictionary) -> void:
	_ctx = ctx
	ctx.bus.subscribe(&"voice.cue", _on_cue)
	ctx.bus.subscribe(&"settings.changed", _on_settings)
	_on_settings(ctx.get("settings", {}))


func teardown() -> void:
	if _ctx:
		_ctx.bus.unsubscribe(&"voice.cue", _on_cue)
		_ctx.bus.unsubscribe(&"settings.changed", _on_settings)
	_ctx = {}


func _on_settings(values: Dictionary) -> void:
	if values.get("voice") is Dictionary:
		on = values.voice.get("on", true) == true


func _on_cue(data: Dictionary) -> void:
	var said := pick(str(data.get("when", "")), str(data.get("place", "campus")), int(data.get("level", 1)), _ctx.clock.now_unix())
	if said:
		_ctx.bus.publish(&"dialogue.say", { text = said.text, emotion = said.emotion, motion = said.motion, clip = clip_of(said) if on else "" })


## 때와 사이에 맞는 문구 가운데 하나. 방금 한 말은 되풀이하지 않는다. 없으면 {}
func pick(when: String, place: String, level: int, unix: float) -> Dictionary:
	var time := time_of_day(unix)
	var fit: Array = TABLE.data.phrases.filter(func(p: Dictionary) -> bool:
		return p.when == when and p.place == place and p.get("time", time) == time and (not p.has("level") or p.level.any(func(l: float) -> bool: return int(l) == level)))
	var fresh := fit.filter(func(p: Dictionary) -> bool: return p.id != _last.get(when))
	if fit.is_empty():
		return {}
	var one: Dictionary = (fresh if fresh else fit).pick_random()
	_last[when] = one.id
	return one


## 웹 shared/rules.ts의 timeOfDay와 같다
static func time_of_day(unix: float) -> String:
	var bias: int = Time.get_time_zone_from_system().bias
	var hour := int(Time.get_datetime_dict_from_unix_time(int(unix) + bias * 60).hour)
	return "morning" if hour >= 5 and hour < 11 else "day" if hour >= 11 and hour < 17 else "sunset" if hour >= 17 and hour < 20 else "night"


static func clip_of(phrase: Dictionary) -> String:
	return (TABLE as Resource).resource_path.get_base_dir().get_base_dir().path_join("clips").path_join(phrase.clip) if phrase.clip else ""

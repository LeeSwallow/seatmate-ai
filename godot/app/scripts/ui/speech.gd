extends Node
## 하린이 하는 말을 차례로 보여 준다. 소리가 있으면 소리에 맞추고, 없으면 읽을 만큼 기다리며 입만 움직인다.
## 어떤 모듈이 한 말이든 dialogue.say 하나로 오고, 소리가 나는지는 clip이 있는지로만 정해진다.

const Character := preload("../character/character.gd")
const MOST := 6 # 밀린 말이 이보다 많으면 오래된 것부터 버린다

signal shown(text: String) # 빈 글이면 말풍선을 닫는다

var harin: Character
var player: AudioStreamPlayer
var _waiting: Array = []
var _left := 0.0 # 지금 말이 끝날 때까지
var _calm := 0.0 # 표정을 거둘 때까지
var _talking := false


func say(line: Dictionary) -> void:
	_waiting.append(line)
	if _waiting.size() > MOST:
		_waiting.pop_front()


## 하던 말을 그만둔다. 사용자가 새로 말을 걸었을 때
func hush() -> void:
	_waiting.clear()
	player.stop()
	_left = 0.0
	_stop_mouth()


static func reading_time(text: String) -> float:
	return clampf(1.2 + text.length() * 0.085, 1.8, 9.0)


func _process(dt: float) -> void:
	if _left > 0.0:
		_left -= dt
		if _left <= 0.0:
			_stop_mouth()
			_calm = 2.2
	elif _waiting:
		_start(_waiting.pop_front())
	elif _calm > 0.0:
		_calm -= dt
		if _calm <= 0.0:
			harin.emotion = "neutral"
			shown.emit("")


func _start(line: Dictionary) -> void:
	var text := str(line.get("text", ""))
	if text == "":
		return
	var clip := str(line.get("clip", ""))
	var sound: AudioStream = load(clip) if clip != "" and ResourceLoader.exists(clip) else null
	harin.emotion = line.get("emotion", "neutral")
	if line.get("motion", "none") != "none":
		harin.play(line.motion)
	harin.fake_talk = sound == null
	harin.activity.send("SPEAK")
	_talking = true
	_left = reading_time(text)
	if sound:
		player.stream = sound
		player.play()
		_left = sound.get_length() + 0.35
	shown.emit(text)


func _stop_mouth() -> void:
	if _talking:
		harin.activity.send("HUSH")
	_talking = false
	harin.fake_talk = false

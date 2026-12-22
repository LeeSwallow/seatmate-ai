extends RefCounted
## 접어 둔 쪽지. 하린이 예측을 먼저 적고 접는다. 적은 뒤에는 바꾸지 않는다. (웹 버전 src/notes.ts)
## 덜 하는 쪽이 유리해지지 않게, 그만두거나 하루가 지난 쪽지는 승패 없이 사라진다.

const PROMISES: Array[String] = ["coffee", "lunch", "truth", "wish"]
const NAMES := {"coffee": "커피 사기", "lunch": "점심 사기", "truth": "질문 하나에 솔직하게 답하기", "wish": "소원 하나 들어주기"}
const AT_CAMPUS := {"coffee": "자판기 음료수 사기", "lunch": "학식 사기"}


static func promise_name(id: String, place: String) -> String:
	return AT_CAMPUS[id] if place == "campus" and AT_CAMPUS.has(id) else NAMES.get(id, "")


## 지금 예측할 수 있는 것. today는 오늘 남은 할 일
static func topics(note: Variant, today: Array) -> Array:
	if note is Dictionary and not note.is_empty():
		return []
	return ["first", "next"] if today.size() >= 2 else ["next"]


## today: [{id, text}], lengths: 최근 집중 길이들(오래된 것부터)
static func write(topic: String, pick: String, day: String, at: float, level: int, today: Array, lengths: Array) -> Dictionary:
	var note := {topic = topic, pick = pick, day = day, at = at, promise = PROMISES[clampi(level, 1, 4) - 1]}
	if topic == "first":
		# 하린의 짐작: 짧고 쉬워 보이는 일부터 끝낼 것이다
		if today.is_empty():
			return {}
		var guess: Dictionary = today[0]
		for t: Dictionary in today:
			if String(t.text).length() < String(guess.text).length():
				guess = t
		note.text = "%s부터 끝낼 것 같다" % guess.text
		note.task_id = guess.id
		return note
	# 하린의 짐작: 늘 하던 만큼 할 것이다
	var times := {}
	for m: int in lengths.slice(-12):
		times[m] = times.get(m, 0) + 1
	var minutes := 25
	var most := 0
	for m: int in times:
		if times[m] > most:
			most = times[m]
			minutes = m
	note.text = "이번엔 %d분 할 것 같다" % minutes
	note.minutes = minutes
	return note


## 일어난 일로 결과가 정해졌는지 본다. 바뀌었으면 참
static func judge(note: Variant, finished := "", focused := 0) -> bool:
	if not note is Dictionary or note.is_empty() or note.has("result"):
		return false
	var hit: bool
	if note.topic == "first" and finished != "":
		hit = finished == note.get("task_id")
	elif note.topic == "next" and focused > 0:
		hit = focused == int(note.get("minutes", 0))
	else:
		return false
	note.result = "won" if (note.pick == "hit") == hit else "lost"
	return true


static func is_stale(note: Variant, day: String) -> bool:
	return note is Dictionary and not note.is_empty() and not note.has("result") and note.get("day") != day

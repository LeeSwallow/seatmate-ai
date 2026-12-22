extends RefCounted
## 웹 버전(Study-Companion)의 data/companion.json에서 할 일을 가져온다. 원본은 읽기만 한다.
## 가져온 일은 웹에서 쓰던 id를 그대로 써서, 여러 번 가져와도 겹치지 않는다.

const Day := preload("day.gd")
const Book := preload("book.gd")


## {ok, why, tasks, open, done, logs, skipped}
static func read(path: String, today: String) -> Dictionary:
	var out := {ok = false, why = "", tasks = [], open = 0, done = 0, logs = 0, skipped = 0}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		out.why = "파일을 열 수 없습니다"
		return out
	var json := JSON.new()
	var bad := json.parse(file.get_as_text()) != OK
	file.close()
	if bad or not json.data is Dictionary:
		out.why = "웹 버전의 저장 파일이 아닙니다"
		return out
	var state: Dictionary = json.data
	# 서버 파일은 {rev, data}로 한 겹 싸여 있고, 브라우저에서 내보낸 것은 알맹이만 있다
	if state.get("data") is Dictionary:
		state = state.data
	if not state.get("tasks") is Array:
		out.why = "할 일이 들어 있지 않은 파일입니다"
		return out
	var logs := {}
	for s: Variant in state.get("sessions", []) if state.get("sessions") is Array else []:
		if s is Dictionary and s.get("taskId") is String and s.get("minutes") is float and s.minutes > 0:
			if not logs.has(s.taskId):
				logs[s.taskId] = []
			logs[s.taskId].append({at = int(s.get("ended", 0)), minutes = int(s.minutes)})
	for raw: Variant in state.tasks:
		var t := convert_task(raw, today)
		if t.is_empty():
			out.skipped += 1
			continue
		t.focus = logs.get(t.id, [])
		out.logs += t.focus.size()
		out[("open" if t.done == null else "done")] += 1
		out.tasks.append(t)
	out.ok = true
	return out


## 웹에서는 날짜 없는 일이 곧 오늘 할 일이었다. 여기서는 '다음 할 일'로 두면 오늘 화면의 고를 것에 그대로 보인다
static func convert_task(raw: Variant, today: String) -> Dictionary:
	if not raw is Dictionary:
		return {}
	var t: Dictionary = raw.duplicate(true)
	t.source = "web"
	t.state = "next"
	if Day.is_clock(t.get("at")) and not Day.is_day(t.get("due")) and not t.get("done"):
		t.due = today # 시각만 있으면 오늘의 그 시각을 뜻했다
	return Book.clean_task(t)

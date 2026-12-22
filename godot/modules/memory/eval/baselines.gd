extends RefCounted
## 견줄 방법들. 모두 say, notice, forget, ask를 가진다.

const When := preload("../parts/when.gd")
const Korean := preload("../parts/korean.gd")


## 웹 버전이 하던 대로: 모델이 제안한 글을 그대로 적고, 같은 글만 거르고, 마지막 20개를 모두 프롬프트에 넣는다
class Web:
	var lists: Dictionary = {}
	var tasks: Dictionary = {}

	func say(text: String, llm: Array, scope: String, _now: float) -> void:
		for line: String in llm:
			_put(line, scope, _now)
		if text == "":
			return

	func _put(line: String, scope: String, now: float) -> void:
		var list: Array = lists.get_or_add(scope, [])
		if not list.any(func(x: Dictionary) -> bool: return x.text == line):
			list.append({text = line.left(80), at = now})
			lists[scope] = list.slice(-20)

	func notice(name: String, data: Dictionary, _now: float) -> void:
		if name in ["task.created", "task.changed"]:
			tasks[data.id] = "할 일 '%s'%s" % [data.text, " " + When.short(data.due) + "까지" if data.has("due") else ""]
		elif name == "task.completed":
			tasks.erase(data.id)

	func forget(pattern: String) -> void:
		var re := RegEx.create_from_string(pattern)
		for scope: String in lists:
			lists[scope] = lists[scope].filter(func(x: Dictionary) -> bool: return re.search(x.text) == null)

	func ask(_q: String, scope: String, _now: float) -> Dictionary:
		var lines: Array = tasks.values()
		for x: Dictionary in lists.get(scope, []):
			lines.append(x.text)
		return {items = lines, block = "\n".join(lines)}


## 덧붙이기만 하고 글자 2-gram BM25와 날짜로 8개를 고른다(CharactorChat이 쓰던 방법과 같은 꼴).
## raw면 모델의 제안 대신 사용자의 말을 그대로 적는다
class Append:
	var lists: Dictionary = {}
	var raw := false
	var k := 8

	func say(text: String, llm: Array, scope: String, now: float) -> void:
		for line: String in [text] if raw else llm:
			_put(line, scope, now)

	func _put(line: String, scope: String, now: float) -> void:
		var list: Array = lists.get_or_add(scope, [])
		for x: Dictionary in list:
			if _alike(x.text, line) >= 0.6:
				return
		list.append({text = line, at = now, grams = _grams(line)})

	func notice(name: String, data: Dictionary, now: float) -> void:
		var line := ""
		match name:
			"task.created": line = "할 일 '%s' 추가%s" % [data.text, ", 마감 " + When.short(data.due) if data.has("due") else ""]
			"task.changed": line = "할 일 '%s' 마감이 %s로 바뀜" % [data.text, When.short(data.get("due", "2026-01-01"))]
			"task.completed": line = "할 일 '%s' 끝냄" % data.text
			"focus.finished": line = "%d분 집중함" % data.minutes
			"minigame.finished": line = "하린과 '%s' 게임을 해서 %s" % [data.title, "이겼다" if data.outcome == "win" else "졌다"]
		if line != "":
			_put(line, "shared", now)

	func forget(pattern: String) -> void:
		var re := RegEx.create_from_string(pattern)
		for scope: String in lists:
			lists[scope] = lists[scope].filter(func(x: Dictionary) -> bool: return re.search(x.text) == null)

	func ask(q: String, scope: String, now: float) -> Dictionary:
		var list: Array = lists.get("shared", []) + lists.get(scope, [])
		var df := {}
		var length := 0.0
		for x: Dictionary in list:
			length += x.grams.size()
			var once := {}
			for g: String in x.grams:
				once[g] = true
			for g: String in once:
				df[g] = df.get(g, 0) + 1
		var average := maxf(1.0, length / maxf(1.0, list.size()))
		var want := {}
		for g: String in _grams(q):
			want[g] = true
		var rows: Array = []
		var top := 0.0
		for x: Dictionary in list:
			var bm := 0.0
			for g: String in want:
				var tf: int = x.grams.count(g)
				if tf > 0:
					bm += log(1.0 + (list.size() - df[g] + 0.5) / (df[g] + 0.5)) * tf * 2.2 / (tf + 1.2 * (0.25 + 0.75 * x.grams.size() / average))
			top = maxf(top, bm)
			rows.append([bm, x])
		for row: Array in rows:
			row[0] = 0.55 * row[0] / maxf(top, 0.0001) + 0.2 / (1.0 + maxf(0.0, now - row[1].at) / 86400.0 / 4.0)
		rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
		var out: Array = []
		for row: Array in rows.slice(0, k):
			out.append("(%s) %s" % [When.short(When.day_of(row[1].at)), row[1].text])
		return {items = out, block = "\n".join(out)}

	static func _grams(text: String) -> Array:
		var out: Array = []
		for w in Korean.words(text):
			out.append_array(Array(Korean.grams(w)))
		return out

	static func _alike(a: String, b: String) -> float:
		var ga := {}
		for g: String in _grams(a):
			ga[g] = true
		var gb := {}
		for g: String in _grams(b):
			gb[g] = true
		var both := 0
		for g: String in ga:
			if gb.has(g):
				both += 1
		return float(both) / maxf(1.0, ga.size() + gb.size() - both)

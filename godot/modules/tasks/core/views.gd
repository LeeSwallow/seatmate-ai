extends RefCounted
## 같은 장부를 화면마다 어떻게 나눠 보여 줄지 정한다. 자료를 바꾸지 않는다.

const Day := preload("day.gd")
const Book := preload("book.gd")

const GROUPS := ["inbox", "next", "planned", "waiting", "later", "done"]
const GROUP_NAMES := {inbox = "정리함", next = "다음 할 일", planned = "예정", waiting = "기다림", later = "언젠가", done = "완료"}
const DONE_SHOWN := 40


static func _when(t: Dictionary) -> String:
	return "%s %s" % [t.due if t.due != "" else "9999-99-99", t.at if t.at != "" else "99:99"]


# 순서가 같으면 장부에 적힌 차례를 지킨다
static func _sorted(list: Array, key: Callable) -> Array:
	var pairs := []
	for i in list.size():
		pairs.append([key.call(list[i]), i, list[i]])
	pairs.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
	return pairs.map(func(p: Array) -> Dictionary: return p[2])


static func open_tasks(book: Book) -> Array:
	return book.tasks.filter(func(t: Dictionary) -> bool: return t.done == null)


## 프로젝트에서 차례를 기다리는 일. 프로젝트마다 맨 앞의 할 일 하나만 '다음'에 올려
## 큰 일을 잘게 나눠도 목록이 길어지지 않게 한다. 날짜, 중요 표시, 시간표가 붙은 일은 그대로 보인다
static func queued(book: Book) -> Dictionary:
	var out := {}
	for p: Dictionary in book.projects:
		var parts: Array = p.parts.map(func(x: Dictionary) -> String: return x.id)
		var line := book.tasks.filter(func(t: Dictionary) -> bool:
			return t.project == p.id and t.done == null and t.state == "next" and t.due == "" and t.pick != book.today() and not t.important and t.blocks.is_empty())
		line = _sorted(line, func(t: Dictionary) -> int: return parts.find(t.part) if t.part in parts else parts.size())
		for t: Dictionary in line.slice(1):
			out[t.id] = true
	return out


static func filtered(list: Array, tag: String) -> Array:
	return list if tag == "" else list.filter(func(t: Dictionary) -> bool: return tag in t.tags)


## 오늘 화면. picks 세 가지, due 오늘까지, next 고를 만한 것, done 오늘 끝낸 것
static func today(book: Book, all := false) -> Dictionary:
	var day := book.today()
	var wait := {} if all else queued(book)
	var out := {picks = book.picks(), due = [], next = [], done = []}
	for t: Dictionary in book.tasks:
		if wait.has(t.id):
			continue
		if t.done != null:
			if Day.day_of(t.done) == day and t.pick != day:
				out.done.append(t)
		elif t.pick == day:
			continue
		elif t.due != "" and t.due <= day and t.state != "later":
			out.due.append(t)
		elif t.blocks.any(func(b: Dictionary) -> bool: return b.day == day):
			out.due.append(t)
		elif t.state in ["next", "doing"] and t.due == "":
			out.next.append(t)
		elif t.state == "next" and t.due <= Day.add(day, 2):
			out.next.append(t) # 모레까지인 일은 오늘 해 둘 만하다
	out.due = _sorted(out.due, _when)
	out.next = _sorted(out.next, func(t: Dictionary) -> String: return ("0" if t.important else "1") + _when(t))
	out.done = _sorted(out.done, func(t: Dictionary) -> int: return -int(t.done))
	return out


## 할 일 화면의 묶음
static func groups(book: Book, all := false) -> Dictionary:
	var day := book.today()
	var wait := {} if all else queued(book)
	var out := {inbox = [], next = [], planned = [], waiting = [], later = [], done = []}
	for t: Dictionary in book.tasks:
		if wait.has(t.id):
			continue
		if t.done != null:
			out.done.append(t)
		elif t.state in ["inbox", "waiting", "later"]:
			out[t.state].append(t)
		elif t.due > day:
			out.planned.append(t)
		else:
			out.next.append(t)
	out.planned = _sorted(out.planned, _when)
	out.done = _sorted(out.done, func(t: Dictionary) -> int: return -int(t.done)).slice(0, DONE_SHOWN)
	return out


## 진행 보드
static func board(book: Book, all := false) -> Dictionary:
	var wait := {} if all else queued(book)
	var week := Day.add(book.today(), -6)
	var out := {next = [], doing = [], waiting = [], done = []}
	for t: Dictionary in book.tasks:
		if wait.has(t.id):
			continue
		if t.done != null:
			if Day.day_of(t.done) >= week:
				out.done.append(t)
		elif out.has(t.state):
			out[t.state].append(t)
	out.next = _sorted(out.next, func(t: Dictionary) -> String: return "0" if t.due != "" and t.due <= book.today() else "1")
	out.done = _sorted(out.done, func(t: Dictionary) -> int: return -int(t.done)).slice(0, DONE_SHOWN)
	return out


## 급한지는 사람이 고르지 않고 마감에서 나온다
static func is_urgent(book: Book, t: Dictionary) -> bool:
	return t.due != "" and t.due <= Day.add(book.today(), book.settings.urgent)


## 중요도 보드. 정리함과 언젠가는 빼고 본다
static func matrix(book: Book, all := false) -> Dictionary:
	var wait := {} if all else queued(book)
	var out := {now = [], plan = [], quick = [], drop = []}
	for t: Dictionary in open_tasks(book):
		if t.state == "later" or wait.has(t.id):
			continue
		var urgent := is_urgent(book, t)
		out[("now" if urgent else "plan") if t.important else ("quick" if urgent else "drop")].append(t)
	for key: String in out:
		out[key] = _sorted(out[key], _when)
	return out


## 그날의 시간표. 겹치는 것은 옆으로 나눠 놓도록 lane과 lanes를 붙인다
static func timeline(book: Book, day: String) -> Array:
	var out := []
	for t: Dictionary in book.tasks:
		for b: Dictionary in t.blocks:
			if b.day == day:
				var from := Day.minutes(b.start)
				out.append({task = t, block = b, from = from, to = from + int(b.minutes), lane = 0, lanes = 1})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.from < b.from if a.from != b.from else a.to > b.to)
	var cluster := []
	var end := -1
	var close := func() -> void:
		var most := 0
		for x: Dictionary in cluster:
			most = maxi(most, x.lane + 1)
		for x: Dictionary in cluster:
			x.lanes = most
	for x: Dictionary in out:
		if x.from >= end and not cluster.is_empty():
			close.call()
			cluster.clear()
		var used := cluster.filter(func(y: Dictionary) -> bool: return y.to > x.from).map(func(y: Dictionary) -> int: return y.lane)
		while x.lane in used:
			x.lane += 1
		cluster.append(x)
		end = maxi(end, x.to) if cluster.size() > 1 else x.to
	close.call()
	return out


## 그날 시각이 정해진 일(시간표에 따로 넣지 않은 것)
static func marks(book: Book, day: String) -> Array:
	return _sorted(open_tasks(book).filter(func(t: Dictionary) -> bool: return t.due == day and t.at != "" and not t.blocks.any(func(b: Dictionary) -> bool: return b.day == day)), _when)


static func tags(book: Book) -> Array:
	var count := {}
	for t: Dictionary in open_tasks(book):
		for tag: String in t.tags:
			count[tag] = count.get(tag, 0) + 1
	var names := count.keys()
	names.sort_custom(func(a: String, b: String) -> bool: return count[a] > count[b] if count[a] != count[b] else a < b)
	return names


## 프로젝트의 셈. left는 남은 예상 횟수, unknown은 예상을 적지 않은 일의 수
static func project_stats(book: Book, id: String) -> Dictionary:
	var out := {total = 0, done = 0, est = 0, spent = 0, left = 0, unknown = 0}
	for t: Dictionary in book.tasks:
		if t.project != id:
			continue
		out.total += 1
		out.spent += Book.spent(t)
		out.est += t.est
		if t.done != null:
			out.done += 1
		elif t.est == 0:
			out.unknown += 1
		else:
			out.left += maxi(0, t.est - Book.spent(t))
	return out

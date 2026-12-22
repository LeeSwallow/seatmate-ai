extends RefCounted
## 문제 모음. 같은 문제를 지문으로 묶고, 상태와 원인, 고친 방법을 기억한다.
## 파일은 다루지 않는다. 저장은 부르는 쪽이 to_data()로 한다.

const VERSION := 1
const MOST := 300
const DAYS := 21

## new 새 문제 / known 알고 있음 / solved 해결됨 / back 해결했는데 다시 나타남
const STATES: Array[StringName] = [&"new", &"known", &"solved", &"back"]

var problems: Dictionary = {} # 지문 → 문제
var known: Array = [] # 미리 알고 있는 문제(data/known_problems.json)
var dirty := false

var _extra: Dictionary = {} # 다음 판이 넣은 모르는 값. 버리지 않는다


func load_from(data: Dictionary) -> void:
	problems = {}
	_extra = data.duplicate(true)
	_extra.erase("problems")
	_extra.erase("version")
	for p: Variant in data.get("problems", []):
		if p is Dictionary and (p as Dictionary).get("id") is String:
			problems[p.id] = _filled(p)
	dirty = false


func to_data() -> Dictionary:
	var out := _extra.duplicate(true)
	out.version = VERSION
	out.problems = problems.values().duplicate(true)
	return out


## 같은 문제인지 가르는 지문. 줄 번호와 숫자는 판이 바뀌면 달라지므로 넣지 않는다.
static func fingerprint(e: Dictionary) -> String:
	var data: Dictionary = e.get("data", {})
	var subject := ""
	for key in ["service", "path", "kind", "stage", "reason"]:
		subject += "|" + str(data.get(key, ""))
	return "|".join([e.get("code", ""), e.get("module", ""), e.get("where", ""), e.get("text", ""), subject]).sha1_text().left(12)


## 일어난 일을 더한다. 바뀐 상태를 알려 준다: "new", "again", "back", "known"
## e: { code, module, level, where, line, text, data, version, times, recovered }
func report(e: Dictionary, now: float) -> Dictionary:
	dirty = true
	var id := fingerprint(e)
	var version := str(e.get("version", ""))
	var today := Time.get_date_string_from_unix_time(int(now))
	var change := &"again"
	var p: Dictionary = problems.get(id, {})
	if p.is_empty():
		p = _filled({
			id = id, code = e.get("code", ""), module = e.get("module", ""), where = e.get("where", ""), text = e.get("text", ""),
			first_seen = now, first_version = version,
		})
		problems[id] = p
		change = &"new"
		_look_up(p, e.get("data", {}), version)
		if p.state != &"new":
			change = &"back" if p.state == &"back" else &"known"
	elif p.state == &"solved" and not _older(version, p.solved_version):
		# 고친 판보다 예전 판에서 난 것은 다시 나타난 것이 아니다
		p.state = &"back"
		p.back += 1
		change = &"back"
	p.count += int(e.get("times", 1))
	p.last_seen = now
	p.last_version = version
	p.level = maxi(int(p.level), int(e.get("level", 3)))
	p.sample = { line = int(e.get("line", 0)), data = e.get("data", {}) }
	p.days[today] = int(p.days.get(today, 0)) + int(e.get("times", 1))
	while p.days.size() > DAYS:
		p.days.erase(p.days.keys()[0])
	if problems.size() > MOST:
		_forget_one(id)
	return { problem = p, change = change }


func recovered(id: String) -> void:
	if problems.has(id):
		problems[id].recovered += 1
		dirty = true


func mark_known(id: String) -> void:
	if problems.has(id):
		problems[id].state = &"known"
		dirty = true


## 해결했다고 적는다. note는 사용자가 적은 고친 방법이다.
func solve(id: String, note: String, version: String, now: float, by := "me") -> void:
	if not problems.has(id):
		return
	var p: Dictionary = problems[id]
	p.state = &"solved"
	p.solved_version = version
	p.solved_at = now
	if note.strip_edges() != "":
		p.fixes.append({ at = now, version = version, note = note.strip_edges().left(500), by = by })
	dirty = true


func reopen(id: String) -> void:
	if problems.has(id):
		problems[id].state = &"new"
		dirty = true


func remove(id: String) -> void:
	dirty = problems.erase(id) or dirty


## 예전에 고친 방법. 같은 지문의 것이 먼저고, 없으면 같은 코드의 다른 문제에서 찾는다.
## { note, at, version, by, same } 또는 빈 것
func earlier_fix(id: String) -> Dictionary:
	var p: Dictionary = problems.get(id, {})
	if p.is_empty():
		return {}
	if not p.fixes.is_empty():
		var own: Dictionary = p.fixes.back().duplicate()
		own.same = true
		return own
	var best := {}
	for other: Dictionary in problems.values():
		# 미리 적어 둔 방법은 그 문제에만 맞는다. 다른 문제에는 사람이 직접 풀어 본 것만 알려 준다
		var mine: Array = other.fixes.filter(func(f: Dictionary) -> bool: return f.by == "me")
		if other.id == id or other.code != p.code or mine.is_empty():
			continue
		var fix: Dictionary = mine.back()
		var near := int(other.module == p.module) + int(other.where == p.where)
		if best.is_empty() or near > best.near or (near == best.near and fix.at > best.at):
			best = fix.duplicate()
			best.near = near
			best.same = false
	best.erase("near")
	return best


## 급한 것부터. 다시 나타난 것, 새 것, 아는 것, 해결된 것 순이다.
func sorted(state := &"") -> Array:
	var order := { &"back": 0, &"new": 1, &"known": 2, &"solved": 3 }
	var out := problems.values().filter(func(p: Dictionary) -> bool: return state == &"" or p.state == state)
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if order[a.state] != order[b.state]:
			return order[a.state] < order[b.state]
		if a.level != b.level:
			return a.level > b.level
		return a.last_seen > b.last_seen)
	return out


## 미리 적어 둔 문제인지 찾는다. match의 칸은 문제의 칸(code, module, where, text)이나 함께 온 값(kind, reason)이다.
## hint가 붙은 것은 그럴 수도 있다는 도움말이라, 문제는 새 문제로 둔다.
func _look_up(p: Dictionary, data: Dictionary, version: String) -> void:
	for k: Variant in known:
		if not (k is Dictionary and k.get("match") is Dictionary) or k.match.is_empty():
			continue
		var same := true
		for field: String in k.match:
			same = same and str(p.get(field, data.get(field, ""))).match(str(k.match[field]))
		if same:
			p.known_id = str(k.get("id", ""))
			p.title = str(k.get("title", ""))
			p.cause = str(k.get("cause", ""))
			if k.get("hint", false):
				p.fixes.append({ at = p.first_seen, version = "", note = str(k.get("fix", "")), by = "hint" })
				return
			p.state = &"solved" if k.get("state") == "solved" else &"known"
			p.solved_version = str(k.get("solved_version", ""))
			if str(k.get("fix", "")) != "":
				p.fixes.append({ at = p.first_seen, version = "", note = str(k.fix), by = "guide" })
			# 이미 고쳤다고 적힌 문제가 고친 판에서 나타났으면 다시 나타난 것이다
			if p.state == &"solved" and not _older(version, p.solved_version):
				p.state = &"back"
			return


func _forget_one(keep: String) -> void:
	# 고친 방법을 적어 둔 것은 나중에 쓸모가 있으니 마지막까지 남긴다
	var worst := ""
	var score := INF
	for p: Dictionary in problems.values():
		if p.id == keep:
			continue
		var s: float = p.last_seen + (1e10 if not p.fixes.is_empty() else 0.0) + p.level * 86400.0
		if s < score:
			score = s
			worst = p.id
	problems.erase(worst)


static func _older(a: String, b: String) -> bool:
	if a == "" or b == "":
		return false
	var x := a.split_floats(".")
	var y := b.split_floats(".")
	for i in maxi(x.size(), y.size()):
		var m := x[i] if i < x.size() else 0.0
		var n := y[i] if i < y.size() else 0.0
		if m != n:
			return m < n
	return false


static func _filled(p: Dictionary) -> Dictionary:
	var base := {
		id = "", code = "", module = "", where = "", text = "", title = "", cause = "", known_id = "",
		level = 0, state = &"new", count = 0, recovered = 0, back = 0,
		first_seen = 0.0, last_seen = 0.0, solved_at = 0.0,
		first_version = "", last_version = "", solved_version = "",
		days = {}, fixes = [], sample = {},
	}
	base.merge(p, true)
	# JSON에서 읽으면 정수와 이름의 자료형이 바뀐다
	for key in ["level", "count", "recovered", "back"]:
		base[key] = int(base[key])
	base.state = StringName(str(base.state)) if StringName(str(base.state)) in STATES else &"new"
	for key in ["days", "sample"]:
		if not base[key] is Dictionary:
			base[key] = {}
	if not base.fixes is Array:
		base.fixes = []
	return base

extends RefCounted
## 들은 말과 일어난 일에서 기억할 거리를 고른다. 여기서는 후보만 만들고 저장은 하지 않는다.
## LLM은 기억할 문장을 제안할 수 있지만 정하는 것은 이 규칙이다.
##   1. 비밀이나 민감한 내용인가  2. 사용자가 정말 한 말인가  3. 물음이나 가정인가  4. 꺼 둔 주제인가
## 절 하나를 읽는 규칙은 clause.gd에 있다.

const When := preload("when.gd")
const Korean := preload("korean.gd")
const Privacy := preload("privacy.gd")
const Item := preload("item.gd")
const Clause := preload("clause.gd")
const Topics := preload("../data/topics.json")

static var _re: Dictionary = {}


static func release() -> void:
	_re = {}
	Clause.release()


static func _rx(pattern: String) -> RegEx:
	if not _re.has(pattern):
		_re[pattern] = RegEx.create_from_string(pattern)
	return _re[pattern]


static func topics() -> Array:
	return Topics.data.topics


static func topic(id: String) -> Dictionary:
	for t: Dictionary in topics():
		if t.id == id:
			return t
	return {}


## 이 주제를 적어도 되는가. chosen은 사용자가 켜고 끈 값 {주제: 참거짓}
static func allowed(id: String, chosen: Dictionary) -> bool:
	return bool(chosen.get(id, topic(id).get("on", true)))


# ---------- 대화 ----------
## turn: {text, turn, at, place, scope, safety, proposals, before, topics}
##   before는 바로 앞의 사용자 말 몇 개, proposals는 LLM이 적은 기억 문장(글 또는 {text})
## 돌려주는 값: {items, blocked: [{level, kind}], command: {type, …}}
static func from_chat(turn: Dictionary) -> Dictionary:
	var out := {items = [], blocked = [], command = {}}
	var text: String = str(turn.get("text", "")).strip_edges().left(500)
	if text == "":
		return out
	var now := float(turn.get("at", 0))
	var today := When.day_of(now)
	var chosen: Dictionary = turn.get("topics", {})
	var before: Array = turn.get("before", [])
	if not turn.get("asked", false): # 화면에서 직접 적은 글은 부탁의 말로 읽지 않는다
		out.command = command(text)
	if out.command.get("type") in ["skip", "mute", "unmute", "forget"]:
		return out
	var asked: bool = out.command.get("type") == "remember" or turn.get("asked", false)
	# 힘든 순간에 한 말은 적지 않는다. 사용자가 부탁하면 적는다
	if str(turn.get("safety", "ok")) != "ok" and not asked:
		out.blocked.append({level = "sensitive", kind = "health"})
		return out
	var heard: String = out.command.get("text", text) if asked else text
	if asked and Korean.keys(heard).is_empty() and not before.is_empty():
		heard = before[-1] # "그거 기억해 줘"는 바로 앞의 말을 가리킨다
	var whole := Privacy.check(heard)
	if whole.level == "secret":
		out.blocked.append(whole) # 절로 나눠 놓으면 괜찮아 보여도 전체가 비밀일 수 있다
		return out
	var found: Array = []
	var clauses := split(heard)
	for i in clauses.size():
		var c: Dictionary = clauses[i]
		if c.question and not asked:
			continue
		var safe := Privacy.check(c.text)
		if safe.level == "sensitive" and not asked and not allowed(safe.kind, chosen):
			out.blocked.append(safe)
			continue
		var context: String = clauses[i - 1].text if i > 0 else " ".join(PackedStringArray(before.slice(-2)))
		var read := Clause.read(c.text, today, context)
		if read.is_empty() and asked:
			read = [Clause.said(c.text, today, {importance = 0.8})]
		for r: Dictionary in read:
			if safe.level == "sensitive":
				r.sensitive = true
				r.topic = safe.kind
				if _rx("알레르기|알러지").search(r.text):
					r.attr = "allergy" # 먹을 것을 이야기할 때 꼭 필요하다
			found.append(r)
	_take_proposals(turn, heard, clauses, today, asked, chosen, found, out)
	for f: Dictionary in found:
		if not f.has("topic"):
			f.topic = topic_of(f.text, f.get("attr", ""))
		if not asked and not f.get("sensitive", false) and not allowed(f.topic, chosen):
			out.blocked.append({level = "off", kind = f.topic})
			continue
		f.merge({at = int(now), day = today, place = turn.get("place", ""), scope = turn.get("scope", Item.SHARED)}, true)
		f.source = {type = f.get("by", "chat"), turn = str(turn.get("turn", "")), ref = ""}
		f.erase("by")
		if asked:
			f.importance = maxf(f.get("importance", 0.5), 0.85)
			f.confidence = 1.0
			f.explicit = true
		out.items.append(f)
	return out


## 기억에 대한 부탁인가: remember 기억해 줘, skip 이건 적지 마, mute 그 주제는 적지 마, unmute 다시 적어도 돼, forget 잊어 줘
static func command(text: String) -> Dictionary:
	var clean := text.strip_edges()
	var m := _rx("^(.*?)(?:얘기|이야기|관련된? ?(?:거|건|얘기|이야기)?|쪽)?(?:은|는|을|를|도)?\\s*(?:이제|앞으로|절대|아무것도)?\\s*(?:(?:기억|저장|기록|메모)\\s?하지|적지|외우지)\\s?(?:마|말아|말고)").search(clean)
	if m:
		var id := _topic_named(m.get_string(1).strip_edges())
		return {type = "mute", topic = id} if id != "" else {type = "skip"}
	m = _rx("^(.*?)(?:얘기|이야기)?(?:은|는)?\\s*(?:다시|이제)\\s*(?:기억|저장|기록)\\s?해도\\s?(?:돼|된다|됩니다)").search(clean)
	if m and _topic_named(m.get_string(1)) != "":
		return {type = "unmute", topic = _topic_named(m.get_string(1))}
	m = _rx("^(.*?)\\s*(?:얘기|이야기|했던 말|한 말|거|것|건)?(?:은|는|을|를)?\\s*(?:이제\\s*)?(?:(?:기억에서\\s*)?(?:잊어|지워|삭제해)\\s?(?:줘|주세요|줄래|버려|라)|잊어$|없던 걸로 해)").search(clean)
	if m:
		return {type = "forget", about = m.get_string(1).strip_edges()}
	m = _rx("^(?:이거|이건|꼭|그리고)?\\s*기억해\\s?(?:줘|주세요|둬|놔)?\\s*[,.:!]\\s*(.+)$").search(clean)
	if m:
		return {type = "remember", text = m.get_string(1)}
	m = _rx("(?:이거|그거|이건|그건|,)?\\s*(?:꼭\\s*|좀\\s*|잘\\s*)?(?:기억해|외워|잊지\\s?마|적어)\\s?(?:줘|주세요|줄래|둬|놔|두|요)?[.!~ㅎㅋ]*$").search(clean)
	if m and not clean.ends_with("?"):
		return {type = "remember", text = clean.left(m.get_start()).strip_edges()}
	return {}


static func _topic_named(about: String) -> String:
	if about == "":
		return ""
	for t: Dictionary in topics():
		for piece: String in [t.name] + Array(t.name.replace("와 ", " ").replace("과 ", " ").split(" ")):
			if piece.length() >= 2 and about.contains(piece) and not (piece in ["좋아하는", "싫어하는", "이야기", "하루", "하린", "같은", "사적인"]):
				return t.id
	for t: Dictionary in topics():
		for w: String in t.words:
			if about.contains(w):
				return t.id
	var safe := Privacy.check(about + " ")
	return safe.kind if safe.level == "sensitive" else ""


## 문장과 절로 나눈다. [{text, question}]
static func split(text: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for m in _rx("(?:[^.!?~…\\n]|(?<=\\d)\\.(?=\\d))+[.!?~…\\n]*").search_all(text):
		var one := m.get_string().strip_edges()
		var question := one.contains("?")
		var body := one.rstrip(".!?~… \nㅋㅎㅠㅜ;^").strip_edges()
		if body == "":
			continue
		# 이어 주는 말 뒤에서 자른다
		var from := 0
		var pieces: Array[String] = []
		for p in _rx("(?<=[가-힣])(?:인데|는데|은데|던데|거든|지만|라서|니까|느라|했고|이고|하고 나서|다가)(?:요)?(?=[\\s,])|,|(?<=\\s)(?=(?:그리고|근데|그런데|그래서|하지만)\\s)|(?<=이야|있어|봐야 해|야 돼|야 해|이다|거야)\\s+(?=(?:진짜 |완전 )?(?:미쳤|망했|망함|큰일|죽었|죽겠|살려|어떡|어떻게 ?해|짜증|대박|최악)[가-힣]*$)").search_all(body):
			pieces.append(body.substr(from, p.get_end() - from))
			from = p.get_end()
		pieces.append(body.substr(from))
		var kept: Array[String] = []
		for piece in pieces:
			var clean := piece.strip_edges().trim_suffix(",").strip_edges()
			if clean != "":
				kept.append(clean)
		for i in kept.size():
			out.append({text = kept[i], question = (question and i == kept.size() - 1) or Clause.is_question(kept[i])})
	return out


static func topic_of(text: String, attr := "") -> String:
	match attr:
		"taste": return "taste"
		"part_time", "job": return "work"
		"major", "grade": return "study"
		"promise": return "together"
		"task", "focus": return "tasks"
	var best := "daily"
	var most := 0
	for t: Dictionary in topics():
		var n := 0
		for w: String in t.words:
			if text.contains(w):
				n += 1
		if n > most:
			most = n
			best = t.id
	return best


# ---------- LLM의 제안 ----------
static func _take_proposals(turn: Dictionary, heard: String, clauses: Array, today: String, asked: bool, chosen: Dictionary, found: Array, out: Dictionary) -> void:
	var told := " ".join(PackedStringArray(turn.get("before", []).slice(-2))) + " " + heard
	var dates := {}
	for past: bool in [false, true]:
		for f in When.find(told, today, past):
			dates[f.day] = true
	for raw: Variant in turn.get("proposals", []).slice(0, 3):
		var line := Item.tidy(str(raw.get("text", "")) if raw is Dictionary else str(raw))
		if Korean.norm(line).length() < 4:
			continue
		var safe := Privacy.check(line)
		if safe.level == "secret" or (safe.level == "sensitive" and not asked and not allowed(safe.kind, chosen)):
			out.blocked.append(safe)
			continue
		var why := reject(line, heard, told, clauses, dates, today, asked)
		if why != "":
			out.blocked.append({level = "proposal", kind = why})
			continue
		var absolute := Item.tidy(When.absolute(line, today))
		# 규칙이 이미 읽은 것과 같은 이야기면 더하지 않는다. 말을 그대로 옮긴 것이면 정리된 문장으로 바꾼다
		var same := false
		for f: Dictionary in found:
			if Korean.covered(f.text, line) >= 0.5 or Korean.covered(line, f.text) >= 0.6:
				same = true
				if f.get("said", false) and Korean.negative(f.text) == Korean.negative(line):
					f.text = absolute
					f.said = false
				break
		if same:
			continue
		var read := Clause.read(line.trim_suffix("."), today)
		if read.is_empty():
			read = [{kind = "fact", text = absolute, about = Clause.person_in(line), importance = 0.5, confidence = 0.65}]
			var day := When.find(line, today)
			if not day.is_empty() and day[-1].day >= today:
				var bare := When.without(line, today)
				read[0].merge({kind = "plan", attr = "plan", op = "new", when = day[-1].day, value = day[-1].day, clock = day[-1].at, subject = " ".join(Korean.keys(bare)), slot = "plan:" + Clause.key(bare)}, true)
		for r: Dictionary in read:
			if r.get("said", false):
				r.text = absolute
				r.said = false
			r.by = "llm"
			if safe.level == "sensitive":
				r.sensitive = true
				r.topic = safe.kind
			r.confidence = minf(r.get("confidence", 0.7), 0.75)
			found.append(r)


## 제안을 받지 않는 까닭. 빈 글이면 받는다
static func reject(line: String, heard: String, told: String, clauses: Array, dates: Dictionary, today: String, asked := false) -> String:
	if not asked and clauses.all(func(c: Dictionary) -> bool: return c.question or Clause.is_guess(c.text)):
		return "question"
	var text := When.without(line, today)
	if Korean.keys(text).is_empty():
		return "empty" # 가리키는 말만 있고 알맹이가 없다
	# 앞의 말도 보지만, 이번 말에서 나온 것이 하나도 없으면 받지 않는다. 지운 이야기를 모델이 되살리지 못하게 한다
	if Korean.covered(text, told) < 0.5 or Korean.covered(text, heard) < 0.3:
		return "not_said"
	for f in When.find(line, today):
		if not dates.has(f.day):
			return "date"
	for m in _rx("\\d+").search_all(text):
		if not told.contains(m.get_string()):
			return "number"
	# 사용자는 아니라고 했는데 그렇다고 적었거나 그 반대
	if clauses.size() == 1 and Korean.negative(line) != Korean.negative(heard):
		return "opposite"
	return ""


# ---------- 할 일, 집중, 이벤트, 노트 ----------
static func from_task(name: String, data: Dictionary, now: float) -> Dictionary:
	var id := str(data.get("id", ""))
	var title := Item.tidy(str(data.get("text", data.get("title", ""))), 40)
	if id == "" or (title == "" and not (name in ["task.completed", "task.deleted"])):
		return {}
	if title != "" and Privacy.check(title).level != "ok":
		return {}
	var due := str(data.get("due", "")) if When.is_day(data.get("due", "")) else ""
	var clock := str(data.get("at", "")) if data.get("at") is String else ""
	var today := When.day_of(now)
	var line := "할 일 '%s'" % title
	if due != "":
		line += ", %s%s까지" % [When.short(due, today), " " + clock if clock != "" else ""]
	return {
		op = {"task.completed": "finish", "task.deleted": "drop"}.get(name, "set"), kind = "plan" if due != "" else "fact", attr = "task", topic = "tasks",
		text = line, title = title, slot = "task:" + id, value = title + "|" + due + "|" + clock, when = due, clock = clock,
		importance = 0.6 if due != "" else 0.4, confidence = 1.0,
		source = {type = "task", ref = "task:" + id, turn = ""}, at = int(now), day = today, scope = Item.SHARED,
	}


static func from_event(name: String, data: Dictionary, now: float) -> Dictionary:
	var title := Item.tidy(str(data.get("title", data.get("name", ""))), 40)
	if title == "":
		return {} # 이름을 모르면 적지 않는다. 번호만 적어 두면 나중에 하린이 엉뚱한 말을 한다
	var line := "'%s' 이벤트를 함께 봤다" % title
	if name == "minigame.finished":
		var how: String = {"win": "이겼다", "won": "이겼다", "lose": "졌다", "lost": "졌다", "draw": "비겼다"}.get(str(data.get("outcome", "")), "끝까지 했다")
		line = "하린과 '%s' 게임을 하고 %s" % [title, how]
	return {
		op = "new", kind = "event", attr = "play", topic = "together", about = "both", text = line, slot = "", importance = 0.4, confidence = 1.0,
		source = {type = "minigame" if name.begins_with("mini") else "event", ref = "", turn = ""}, at = int(now), day = When.day_of(now), place = str(data.get("place", "")),
	}


## 노트는 사용자가 허락했을 때만. 제목만 본다
static func from_note(data: Dictionary, now: float) -> Dictionary:
	var title := Item.tidy(str(data.get("title", "")), 50)
	var id := str(data.get("id", ""))
	if title == "" or id == "" or Privacy.check(title).level != "ok":
		return {}
	return {
		op = "set", kind = "event", attr = "note", topic = "notes", text = "노트 '%s'에 적었다" % title, title = title, slot = "note:" + id, value = title, importance = 0.35, confidence = 1.0,
		source = {type = "note", ref = "note:" + id, turn = ""}, at = int(now), day = When.day_of(now), scope = Item.SHARED,
	}

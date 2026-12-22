extends RefCounted
## 이벤트 파일 검사기. 어디가, 왜, 어떻게 고치면 되는지 한국어로 알려 준다.
## error는 그 이벤트를 쓰지 않고, warn은 알리기만 한다. 앱은 어느 쪽이든 계속 돈다.

const Day := preload("day_kit.gd")
const Rules := preload("rules.gd")

const EVENT_KEYS: Array[String] = ["_", "id", "place", "type", "trigger", "repeat", "cooldown_days", "priority", "when", "beats", "variants", "choices", "effects", "ai", "calendar", "pinnable"]
const FILE_KEYS: Array[String] = ["_", "place", "order", "events"]
const LINE_KEYS: Array[String] = ["_", "text", "emotion", "motion", "who", "before", "after", "look", "shot", "cut", "seconds", "expression"]
const CHOICE_KEYS: Array[String] = ["_", "text", "emotion", "motion", "reply", "affection", "before", "after", "look", "shot", "cut", "effects"]
const CUTS: Array[String] = ["move", "cut", "fade", "light"]
const AI: Array[String] = ["arrive", "comeback", "complete", "quiet", "headpat", "poke", "cheek", "quit"]
const COMMANDS: Array[String] = ["todo_add", "todo_done", "todo_move", "todo_list", "focus_start", "music_play", "music_stop", "music_next"]
## 효과 이름: [꼭 있어야 하는 값, 설명]
const EFFECTS := {
	"affection": [["value"], "호감도를 더한다"], "note": [["topic", "pick"], "하린이 쪽지를 적어 접는다"], "command": [["command"], "할 일, 타이머, 음악 명령"],
	"stamp": [["kind"], "오늘 달력에 도장을 찍는다"], "minigame": [[], "미니게임을 연다. id가 없으면 오늘의 게임"], "publish": [["name"], "통로로 소식을 보낸다"],
}
const LINE_MAX := 90
const THOUGHT_MAX := 60
const HOLDERS := {"note": "result", "leftover": "leftover", "memory": "memory", "task": "task", "countdown": "countdown"}
const POLITE := "(요|(?<!아)니다|죠)[.?!,]" # 대학교의 하린은 반말만 쓴다
const FEELING := "설렌|설렜|심장|가슴이|좋아한다|사랑|두근|기쁘|행복|질투" # 나의 속마음은 보고 들은 것만 적는다
const GUILT := "왜 이제|안 와서 서운|기다렸는데 안|연속 기록|며칠째 안|끊겼|빠졌네" # 오지 않은 날을 탓하지 않는다

var names := {emotions = [], motions = [], expressions = [], looks = [], shots = [], stamps = []}
var issues: Array[Dictionary] = []
var _file := ""
var _id := ""
var _place: Variant = null
var _re := {}


func _init() -> void:
	var path := (get_script() as Script).resource_path.get_base_dir().path_join("../data/names.json").simplify_path()
	var got: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if got is Dictionary:
		for k: String in names:
			names[k] = got.get(k, [])
	for k: String in ["POLITE", "FEELING", "GUILT"]:
		_re[k] = RegEx.create_from_string({"POLITE": POLITE, "FEELING": FEELING, "GUILT": GUILT}[k])


func errors() -> Array:
	return issues.filter(func(i: Dictionary) -> bool: return i.level == "error")


static func say(i: Dictionary) -> String:
	var at: String = i.file + (" > '%s'" % i.id if i.id != "" else "") + (" > %s" % i.where if i.where != "" else "")
	return "[%s] %s: %s" % ["고쳐야 함" if i.level == "error" else "확인", at, i.text]


func _add(level: String, where: String, text: String) -> void:
	issues.append({level = level, file = _file, id = _id, where = where, text = text})


func _bad(where: String, text: String) -> bool:
	_add("error", where, text)
	return false


# ---------- 파일 ----------
## 파일 하나를 읽고 검사한다. 쓸 수 있는 이벤트만 돌려준다
func read(path: String, shown := "") -> Array:
	return read_text(FileAccess.get_file_as_string(path), shown if shown != "" else path)


func read_text(text: String, file: String) -> Array:
	_file = file
	_id = ""
	var json := JSON.new()
	if json.parse(text) != OK:
		_bad("%d번째 줄 근처" % (json.get_error_line() + 1), "JSON을 읽지 못했습니다. 바로 앞줄까지 쉼표, 따옴표, 괄호가 빠지거나 남지 않았는지 보세요. (%s)" % json.get_error_message())
		return []
	var data: Variant = whole(json.data)
	var place: Variant = null
	var order := 0
	var list: Array = []
	if data is Dictionary and data.has("events"):
		_known(data, FILE_KEYS, "")
		place = data.get("place")
		order = data.order if data.get("order") is int else 0
		if not data.events is Array:
			_bad("events", "이벤트를 [ ] 안에 적어야 합니다.")
			return []
		list = data.events
	elif data is Dictionary:
		list = [data] # 파일 하나에 이벤트 하나
	elif data is Array:
		list = data
	else:
		_bad("", "이벤트는 { } 하나이거나 { \"events\": [ ... ] } 꼴이어야 합니다.")
		return []
	var out := []
	for i in list.size():
		var e: Variant = list[i]
		if not e is Dictionary:
			_id = ""
			_bad("%d번째" % (i + 1), "이벤트는 { }로 적어야 합니다.")
			continue
		e = _short(e)
		if place != null and not e.has("place"):
			e.place = place
		if check(e, file, i):
			e.order = order
			out.append(e)
	return out


## JSON의 수는 모두 실수로 읽힌다. 3.0은 3으로 바꿔 둔다
static func whole(v: Variant) -> Variant:
	if v is float and v == floorf(v) and absf(v) < 1e15:
		return int(v)
	if v is Array:
		return v.map(whole)
	if v is Dictionary:
		var out := {}
		for k: Variant in v:
			out[k] = whole(v[k])
		return out
	return v


# 짧게 적은 것을 펼친다: "trigger": "arrive" → ["arrive"], 대사가 글뿐이면 표정은 neutral
func _short(e: Dictionary) -> Dictionary:
	if e.get("trigger") is String:
		e.trigger = [e.trigger]
	for part in ["beats", "variants"]:
		if e.get(part) is Array:
			e[part] = e[part].map(func(l: Variant) -> Variant: return {emotion = "neutral", text = l} if l is String else l)
	return e


# ---------- 이벤트 하나 ----------
func check(e: Dictionary, file := "", index := 0) -> bool:
	_file = file
	_id = e.id if e.get("id") is String else ""
	_place = e.get("place")
	var before := errors().size()
	if _id == "":
		_bad("%d번째" % (index + 1), "'id'가 없습니다. 겹치지 않는 이름을 영어 소문자, 숫자, -로 적어 주세요. 예: \"rainy-umbrella\"")
	elif not RegEx.create_from_string("^[a-z0-9][a-z0-9-]*$").search(_id):
		_bad("id", "'%s'에는 영어 소문자, 숫자, -만 쓸 수 있습니다. 저장에 쓰이는 이름이라 나중에 바꾸면 본 기록이 끊깁니다." % _id)
	_known(e, EVENT_KEYS, "")
	if e.has("place"):
		_choice_of(e.place, ["campus", "office"], "place", true)
	_required(e, "type", Rules.RANK.keys())
	if not e.get("trigger") is Array or e.trigger.is_empty():
		_bad("trigger", "언제 나올지 적어야 합니다. 쓸 수 있는 것: %s" % ", ".join(Rules.TRIGGERS.keys()))
	else:
		_choice_of(e.trigger, Rules.TRIGGERS.keys(), "trigger", true)
	if e.has("repeat"):
		_choice_of(e.repeat, Rules.REPEATS, "repeat", false)
	_number(e, "cooldown_days", 0, 3650)
	_number(e, "priority", -100, 100)
	if e.has("when"):
		if e.when is Dictionary:
			_when(e.when, "when")
		else:
			_bad("when", "조건은 { }로 적어야 합니다. 예: { \"level\": 2, \"weather\": \"rain\" }")
	_script_of(e)
	if e.has("effects"):
		_effects(e.effects, "effects")
	if e.has("calendar"):
		if not e.calendar is Dictionary or not e.calendar.get("title") is String:
			_bad("calendar", "달력에 보일 이름이 필요합니다. 예: { \"title\": \"벚꽃\", \"stamp\": \"flower\" }")
		elif e.calendar.has("stamp"):
			_choice_of(e.calendar.stamp, names.stamps, "calendar.stamp", false)
	if errors().size() == before and e.has("calendar") and not e.get("when", {}).has("date") and not e.get("pinnable", false):
		_add("warn", "calendar", "날짜 조건('date')이 없어서 달력에 나오지 않습니다.")
	return errors().size() == before


func _script_of(e: Dictionary) -> void:
	var has_beats: bool = e.has("beats")
	if has_beats == e.has("variants"):
		_bad("beats", "'beats'(차례로 모두 말함)와 'variants'(하나만 골라 말함) 가운데 하나만 적어야 합니다.")
		return
	var part := "beats" if has_beats else "variants"
	var lines: Variant = e[part]
	if not lines is Array or lines.is_empty():
		_bad(part, "대사를 하나 이상 적어야 합니다.")
		return
	if e.has("ai"):
		_choice_of(e.ai, AI, "ai", false)
		if has_beats:
			_bad("ai", "AI 대사는 'variants'를 쓰는 이벤트에만 붙일 수 있습니다. variants는 AI가 대답하지 못할 때 쓰입니다.")
	var mine := 0
	var eyes := 0
	var covers := 0
	var dots := 0
	for i in lines.size():
		var where := "대사 %d" % (i + 1)
		var l: Variant = lines[i]
		if not l is Dictionary:
			_bad(where, "대사는 { \"emotion\": \"happy\", \"text\": \"...\" } 꼴로 적어야 합니다.")
			continue
		_known(l, LINE_KEYS, where)
		_line(l, where, e)
		mine += int(l.get("who") == "me")
		eyes += int(l.get("shot") == "eyes")
		covers += int(l.get("cut") in ["fade", "light"])
		dots += str(l.get("text", "")).count("...")
		if e.get("type") == "ambient" and (l.has("shot") or l.has("cut") or l.has("who")):
			_bad(where, "평소 대사(ambient)에는 'shot', 'cut', 'who'를 쓰지 않습니다. 정작 중요한 순간이 눈에 띄지 않게 됩니다.")
	if mine > 2:
		_bad(part, "나의 속마음(\"who\": \"me\")은 한 이벤트에 두 번까지입니다. 지금 %d번입니다." % mine)
	if eyes > 1:
		_bad(part, "\"shot\": \"eyes\"는 한 번까지입니다.")
	if covers > 1:
		_bad(part, "화면을 덮는 전환(fade, light)은 한 번까지입니다.")
	if dots > 3:
		_add("warn", part, "'...'이 %d번 나옵니다. 침묵은 글자보다 'before'(말하기 전 멈춤, 초)로 만드는 편이 낫습니다." % dots)
	if has_beats and lines.back() is Dictionary and lines.back().get("who") == "me":
		_bad("대사 %d" % lines.size(), "마지막은 하린의 말이어야 합니다. 그래야 선택지가 무엇에 대한 대답인지 알 수 있습니다.")
	if e.has("choices"):
		_choices(e)


func _line(l: Dictionary, where: String, e: Dictionary) -> void:
	_required(l, "emotion", names.emotions, where)
	_motion(l, "motion", names.motions, where)
	_motion(l, "expression", names.expressions, where)
	_optional(l, "look", names.looks, where)
	_optional(l, "shot", names.shots, where)
	_optional(l, "cut", CUTS, where)
	_optional(l, "who", ["me"], where)
	_number(l, "before", 0, 3, where)
	_number(l, "after", 0, 3, where)
	_number(l, "seconds", 0.5, 20, where)
	if not l.has("text") and (l.has("seconds") or l.has("motion") or l.has("expression")):
		if not l.has("seconds"):
			_bad(where, "말 없이 몸짓만 하는 대사에는 'seconds'(몇 초)를 적어야 합니다.")
		return
	_text(l.get("text"), "text", where, l.get("who") == "me")
	if l.get("text") is String:
		for m in RegEx.create_from_string("\\{(\\w*)\\}").search_all(l.text):
			var hole := m.get_string(1)
			if not HOLDERS.has(hole):
				_bad(where, "'{%s}'는 채울 수 없는 자리입니다. 쓸 수 있는 것: %s" % [hole, ", ".join(HOLDERS.keys().map(func(k: String) -> String: return "{%s}" % k))])
			elif not e.get("when") is Dictionary or not e.when.has(HOLDERS[hole]):
				_bad(where, "'{%s}'를 쓰려면 조건에 '%s'이 있어야 합니다. 없으면 빈 말이 나올 수 있습니다." % [hole, HOLDERS[hole]])


func _text(text: Variant, name: String, where: String, thought := false) -> void:
	if not text is String or text.strip_edges() == "":
		_bad(where, "'%s'이 비어 있습니다." % name)
		return
	var most := THOUGHT_MAX if thought else LINE_MAX
	if text.length() > most:
		_bad(where, "'%s'이 %d자입니다. %s %d자까지 쓸 수 있습니다." % [name, text.length(), "나의 속마음은" if thought else "대사는", most])
	if thought and _re.FEELING.search(text):
		_bad(where, "나의 속마음에 감정을 정해 적었습니다('%s'). 보고 들은 것만 적고, 마음은 선택지로 고르게 해 주세요." % _re.FEELING.search(text).get_string())
	if _place is String and _place == "campus" and not thought and _re.POLITE.search(text):
		_bad(where, "대학교의 하린은 반말만 씁니다. 존댓말이 들어 있습니다: '%s'" % text)
	if _re.GUILT.search(text):
		_bad(where, "오지 않은 날을 탓하거나 이어 온 기록으로 부담을 주는 말입니다: '%s'" % _re.GUILT.search(text).get_string())


func _choices(e: Dictionary) -> void:
	if not e.choices is Array or e.choices.size() != 2:
		_bad("choices", "선택지는 두 개여야 합니다. 하나는 마음을 받아 주는 말, 하나는 되받아치는 말로 적어 보세요.")
		return
	for i in 2:
		var c: Variant = e.choices[i]
		var where := "선택지 %d" % (i + 1)
		if not c is Dictionary:
			_bad(where, "{ \"text\": 고르는 말, \"emotion\": 하린의 표정, \"reply\": 하린의 대답 } 꼴로 적어야 합니다.")
			continue
		_known(c, CHOICE_KEYS, where)
		_required(c, "emotion", names.emotions, where)
		_motion(c, "motion", names.motions, where)
		if not c.get("text") is String or c.text == "":
			_bad(where, "'text'가 비어 있습니다.")
		elif c.text.length() > 30:
			_add("warn", where, "고르는 말이 %d자입니다. 짧을수록 고르기 쉽습니다(30자 안쪽)." % c.text.length())
		_text(c.get("reply"), "reply", where)
		_number(c, "affection", 0, 5, where)
		if c.has("effects"):
			_effects(c.effects, where)


func _effects(list: Variant, where: String) -> void:
	if not list is Array:
		_bad(where, "'effects'는 [ ] 안에 적어야 합니다.")
		return
	for i in list.size():
		var x: Variant = list[i]
		var at := "%s의 효과 %d" % [where, i + 1] if where != "effects" else "효과 %d" % (i + 1)
		if not x is Dictionary or not _required(x, "type", EFFECTS.keys(), at):
			continue
		for need: String in EFFECTS[x.type][0]:
			if not x.has(need):
				_bad(at, "'%s' 효과에는 '%s'이 필요합니다." % [x.type, need])
		match x.type:
			"affection": _number(x, "value", 0, 5, at)
			"note":
				_optional(x, "topic", ["first", "next"], at)
				if x.get("pick") != "miss":
					_bad(at, "'pick'은 \"miss\"만 씁니다. 펼칠 때의 대사가 '하린이 틀리면 내가 이긴다'로 적혀 있습니다.")
			"command": _optional(x, "command", COMMANDS, at)
			"stamp": _optional(x, "kind", names.stamps, at)


# ---------- 조건 ----------
func _when(when: Dictionary, where: String) -> void:
	for name: String in when:
		if name == "_":
			continue
		if not Rules.CONDITIONS.has(name):
			_bad(where, "'%s'라는 조건은 없습니다.%s" % [name, _near(name, Rules.CONDITIONS.keys())])
			continue
		_value(name, when[name], "%s > %s" % [where, name], Rules.CONDITIONS[name][0])
	if when.has("level") and when.has("only_level"):
		_add("warn", where, "'level'과 'only_level'을 함께 적었습니다. 하나만 있으면 됩니다.")


func _value(name: String, v: Variant, where: String, kind: String) -> void:
	var tell := "%s." % Rules.CONDITIONS[name][1]
	match kind:
		"count":
			if not (v is int and v >= 0):
				_bad(where, "0 이상의 정수를 적어야 합니다. %s" % tell)
		"level":
			if not (v is int and v >= 1 and v <= 4):
				_bad(where, "1에서 4 사이의 수를 적어야 합니다. %s" % tell)
		"levels", "weekdays":
			var low := 1 if kind == "levels" else 0
			var high := 4 if kind == "levels" else 6
			for one: Variant in v if v is Array else [v]:
				if not (one is int and one >= low and one <= high):
					_bad(where, "%d에서 %d 사이의 수를 적어야 합니다. %s" % [low, high, tell])
		"bool":
			if not v is bool:
				_bad(where, "true나 false를 따옴표 없이 적어야 합니다. %s" % tell)
		"times": _choice_of(v, Rules.TIMES, where, true)
		"seasons": _choice_of(v, Rules.SEASONS, where, true)
		"weathers": _choice_of(v, Rules.WEATHERS, where, true)
		"themes": _choice_of(v, Rules.THEMES, where, true)
		"offer": _choice_of(v, ["first", "next"], where, false)
		"result": _choice_of(v, ["won", "lost"], where, false)
		"promise": _choice_of(v, Rules.PROMISES, where, false)
		"hours":
			if not (v is Array and v.size() == 2 and v.all(func(h: Variant) -> bool: return h is int and h >= 0 and h <= 24)):
				_bad(where, "[몇 시부터, 몇 시 전까지] 꼴로 적어야 합니다. 예: [22, 4]")
		"dates":
			for d: Variant in v if v is Array else [v]:
				if not d is String or not Array(d.split("~")).all(Day.is_date) or d.count("~") > 1:
					_bad(where, "'%s'은 없는 날짜입니다. \"12-24\"나 \"04-01~04-10\"처럼 적어 주세요." % d)
		"events":
			for d: Variant in v if v is Array else [v]:
				if not d is String:
					_bad(where, "이벤트의 id를 따옴표 안에 적어야 합니다.")
		"since":
			if not v is Dictionary or not v.get("event") is String or not v.get("days", 1) is int:
				_bad(where, "{ \"event\": \"이벤트 id\", \"days\": 3 } 꼴로 적어야 합니다.")
		"choice":
			if not v is Dictionary or v.is_empty():
				_bad(where, "{ \"이벤트 id\": 0 } 꼴로 적어야 합니다. 0이 첫 번째 대답입니다.")
		"game", "played":
			if not v is Dictionary:
				_bad(where, "{ \"id\": \"cans\" } 꼴로 적어야 합니다. %s" % tell)
			elif v.has("outcome"):
				_choice_of(v.outcome, Rules.OUTCOMES, where + " > outcome", true)
		"countdown":
			if not v is Dictionary or not (v.has("within") or v.has("passed")):
				_bad(where, "{ \"kind\": \"exam\", \"within\": 1 } 꼴로 적어야 합니다. 지난 날이면 \"passed\"를 씁니다.")
			elif v.has("kind"):
				_choice_of(v.kind, Rules.COUNTDOWNS, where + " > kind", true)
		"chance":
			if not (v is float or v is int) or v <= 0 or v > 1:
				_bad(where, "0보다 크고 1 이하인 수를 적어야 합니다. 예: 0.3")
		"any":
			if not v is Array or v.is_empty() or not v.all(func(w: Variant) -> bool: return w is Dictionary):
				_bad(where, "[ { 조건 }, { 조건 } ] 꼴로 적어야 합니다.")
			else:
				for i in v.size():
					_when(v[i], "%s %d" % [where, i + 1])
		"not":
			if v is Dictionary:
				_when(v, where)
			else:
				_bad(where, "{ 조건 } 꼴로 적어야 합니다.")


# ---------- 여러 이벤트를 함께 보기 ----------
## 모두 모은 뒤에 본다: 없는 이벤트를 가리키는지, 앞의 것에 가려 영영 나오지 않는지
func together(events: Array) -> void:
	var ids := {}
	for e: Dictionary in events:
		ids[e.id] = true
	for i in events.size():
		var e: Dictionary = events[i]
		_file = e.get("file", "")
		_id = e.id
		for want: String in _mentions(e.get("when", {})):
			if not ids.has(want):
				_add("warn", "when", "'%s'라는 이벤트가 없어서 이 조건은 맞을 수 없습니다.%s" % [want, _near(want, ids.keys())])
		for trigger: String in e.trigger:
			var wall := _hider(events, i, trigger)
			if wall != "":
				_add("warn", "", "'%s' 때는 늘 먼저 나오는 '%s'에 가려 나오지 않습니다. 'priority'를 올리거나 조건을 바꿔 주세요." % [Rules.TRIGGERS[trigger], wall])


func _mentions(when: Dictionary) -> Array:
	var out := []
	for k: String in when:
		var v: Variant = when[k]
		match k:
			"seen", "not_seen": out.append_array(v if v is Array else [v])
			"since": out.append(v.event)
			"choice": out.append_array(v.keys())
			"not": out.append_array(_mentions(v))
			"any":
				for w: Dictionary in v:
					out.append_array(_mentions(w))
	return out


# i번째보다 늘 먼저 뽑히는 것이 있는지. 매번 나오고 조건이 더 느슨한 것만 본다
func _hider(events: Array, i: int, trigger: String) -> String:
	var e: Dictionary = events[i]
	for k in events.size():
		var other: Dictionary = events[k]
		if k == i or trigger not in other.trigger or other.type != e.type or other.get("place") != e.get("place"):
			continue
		var a: int = other.get("priority", 0)
		var b: int = e.get("priority", 0)
		if a < b or (a == b and k > i) or other.get("repeat", Rules.REPEAT[other.type]) != "always" or other.get("cooldown_days", 0) > 0:
			continue
		var looser := true
		for name: String in other.get("when", {}):
			looser = looser and _implied(name, other.when[name], e.get("when", {}))
		if looser:
			return other.id
	return ""


func _implied(name: String, want: Variant, when: Dictionary) -> bool:
	if not when.has(name):
		return false
	if Rules.CONDITIONS[name][0] in ["count", "level"]:
		return when[name] >= want
	if want is Array and not when[name] is Dictionary:
		return (when[name] if when[name] is Array else [when[name]]).all(func(v: Variant) -> bool: return v in want)
	return when[name] == want


# ---------- 거들기 ----------
func _known(d: Dictionary, keys: Array, where: String) -> void:
	for k: Variant in d:
		if not str(k) in keys and not str(k).begins_with("x-"):
			_add("warn", where, "'%s'는 모르는 이름이라 쓰이지 않습니다.%s" % [k, _near(str(k), keys)])


func _required(d: Dictionary, name: String, list: Array, where := "") -> bool:
	if not d.has(name):
		return _bad(where if where != "" else name, "'%s'이 없습니다. 쓸 수 있는 것: %s" % [name, ", ".join(list)])
	return _choice_of(d[name], list, (where + " > " if where != "" else "") + name, false)


func _optional(d: Dictionary, name: String, list: Array, where: String) -> void:
	if d.has(name):
		_choice_of(d[name], list, "%s > %s" % [where, name], false)


func _choice_of(v: Variant, list: Array, where: String, many: bool) -> bool:
	var fine := true
	for one: Variant in v if many and v is Array else [v]:
		if not one is String or one not in list:
			fine = _bad(where, "'%s'는 쓸 수 없습니다.%s 쓸 수 있는 것: %s" % [one, _near(str(one), list), ", ".join(list)])
	return fine


# 동작과 표정은 캐릭터 모듈이 늘려 간다. 모르는 이름이어도 막지 않고 알리기만 한다
func _motion(d: Dictionary, name: String, list: Array, where: String) -> void:
	if d.has(name) and (not d[name] is String or d[name] not in list):
		_add("warn", "%s > %s" % [where, name], "'%s'는 names.json에 없는 이름입니다.%s 캐릭터 모듈에 있다면 names.json에 더해 주세요. 없으면 기본 동작이 나옵니다." % [d[name], _near(str(d[name]), list)])


func _number(d: Dictionary, name: String, low: float, high: float, where := "") -> void:
	if d.has(name) and not ((d[name] is int or d[name] is float) and d[name] >= low and d[name] <= high):
		_bad(("%s > " % where if where != "" else "") + name, "%s에서 %s 사이의 수를 적어야 합니다." % [String.num(low), String.num(high)])


## 비슷한 이름이 있으면 알려 준다
static func _near(word: String, list: Array) -> String:
	var best := ""
	var score := 0.45
	for one: Variant in list:
		var s := word.to_lower().similarity(str(one).to_lower())
		if s > score:
			score = s
			best = str(one)
	return " '%s'을 쓰려던 것인가요?" % best if best != "" else ""

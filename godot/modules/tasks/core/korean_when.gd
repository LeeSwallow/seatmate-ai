extends RefCounted
## 한 줄로 적은 할 일에서 날짜, 시각, 되풀이, 태그를 떼어 낸다. AI 없이 규칙으로만 읽는다.
##   "내일 3시 세미나 발표 자료 #논문" → 세미나 발표 자료 / 내일 / 15:00 / 논문
## 잘못 읽은 부분은 화면에서 칩의 ×를 누르면 글로 돌아간다(skip).

const Day := preload("day.gd")
const Repeat := preload("repeat.gd")

const FOCUS := 25 # 집중 한 번의 길이(분). 걸리는 시간을 횟수로 바꿀 때 쓴다
const MIDNIGHT := 23 * 60 + 59 # '내일 자정까지'는 내일이 끝날 때를 뜻한다
const HOURS := {"한": 1, "두": 2, "세": 3, "네": 4, "다섯": 5, "여섯": 6, "일곱": 7, "여덟": 8, "아홉": 9, "열": 10, "열한": 11, "열두": 12}
const COUNTS := {"하루": 1, "이틀": 2, "사흘": 3, "나흘": 4, "닷새": 5, "엿새": 6, "이레": 7, "일주일": 7, "열흘": 10, "보름": 15}
const DAYS := {"오늘": 0, "내일": 1, "모레": 2, "내일모레": 2, "글피": 3}

const LEFT := "(?<![^\\s,(])" # 앞이 비었거나 띄어쓰기
const RIGHT := "(?=$|[\\s,)])"
const TAIL := "(?:\\s*(?<tail>까지(?:는|만)?|이전|전까지|안에|이내|부터|에는|에|으로|로))?"
const PART := "(?<half>오전|오후|새벽|아침|점심|낮|저녁|밤)\\s*"
const NUMBER := "(?<hour>\\d{1,2}|열두|열한|열|아홉|여덟|일곱|여섯|다섯|네|세|두|한(?=\\s))"
const CLOCK := "(?:(?:" + PART + ")?(?:(?<h24>\\d{1,2}):(?<m24>\\d{2})|" + NUMBER + "\\s*시(?!간)(?:\\s*(?:(?<min>\\d{1,2})\\s*분|(?<thirty>반)))?)|(?<noon>정오)|(?<midnight>자정))"

# 이름: [정규식, 문장 가운데에서도 믿을 수 있는지]
const DATES := {
	"full": ["(?<y>\\d{4})\\s*[-./]\\s*(?<m>\\d{1,2})\\s*[-./]\\s*(?<d>\\d{1,2})", true],
	"month_day": ["(?:(?<y>\\d{4})\\s*년\\s*)?(?<m>\\d{1,2})\\s*월\\s*(?<d>\\d{1,2})\\s*일", true],
	"near_month": ["(?<which>이번|다음)\\s*달\\s*(?:(?<d>\\d{1,2})\\s*일|(?<edge>말|초))?", true],
	"word": ["(?<word>내일모레|오늘|내일|모레|글피)", true],
	"weekday": ["(?:(?<which>이번|다음|다다음)\\s*주\\s*)?(?<w>[월화수목금토일])요일", true],
	"short_weekday": ["(?<which>이번|다음|다다음)\\s*주\\s*(?<w>[월화수목금토일])", true],
	"week": ["(?<which>이번|다음|다다음)\\s*주(?<end>말)?", true],
	"after": ["(?:(?<n>\\d{1,3})\\s*(?<unit>일|주일|주|개월|달)|(?<count>하루|이틀|사흘|나흘|닷새|엿새|이레|일주일|열흘|보름)|(?<months>한|두|세)\\s*달)\\s*(?<rel>뒤|후|안|이내)", true],
	"month_end": ["(?<edge>월말|연말)", false],
	"weekend": ["(?<weekend>주말)", false],
	"slash": ["(?<m>\\d{1,2})/(?<d>\\d{1,2})", false],
	"day": ["(?<d>\\d{1,2})\\s*일(?!\\s*\\d+(?!\\s*시|\\d|:))", false],
}
const REPEATS := {
	"daily": "매일|날마다",
	"weekdays": "(?:매주\\s*)?평일\\s*마다|매주\\s*평일",
	"weekends": "(?:매주\\s*)?주말\\s*마다|매주\\s*주말",
	"weekly": "(?<head>매주|격주|(?<n>\\d{1,2})\\s*주\\s*마다)(?:\\s*(?<w>[월화수목금토일](?:\\s*[·,/]?\\s*[월화수목금토일])*)(?:요일)?(?:\\s*마다|에)?(?=$|\\s))?",
	"weekday_each": "(?<w>[월화수목금토일](?:[·,/]?[월화수목금토일])*)(?:요일)?\\s*마다",
	"monthly": "매(?:달|월)(?:\\s*(?:(?<d>\\d{1,2})\\s*일|(?<last>말일|마지막\\s*날|말)))?(?:\\s*마다|에)?",
	"every_days": "(?:(?<n>\\d{1,2})\\s*일|(?<count>이틀|사흘|나흘|닷새|열흘|보름))\\s*마다",
	"every_months": "(?<n>\\d{1,2})\\s*(?:달|개월)\\s*마다",
}

static var _cache: Dictionary = {}


## now는 밀리초. options: skip(글로 남길 조각들), projects(이름 목록)
static func parse(input: String, now: int, options: Dictionary = {}) -> Dictionary:
	var today := Day.day_of(now)
	var reader := {
		text = input.replace("\t", " ").replace("\n", " "), now = now, today = today, skip = options.get("skip", []),
		marks = [], due = "", at = "", tags = [], est = 0, important = false, project = "", repeat = {}, block = {},
	}
	_tags(reader, options.get("projects", []))
	_flag(reader)
	_repeat(reader)
	_clock(reader)
	_date(reader)
	_length(reader)
	_settle(reader)
	var left: String = _find("\\s+").sub(reader.text.replace("\u0001", " "), " ", true).strip_edges()
	left = _find("^[,·\\-~\\s]+|[,·\\-~\\s]+$").sub(left, "", true)
	reader.marks.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.from < b.from)
	return {
		text = left, due = reader.due, at = reader.at, tags = reader.tags, est = reader.est, important = reader.important,
		project = reader.project, repeat = reader.repeat, block = reader.block, marks = reader.marks,
	}


static func _find(pattern: String) -> RegEx:
	if not _cache.has(pattern):
		_cache[pattern] = RegEx.create_from_string(pattern)
	return _cache[pattern]


# 읽은 자리를 비워 다음 규칙이 다시 읽지 않게 한다
static func _take(r: Dictionary, m: RegExMatch, kind: String) -> bool:
	var raw := m.get_string().strip_edges()
	if raw in r.skip:
		return false
	var from := m.get_start()
	var size := m.get_end() - from
	r.text = r.text.substr(0, from) + "\u0001".repeat(size) + r.text.substr(from + size)
	r.marks.append({kind = kind, raw = raw, from = from, to = from + size})
	return true


static func _tags(r: Dictionary, projects: Array) -> void:
	for m in _find("(?<!\\S)#([^\\s#@]{1,20})").search_all(r.text):
		if _take(r, m, "tag"):
			var tag := m.get_string(1).trim_suffix(",")
			if tag not in r.tags:
				r.tags.append(tag)
	var at := _find("(?<!\\S)@([^\\s#@]{1,30})").search(r.text)
	if at:
		# 이름 앞부분만 적어도 하나로 좁혀지면 그 프로젝트로 본다
		var want := at.get_string(1).to_lower()
		var found := projects.filter(func(p: String) -> bool: return p.replace(" ", "").to_lower().begins_with(want))
		var exact := projects.filter(func(p: String) -> bool: return p.replace(" ", "").to_lower() == want)
		if exact.size() == 1:
			found = exact
		if found.size() == 1 and _take(r, at, "project"):
			r.project = found[0]


static func _flag(r: Dictionary) -> void:
	var m := _find("(?<!\\S)(?:!{1,3}|중요!)(?=$|\\s)").search(r.text)
	if m and _take(r, m, "important"):
		r.important = true


static func _repeat(r: Dictionary) -> void:
	for kind: String in REPEATS:
		var m := _find(LEFT + "(?:" + REPEATS[kind] + ")" + RIGHT).search(r.text)
		if m == null:
			continue
		var rule := {every = "week", step = 1}
		match kind:
			"daily": rule = {every = "day", step = 1}
			"weekdays": rule.days = [0, 1, 2, 3, 4]
			"weekends": rule.days = [5, 6]
			"weekly", "weekday_each":
				if kind == "weekly":
					rule.step = 2 if m.get_string("head") == "격주" else maxi(1, int(m.get_string("n")))
				rule.days = []
				for ch in m.get_string("w"):
					var i := Day.WEEK.find(ch)
					if i >= 0:
						rule.days.append(i)
			"monthly": rule = {every = "month", step = 1, date = -1 if m.get_string("last") != "" else int(m.get_string("d"))}
			"every_days": rule = {every = "day", step = int(m.get_string("n")) if m.get_string("n") != "" else COUNTS[m.get_string("count")]}
			"every_months": rule = {every = "month", step = int(m.get_string("n")), date = 0}
		if rule.get("date", 0) > 31 or rule.step == 0:
			continue
		if _take(r, m, "repeat"):
			r.repeat = Repeat.clean(rule)
		return


# ---------- 시각 ----------
static func _clock(r: Dictionary) -> void:
	# 세 시부터 다섯 시까지, 3-5시, 15:00~16:30
	var second := CLOCK
	for name in ["half", "hour", "h24", "m24", "min", "thirty", "noon", "midnight"]:
		second = second.replace("<%s>" % name, "<%s2>" % name)
	var bare := "(?:(?:%s)?(?<bare>\\d{1,2}))" % PART.replace("<half>", "<half3>")
	var span := _find(LEFT + "(?:" + CLOCK + "\\s*(?:부터|에서|[~\\-–])\\s*|" + bare + "\\s*[~\\-–]\\s*)" + second + "(?:\\s*까지)?" + RIGHT).search(r.text)
	if span:
		var end := _minutes(span, "2", "")
		var start := _minutes(span, "", "")
		if span.get_string("bare") != "":
			start = _hour(int(span.get_string("bare")), 0, span.get_string("half3"), false)
			if span.get_string("half3") == "" and span.get_string("half2") != "":
				start = _hour(int(span.get_string("bare")), 0, span.get_string("half2"), false)
		if start >= 0 and end >= 0:
			if end <= start and end + 720 > start and end + 720 <= 1440:
				end += 720 # 11시부터 1시까지
			if end - start > 720 and span.get_string("half") == "" and start + 720 < end:
				start += 720 # 9시부터 오후 10시까지처럼 벌어지면 가까운 쪽으로 본다
			if end > start and _take(r, span, "at"):
				r.at = Day.clock(start)
				r.block = {start = Day.clock(start), minutes = end - start}
				return
	# 30분 뒤, 2시간 뒤
	var soon := _find(LEFT + "(?:(?<h>\\d{1,2})\\s*시간)?\\s*(?:(?<m>\\d{1,3})\\s*분|(?<thirty>반))?\\s*(?:뒤|후)(?:에)?" + RIGHT).search(r.text)
	if soon and (soon.get_string("h") != "" or soon.get_string("m") != "") and _take(r, soon, "at"):
		var add := int(soon.get_string("h")) * 60 + int(soon.get_string("m")) + (30 if soon.get_string("thirty") != "" else 0)
		var when: int = r.now + add * Day.MINUTE
		r.due = Day.day_of(when)
		r.at = Day.clock_of(when)
		return
	for m in _find(LEFT + CLOCK + "(?:\\s*(?:정각|쯤|경))?" + TAIL + RIGHT).search_all(r.text):
		var at := _minutes(m, "", "")
		if at >= 0 and _take(r, m, "at"):
			r.at = Day.clock(at)
			r.exact = m.get_string("half") != "" or m.get_string("h24") != "" or m.get_string("noon") != ""
			return


# 읽을 수 없는 시각이면 -1
static func _minutes(m: RegExMatch, no: String, _unused: String) -> int:
	if m.get_string("noon" + no) != "":
		return 720
	if m.get_string("midnight" + no) != "":
		return MIDNIGHT
	var half := m.get_string("half" + no)
	if m.get_string("h24" + no) != "":
		return _hour(int(m.get_string("h24" + no)), int(m.get_string("m24" + no)), half, true)
	var raw := m.get_string("hour" + no)
	if raw == "":
		return -1
	var hour: int = HOURS[raw] if HOURS.has(raw) else int(raw)
	var minute := int(m.get_string("min" + no)) if m.get_string("min" + no) != "" else (30 if m.get_string("thirty" + no) != "" else 0)
	return _hour(hour, minute, half, false)


static func _hour(hour: int, minute: int, half: String, written: bool) -> int:
	if hour > 24 or minute > 59 or (hour == 24 and minute > 0):
		return -1
	if half in ["오후", "점심", "낮", "저녁", "밤"] and hour < 12 and not (half in ["점심", "낮"] and hour >= 10):
		hour += 12
	if half in ["오전", "새벽", "아침"] and hour == 12:
		hour = 0
	if (half == "밤" and hour == 12) or hour == 24:
		return MIDNIGHT
	if half == "" and not written and hour >= 1 and hour <= 6:
		hour += 12 # '3시 회의'는 오후로 본다
	return (hour % 24) * 60 + minute


# ---------- 날짜 ----------
static func _date(r: Dictionary) -> void:
	if r.due != "":
		return
	for kind: String in DATES:
		var spec: Array = DATES[kind]
		for m in _find(LEFT + "(?:" + spec[0] + ")" + TAIL + RIGHT).search_all(r.text):
			var before: String = r.text.substr(0, m.get_start()).replace("\u0001", " ").strip_edges()
			var after: String = r.text.substr(m.get_end()).replace("\u0001", " ").strip_edges()
			if before.ends_with("지난") or before.ends_with("저번") or before.ends_with("매"):
				continue
			if not spec[1] and before != "" and after != "" and m.get_string("tail") == "":
				continue
			if kind == "slash" and (before != "" and m.get_string("tail") == ""):
				continue # '논문 2/3'은 날짜가 아니다
			var day := _resolve(kind, m, r.today)
			if day != "" and _take(r, m, "due"):
				r.due = day
				return


static func _resolve(kind: String, m: RegExMatch, today: String) -> String:
	var year := int(today.substr(0, 4))
	var month := int(today.substr(5, 2))
	var till := m.get_string("tail").begins_with("까지") or m.get_string("tail") in ["안에", "이내", "이전", "전까지"]
	match kind:
		"full", "month_day", "slash":
			var y := int(m.get_string("y")) if kind != "slash" and m.get_string("y") != "" else year
			var day := Day.key(y, int(m.get_string("m")), int(m.get_string("d")))
			if not Day.is_day(day):
				return ""
			# 해를 적지 않았고 이미 지났으면 내년을 뜻한다
			if day < today and (kind == "slash" or m.get_string("y") == ""):
				day = Day.key(y + 1, int(m.get_string("m")), int(m.get_string("d")))
			return day if Day.is_day(day) else ""
		"near_month":
			var base := Day.add_months(today.substr(0, 8) + "01", 0 if m.get_string("which") == "이번" else 1)
			if m.get_string("d") != "":
				var day := base.substr(0, 8) + "%02d" % int(m.get_string("d"))
				return day if Day.is_day(day) else ""
			if m.get_string("edge") == "말" or (m.get_string("edge") == "" and till):
				return Day.add_months(base, 0, -1)
			return base if base > today else ""
		"word":
			return Day.add(today, DAYS[m.get_string("word")])
		"weekday", "short_weekday":
			# 한 주는 월요일에 시작한다. '금요일'은 다가오는 금요일, '다음 주 금요일'은 다음 주의 금요일이다
			var gap := Day.WEEK.find(m.get_string("w")) - Day.weekday(today)
			match m.get_string("which"):
				"": gap = posmod(gap, 7)
				"다음": gap += 7
				"다다음": gap += 14
			return Day.add(today, gap)
		"week":
			var monday := Day.add(today, -Day.weekday(today) + {"이번": 0, "다음": 7, "다다음": 14}[m.get_string("which")])
			if m.get_string("end") != "":
				return Day.add(monday, 6 if till else 5)
			if till or m.get_string("which") == "이번":
				return Day.add(monday, 6)
			return monday
		"weekend":
			var saturday := Day.add(today, -Day.weekday(today) + 5)
			return Day.add(saturday, 1) if till or saturday < today else saturday
		"month_end":
			return Day.add_months(today, 0, -1) if m.get_string("edge") == "월말" else Day.key(year, 12, 31)
		"after":
			if m.get_string("count") != "":
				return Day.add(today, COUNTS[m.get_string("count")])
			if m.get_string("months") != "":
				return Day.add_months(today, {"한": 1, "두": 2, "세": 3}[m.get_string("months")])
			var n := int(m.get_string("n"))
			match m.get_string("unit"):
				"일": return Day.add(today, n)
				"주", "주일": return Day.add(today, n * 7)
			return Day.add_months(today, n)
		"day":
			var date := int(m.get_string("d"))
			for i in 3: # 이번 달에 지났거나 없는 날이면 다음 달을 본다
				var base := Day.add_months(today.substr(0, 8) + "01", i)
				var day := base.substr(0, 8) + "%02d" % date
				if Day.is_day(day) and day >= today:
					return day
	return ""


# ---------- 걸리는 시간 ----------
static func _length(r: Dictionary) -> void:
	var times := _find(LEFT + "(?:(?:뽀모도로|포모도로|뽀모|포모)\\s*(?<a>\\d{1,2})|(?<b>\\d{1,2})\\s*(?:뽀모도로|포모도로|뽀모|포모))\\s*(?:개|번|회)?" + RIGHT).search(r.text)
	if times and _take(r, times, "est"):
		r.est = clampi(int(times.get_string("a") + times.get_string("b")), 0, 40)
		return
	var m := _find(LEFT + "(?:(?<h>\\d{1,2})\\s*시간(?:\\s*(?:(?<m>\\d{1,2})\\s*분|(?<half>반)))?|(?<only>\\d{1,3})\\s*분)\\s*(?<tail>동안|짜리|정도|예상|걸림)?" + RIGHT + "(?!\\s*(?:전|뒤|후|이내|안에)(?:\\s|$|에))").search(r.text)
	if m == null:
		return
	var before: String = r.text.substr(0, m.get_start()).replace("\u0001", " ").strip_edges()
	var after: String = r.text.substr(m.get_end()).replace("\u0001", " ").strip_edges()
	if before != "" and after != "" and m.get_string("tail") == "":
		return
	var total := int(m.get_string("h")) * 60 + int(m.get_string("m")) + (30 if m.get_string("half") != "" else 0) + int(m.get_string("only"))
	if total > 0 and _take(r, m, "est"):
		r.est = clampi(ceili(total / float(FOCUS)), 1, 40)
		if r.at != "" and r.block.is_empty():
			r.block = {start = r.at, minutes = total}


# 빠진 것을 채운다
static func _settle(r: Dictionary) -> void:
	if not r.repeat.is_empty():
		if r.due == "":
			var from: String = r.today
			if r.at != "" and Day.minutes(r.at) < Day.minutes(Day.clock_of(r.now)):
				from = Day.add(from, 1)
			var rule: Dictionary = r.repeat
			if rule.every == "week" and rule.get("days", []).is_empty():
				rule.days = [Day.weekday(from)]
			r.due = Repeat.first(rule, from)
		r.repeat.from = r.due
	elif r.at != "" and r.due == "":
		# 시각만 적었는데 이미 지났으면, 저녁에 적은 '9시'는 밤 아홉 시로, 아니면 내일로 본다
		var clock: int = Day.minutes(Day.clock_of(r.now))
		var at := Day.minutes(r.at)
		r.due = r.today
		if at + 30 < clock:
			if not r.get("exact", false) and r.block.is_empty() and at + 720 >= clock and at + 720 < 1440:
				r.at = Day.clock(at + 720)
			else:
				r.due = Day.add(r.today, 1)
	if not r.block.is_empty():
		r.block.day = r.due

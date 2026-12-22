extends RefCounted
## 한국어 날짜 말을 찾아 진짜 날짜로 바꾼다. "금요일에 시험"을 그대로 적어 두면 다음 주에는 틀린 말이 되기 때문이다.
## 날짜는 'YYYY-MM-DD', 시각은 'HH:MM'으로 다룬다. 한 주는 월요일에 시작한다(웹 버전과 같다).

const WEEKDAYS := "일월화수목금토"
const WORDS := {"그끄저께": -3, "그저께": -2, "그제": -2, "엊그제": -2, "어제": -1, "어저께": -1, "오늘": 0, "내일모레": 2, "내일": 1, "낼": 1, "모레": 2, "글피": 3}
const COUNTS := {"하루": 1, "이틀": 2, "사흘": 3, "나흘": 4, "닷새": 5, "열흘": 10, "보름": 15, "일주일": 7, "이주일": 14, "한 달": 30, "한달": 30}
const NAMED := {"크리스마스 이브": "12-24", "크리스마스이브": "12-24", "크리스마스": "12-25", "성탄절": "12-25", "새해 첫날": "01-01", "어린이날": "05-05"}

static var _date: RegEx
static var _time: RegEx
static var _left: RegEx
static var _span: RegEx
static var bias_minutes: int = Time.get_time_zone_from_system().bias


static func day_of(unix: float) -> String:
	return Time.get_date_string_from_unix_time(int(unix) + bias_minutes * 60)


static func hour_of(unix: float) -> int:
	return Time.get_datetime_dict_from_unix_time(int(unix) + bias_minutes * 60).hour


static func clock_of(unix: float) -> String:
	return Time.get_time_string_from_unix_time(int(unix) + bias_minutes * 60).left(5)


## "2026-12-22 10:00" → 유닉스 시각
static func unix_of(day: String, clock := "12:00") -> float:
	return Time.get_unix_time_from_datetime_string("%sT%s:00" % [day, clock]) - bias_minutes * 60.0


static func number(day: String) -> int:
	return int(Time.get_unix_time_from_datetime_string(day + "T00:00:00") / 86400.0)


static func from_number(n: int) -> String:
	return Time.get_date_string_from_unix_time(n * 86400)


static func add(day: String, days: int) -> String:
	return from_number(number(day) + days)


static func between(from: String, to: String) -> int:
	return number(to) - number(from)


## 0이 일요일
static func weekday(day: String) -> int:
	return posmod(number(day) + 4, 7)


static func monday_of(day: String) -> String:
	return add(day, -posmod(weekday(day) - 1, 7))


static func is_day(value: Variant) -> bool:
	if not (value is String) or value.length() != 10 or value[4] != "-" or value[7] != "-":
		return false
	var parts: PackedStringArray = value.split("-")
	return parts.size() == 3 and parts[0].is_valid_int() and parts[1].is_valid_int() and parts[2].is_valid_int() \
		and _real(int(parts[0]), int(parts[1]), int(parts[2]))


static func _real(y: int, m: int, d: int) -> bool:
	if y < 1970 or m < 1 or m > 12 or d < 1:
		return false
	var last: int = [31, 29 if (y % 4 == 0 and y % 100 != 0) or y % 400 == 0 else 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31][m - 1]
	return d <= last


## 글 어디에 있든 날짜 말을 모두 찾는다. past면 요일만 말했을 때 지난 쪽으로 읽는다("금요일에 봤어").
## [{start, end, day, at, said}]. at은 시각이 없으면 ""
static func find(text: String, today: String, past := false) -> Array[Dictionary]:
	_build()
	var out: Array[Dictionary] = []
	for m in _date.search_all(text):
		var day := _read(m, text, today, past)
		if day == "":
			continue
		var end := m.get_end()
		var clock := _time.search(text, end)
		var at := ""
		if clock and clock.get_start() == end:
			at = _clock(clock)
			if at != "":
				end = clock.get_end()
		out.append({start = m.get_start(), end = end, day = day, at = at, said = text.substr(m.get_start(), end - m.get_start()).strip_edges()})
	return out


## "다음 주에 시험", "다음 달에 이사"처럼 날까지는 말하지 않은 것. {kind: week|month, day: 첫날} 또는 빈 사전
static func find_span(text: String, today: String) -> Dictionary:
	_build()
	var m := _span.search(text)
	if not m:
		return {}
	var word := m.get_string(1)
	if m.get_string(2) == "주":
		return {kind = "week", day = add(monday_of(today), {"이번": 0, "다음": 7, "담": 7, "다다음": 14}[word])}
	var p := today.split("-")
	var n: int = int(p[0]) * 12 + int(p[1]) - 1 + {"이번": 0, "다음": 1, "담": 1, "다다음": 2}[word]
	return {kind = "month", day = "%04d-%02d-01" % [n / 12, n % 12 + 1]}


## 그 주나 그 달의 마지막 날
static func span_end(day: String, kind: String) -> String:
	if kind == "week":
		return add(day, 6)
	if kind == "month":
		return add(add(day, 31).left(8) + "01", -1)
	return day


## 적어 둘 이름. "12월 28일부터 한 주", "1월 중"
static func span_name(day: String, kind: String, today: String) -> String:
	if kind == "week":
		return "%s이 든 주" % short(day, today).get_slice("(", 0)
	return "%s 중" % short(day, today).split(" %d일" % int(day.substr(8)))[0]


static func span_relative(day: String, kind: String, today: String) -> String:
	if kind == "week":
		var weeks := between(monday_of(today), day) / 7
		return {0: "이번 주", 1: "다음 주", -1: "지난주"}.get(weeks, "%d주 뒤" % weeks if weeks > 0 else "%d주 전" % -weeks)
	var a := today.split("-")
	var b := day.split("-")
	var months := (int(b[0]) - int(a[0])) * 12 + int(b[1]) - int(a[1])
	return {0: "이번 달", 1: "다음 달", -1: "지난달"}.get(months, "%d달 뒤" % months if months > 0 else "%d달 전" % -months)


static func find_time(text: String) -> String:
	_build()
	for m in _time.search_all(text):
		var at := _clock(m)
		if at != "":
			return at
	return ""


## 글에서 날짜와 시각을 덜어 낸다. 무엇에 대한 말인지 볼 때 쓴다
static func without(text: String, today: String) -> String:
	var out := text
	var found := find(text, today)
	found.reverse()
	for f in found:
		out = out.left(f.start) + " \u0001" + out.substr(f.end) # 자리를 표시해 두고, 바로 뒤에 남은 조사를 함께 뗀다
	out = _span.sub(out, " \u0001", true)
	out = _time.sub(out, " ", true)
	out = _left.sub(out, " ", true)
	return " ".join(out.split(" ", false))


## 때에 따라 뜻이 달라지는 말만 날짜로 바꾼다. "금요일에 시험" → "12월 25일(금)에 시험"
static func absolute(text: String, today: String, past := false) -> String:
	var out := text
	var found := find(text, today, past)
	found.reverse()
	for f in found:
		var said: String = f.said
		var tail := ""
		for t: String in ["까지", "부터", "에"]:
			if said.ends_with(t):
				tail = t
				break
		var clock: String = " " + f.at if f.at != "" else ""
		var gap := " " if f.end < text.length() and text[f.end - 1] == " " else ""
		out = out.left(f.start) + short(f.day, today) + clock + tail + gap + out.substr(f.end)
	return out


## 12월 25일(금). 해가 다르면 해도 붙인다
static func short(day: String, today := "") -> String:
	var p := day.split("-")
	var year := "" if today == "" or today.left(4) == p[0] else p[0] + "년 "
	return "%s%d월 %d일(%s)" % [year, int(p[1]), int(p[2]), WEEKDAYS[weekday(day)]]


## 오늘을 기준으로 한 말. 작은 모델은 날짜 셈을 자주 틀리므로 우리가 계산해서 준다
static func relative(day: String, today: String) -> String:
	var n := between(today, day)
	match n:
		0: return "오늘"
		1: return "내일"
		2: return "모레"
		-1: return "어제"
		-2: return "그저께"
	if n > 0:
		return "%d일 뒤" % n if n < 14 else "%d주 뒤" % (n / 7) if n < 60 else "%d달 뒤" % (n / 30)
	return "%d일 전" % -n if n > -14 else "%d주 전" % (-n / 7) if n > -60 else "%d달 전" % (-n / 30) if n > -365 else "%d년 전" % (-n / 365)


static func _build() -> void:
	if _date:
		return
	_date = RegEx.create_from_string(
		"(?<iso>\\d{4}-\\d\\d-\\d\\d)"
		+ "|(?<named>크리스마스\\s?이브|크리스마스|성탄절|새해 첫날|어린이날)"
		+ "|(?<![가-힣])(?<word>그끄저께|그저께|엊그제|그제|어저께|어제|오늘|내일모레|내일|낼|모레|글피)(?![가-힣]*(?:같은|처럼))"
		+ "|(?<![가-힣])(?:(?<cnt>하루|이틀|사흘|나흘|닷새|열흘|보름|일주일|이주일|한 ?달)|(?<num>\\d{1,3})\\s*(?<unit>일|주일|주|달|개월))\\s*(?<dir>뒤|후|있다가|전)(?![가-힣]*(?:부터))"
		+ "|(?<![가-힣])(?<we>이번 주말|다음 주말|주말)"
		+ "|(?<rel>지지난|지난|저번|이번|다다음|다음|담)\\s*주(?:\\s*(?:(?<rwd>[월화수목금토일])(?:요일|욜)|(?<rwe>주말)|(?<rshort>[월화수목금토일])(?![가-힣])))?"
		+ "|(?<!매주 )(?<!매주)(?<!마다 )(?<![가-힣])(?<wd>[월화수목금토일])(?:요일|욜)(?!마다| 마다)"
		+ "|(?:(?<y>\\d{4})\\s*년\\s*)?(?<!\\d)(?<mo>\\d{1,2})\\s*월\\s*(?<d>\\d{1,2})\\s*일(?:\\([월화수목금토일]\\))?"
		+ "|(?<rmo>이번|다음|담)\\s*달\\s*(?<rd>\\d{1,2})\\s*일"
		+ "|(?<![\\d월:] )(?<![\\d./:])(?<od>\\d{1,2})일(?!\\s*(?:동안|간|째|차|마다|이나|밖에|내내|만에|치|\\d))"
		+ "|(?<![\\d./])(?<sm>1[0-2]|0?[1-9])/(?<sd>3[01]|[12]\\d|0?[1-9])(?![\\d./])")
	_span = RegEx.create_from_string("(?<![가-힣])(이번|다음|다다음|담)\\s*(주|달)(?=에|중|쯤|까지|\\s|$)")
	_left = RegEx.create_from_string("\\x{1}(?:에는|에|까지는|까지|부터|으로|로|은|는|이라|이고|이|날)?(?=\\s|$)|\\x{1}")
	_time = RegEx.create_from_string(
		"\\s*(?:(?<half>오전|오후|아침|낮|저녁|밤|새벽)\\s*)?(?:(?<h>\\d{1,2}):(?<m>\\d\\d)|(?<o>\\d{1,2})\\s*시(?!간)(?:\\s*(?:(?<mm>\\d{1,2})\\s*분|(?<thirty>반)))?)(?:까지|부터|에|로|으로)?")


static func _read(m: RegExMatch, text: String, today: String, past: bool) -> String:
	if m.get_string("iso") != "":
		return m.get_string("iso") if is_day(m.get_string("iso")) else ""
	if m.get_string("named") != "":
		var md: String = NAMED[m.get_string("named")]
		return _next_yearly(md, today, past)
	if m.get_string("word") != "":
		return add(today, WORDS[m.get_string("word")])
	if m.get_string("dir") != "":
		var n := 0
		if m.get_string("cnt") != "":
			n = COUNTS[m.get_string("cnt")]
		else:
			n = int(m.get_string("num")) * {"일": 1, "주": 7, "주일": 7, "달": 30, "개월": 30}[m.get_string("unit")]
		return add(today, -n if m.get_string("dir") == "전" else n)
	if m.get_string("rel") != "":
		var monday := monday_of(today)
		var shift: int = {"지지난": -14, "지난": -7, "저번": -7, "이번": 0, "다음": 7, "담": 7, "다다음": 14}[m.get_string("rel")]
		var name := m.get_string("rwd") + m.get_string("rshort")
		if m.get_string("rwe") != "":
			return add(monday, shift + 5)
		return add(monday, shift + _order(name)) if name != "" else ""
	if m.get_string("wd") != "":
		var gap := posmod(_order(m.get_string("wd")) - posmod(weekday(today) - 1, 7), 7)
		return add(today, gap - 7 if past and gap > 0 else gap)
	if m.get_string("mo") != "":
		var mo := int(m.get_string("mo"))
		var d := int(m.get_string("d"))
		var y := int(m.get_string("y")) if m.get_string("y") != "" else 0
		if y > 0:
			return "%04d-%02d-%02d" % [y, mo, d] if _real(y, mo, d) else ""
		return _next_yearly("%02d-%02d" % [mo, d], today, past)
	if m.get_string("sm") != "":
		return _next_yearly("%02d-%02d" % [int(m.get_string("sm")), int(m.get_string("sd"))], today, past)
	if m.get_string("rmo") != "":
		return _month_day(today, 0 if m.get_string("rmo") == "이번" else 1, int(m.get_string("rd")))
	if m.get_string("od") != "":
		var d := int(m.get_string("od"))
		var here := _month_day(today, 0, d)
		if past:
			return here if here != "" and here <= today else _month_day(today, -1, d)
		return here if here != "" and here >= today else _month_day(today, 1, d)
	if m.get_string("we") != "":
		var saturday := add(monday_of(today), 5)
		if m.get_string("we").begins_with("다음"):
			return add(saturday, 7)
		return add(saturday, -7) if past and saturday > today else saturday if saturday >= today or weekday(today) == 0 else add(saturday, 7)
	return ""


static func _order(name: String) -> int:
	return posmod(WEEKDAYS.find(name) - 1, 7)


## 해를 말하지 않은 날짜. 이미 지났으면 내년이다. 다만 두 달 안쪽으로 지났고 지난 이야기면 올해다
static func _next_yearly(md: String, today: String, past: bool) -> String:
	var year := int(today.left(4))
	var day := "%04d-%s" % [year, md]
	if not is_day(day):
		return ""
	if past:
		return day if day <= today else "%04d-%s" % [year - 1, md]
	return day if day >= today else "%04d-%s" % [year + 1, md]


static func _month_day(today: String, months: int, d: int) -> String:
	var p := today.split("-")
	var n := int(p[0]) * 12 + int(p[1]) - 1 + months
	return "%04d-%02d-%02d" % [n / 12, n % 12 + 1, d] if _real(n / 12, n % 12 + 1, d) else ""


static func _clock(m: RegExMatch) -> String:
	var said := m.get_string("h") + m.get_string("o")
	var h := int(said)
	var mm := int(m.get_string("m") + m.get_string("mm")) if m.get_string("thirty") == "" else 30
	if h > 24 or mm > 59:
		return ""
	var half := m.get_string("half")
	if half in ["오후", "낮", "저녁", "밤"] and h < 12:
		h += 12
	if half in ["오전", "아침", "새벽"] and h == 12:
		h = 0
	if half == "밤" and int(said) == 12:
		h = 0
	if half == "" and m.get_string("h") == "" and h >= 1 and h <= 6:
		h += 12 # '3시 회의'는 오후로 본다
	return "%02d:%02d" % [h % 24, mm]

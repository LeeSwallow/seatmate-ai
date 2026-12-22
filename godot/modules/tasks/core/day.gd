extends RefCounted
## 날짜와 시각. 날짜는 "2026-12-22", 시각은 "15:00", 순간은 1970년부터의 밀리초로 적는다. 웹 버전과 같은 모양이다.

const WEEK := "월화수목금토일"
const MINUTE := 60_000


# ---------- 시계 ----------
## ctx.clock이 무엇이든 지금을 밀리초로 읽는다. 없으면 이 컴퓨터의 시각이다
static func now_ms(clock: Variant = null) -> int:
	if clock is Object:
		if clock.has_method("now_ms"):
			return int(clock.now_ms())
		for name in ["now_unix", "unix", "now"]:
			if clock.has_method(name):
				var got: Variant = clock.call(name)
				if got is float or got is int:
					return int(got * 1000.0) if got < 1e11 else int(got) # 초로 주는 시계와 밀리초로 주는 시계를 모두 받는다
				if got is Dictionary and got.has("year"):
					return ms_of(key(int(got.year), int(got.month), int(got.day)), "%02d:%02d" % [int(got.get("hour", 0)), int(got.get("minute", 0))])
	return int(Time.get_unix_time_from_system() * 1000.0)


static func _bias() -> int:
	return int(Time.get_time_zone_from_system().bias) * 60


static func day_of(ms: int) -> String:
	return Time.get_date_string_from_unix_time(int(ms / 1000.0) + _bias())


static func clock_of(ms: int) -> String:
	return Time.get_time_string_from_unix_time(int(ms / 1000.0) + _bias()).substr(0, 5)


static func ms_of(day: String, at := "00:00") -> int:
	return (_unix(day) + minutes(at) * 60 - _bias()) * 1000


# ---------- 셈 ----------
static func key(year: int, month: int, day: int) -> String:
	return "%04d-%02d-%02d" % [year, month, day]


static func _unix(day: String) -> int:
	return int(Time.get_unix_time_from_datetime_string(day))


static func add(day: String, n: int) -> String:
	return Time.get_date_string_from_unix_time(_unix(day) + n * 86400)


static func between(a: String, b: String) -> int:
	return roundi((_unix(b) - _unix(a)) / 86400.0)


## 월요일이 0
static func weekday(day: String) -> int:
	return (int(Time.get_datetime_dict_from_unix_time(_unix(day)).weekday) + 6) % 7


static func days_in(year: int, month: int) -> int:
	if month == 2:
		return 29 if year % 4 == 0 and (year % 100 != 0 or year % 400 == 0) else 28
	return 30 if month in [4, 6, 9, 11] else 31


## 달을 옮긴다. 그 달에 없는 날이면 마지막 날이 된다. date가 -1이면 늘 마지막 날
static func add_months(day: String, n: int, date := 0) -> String:
	var p := day.split("-")
	var m := int(p[1]) - 1 + n
	var year := int(p[0]) + floori(m / 12.0)
	var month := posmod(m, 12) + 1
	var last := days_in(year, month)
	var want := last if date == -1 else (date if date > 0 else int(p[2]))
	return key(year, month, mini(want, last))


static func is_day(v: Variant) -> bool:
	if not v is String or v.length() != 10 or v[4] != "-" or v[7] != "-":
		return false
	var p: PackedStringArray = v.split("-")
	if p.size() != 3 or not (p[0].is_valid_int() and p[1].is_valid_int() and p[2].is_valid_int()):
		return false
	var month := int(p[1])
	return month >= 1 and month <= 12 and int(p[2]) >= 1 and int(p[2]) <= days_in(int(p[0]), month)


static func is_clock(v: Variant) -> bool:
	if not v is String or v.length() != 5 or v[2] != ":":
		return false
	var h: String = v.substr(0, 2)
	var m: String = v.substr(3, 2)
	return h.is_valid_int() and m.is_valid_int() and int(h) >= 0 and int(h) < 24 and int(m) >= 0 and int(m) < 60


static func minutes(at: String) -> int:
	return int(at.substr(0, 2)) * 60 + int(at.substr(3, 2)) if at.length() >= 5 else 0


static func clock(total: int) -> String:
	var t := clampi(total, 0, 24 * 60 - 1)
	return "%02d:%02d" % [floori(t / 60.0), t % 60]


# ---------- 읽는 말 ----------
static func name_of(day: String, today: String) -> String:
	match between(today, day):
		-1: return "어제"
		0: return "오늘"
		1: return "내일"
		2: return "모레"
	var p := day.split("-")
	var text := "%d월 %d일 (%s)" % [int(p[1]), int(p[2]), WEEK[weekday(day)]]
	return text if p[0] == today.split("-")[0] else "%s년 %s" % [p[0], text]


## 15:00 → 오후 3:00
static func clock_name(at: String) -> String:
	var h := int(at.substr(0, 2))
	return "%s %d:%s" % ["오전" if h < 12 else "오후", 12 if h % 12 == 0 else h % 12, at.substr(3, 2)]


## "오후 2시". 하루의 끝(24)은 자정이라고 쓴다
static func hour_name(h: int) -> String:
	if h == 24:
		return "자정"
	return "%s %d시" % ["오전" if h < 12 else "오후", 12 if h % 12 == 0 else h % 12]


## "오후 2:00~3:15". 오전과 오후가 바뀔 때만 뒤에도 붙인다
static func span_name(from: int, length: int) -> String:
	var to := from + length
	var end := clock_name(clock(to)) if to < 24 * 60 else "자정"
	if to < 24 * 60 and (from < 12 * 60) == (to < 12 * 60):
		end = end.substr(3)
	return "%s~%s" % [clock_name(clock(from)), end]


static func length_name(total: int) -> String:
	var h := floori(total / 60.0)
	var m := total % 60
	if h == 0:
		return "%d분" % m
	return "%d시간" % h if m == 0 else "%d시간 %d분" % [h, m]

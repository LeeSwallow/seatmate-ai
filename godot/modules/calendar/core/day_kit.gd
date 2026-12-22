extends RefCounted
## 날짜 셈과 ctx 다루기. events, calendar, minigames가 같은 파일을 하나씩 가진다(모듈끼리 서로를 부르지 않기 위해).
## 고치면 세 곳을 함께 고친다. 시험이 세 파일이 같은지 확인한다.
## 날짜는 "2026-12-22", 시각은 "15:00", 요일은 0이 일요일이다.

const WEEK := "일월화수목금토"
const SEASONS := {"spring": "봄", "summer": "여름", "autumn": "가을", "winter": "겨울"}


# ---------- 날짜 ----------
static func key(year: int, month: int, day: int) -> String:
	return "%04d-%02d-%02d" % [year, month, day]


static func days_in(year: int, month: int) -> int:
	if month == 2:
		return 29 if year % 4 == 0 and (year % 100 != 0 or year % 400 == 0) else 28
	return 30 if month in [4, 6, 9, 11] else 31


static func is_day(v: Variant) -> bool:
	if not v is String or v.length() != 10 or v[4] != "-" or v[7] != "-":
		return false
	for i in 10:
		if i != 4 and i != 7 and (v[i] < "0" or v[i] > "9"):
			return false
	var m := int(v.substr(5, 2))
	return m >= 1 and m <= 12 and int(v.substr(8, 2)) >= 1 and int(v.substr(8, 2)) <= days_in(int(v.substr(0, 4)), m)


## "12-24"처럼 해가 없는 날짜. 2월 29일도 받는다
static func is_date(v: Variant) -> bool:
	return v is String and v.length() == 5 and is_day("2024-" + v)


static func is_clock(v: Variant) -> bool:
	if not v is String or v.length() != 5 or v[2] != ":":
		return false
	return v.substr(0, 2).is_valid_int() and v.substr(3, 2).is_valid_int() and int(v.substr(0, 2)) in range(24) and int(v.substr(3, 2)) in range(60)


## 1970년 1월 1일부터 센 날수. 표준 시간대나 서머타임과 상관없이 정수로만 셈한다
static func ordinal(day: String) -> int:
	var y := int(day.substr(0, 4))
	var m := int(day.substr(5, 2))
	var d := int(day.substr(8, 2))
	if m <= 2:
		y -= 1
	var era := floori(y / 400.0)
	var yoe := y - era * 400
	var doy := floori((153 * (m + (-3 if m > 2 else 9)) + 2) / 5.0) + d - 1
	return era * 146097 + yoe * 365 + floori(yoe / 4.0) - floori(yoe / 100.0) + doy - 719468


static func from_ordinal(n: int) -> String:
	n += 719468
	var era := floori(n / 146097.0)
	var doe := n - era * 146097
	var yoe := floori((doe - floori(doe / 1460.0) + floori(doe / 36524.0) - floori(doe / 146096.0)) / 365.0)
	var doy := doe - (365 * yoe + floori(yoe / 4.0) - floori(yoe / 100.0))
	var mp := floori((5 * doy + 2) / 153.0)
	var m := mp + 3 if mp < 10 else mp - 9
	return key(yoe + era * 400 + (1 if m <= 2 else 0), m, doy - floori((153 * mp + 2) / 5.0) + 1)


static func add(day: String, n: int) -> String:
	return from_ordinal(ordinal(day) + n)


## a에서 b까지 며칠. 지난 날이면 음수
static func between(a: String, b: String) -> int:
	return ordinal(b) - ordinal(a)


static func weekday(day: String) -> int:
	return posmod(ordinal(day) + 4, 7)


## "2026-12"에서 n달 뒤
static func add_months(month: String, n: int) -> String:
	var total := int(month.substr(0, 4)) * 12 + int(month.substr(5, 2)) - 1 + n
	return "%04d-%02d" % [floori(total / 12.0), posmod(total, 12) + 1]


static func season(day: String) -> String:
	match int(day.substr(5, 2)):
		3, 4, 5: return "spring"
		6, 7, 8: return "summer"
		9, 10, 11: return "autumn"
	return "winter"


## 웹 버전과 같은 나눔: 5~11시 아침, 11~17시 낮, 17~20시 저녁, 나머지 밤
static func time_of_day(hour: int) -> String:
	if hour >= 5 and hour < 11: return "morning"
	if hour >= 11 and hour < 17: return "day"
	if hour >= 17 and hour < 20: return "sunset"
	return "night"


# ---------- 읽는 말 ----------
static func label(day: String) -> String:
	return "%d월 %d일 (%s)" % [int(day.substr(5, 2)), int(day.substr(8, 2)), WEEK[weekday(day)]]


static func clock_name(at: String) -> String:
	var h := int(at.substr(0, 2))
	return "%s %d:%s" % ["오전" if h < 12 else "오후", 12 if h % 12 == 0 else h % 12, at.substr(3, 2)]


static func length_name(minutes: int) -> String:
	var h := floori(minutes / 60.0)
	var m := minutes % 60
	if h == 0:
		return "%d분" % m
	return "%d시간" % h if m == 0 else "%d시간 %d분" % [h, m]


# ---------- ctx ----------
## 지금. {day, hour, minute, weekday, unix}. clock이 초나 밀리초를 주든, 사전을 주든 받아들인다
static func now(ctx: Dictionary) -> Dictionary:
	var clock: Variant = ctx.get("clock")
	var got: Variant = null
	if clock is Object:
		for name in ["now_ms", "now_unix", "unix", "now"]:
			if clock.has_method(name):
				got = clock.call(name)
				break
	if got is Dictionary and got.has("year"):
		return _stamp(got, Time.get_unix_time_from_system())
	var unix := Time.get_unix_time_from_system()
	if got is float or got is int:
		unix = got / 1000.0 if got > 1e11 else float(got)
	var bias := int(Time.get_time_zone_from_system().bias) * 60
	return _stamp(Time.get_datetime_dict_from_unix_time(int(unix) + bias), unix)


static func _stamp(d: Dictionary, unix: float) -> Dictionary:
	var day := key(int(d.year), int(d.month), int(d.day))
	return {day = day, hour = int(d.get("hour", 0)), minute = int(d.get("minute", 0)), weekday = weekday(day), unix = unix}


static func today(ctx: Dictionary) -> String:
	return now(ctx).day


static func publish(ctx: Dictionary, name: StringName, data: Dictionary = {}) -> void:
	if ctx.get("bus"):
		ctx.bus.publish(name, data)


## {소식 이름: 함수}를 한꺼번에 듣고, teardown에서 같은 사전으로 끊는다
static func listen(ctx: Dictionary, table: Dictionary) -> void:
	if ctx.get("bus"):
		for name: StringName in table:
			ctx.bus.subscribe(name, table[name])


static func unlisten(ctx: Dictionary, table: Dictionary) -> void:
	if ctx.get("bus") and ctx.bus.has_method("unsubscribe"):
		for name: StringName in table:
			ctx.bus.unsubscribe(name, table[name])


static func read(ctx: Dictionary, id: String) -> Dictionary:
	var got: Variant = ctx.store.read(id) if ctx.get("store") else null
	return got if got is Dictionary else {}


static func write(ctx: Dictionary, id: String, data: Dictionary) -> void:
	if ctx.get("store"):
		ctx.store.write(id, data)


static func setting(ctx: Dictionary, name: String, fallback: Variant) -> Variant:
	var s: Variant = ctx.get("settings")
	var got: Variant = null
	if s is Dictionary:
		got = s.get(name)
	elif s is Object:
		got = s.read(name) if s.has_method("read") else s.get(name)
	return fallback if got == null else got


## 저장된 수는 JSON을 다녀오면 실수가 된다. 정수로 읽는다
static func whole(v: Variant, fallback := 0) -> int:
	return int(v) if (v is int or v is float) and is_finite(v) else fallback

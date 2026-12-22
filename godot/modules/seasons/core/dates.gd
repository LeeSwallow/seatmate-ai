extends RefCounted
## 날짜 조건. "12-24" 하루, "12-01~12-30" 기간. "12-31~01-07"처럼 해를 넘겨도 된다.

const LAST := [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]


static func is_day(text: String) -> bool:
	var p := text.split("-")
	if p.size() != 2 or p[0].length() != 2 or p[1].length() != 2 or not (p[0].is_valid_int() and p[1].is_valid_int()):
		return false
	var m := int(p[0])
	return m >= 1 and m <= 12 and int(p[1]) >= 1 and int(p[1]) <= LAST[m - 1]


static func is_range(text: String) -> bool:
	var p := text.split("~")
	return p.size() <= 2 and Array(p).all(is_day)


## day는 "2026-12-24"나 "12-24"
static func inside(want: Variant, day: String) -> bool:
	var at := day.right(5)
	for one: String in want if want is Array else [want]:
		var from := one.get_slice("~", 0)
		var to := one.get_slice("~", 1) if one.contains("~") else from
		if (at >= from and at <= to) if from <= to else (at >= from or at <= to):
			return true
	return false


## 이 컴퓨터의 오늘. ctx.clock이 있으면 그 시각을 쓴다
static func today(ctx: Dictionary) -> String:
	return Time.get_date_string_from_unix_time(int(local(ctx)))


static func hour(ctx: Dictionary) -> int:
	return int(Time.get_time_dict_from_unix_time(int(local(ctx))).hour)


static func local(ctx: Dictionary) -> float:
	var clock: Variant = ctx.get("clock")
	var now := Time.get_unix_time_from_system()
	if clock is Object and clock.has_method("now_unix"):
		now = clock.now_unix()
	return now + Time.get_time_zone_from_system().bias * 60.0

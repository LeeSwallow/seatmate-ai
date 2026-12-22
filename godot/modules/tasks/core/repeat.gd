extends RefCounted
## 되풀이 규칙. 하나를 끝내면 다음 한 번만 만든다. 밀린 횟수만큼 쌓지 않는다.
##   {every = "week", step = 1, days = [0, 2], from = "2026-12-21"}   매주 월·수
##   {every = "month", step = 1, date = -1, from = ...}               매달 마지막 날
## days는 월요일이 0. from은 처음 정한 날이라 '2주마다'의 기준이 된다.

const Day := preload("day.gd")
const KINDS := ["day", "week", "month"]


## 읽을 수 없는 규칙이면 빈 사전
static func clean(raw: Variant) -> Dictionary:
	if not raw is Dictionary or raw.get("every") not in KINDS:
		return {}
	var out: Dictionary = raw.duplicate(true)
	out.step = clampi(int(raw.get("step", 1)), 1, 99)
	if out.every == "week":
		var days := {}
		for d: Variant in raw.get("days", []) if raw.get("days") is Array else []:
			if int(d) >= 0 and int(d) <= 6:
				days[int(d)] = true
		out.days = days.keys()
		out.days.sort()
	if out.every == "month":
		var date := int(raw.get("date", 0))
		out.date = -1 if date < 0 else mini(date, 31)
	if not Day.is_day(raw.get("from")):
		out.erase("from")
	if raw.has("until") and not Day.is_day(raw.until):
		out.erase("until")
	return out


## day와 같거나 뒤에 처음 오는 날. 끝난 되풀이면 ""
static func first(rule: Dictionary, day: String) -> String:
	return next(rule, Day.add(day, -1), day)


## after보다 뒤에 오는 첫날. base는 기준일(from이 없을 때)
static func next(rule: Dictionary, after: String, base := "") -> String:
	var from: String = rule.get("from", base if base != "" else Day.add(after, 1))
	var step: int = rule.get("step", 1)
	var found := ""
	match rule.get("every"):
		"day":
			if after < from:
				found = from
			else:
				found = Day.add(from, (floori(Day.between(from, after) / float(step)) + 1) * step)
		"week":
			var days: Array = rule.get("days", [])
			if days.is_empty():
				days = [Day.weekday(from)]
			var monday := Day.add(from, -Day.weekday(from))
			var day := Day.add(after, 1) if after >= from else from
			for i in 7 * step + 7:
				var weeks := floori(Day.between(monday, day) / 7.0)
				if weeks % step == 0 and Day.weekday(day) in days:
					found = day
					break
				day = Day.add(day, 1)
		"month":
			var date: int = rule.get("date", 0)
			if date == 0:
				date = int(from.substr(8, 2))
			var first_of := from.substr(0, 8) + "01"
			for i in 1200:
				var day := Day.add_months(first_of, i * step, date)
				if day > after and day >= from:
					found = day
					break
	if rule.get("until", "") != "" and found > rule.until:
		return ""
	return found


static func describe(rule: Dictionary) -> String:
	var step: int = rule.get("step", 1)
	match rule.get("every"):
		"day":
			return "매일" if step == 1 else "%d일마다" % step
		"week":
			var days: Array = rule.get("days", [])
			var head := "매주" if step == 1 else ("격주" if step == 2 else "%d주마다" % step)
			if days == [0, 1, 2, 3, 4]:
				return "평일마다" if step == 1 else head + " 평일"
			if days == [5, 6]:
				return "주말마다" if step == 1 else head + " 주말"
			if days.size() == 7:
				return "매일"
			return "%s %s" % [head, "·".join(days.map(func(d: int) -> String: return Day.WEEK[d]))] if not days.is_empty() else head
		"month":
			var head := "매달" if step == 1 else "%d달마다" % step
			var date: int = rule.get("date", 0)
			return head + (" 마지막 날" if date == -1 else (" %d일" % date if date > 0 else ""))
	return ""

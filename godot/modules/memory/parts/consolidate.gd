extends RefCounted
## 후보를 기억에 합친다. 같은 말은 하나로, 바뀐 사실은 새것으로, 지난날은 요약으로 만든다.
## 옛 사실은 버리지 않고 새것과 이어 둔다. 그래서 "원래는 언제였지?"에도 답할 수 있다.

const When := preload("when.gd")
const Korean := preload("korean.gd")
const Item := preload("item.gd")
const Privacy := preload("privacy.gd")
const Store := preload("store.gd")

const TALK := 1800 # 이 시간(초) 안에 나온 이야기는 한 대화로 본다
const LIMIT := 800 # 한 곳에 두는 기억 수
const KEEP_DAILY := 21 # 하루 요약을 두는 날 수. 그 뒤에는 한 주 요약만 남는다
const KEEP_OLD := 120 # 바뀌기 전의 사실을 두는 날 수
## 며칠이 지나면 10%쯤 흐려지는가
const STABLE := {"plan": 5.0, "event": 7.0, "promise": 20.0, "summary": 20.0, "said": 20.0, "slot": 60.0}
const FOREVER := ["name", "call", "birthday"]

var store: Store


func _init(target: Store) -> void:
	store = target


# ---------- 합치기 ----------
## did: added 새로 적음, seen 이미 아는 것, replaced 바뀐 사실로 고침, closed 끝난 일로 표시, unsure 확실하지 않음, none
func absorb(c: Dictionary) -> Dictionary:
	var op: String = c.get("op", "")
	c.erase("op")
	match op:
		"set", "finish", "drop":
			return _by_ref(op, c)
		"new", "change", "cancel", "done":
			return _plan(op, c)
	return _fact(c)


func _by_ref(op: String, c: Dictionary) -> Dictionary:
	var old := _slot(c.scope, c.slot)
	if op == "drop":
		if old.is_empty():
			return {did = "none"}
		return {did = "erase", id = old.id}
	if op == "finish":
		var title: String = c.get("title", "") if c.get("title", "") != "" else old.get("title", "")
		if not old.is_empty():
			store.patch(old.id, {ended = c.day, until = c.day})
		if title == "" or not _slot(c.scope, "done:" + c.source.ref).is_empty():
			return {did = "none"}
		var made := store.add({kind = "event", attr = "done", topic = c.topic, text = "할 일 '%s'을 끝냈다" % title if Korean.closed(title) else "할 일 '%s'를 끝냈다" % title, title = title, slot = "done:" + c.source.ref, importance = 0.45, confidence = 1.0, source = c.source, at = c.at, day = c.day, scope = c.scope})
		return {did = "added", id = made.id}
	if old.is_empty():
		return {did = "added", id = store.add(c).id}
	if old.value == c.value:
		return {did = "seen", id = old.id}
	return _replace(old, c)


func _fact(c: Dictionary) -> Dictionary:
	if c.get("slot", "") != "":
		var old := _slot(c.scope, c.slot)
		if old.is_empty():
			var made := store.add(c)
			_close_opposites(c, made.id)
			return {did = "added", id = made.id}
		if old.value == c.value:
			return _seen(old, c)
		var next := _replace(old, c)
		_close_opposites(c, next.id)
		return next
	# 틀이 없는 이야기는 글이 닮은 것을 찾는다
	var best := {}
	var most := 0.0
	for item: Dictionary in store.live(c.scope):
		if item.kind == "summary" or item.slot != "" or item.about != c.get("about", "user"):
			continue
		var s := Korean.similar(item.text, c.text)
		if s > most:
			most = s
			best = item
	if not best.is_empty():
		var flipped := Korean.negative(best.text) != Korean.negative(c.text)
		var numbers := _numbers(best.text) != _numbers(c.text)
		if best.kind == "event" or c.kind == "event":
			# 같은 날의 같은 일만 하나로 본다. 다른 날이면 또 일어난 일이다
			if most >= 0.6 and best.day == c.day and not flipped:
				return _seen(best, c)
		elif most >= 0.45 and (flipped or numbers):
			return _replace(best, c)
		elif most >= 0.6:
			return _seen(best, c)
	return {did = "added", id = store.add(c).id}


## '커피 끊었어'라고 하면 '하루에 두 잔 마신다'도 이제 맞지 않는다
func _close_opposites(c: Dictionary, id: String) -> void:
	if c.get("attr", "") != "taste" or not (c.value in ["quit", "cannot", "hate"]):
		return
	var what := Korean.keys(c.slot.get_slice(":", 2).replace("_", " "))
	if what.is_empty():
		return
	for item: Dictionary in store.live(c.scope):
		if item.id != id and item.slot == "" and item.kind == "fact" and item.about == c.get("about", "user") and not Korean.negative(item.text) \
				and Korean.covered(" ".join(what), item.text) >= 0.9:
			store.patch(item.id, {replaced_by = id, until = c.day})


func _seen(old: Dictionary, c: Dictionary) -> Dictionary:
	var change := {seen = old.seen + 1, last_seen = c.at, confidence = minf(1.0, maxf(old.confidence, c.get("confidence", 0.8)) + 0.05), importance = maxf(old.importance, c.get("importance", 0.5))}
	if c.get("explicit", false):
		change.explicit = true
	store.patch(old.id, change)
	return {did = "seen", id = old.id}


func _replace(old: Dictionary, c: Dictionary) -> Dictionary:
	c.supersedes = old.id
	c.pinned = old.pinned
	c.importance = maxf(old.importance, c.get("importance", 0.5))
	if old.sensitive:
		c.sensitive = true
		c.topic = old.topic
	var made := store.add(c)
	store.patch(old.id, {replaced_by = made.id, until = c.day})
	return {did = "replaced", id = made.id, old = old.id}


func _slot(scope: String, slot: String) -> Dictionary:
	for item: Dictionary in store.live(scope):
		if item.slot == slot:
			return item
	return {}


# ---------- 일정 ----------
func _plan(op: String, c: Dictionary) -> Dictionary:
	var found := find_plan(c.scope, c.get("subject", ""), int(c.at), c.day)
	var old: Dictionary = found.item
	if op == "new":
		if found.score >= 0.75:
			if old.loose != "" and c.get("loose", "") == "":
				if c.when >= old.when and c.when <= Item.last_day(old):
					return _replace(old, c) # "다음 주에 시험"이라고 했다가 날짜가 정해졌다
			if old.when == c.when:
				if c.get("clock", "") != "" and c.clock != old.clock:
					return _replace(old, c)
				return _seen(old, c)
			var often: bool = facets(c.subject).same.any(func(n: String) -> bool: return n in Korean.data().often) and facets(c.subject).own.is_empty()
			if not often and not facets(c.subject).own.is_empty():
				return _replace(old, c)
			var made := store.add(c)
			# '시험은 금요일', '시험은 화요일'. 바뀐 것인지 둘인지 알 수 없다. 둘 다 두고 물어보게 한다
			return {did = "added", id = made.id, unsure = [] if often else [old.id, made.id]}
		return {did = "added", id = store.add(c).id}
	if old.is_empty() or found.score < 0.6:
		if c.get("only_known", false):
			return {did = "none"}
		if op == "change" and (c.get("subject", "") == "" or c.when == ""):
			return {did = "unsure", ids = found.close}
		if op == "cancel" and c.get("subject", "") == "":
			return {did = "unsure", ids = found.close}
		if op == "cancel":
			c.kind = "event"
		c.erase("only_known")
		c.slot = "" if op != "change" else c.slot
		c.erase("shift")
		return {did = "added", id = store.add(c).id}
	match op:
		"change":
			var day: String = c.when
			if c.has("shift"):
				day = When.add(old.when, int(c.shift)) if old.when != "" else ""
				if c.clock == "":
					c.clock = old.clock
			elif day == "":
				day = old.when
			c.erase("shift")
			if day == "":
				return {did = "unsure", ids = [old.id]}
			if old.when == day and (c.clock == "" or c.clock == old.clock):
				return _seen(old, c)
			c.when = day
			c.value = day
			if c.has("loose") and c.loose == "" and old.loose != "" and day == old.when:
				c.loose = old.loose
			c.subject = old.subject if old.subject.length() >= c.subject.length() else c.subject
			c.slot = old.slot
			if old.said:
				var line: String = old.text.left(44)
				c.text = "\"%s\"라던 일은 %s%s로 바뀌었다" % [line, When.short(day, c.day), " " + c.clock if c.clock != "" else ""]
			else:
				c.text = "%s %s%s" % [Korean.josa(c.subject, "은/는"), When.short(day, c.day), " " + c.clock if c.clock != "" else ""]
			return _replace(old, c)
		"cancel":
			c.kind = "event"
			c.attr = "cancelled"
			c.when = old.when
			c.value = "cancelled"
			c.slot = old.slot
			c.text = "%s 취소됐다" % Korean.josa(old.subject if old.subject != "" and not old.said else "\"%s\"라던 일" % old.text.left(50), "은/는")
			return _replace(old, c)
	c.erase("only_known")
	# done: 날짜는 남겨 두고 어떻게 됐는지를 잇는다
	var result := store.add(c)
	store.patch(old.id, {outcome = result.id, asked = true})
	return {did = "added", id = result.id, closed = old.id}


## 이 말이 어느 일정에 대한 것인지 찾는다. score가 0.6이면 이름이 겹치는 정도, 1이면 같은 일
func find_plan(scope: String, subject: String, now: int, today: String) -> Dictionary:
	var best := {}
	var most := 0.0
	var close: Array = []
	for item: Dictionary in store.live(scope):
		if item.attr != "plan" or item.kind != "plan":
			continue
		if item.when != "" and When.between(Item.last_day(item), today) > 7:
			continue # 한 주도 더 지난 일은 같은 이름이어도 다른 일이다
		var s := 0.0
		if subject == "":
			# "그거 미뤄졌어"는 방금 하던 이야기를 가리킨다
			s = 0.7 if now - item.last_seen <= TALK else 0.0
		else:
			s = same_plan(subject, item.subject if item.subject != "" else item.text)
		if s <= 0.0:
			continue
		if s > most + 0.01:
			close = [item.id] if s >= 0.5 else []
			most = s
			best = item
		elif absf(s - most) <= 0.01:
			close.append(item.id)
			if item.last_seen > best.last_seen:
				best = item
	if close.size() > 1:
		# 둘 이상이 똑같이 맞으면 방금 이야기한 쪽만 믿는다
		var fresh := close.filter(func(id: String) -> bool: return now - store.find(id).last_seen <= TALK)
		if fresh.size() == 1:
			best = store.find(fresh[0])
		elif most < 0.95 or fresh.size() != 1:
			return {item = {}, score = 0.0, close = close}
	return {item = best, score = most, close = close}


## 일정 이름을 종류(시험, 발표 …)와 고유한 말(한국사, 토익 …)로 나눈다
static func facets(text: String) -> Dictionary:
	var words := Korean.data()
	var same: Array = []
	var own: Array = []
	for w in Korean.words(text):
		var k := Korean.stem(w)
		if Korean.is_stop(w):
			continue
		var kind := ""
		for noun: String in words.plan_nouns:
			if k == noun.to_lower() or k.ends_with(noun.to_lower()) and noun.length() >= 2:
				if noun.length() > kind.length():
					kind = noun
		if kind == "":
			own.append(k)
			continue
		var group := kind
		for g: Array in words.same_kind:
			if kind in g:
				group = g[0]
		if not same.has(group):
			same.append(group)
		for n: String in words.named:
			if k.begins_with(n.to_lower()) and not own.has(n):
				own.append(n)
		var rest := k.trim_suffix(kind.to_lower())
		if rest.length() >= 2 and not own.has(rest):
			own.append(rest)
	return {same = same, own = own}


static func same_plan(a: String, b: String) -> float:
	var fa := facets(a)
	var fb := facets(b)
	if not fa.same.is_empty() and not fb.same.is_empty() and not fa.same.any(func(x: String) -> bool: return x in fb.same):
		return 0.0
	if fa.own.is_empty() and fb.own.is_empty():
		return 1.0 if not fa.same.is_empty() and not fb.same.is_empty() else 0.0
	if fa.own.is_empty() or fb.own.is_empty():
		return 0.62 if not fa.same.is_empty() and not fb.same.is_empty() else 0.0
	var small: Array = fa.own if fa.own.size() <= fb.own.size() else fb.own
	var large: Array = fb.own if fa.own.size() <= fb.own.size() else fa.own
	var sum := 0.0
	for x: String in small:
		var most := 0.0
		for y: String in large:
			most = maxf(most, Korean.word_match(x, y))
		sum += most
	var share := sum / small.size()
	return 0.5 + 0.5 * share if share >= 0.6 else 0.0


static func _numbers(text: String) -> Array:
	var out: Array = []
	for w in Korean.words(text):
		if w.is_valid_int():
			out.append(w)
	return out


# ---------- 집중 ----------
## 집중은 하루에 여러 번 있으므로 하루에 하나로 모은다
func add_focus(minutes: int, task: String, now: float) -> Dictionary:
	if minutes <= 0:
		return {did = "none"}
	var day := When.day_of(now)
	var old := _slot(Item.SHARED, "focus:" + day)
	var data: Dictionary = old.get("data", {count = 0, minutes = 0, tasks = {}}).duplicate(true)
	data.count = int(data.get("count", 0)) + 1
	data.minutes = int(data.get("minutes", 0)) + minutes
	if task != "":
		data.tasks[task] = int(data.tasks.get(task, 0)) + minutes
	var line := "%s에 집중 %d번, 모두 %d분" % [When.short(day), data.count, data.minutes]
	var top := _top(data.tasks)
	if top != "":
		line += ". 가장 오래 한 일은 '%s'" % top.left(24)
	if old.is_empty():
		return {did = "added", id = store.add({kind = "event", attr = "focus", topic = "tasks", text = line, slot = "focus:" + day, importance = 0.35, confidence = 1.0, source = {type = "focus", ref = "", turn = ""}, at = int(now), day = day, when = day, scope = Item.SHARED, data = data}).id}
	store.patch(old.id, {text = line, data = data, last_seen = int(now)})
	return {did = "seen", id = old.id}


static func _top(tasks: Dictionary) -> String:
	var best := ""
	for name: String in tasks:
		if best == "" or tasks[name] > tasks[best]:
			best = name
	return best


# ---------- 요약과 정리 ----------
## 하루에 한 번. 지난날의 요약을 만들고 오래된 것을 정리한다
func roll(scope: String, today: String) -> Dictionary:
	var days := {}
	for item: Dictionary in store.all(scope):
		if item.kind != "summary" and item.day != "" and item.day < today and When.between(item.day, today) <= 60:
			days.get_or_add(item.day, []).append(item)
	var have := {}
	for item: Dictionary in store.live(scope):
		if item.kind == "summary":
			have[item.slot] = item
	var made: Array = []
	var weeks := {}
	for day: String in days:
		weeks.get_or_add(When.monday_of(day), []).append_array(days[day])
		if not have.has("day:" + day) and When.between(day, today) <= KEEP_DAILY:
			var one := _summary(scope, "day:" + day, days[day], day)
			if one != "":
				made.append(one)
	for monday: String in weeks:
		if When.add(monday, 7) <= today and not have.has("week:" + monday):
			var one := _summary(scope, "week:" + monday, weeks[monday], When.add(monday, 6))
			if one != "":
				made.append(one)
	return {made = made, dropped = tidy(scope, today)}


## 요약 하나를 만든다. 민감한 기억은 넣지 않는다. 적을 것이 둘보다 적으면 만들지 않는다
func _summary(scope: String, slot: String, items: Array, day: String) -> String:
	var line := write_summary(slot, items)
	if line.text == "":
		return ""
	return store.add({
		kind = "summary", attr = "week" if slot.begins_with("week") else "day", topic = "daily", about = "both", slot = slot, text = line.text, parts = line.parts,
		importance = 0.5 if slot.begins_with("week") else 0.35, confidence = 0.95, scope = scope, day = day, when = day, at = int(When.unix_of(day, "23:59")),
		source = {type = "summary", ref = "", turn = ""},
	}).id


static func write_summary(slot: String, items: Array) -> Dictionary:
	var weekly := slot.begins_with("week")
	var use := items.filter(func(x: Dictionary) -> bool: return not x.sensitive and x.kind != "summary" and x.ended == "" and (x.replaced_by == "" or x.attr != "plan"))
	use = use.filter(func(x: Dictionary) -> bool: return x.replaced_by == "")
	if use.size() < (3 if weekly else 2):
		return {text = "", parts = []}
	var parts: Array = []
	var bits: Array[String] = []
	var count := 0
	var minutes := 0
	var tasks := {}
	for x: Dictionary in use:
		if x.attr == "focus" and x.get("data") is Dictionary:
			parts.append(x.id)
			count += int(x.data.get("count", 0))
			minutes += int(x.data.get("minutes", 0))
			for name: String in x.data.get("tasks", {}):
				tasks[name] = int(tasks.get(name, 0)) + int(x.data.tasks[name])
	if count > 0:
		bits.append("집중 %d번 %d분" % [count, minutes] + (" ('%s' 가장 오래)" % _top(tasks).left(16) if _top(tasks) != "" else ""))
	var rest := use.filter(func(x: Dictionary) -> bool: return x.attr != "focus")
	rest.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.importance > b.importance if a.importance != b.importance else a.at < b.at)
	for x: Dictionary in rest.slice(0, 6 if weekly else 4):
		var bit: String = "\"%s\"라고 함" % x.text if x.said else x.text
		if " / ".join(bits).length() + bit.length() > Item.SUMMARY - 24:
			break
		bits.append(bit)
		parts.append(x.id)
	if bits.size() < 2:
		return {text = "", parts = []}
	var day := slot.get_slice(":", 1)
	var head := "%s 주" % When.short(day).get_slice("(", 0) if weekly else When.short(day)
	return {text = "%s: %s" % [head, " / ".join(bits)], parts = parts}


## 요약에 쓰인 기억을 지울 때 함께 지울 요약들
func summaries_using(ids: Array) -> Array:
	var out: Array = []
	for scope: String in store.scopes():
		for item: Dictionary in store.all(scope):
			if item.kind == "summary" and item.parts.any(func(p: Variant) -> bool: return ids.has(p)):
				out.append({id = item.id, scope = scope, slot = item.slot, day = item.day, parts = item.parts.filter(func(p: Variant) -> bool: return not ids.has(p))})
	return out


## 남은 기억만으로 요약을 다시 쓴다
func rebuild(old: Array) -> Array:
	var made: Array = []
	for s: Dictionary in old:
		var items: Array = []
		var from: String = s.slot.get_slice(":", 1)
		var to: String = When.add(from, 6) if s.slot.begins_with("week") else from
		for item: Dictionary in store.all(s.scope):
			if item.kind != "summary" and item.day >= from and item.day <= to:
				items.append(item)
		var id := _summary(s.scope, s.slot, items, s.day)
		if id != "":
			made.append(id)
	return made


## LLM이 다듬은 요약 문장을 받는다. 없던 말이나 숫자가 들어 있으면 받지 않고 규칙이 쓴 문장을 둔다
func polish(id: String, line: String) -> bool:
	var item := store.find(id)
	if item.is_empty() or item.kind != "summary":
		return false
	var clean := Item.tidy(line, Item.SUMMARY)
	var source := item.text as String
	for p: Variant in item.parts:
		source += " " + str(store.find(str(p)).get("text", ""))
	if clean.length() < 8 or Privacy.check(clean).level != "ok" or Korean.covered(clean, source) < 0.75:
		return false
	for n: String in _numbers(clean):
		if not _numbers(source).has(n):
			return false
	store.patch(id, {text = clean})
	return true


## 남아 있는 정도(0~1). FSRS가 쓰는 망각 곡선과 같은 꼴로, 여러 번 듣거나 꺼내 쓰면 천천히 흐려진다
static func strength(item: Dictionary, today: String) -> float:
	if item.pinned or item.attr in FOREVER:
		return 1.0
	var from: String = item.day
	if item.kind == "plan":
		if item.when == "" or Item.last_day(item) >= today:
			return 1.0
		from = Item.last_day(item)
	var base: float = STABLE.get(item.kind, STABLE.slot if item.slot != "" else STABLE.said)
	var again := 1.0 + 0.7 * log(maxf(1.0, item.seen)) + 0.25 * log(1.0 + item.uses)
	if item.explicit:
		again *= 3.0
	var latest := When.day_of(item.last_seen) if item.last_seen > 0 else from
	if item.kind != "plan" and latest > from:
		from = latest
	if from == "":
		return 0.6 # 언제 들었는지 모르는 옛 기억
	var days := maxf(0.0, When.between(from, today))
	return pow(1.0 + 0.2346 * days / (base * again * (0.5 + item.importance)), -0.5)


## 흐려진 것을 정리한다. 고정한 것, 부탁받은 것, 다가올 일은 건드리지 않는다
func tidy(scope: String, today: String) -> int:
	var drop: Array = []
	var weeks := {}
	var kept: Array = []
	for item: Dictionary in store.all(scope):
		if item.attr == "week" and item.kind == "summary":
			weeks[item.slot.get_slice(":", 1)] = true
	for item: Dictionary in store.all(scope):
		if item.pinned or item.explicit or item.attr in FOREVER or (item.kind == "plan" and item.when != "" and Item.last_day(item) >= today and Item.live(item)):
			continue
		var age := When.between(item.day, today) if item.day != "" else 0
		if item.kind == "summary":
			if item.attr == "day" and age > KEEP_DAILY and weeks.has(When.monday_of(item.day)):
				drop.append(item.id)
			continue
		if not Item.live(item):
			if age > KEEP_OLD:
				drop.append(item.id)
			continue
		if item.attr in ["focus", "done", "play", "task"] and age > 60 and weeks.has(When.monday_of(item.day)):
			drop.append(item.id)
			continue
		kept.append(item)
	var over := kept.size() - LIMIT
	if over > 0:
		kept.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return strength(a, today) * a.importance < strength(b, today) * b.importance)
		for item: Dictionary in kept.slice(0, over):
			drop.append(item.id)
	if drop.is_empty():
		return 0
	return store.erase(drop, false).size()

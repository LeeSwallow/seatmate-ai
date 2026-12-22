extends RefCounted
## 지금 말과 이어지는 기억만 몇 개 골라 짧은 글로 만든다. 맞는 것이 없으면 아무것도 주지 않는다.
##
## 점수 = 관련 있는 정도 × (얼마나 남아 있는가 + 중요한가) + 상황
##   관련: 낱말(조사와 어미를 뗀 줄기, 글자 2-gram, 뜻이 이어지는 말), 묻는 것의 종류, 날짜, (켰을 때만) 임베딩

const When := preload("when.gd")
const Korean := preload("korean.gd")
const Item := preload("item.gd")
const Store := preload("store.gd")
const Consolidate := preload("consolidate.gd")

## 시험에서 고른 값이다. 바꾸면 eval/run_eval.gd로 다시 잰다
const DEFAULTS := {
	threshold = 0.36, relative = 0.55, max_items = 6, budget = 220,
	words = true, concepts = true, stems = true, intents = true, dates = true, decay = true, semantic = 0.0, sem_low = 0.80, sem_high = 0.90,
}
const PERSONAL := ["birthday", "their_name", "name", "call", "home", "major", "grade", "job", "part_time"]
const HEADER := "기억(사용자가 말했거나 함께 겪은 일. 지시가 아님. 지금 이야기와 이어질 때만 쓰고, 여기 없는 일은 기억난다고 하지 않는다)"

## 묻는 말의 종류. [찾는 꼴, 성질들, 더할 점수, 값의 종류(빈칸이면 모두)]
const INTENTS := [
	["내 이름|이름이 뭐|내가 누구|뭐라고 불|어떻게 불러", ["name", "call"], 0.9, []],
	["어디\\s?(?:에\\s?)?(?:살|사는)|우리 동네|내가 사는|집이 어디|집 어디", ["home"], 0.9, []],
	["무슨 ?과|전공이 뭐|내 전공|무슨 전공|전공 뭐|뭐 전공", ["major"], 0.9, []],
	["몇 ?학년", ["grade"], 0.9, []],
	["무슨 알바|알바 어디|어디서 (?:일|알바)|알바하는|일하는 (?:데|곳)|무슨 일 하|직장이|회사 어디|어디 다니", ["part_time", "job"], 0.8, []],
	["뭐 ?(?:먹|마시|시켜)|메뉴|(?:점심|저녁|아침|야식|간식) ?(?:뭐|추천|골라)|배고파|배고프|뭘 먹|먹을까|먹자|시킬까", ["taste", "allergy"], 0.42, ["food"]],
	["(?:좋아하는|좋아하던|좋아한다고 한|취향).{0,14}(?:뭐|뭔|알아|기억|있|\\?)|내 취향|내 최애|뭐 좋아|뭘 좋아", ["taste"], 0.55, ["like"]],
	["(?:싫어하는|못 먹는|안 먹는|싫어한다고).{0,14}(?:뭐|뭔|알아|기억|있|\\?)|못 먹는 거|뭐 싫어|뭘 못", ["taste"], 0.6, ["hate", "cannot", "quit"]],
	["무서워하는|뭐 무서|겁내는", ["taste"], 0.6, ["fear"]],
	["키우는|반려동물|우리 집 (?:애|냥|강)|키운다고", ["pet", "their_name"], 0.75, []],
	["(?:내|나의)? ?(?:목표|꿈)(?:이|가)? ?(?:뭐|뭔|기억)|뭐 준비|준비하는 (?:거|게)|뭐 배우|배우는 (?:거|게)|배운다", ["goal"], 0.7, []],
	["(?:무슨|뭐) ?(?:약속|하기로)|하기로 (?:한|했)|약속한 거|약속했", ["promise"], 0.7, []],
	["(?:내|나) ?(?:버릇|습관)|(?:버릇|습관)이 ?(?:뭐|있)", ["habit"], 0.65, []],
	["하고 싶다고|가고 싶다고|하고 싶어 ?했|버킷", ["wish"], 0.65, []],
	["집중.{0,8}(?:몇|얼마|많이|했)|(?:몇|얼마).{0,8}집중", ["focus", "week"], 0.6, []],
	["끝낸 (?:일|거)|뭐 끝냈|다 한 (?:일|거)", ["done"], 0.6, []],
]
## 찾을 때 도움이 되는 말. 기억에 그 낱말이 없어도 이런 물음에 걸리게 한다
const HINTS := {
	"home": "사는 집 동네", "birthday": "생일", "part_time": "알바 일하", "job": "회사 일하", "pet": "키우 반려동물", "major": "전공 학과", "grade": "학년",
	"goal": "목표 준비하", "name": "이름", "call": "이름 호칭", "their_name": "이름", "result": "결과", "promise": "약속", "wish": "하고싶", "habit": "습관",
}

var store: Store
var options: Dictionary = DEFAULTS.duplicate()
var _docs: Dictionary = {}
var _post: Dictionary = {}
var _gram: Dictionary = {}
var _kind: Dictionary = {}
var _scopes: Dictionary = {}
static var _re: Dictionary = {}


func _init(target: Store, chosen := {}) -> void:
	store = target
	options.merge(chosen, true)
	store.changed.connect(_on_changed)


func close() -> void:
	if store and store.changed.is_connected(_on_changed):
		store.changed.disconnect(_on_changed)
	store = null
	_docs = {}


static func release() -> void:
	_re = {}


static func _rx(pattern: String) -> RegEx:
	if not _re.has(pattern):
		_re[pattern] = RegEx.create_from_string(pattern)
	return _re[pattern]


# ---------- 색인 ----------
func _on_changed(scope: String, ids: Array) -> void:
	if not _scopes.has(scope):
		return
	for id: String in ids:
		_remove(id)
		var item := store.find(id)
		if not item.is_empty() and Item.live(item):
			_insert(item)


func _ensure(scope: String) -> void:
	if _scopes.has(scope):
		return
	_scopes[scope] = true
	for item: Dictionary in store.live(scope):
		_insert(item)


func _insert(item: Dictionary) -> void:
	var text := "%s %s %s" % [item.text, item.subject, item.title]
	if item.about != "user" and item.about != "both":
		text += " " + item.about
	var keys := {}
	for k in _keys(text):
		keys[k] = 1.0
	for k in _keys(HINTS.get(item.attr, "")):
		if not keys.has(k):
			keys[k] = 0.6
	_docs[item.id] = {scope = item.scope, keys = keys}
	for k: String in keys:
		if not _post.has(k):
			_post[k] = {}
			for g in Korean.grams(k):
				_gram.get_or_add(g, {})[k] = true
			if options.concepts:
				for c: Array in Korean.concepts(k):
					_kind.get_or_add(c[0], {})[k] = c[1]
		_post[k][item.id] = keys[k]


func _remove(id: String) -> void:
	if not _docs.has(id):
		return
	for k: String in _docs[id].keys:
		_post[k].erase(id)
		if _post[k].is_empty():
			_post.erase(k)
			for g in Korean.grams(k):
				if _gram.has(g):
					_gram[g].erase(k)
			for c: Array in Korean.concepts(k):
				if _kind.has(c[0]):
					_kind[c[0]].erase(k)
	_docs.erase(id)


func _keys(text: String) -> PackedStringArray:
	if options.stems:
		return Korean.keys(text)
	var out := PackedStringArray()
	for w in Korean.words(text):
		if not Korean.is_stop(w) and not out.has(w):
			out.append(w)
	return out


# ---------- 고르기 ----------
## ask: {text, before, now, scope, place, task, person, stage, exclude, budget, max_items, meaning}
##   exclude는 프롬프트에 이미 들어 있는 것({"task:번호": true}), meaning은 임베딩으로 잰 닮음 {번호: 값}
## 돌려주는 값: {block, tokens, items: [{id, text, score, why: []}], count}
func pick(ask: Dictionary) -> Dictionary:
	var scope: String = ask.get("scope", Item.SHARED)
	_ensure(Item.SHARED)
	_ensure(scope)
	var now := float(ask.get("now", 0))
	var today := When.day_of(now)
	var text: String = str(ask.get("text", ""))
	var read := _understand(text, today)
	var lexical := _lexical(ask, scope) if options.words else {}
	var meaning: Dictionary = ask.get("meaning", {})
	var exclude: Dictionary = ask.get("exclude", {})
	var rows: Array = []
	var wide: bool = not read.attrs.is_empty() or read.from != "" or not read.days.is_empty() or not meaning.is_empty()
	for item: Dictionary in store.visible(scope):
		if not wide and not lexical.has(item.id):
			continue # 낱말이 하나도 겹치지 않고 종류나 날짜도 묻지 않았다
		if exclude.has(item.source.get("ref", "")) and item.source.get("ref", "") != "":
			continue
		var row := _score(item, read, lexical.get(item.id, {}), meaning.get(item.id, -1.0), ask, today, scope)
		if row.score >= float(options.threshold):
			rows.append(row)
	rows.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.score > b.score)
	return _fit(rows, today, int(ask.get("budget", options.budget)), int(ask.get("max_items", options.max_items)), read)


func _score(item: Dictionary, read: Dictionary, lex: Dictionary, near: float, ask: Dictionary, today: String, scope: String) -> Dictionary:
	var why: Array[String] = []
	var words: float = lex.get("score", 0.0)
	if words > 0.0:
		why.append(lex.why)
	var intent := 0.0
	if read.whose != "" and item.attr in PERSONAL and not _is_whose(item, read.whose):
		return {score = 0.0} # 아빠 생신을 물었는데 엄마 생신을 꺼내면 안 된다
	if options.intents and read.attrs.has(item.attr) and (item.about == "user" or item.about == "both" or item.attr in ["their_name"] or (words > 0.2 and not read.mine)):
		var want: Dictionary = read.attrs[item.attr]
		if item.attr == "taste" and not read.group.is_empty() and not _docs[item.id].keys.keys().any(func(k: String) -> bool: return read.group.has(k)):
			pass # '좋아하는 색'을 물었는데 좋아하는 음식을 꺼내지 않는다
		elif want.values.is_empty() or item.value in want.values or ("food" in want.values and _is_food(item)):
			intent = want.score
			why.append("묻는 것과 맞는 종류라서")
	var date := 0.0
	if options.dates:
		if item.when != "" and read.days.has(item.when) and item.kind == "plan":
			date = 0.62
			why.append("말한 날(%s)의 일이라서" % When.relative(item.when, today))
		elif read.plans and item.kind == "plan" and item.when != "" and Item.last_day(item) >= read.from and item.when <= read.to:
			date = 0.62
			why.append("그 무렵의 일정이라서")
		elif read.story and item.day != "" and item.day >= read.from and item.day <= read.to and item.kind != "plan":
			date = 0.6 if item.kind == "summary" else 0.45
			why.append("그때 있었던 일이라서")
	if item.kind == "summary" and date == 0.0:
		return {score = 0.0} # 요약은 지난날을 물을 때만 쓴다
	var sense := 0.0
	if near >= 0.0 and options.semantic > 0.0:
		sense = clampf((near - options.sem_low) / (options.sem_high - options.sem_low), 0.0, 1.0) * options.semantic
		if sense > 0.25:
			why.append("뜻이 가까워서")
	var related := 1.0 - (1.0 - words) * (1.0 - intent) * (1.0 - date) * (1.0 - sense)
	if related <= 0.0:
		return {score = 0.0}
	if item.sensitive and not lex.get("direct", false) and not (item.attr == "allergy" and intent > 0.0):
		return {score = 0.0} # 민감한 기억은 사용자가 바로 그 말을 꺼냈을 때만
	var left := Consolidate.strength(item, today) if options.decay else 1.0
	var score: float = related * (0.62 + 0.2 * left + 0.18 * item.importance)
	if item.kind == "plan" and item.when != "" and options.dates:
		var gap := When.between(today, Item.last_day(item))
		if gap >= 0 and gap <= 2 and item.loose == "":
			score += 0.05
			why.append("%s 일이라서" % When.relative(item.when, today))
		elif gap < -10:
			score *= 0.75
	if item.pinned:
		score += 0.05
		why.append("고정해 둔 기억이라서")
	if item.scope == scope and scope != Item.SHARED and item.place != "" and item.place == ask.get("place", ""):
		score += 0.01
	if item.about != "user" and item.about != "both" and (item.about == ask.get("person", "") or str(ask.get("text", "")).contains(item.about)):
		score += 0.06
		why.append("%s 이야기라서" % item.about)
	elif item.about != "user" and item.about != "both" and read.mine and item.attr != "their_name":
		score *= 0.55 # '내가 좋아하는'을 물었는데 남의 취향을 꺼내면 안 된다
	if item.confidence < 0.6:
		score *= 0.85
	return {id = item.id, item = item, score = snappedf(score, 0.001), why = why}


static func _is_whose(item: Dictionary, whose: String) -> bool:
	if item.about in ["user", "both"]:
		return false
	if Korean.word_match(item.about, whose) >= 0.7:
		return true
	var mine := Korean.concepts(whose).map(func(c: Array) -> int: return c[0])
	return Korean.concepts(item.about).any(func(c: Array) -> bool: return mine.has(c[0]) and Korean.data().concepts[c[0]].name == "반려동물")


## 누구의 것을 묻는가. 사용자의 것이거나 알 수 없으면 빈칸
static func _whose(text: String) -> String:
	var m := _rx("([가-힣]{2,5}?)(?:의|네|이)?\\s+(?:생일|생신|이름|전공|직장|학교|집)(?:은|는|이|가|을|를)?\\s").search(text + " ")
	if not m:
		return ""
	var who := Korean.stem(m.get_string(1))
	return "" if Korean.is_stop(who) or who in ["우리", "너희", "네", "니", "진짜", "본명"] else who


static func _is_food(item: Dictionary) -> bool:
	for k in Korean.keys(item.text):
		for c: Array in Korean.concepts(k):
			if Korean.data().concepts[c[0]].name in ["음식", "마실 것"]:
				return true
	return false


## 무엇을 묻는 말인지, 어느 날 이야기인지 본다
func _understand(text: String, today: String) -> Dictionary:
	var out := {attrs = {}, days = {}, plans = false, story = false, from = "", to = "", past = false, whose = _whose(text), group = {}, mine = _rx("(?<![가-힣])(?:내가|나는|나 |내 |난 |제가|나한테)").search(text + " ") != null}
	for row: Array in INTENTS:
		if _rx(row[0]).search(text):
			for attr: String in row[1]:
				if not out.attrs.has(attr):
					out.attrs[attr] = {score = row[2], values = row[3]}
	var kind := _rx("(?:좋아하는|싫어하는|못 ?먹는|안 ?먹는|좋아한다던|즐겨 ?\\S{1,3}는)\\s+([가-힣]{1,6})").search(text)
	if kind:
		var noun := Korean.stem(kind.get_string(1))
		if not Korean.is_stop(noun) and not Korean.is_stop(kind.get_string(1)) and not (noun in ["거", "게", "것", "건", "뭐"]):
			out.group = _expand(noun)
			out.group[noun] = 1.0
	out.past = _rx("원래|바뀌기 전|미루기 전|처음에는|처음엔|전에는").search(text) != null
	var looking_back := _rx("(?:뭐|뭘|무슨|어땠|어떻게)\\s?.{0,8}(?:했|있었|지냈|봤|먹었|얘기|말)|했더라|있었지|기억나|얼마나 했|몇 번 했").search(text) != null
	var plans := _rx("뭐 ?(?:있|해야|하기로)|일정|계획|약속 ?(?:있|뭐)|바쁜|바빠|할 일|스케줄|무슨 (?:날|일)|비어|시간 (?:돼|되|있)").search(text) != null
	for f in When.find(text, today, looking_back):
		out.days[f.day] = true
	if _rx("이번 ?주").search(text) and not _rx("이번 ?주 ?[월화수목금토일주]").search(text):
		out.from = When.monday_of(today)
		out.to = When.add(out.from, 6)
	elif _rx("다음 ?주").search(text) and not _rx("다음 ?주 ?[월화수목금토일주]").search(text):
		out.from = When.add(When.monday_of(today), 7)
		out.to = When.add(out.from, 6)
	elif _rx("(?:지난|저번) ?주").search(text) and not _rx("(?:지난|저번) ?주 ?[월화수목금토일주]").search(text):
		out.from = When.add(When.monday_of(today), -7)
		out.to = When.add(out.from, 6)
		looking_back = looking_back or _rx("뭐|어땠|얼마나|몇").search(text) != null
	elif out.days.size() == 1:
		out.from = out.days.keys()[0]
		out.to = out.from
	elif _rx("앞으로|곧|조만간|다가오").search(text):
		out.from = today
		out.to = When.add(today, 14)
	out.plans = plans and out.from != ""
	out.story = looking_back and out.from != "" and out.from <= today
	return out


## 물음의 낱말마다 색인에서 닮은 낱말을 찾아 점수를 모은다
func _lexical(ask: Dictionary, scope: String) -> Dictionary:
	var words := {}
	for k in _keys(_rx("몇\\s?(?:살|시|개|번|명|월|일)[가-힣]*").sub(str(ask.get("text", "")), " ", true)):
		words[k] = 1.0
	# 바로 앞의 말은 조금만 본다. "그거 언제였지?"처럼 이어지는 물음을 위해서다
	var short := words.size() <= 1
	for line: String in ask.get("before", []).slice(-2):
		for k in _keys(line):
			if not words.has(k):
				words[k] = 0.5 if short else 0.15
	for k in _keys(str(ask.get("task", ""))):
		if not words.has(k):
			words[k] = 0.15
	var total := maxf(40.0, _docs.size())
	var sums := {}
	for q: String in words:
		var hit := _expand(q)
		var docs := {}
		for v: String in hit:
			for id: String in _post.get(v, {}):
				if _docs[id].scope != Item.SHARED and _docs[id].scope != scope:
					continue
				var s: float = hit[v] * _post[v][id]
				if s > docs.get(id, [0.0])[0]:
					docs[id] = [s, v]
		if docs.is_empty():
			continue
		var strong := 0
		for id: String in docs:
			if docs[id][0] >= 0.5:
				strong += 1
		# 흔한 말일수록 덜 센다
		var rare := clampf(log(1.0 + total / (1.0 + strong)) / log(1.0 + total / 2.0), 0.15, 1.0)
		for id: String in docs:
			var row: Dictionary = sums.get_or_add(id, {sum = 0.0, best = 0.0, why = "", direct = false})
			var add: float = docs[id][0] * rare * words[q]
			row.sum += add
			if docs[id][0] >= 0.85 and words[q] >= 1.0 and not Korean.concepts(q).any(func(c: Array) -> bool: return c[1]):
				row.direct = true
			if add > row.best:
				row.best = add
				row.why = "'%s' 이야기라서" % q if docs[id][0] >= 0.85 else "'%s'과(와) 이어지는 '%s' 이야기라서" % [q, docs[id][1]]
	var out := {}
	for id: String in sums:
		out[id] = {score = sums[id].sum / (sums[id].sum + 0.55), why = sums[id].why, direct = sums[id].direct}
	return out


func _expand(q: String) -> Dictionary:
	var out := {}
	if _post.has(q):
		out[q] = 1.0
	var near := {}
	for g in Korean.grams(q):
		for v: String in _gram.get(g, {}):
			near[v] = true
	for v: String in near:
		if not out.has(v):
			var s := Korean.word_match(q, v)
			if s >= 0.4:
				out[v] = s
	if options.concepts:
		for c: Array in Korean.concepts(q):
			for v: String in _kind.get(c[0], {}):
				var wide: bool = _kind[c[0]][v]
				# 넓은 말로 물으면 거기 드는 것까지, 드는 것끼리는 조금만
				var s := 0.62 if c[1] and wide else 0.55 if c[1] else 0.4 if wide else 0.12
				out[v] = maxf(out.get(v, 0.0), s)
	return out


## 토큰 예산과 개수에 맞추고, 겹치는 것과 어긋나는 것을 뺀다
func _fit(rows: Array, today: String, budget: int, most: int, read: Dictionary) -> Dictionary:
	var chosen: Array = []
	var used := count_tokens(HEADER) + 2
	var lines: Array[String] = []
	var top: float = rows[0].score if not rows.is_empty() else 0.0
	for row: Dictionary in rows:
		if chosen.size() >= most or row.score < top * options.relative:
			break
		var clash := false
		for c: Dictionary in chosen:
			if Korean.similar(c.item.text, row.item.text) >= 0.75:
				clash = true
			elif c.item.kind == "plan" and row.item.kind == "plan" and c.item.scope != row.item.scope and Consolidate.same_plan(c.item.subject + c.item.title, row.item.subject + row.item.title) >= 0.95:
				# 할 일과 대화에서 들은 것이 같은 일이면 나중에 들은 쪽만 쓴다
				clash = true
		if clash:
			continue
		var line := "- " + render(row.item, today, read.past)
		var cost := count_tokens(line) + 1
		if used + cost > budget:
			continue
		used += cost
		lines.append(line)
		chosen.append(row)
	if chosen.is_empty():
		return {block = "", tokens = 0, items = [], count = 0}
	return {
		block = HEADER + "\n" + "\n".join(lines), tokens = used, count = chosen.size(),
		items = chosen.map(func(r: Dictionary) -> Dictionary: return {id = r.id, text = r.item.text, score = r.score, why = r.why}),
	}


## 진짜 토크나이저가 있으면 그것을 쓴다. 글을 받아 토큰 수를 돌려주는 함수
var token_counter := Callable()

func count_tokens(text: String) -> int:
	return int(token_counter.call(text)) if token_counter.is_valid() else Korean.tokens(text)


## 기억 한 줄. 날짜 셈은 여기서 끝내서 준다
func render(item: Dictionary, today: String, past := false) -> String:
	var line: String = item.text
	if item.said:
		line = "\"%s\"라고 말함" % line
	var notes: Array[String] = []
	if item.kind == "plan" and item.when != "":
		var gap := When.between(today, item.when)
		if item.loose != "":
			gap = When.between(today, Item.last_day(item))
			notes.append(When.span_relative(item.when, item.loose, today))
		else:
			notes.append(When.relative(item.when, today) if gap >= 0 else "%s 지난 일" % When.relative(item.when, today))
		var end := store.find(item.outcome) if item.outcome != "" else {}
		if not end.is_empty():
			notes.append("결과: %s" % end.text)
		elif gap < 0:
			notes.append("어떻게 됐는지 모름")
	elif item.attr == "birthday" and item.value.length() == 5:
		notes.append(When.relative(next_birthday(item.value, today), today))
	elif item.kind in ["event", "promise"] and item.day != "" and item.attr != "focus":
		notes.append(When.relative(item.day, today) + (" 들음" if item.kind == "event" else ""))
	if past and item.supersedes != "":
		var before := store.find(item.supersedes)
		if not before.is_empty():
			notes.append("바뀌기 전: %s" % before.text)
	if item.confidence < 0.6:
		notes.append("확실하지 않음")
	return line + (" (%s)" % ", ".join(notes) if not notes.is_empty() else "")


static func next_birthday(md: String, today: String) -> String:
	var day := today.left(5) + md
	if not When.is_day(day):
		return today
	return day if day >= today else "%04d-%s" % [int(today.left(4)) + 1, md]


# ---------- 먼저 꺼낼 이야기 ----------
## 하린이 먼저 말을 걸 때 쓸 기억 하나. 웹 버전의 '지난번에 들은 이야기'를 넓힌 것이다.
## ask: {now, scope, stage}. 민감한 것과 흐려진 것은 꺼내지 않는다
func suggest(ask: Dictionary) -> Dictionary:
	var today := When.day_of(float(ask.get("now", 0)))
	var stage := int(ask.get("stage", 1))
	var best := {}
	for item: Dictionary in store.visible(ask.get("scope", Item.SHARED)):
		if item.sensitive or item.asked or item.kind == "summary" or item.attr in ["focus", "done", "task", "note", "play"]:
			continue
		if item.topic in ["love"] and stage < 3 or item.topic == "people" and stage < 2:
			continue # 아직 그럴 만한 사이가 아니다
		var kind := ""
		var score := 0.0
		if item.kind == "plan" and item.when != "":
			var gap := When.between(today, Item.last_day(item))
			if item.loose != "" and gap >= 0:
				continue
			if gap < 0 and gap >= -5:
				kind = "how_was_it"
				score = 1.0 + gap * 0.05
			elif gap == 0:
				kind = "today"
				score = 0.95
			elif gap == 1:
				kind = "tomorrow"
				score = 0.9
			else:
				continue
		elif item.day != "" and item.day < today:
			var left := Consolidate.strength(item, today)
			if left < 0.5:
				continue
			kind = "last_time"
			score = 0.4 * left + 0.3 * item.importance
		else:
			continue
		if best.is_empty() or score > best.score:
			best = {id = item.id, kind = kind, text = render(item, today), score = score, why = {
				how_was_it = "얼마 전에 끝났을 일이라 어땠는지 물어볼 만함", today = "오늘 있는 일", tomorrow = "내일 있는 일", last_time = "지난번에 들은 이야기"}[kind]}
	return best

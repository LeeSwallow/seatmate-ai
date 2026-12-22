extends RefCounted
## 한국어 절 하나를 읽어 기억 후보로 바꾸는 규칙. 하나의 규칙은 _read_로 시작하는 함수 하나다.
## 새 규칙을 더하려면 함수를 만들고 read()의 목록에 넣는다.
##
## 후보에는 op가 있을 수 있다: new 새 일정, change 날짜가 바뀜, cancel 취소, done 끝남. 없으면 사실이다.

const When := preload("when.gd")
const Korean := preload("korean.gd")

const ADVERBS := ["제일", "가장", "진짜", "너무", "완전", "되게", "엄청", "정말", "원래", "요즘", "요새", "별로", "잘", "아예", "절대", "은근", "사실", "그냥", "더", "많이", "자주", "아직", "아직도", "이제", "이젠", "이제는", "다시", "또", "벌써", "드디어", "결국", "방금", "아까", "지금", "오늘", "그리고", "근데", "그런데", "그래서", "그럼", "아", "음", "어", "와", "헐", "아니", "응", "역시", "꽤", "좀", "조금", "약간", "갑자기", "혹시", "일단", "우선", "당분간", "올해", "작년", "내년", "평소에", "평소", "특히", "아주", "무지", "계속", "그때", "하린아", "있잖아", "있지", "다음", "이번", "이번에", "새로", "혼자", "어쩌다", "솔직히", "푹"]
const SELF := ["나", "내", "난", "나는", "내가", "나도", "나만", "저", "제", "전", "저는", "제가", "저도", "나한텐", "나한테", "우리", "우리는"]
const LIGHT := ["거", "것", "날", "때", "데", "곳", "음식", "사람", "색", "맛", "소리", "냄새", "노래", "영화", "책", "게임", "음악"]
const NOT_TASTE := ["기분", "날씨", "느낌", "컨디션", "몸", "사이", "결과", "분위기", "생각", "운", "타이밍", "머리", "성격", "이게", "그게", "저게", "이거", "그거", "뭐", "점수", "성적", "집중", "말", "아무것", "것"]
## '이'로 끝나지만 조사가 아닌 이름
const ENDS_WITH_I := ["고양이", "떡볶이", "오이", "호랑이", "거북이", "어린이", "종이", "놀이", "아이", "나이", "차이", "원숭이", "지렁이", "달팽이", "구이", "볶음이", "튀김이", "목걸이", "귀걸이", "먹이", "높이", "길이", "제주도", "독도", "기타", "포도", "만두", "녹두", "마라도", "온도", "속도", "태도", "수도", "국가", "평가", "작가", "휴가", "가가", "요가", "참외"]
const TRIVIAL := "비 (?:온|와|왔|내|오)|눈 (?:온|와|왔|내|오)|날씨|춥|추워|덥|더워|피곤|졸려|졸리|배고|배불|심심|귀찮|힘들|지쳤|짜증|뭐 하|뭐 해|뭐 먹"
const PAST := "(?:았|었|였|했|갔|왔|봤|났|졌|냈|렸|쳤|꼈|켰|셨|샀|됐)(?:어|다|는데|거든|지|음|네|던|대|습니다|고|$)"

static var _re: Dictionary = {}


static func release() -> void:
	_re = {}


static func _rx(pattern: String) -> RegEx:
	if not _re.has(pattern):
		_re[pattern] = RegEx.create_from_string(pattern)
	return _re[pattern]


static func _has(text: String, pattern: String) -> bool:
	return _rx(pattern).search(text) != null


## 규칙에 걸린 것을 돌려준다. context는 바로 앞의 절이나 말
static func read(raw: String, today: String, context := "") -> Array:
	# "교수님이 발표 목요일이라고 했어"는 옮긴 말이라, 옮겼다는 부분을 떼고 본다
	var text := raw.strip_edges()
	var told := _rx("(이라고|라고|다고|자고)\\s?(?:했|하셨|하더|하네|그랬|그러|말했|들었|나왔|떴|공지)[가-힣]*$").search(text)
	if told:
		text = text.left(told.get_start()) + ("다" if told.get_string(1) == "다고" else "")
		if told.get_string(1).ends_with("라고"):
			text = _rx("^[가-힣]{2,6}(?:이|가|께서|은|는|한테서?)\\s+(?=\\S+\\s)").sub(text, "") # 말을 전한 사람은 주인공이 아니다
	if text.length() < 2 or is_guess(text):
		return []
	var who := person_in(text)
	for reader: Callable in [_read_name, _read_birthday, _read_plan, _read_life, _read_pet, _read_goal, _read_taste, _read_story]:
		var got: Array = reader.call(text, today, who, context)
		if not got.is_empty():
			return got
	return []


static func is_question(text: String) -> bool:
	return _has(text, "(?<![가-힣])(?:언제|뭐(?!든|라)|뭘|뭔지|뭐였|누구|누가|어디(?!든)|몇 ?(?:시|일|개|번|살|명|월)|왜(?!냐)|어떻게|얼마|무슨|어느|어땠|어때|어떡)|(?:을까|할까|일까|볼까|갈까|먹을까|나요|던가|였더라|했더라|인가요?|건가|는가|냐|(?<![아머언])니)$|(?:기억나|기억해|알아|맞지|그치|맞나)$")


static func is_guess(text: String) -> bool:
	return _has(text, "(?:다면|(?<!떡)이라면|었으면|았으면|했으면|하면|되면|보면|가면|끝나면|붙으면|떨어지면|없으면|있으면|려나|을걸|할걸)(?![가-힣])|(?:농담|거짓말|뻥)(?:이야|이었|인데|임)|(?:꿈에서|꿈꿨)")


## 누구 이야기인가. 사용자면 user. '친구랑'처럼 함께한 사람은 주인공이 아니다
static func person_in(text: String) -> String:
	var people: Array = Korean.data().get("people", [])
	for w in text.split(" ", false):
		for p: String in people:
			var at := w.find(p)
			if at < 0 or at > 2 or (p.length() == 1 and at > 0):
				continue
			var rest := w.substr(at + p.length())
			if rest in ["", "이", "가", "은", "는", "도", "의", "네", "께서", "님", "님이", "님은"]:
				return w.left(at + p.length())
	var m := _rx("^(?:오늘|어제|내일|요즘|아까|근데)?\\s*([가-힣]{2,3}?)(?:이가|이는)\\s").search(text)
	if m and not (m.get_string(1) in SELF) and not (m.get_string(1) + "이" in ENDS_WITH_I) and not (m.get_string(1) + "이" in Korean.data().get("pets", [])):
		return m.get_string(1)
	return "user"


static func _lead(who: String) -> String:
	return "" if who == "user" else Korean.josa(who, "은/는") + " "


static func key(text: String) -> String:
	return "_".join(Korean.keys(text))


## 사용자의 말을 그대로 옮긴 후보. 날짜 말만 진짜 날짜로 바꾼다
static func said(text: String, today: String, values: Dictionary, past := true) -> Dictionary:
	var line := text.strip_edges()
	for i in 2:
		for w: String in ["아 ", "음 ", "근데 ", "그리고 ", "있잖아 ", "아니 ", "와 ", "하린아 ", "그런데 ", "응 ", "헐 ", "그래서 ", "맞다 "]:
			line = line.trim_prefix(w)
	line = _rx("(?:이라고|라고)$").sub(line, "")
	for pair: Array in [["있는 거", "있음"], ["없는 거", "없음"], ["하는 거", "함"], ["한 거", "함"], ["인 거", ""]]:
		if line.ends_with(pair[0]):
			line = line.trim_suffix(pair[0]) + pair[1] # "…있는 거 기억해 줘"의 앞부분
	# 이어 주는 말로 끊긴 절을 맺는다. '들어갔는데' → '들어갔어'
	line = _rx("(?<=[았었였했갔왔봤났졌냈렸쳤샀됐])(?:는데|거든|지만|으니까|고)요?$").sub(line, "어")
	var dates := When.find(line, today, past)
	var out := {kind = "fact", said = true, text = When.absolute(line, today, past), importance = 0.5, confidence = 0.8}
	if not dates.is_empty():
		out.when = dates[-1].day
	out.merge(values, true)
	return out


# ---------- 이름, 생일 ----------
static func _read_name(text: String, _today: String, _who: String, context: String) -> Array:
	var m := _rx("(?:내|제|나의)\\s?(?:이름|본명)(?:은|이)?\\s*([가-힣A-Za-z]{2,10}?)(?:이야|야|이에요|예요|입니다|이라고|라고|이고|인데|이다|다)?(?:\\s|$)").search(text)
	if m:
		return [{kind = "fact", attr = "name", slot = "name:user", value = m.get_string(1), text = "이름은 %s" % m.get_string(1), topic = "daily", importance = 0.95, confidence = 0.95}]
	m = _rx("([가-힣A-Za-z]{1,10}?)(?:이라고|라고)\\s?(?:불러|부르)").search(text)
	if m and not Korean.is_stop(m.get_string(1)):
		return [{kind = "fact", attr = "call", slot = "call:user", value = m.get_string(1), text = "%s 불리고 싶어 한다" % Korean.josa(m.get_string(1), "이라고/라고"), topic = "daily", importance = 0.95, confidence = 0.95}]
	m = _rx("이름(?:은|이)\\s*([가-힣A-Za-z]{1,8}?)(?:이야|야|이에요|예요|인데|이고|이라고|라고|거든|이거든|이다)?(?:\\s|$)").search(text)
	if m:
		# "고양이 키워. 이름은 나비야"처럼 앞의 말에 나온 것의 이름
		for source: String in [text, context]:
			var owner := person_in(source)
			if owner == "user":
				for p: String in Korean.data().get("pets", []):
					if source.contains(p) and (p.length() > 1 or _has(source, "(?<![가-힣])" + p + "(?:를|는|가)?\\s")):
						owner = p
						break
			if owner != "user":
				return [{kind = "fact", attr = "their_name", about = owner, slot = "name:" + owner, value = m.get_string(1), text = "%s 이름은 %s" % [owner, m.get_string(1)], topic = "people" if owner in Korean.data().people else "daily", importance = 0.75, confidence = 0.9}]
	return []


static func _read_birthday(text: String, today: String, who: String, _context: String) -> Array:
	if not _has(text, "생일|생신") or _has(text, "파티|선물|케이크"):
		return []
	var dates := When.find(text, today)
	if dates.is_empty():
		return []
	var day: String = dates[-1].day
	return [{kind = "fact", attr = "birthday", about = who, slot = "birthday:" + who, value = day.substr(5), when = day, text = "%s생일은 %d월 %d일" % ["" if who == "user" else who + " ", int(day.substr(5, 2)), int(day.substr(8))], topic = "people" if who != "user" else "daily", importance = 0.85, confidence = 0.95}]


# ---------- 날짜가 있는 일 ----------
static func _read_plan(text: String, today: String, who: String, context: String) -> Array:
	# '예약했어', '날짜 잡혔어'는 지난 일이 아니라 앞날의 일이다
	var past := _has(text, PAST) and not _has(text, "예약했|예매했|신청했|접수했|잡았|잡혔|정했|정해졌|끊었")
	var changed := _has(text, "미뤄|미루|미뤘|밀렸|밀려|연기|바뀌|바꼈|바뀐|바뀜|변경|당겨|당겼|앞당|옮겨|옮겼|늦춰|늦췄|조정|아니라|아니고")
	var cancelled := _has(text, "취소|없어졌|없어진|엎어|파투|안 하기로|안 가기로|안 보기로|안 봐도|안 가도|안 내도|무산")
	var done := _has(text, "끝났|끝냈|마쳤|잘 ?봤|망했|망쳤|통과|합격|떨어졌|제출했|(?<![가-힣])냈어|다녀왔|갔다 ?왔|치렀|찢었|털렸|붙었|(?:시험|면접|토익|토플|오픽|퀴즈|고사)(?:을|를|도)?\\s?(?:다 )?(?:봤|보고 왔)")
	var dates := When.find(text, today, past and not changed)
	var bare := When.without(text, today)
	var noun := _plan_noun(bare)
	var subject := _subject(bare, noun) if noun != "" else ""
	var day: String = dates[-1].day if not dates.is_empty() else ""
	var clock: String = dates[-1].at if not dates.is_empty() else When.find_time(text)
	var loose := {}
	if day == "":
		loose = When.find_span(text, today)
		if not loose.is_empty():
			day = loose.day
		elif clock != "" and noun != "" and not past and not changed:
			day = today # "3시에 회의 있어"
	if changed and subject == "" and context != "":
		# "보고서 마감이 목요일이었는데 다음 주 월요일로 바뀌었어"처럼 이름이 앞의 말에 있다
		var before := When.without(context, today)
		if _plan_noun(before) != "":
			subject = _subject(before, _plan_noun(before))
	var base := {kind = "plan", attr = "plan", about = who, subject = subject, slot = "plan:" + key(subject), when = day, value = day, clock = clock, loose = loose.get("kind", ""), importance = 0.8, confidence = 0.9}
	if cancelled and (subject != "" or _has(text, "^(?:그거|그건|그게|그)(?:\\s|$)")):
		base.merge({op = "cancel", text = "%s 취소됐다" % Korean.josa(subject if subject != "" else "그 일", "은/는")}, true)
		return [base]
	if changed and not done:
		var shift := _rx("(하루|이틀|사흘|나흘|일주일|이주일|(\\d{1,2})\\s?(일|주))\\s*(?:정도 |쯤 |더 )?(?:미뤄|미뤘|밀렸|밀려|연기|늦춰|늦췄|당겨|당겼|앞당)").search(text)
		if shift:
			var n: int = When.COUNTS.get(shift.get_string(1), 0)
			if n == 0:
				n = int(shift.get_string(2)) * (7 if shift.get_string(3) == "주" else 1)
			base.shift = -n if _has(text, "당겨|당겼|앞당") else n
			base.merge({when = "", value = "", clock = ""}, true)
			day = ""
		if day != "" or base.has("shift") or clock != "":
			base.op = "change"
			base.text = plan_text(subject if subject != "" else "그 일", day, clock, today, base.loose)
			return [base]
		if noun != "":
			return [] # 바뀌었다는데 언제로 바뀌었는지는 모른다
	if done and noun != "" and not (day != "" and day > today):
		return [said(text, today, {op = "done", kind = "event", attr = "result", subject = subject, when = day, importance = 0.65, about = who})]
	if done and noun == "" and not past_only(text):
		# "한국사 끝났다! 근데 망했어"처럼 시험이라는 말이 없다. 적어 둔 일정과 맞을 때만 남는다
		var ends := _rx("[가-힣]*(?:끝났|끝냈|마쳤|망했|망쳤|통과|합격|떨어졌|제출했|붙었|봤)[가-힣]*|(?<![가-힣])냈[가-힣]*")
		var about := Korean.keys(ends.sub(bare, " ", true))
		var line := text
		if about.is_empty() and context != "":
			about = Korean.keys(ends.sub(When.without(context, today), " ", true)).slice(0, 2)
			line = " ".join(about) + " " + _rx("^(?:근데|그런데|그리고|아|진짜|완전)\\s+").sub(text, "")
		if not about.is_empty():
			return [said(line, today, {op = "done", kind = "event", attr = "result", subject = " ".join(about), when = "", importance = 0.65, about = who, only_known = _read_story(text, today, who, context).is_empty()})]
	if day == "" or past or (day < today and loose.is_empty()):
		return []
	if noun != "":
		if _has(text, "(?:없어|없다|없네|없지|아니야|아니다|아닌데|안 해|안 봐)(?:요)?$"):
			return []
		if day == today and clock == "" and not _has(text, "있|이야|야$|인데|이다|봐|보러|까지"):
			return []
		base.op = "new"
		base.text = plan_text(subject, day, clock, today, base.loose)
		return [base]
	# 정해 둔 낱말은 없어도 앞날에 할 일을 말했다: '토요일에 민수 만나', '모레 부산 가'
	if loose.is_empty() and (day > today or clock != "") and not _has(text, TRIVIAL) and _has(text, "가기로|하기로|보기로|먹기로|만나|(?<![가-힣])가(?:야|서|$|는데|거든|요)|갈 거|갈게|갈 예정|할 거|할 예정|해야|봐야|내야|가야|있어|있거든|있는데|보러|먹으러|놀러|떠나|출발|도착|시작|나와|나온"):
		return [said(text, today, {op = "new", kind = "plan", attr = "plan", about = who, when = day, value = day, clock = clock, slot = "plan:" + key(bare), subject = " ".join(Korean.keys(bare)), importance = 0.65}, false)]
	return []


## 집안일처럼 일정이 아닌 것의 '끝냈다'
static func past_only(text: String) -> bool:
	return _has(text, "(?:밥|샤워|청소|빨래|설거지|드라마|영화|게임|방송|통화)(?:을|를|이|가|은|는|도)?\\s?(?:다 )?(?:끝|마쳤)")


static func plan_text(subject: String, day: String, clock: String, today: String, loose := "") -> String:
	if loose != "":
		return "%s %s" % [Korean.josa(subject, "은/는"), When.span_name(day, loose, today)]
	if day == "":
		return "%s %s" % [Korean.josa(subject, "은/는"), clock]
	return "%s %s%s" % [Korean.josa(subject, "은/는"), When.short(day, today), " " + clock if clock != "" else ""]


static func _plan_noun(text: String) -> String:
	var best := ""
	for n: String in Korean.data().get("plan_nouns", []):
		if n.length() > best.length() and text.contains(n) and _has(text, n + "(?!부장|부원|생(?!활)|지$|장$)"):
			best = n
	return best


## '운영체제 기말고사 있어'에서 '운영체제 기말고사'
static func _subject(bare: String, noun: String) -> String:
	var list := bare.split(" ", false)
	var at := -1
	for i in list.size():
		if list[i].contains(noun):
			at = i
	if at < 0:
		return noun
	var out := list[at].left(list[at].find(noun) + noun.length())
	var people: Array = Korean.data().get("people", [])
	var i := at - 1
	while i >= 0 and at - i <= 2:
		var w := list[i].trim_suffix(",")
		if w in SELF or w in ADVERBS or Korean.stem(w) in ADVERBS or Korean.is_stop(w) or w.is_valid_int():
			break
		if Korean.stem(w) != w and not (w in people) and not _has(w, "(?:랑|하고|의|과|와)$") and not (w in ENDS_WITH_I):
			break
		out = w + " " + out
		i -= 1
	return out.strip_edges()


# ---------- 사는 곳, 전공, 일 ----------
static func _read_life(text: String, _today: String, who: String, _context: String) -> Array:
	var make := func(attr: String, value: String, line: String, weight: float) -> Array:
		var r := {kind = "fact", attr = attr, about = who, slot = "%s:%s" % [attr, who], value = value, text = _lead(who) + line, importance = weight, confidence = 0.9}
		if who != "user":
			r.topic = "people"
		return [r]
	var m := _rx("(알바|아르바이트|회사|직장|학원|동아리|과외|인턴|(?<![가-힣])일)(?:을|를|도|은|는)?\\s*(?:그만뒀|그만둬|그만두기로|관뒀|때려치|때려쳤|퇴사|잘렸|짤렸|접었)|퇴사했").search(text)
	if m:
		var what := m.get_string(1) if m.get_string(1) != "" else "회사"
		var attr: String = "part_time" if what in ["알바", "아르바이트"] else "job" if what in ["회사", "직장", "인턴", "일"] else "goes"
		return make.call(attr, "quit", "%s 그만뒀다" % Korean.josa(what, "을/를"), 0.75)
	m = _rx("([가-힣A-Za-z]{2,12})에서\\s?(?:알바|아르바이트)|([가-힣]{0,6}(?:카페|편의점|식당|학원|서점|빵집|마트|피시방|PC방|도서관|고깃집|술집|영화관|과외))\\s?(?:알바|아르바이트)").search(text)
	if m and _has(text, "(?:해$|해요|하고|하는|한다|시작|중이|하거든|다녀|구했|붙었|뽑혔)"):
		var where := m.get_string(1) + m.get_string(2)
		if not Korean.is_stop(where):
			var often := _rx("매주 ?[월화수목금토일]요일|[월화수목금토일](?:요일)?마다|주말마다|주말에|평일에|매일").search(text)
			return make.call("part_time", where, "%s에서 알바를 한다%s" % [where, "(%s)" % often.get_string().trim_suffix("에") if often else ""], 0.75)
	m = _rx("전공(?:은|이)?\\s+([가-힣A-Za-z]{2,14}?)(?:이야|야|이에요|예요|인데|이고|거든|이거든|입니다|이다|다)?(?:\\s|$)|(?<![가-힣])([가-힣]{2,10}(?:학과|공학과|교육과|학부|문과))(?:야|이야|예요|다녀|에 다녀|인데|거든|다|(?=\\s?[1-6]학년))|([가-힣]{2,10}(?:학|공학|문학|디자인|경영|경제))(?:을|를)?\\s?전공").search(text)
	var grade := _rx("(?<!\\d)([1-6])학년(?:이야|이에요|이고|인데|이거든|임|이다|올라가|\\s?됐|$)").search(text)
	if m:
		var what := m.get_string(1) + m.get_string(2) + m.get_string(3)
		if what != "" and not Korean.is_stop(what) and not (what in ["수업", "시험", "과목", "책", "필수", "선택"]):
			var out: Array = make.call("major", what, "전공은 %s" % what, 0.8)
			return out + (make.call("grade", grade.get_string(1), "%s학년이다" % grade.get_string(1), 0.7) if grade else [])
	m = _rx("([가-힣]{2,8}?)(?:으로|로)\\s*(?:이사(?:를)?\\s?(?:했|왔|갔))").search(text)
	if m and not Korean.is_stop(m.get_string(1)):
		return make.call("home", m.get_string(1), "%s 이사했다. 지금은 %s에 산다" % [Korean.josa(m.get_string(1), "으로/로"), m.get_string(1)], 0.8)
	m = _rx("([가-힣]{2,8}?)(?:에서|에)?\\s*(?:혼자\\s|같이\\s)?(?:살아(?!남|있)|살고 있|자취해|자취하|자취 ?중|삽니다|살거든|사는데|산다$)").search(text)
	if m:
		var where := Korean.stem(m.get_string(1))
		if not Korean.is_stop(where) and not (where in ["집", "여기", "거기", "혼자", "같이", "따로", "가족", "밖", "자취방", "열심히", "그렇게", "이렇게", "바쁘게"]) and not (where in Korean.data().people) and where != who:
			return make.call("home", where, "%s에 산다" % where, 0.8)
	if grade:
		return make.call("grade", grade.get_string(1), "%s학년이다" % grade.get_string(1), 0.7)
	m = _rx("([가-힣A-Za-z]{2,12}?)(?:에)?\\s?(?:다녀(?!올|왔|온)|다니고 있|다닌다|다니거든|다니는데|입사했|취직했|취업했)").search(text)
	if m:
		var where := Korean.stem(m.get_string(1))
		if not Korean.is_stop(where) and not (where in ["걸어", "돌아", "같이", "학교", "여행", "놀러", "들고", "데리고", "카페"]) and not where.ends_with("어") and not where.ends_with("아"):
			if _has(where, "(?:학원|장|센터|동아리|교실)$"):
				var r: Array = make.call("goes", where, "%s에 다닌다" % where, 0.6)
				r[0].slot = "goes:%s:%s" % [who, where]
				return r
			return make.call("job", where, "%s에 다닌다" % where, 0.8)
	return []


static func _read_pet(text: String, _today: String, who: String, _context: String) -> Array:
	for p: String in Korean.data().get("pets", []):
		if not text.contains(p):
			continue
		var m := _rx("(?<![가-힣])" + p + "(?:를|을|도|이|가|랑)?\\s*(?:([가-힣\\d]+)\\s?마리(?:를|를)?\\s*)?(?:키워|키우|길러|기르|키운|데려왔|입양)").search(text)
		if m:
			var many := m.get_string(1)
			return [{kind = "fact", attr = "pet", about = who, slot = "pet:%s:%s" % [who, p], value = many, text = _lead(who) + ("%s 키운다" % Korean.josa(p, "을/를") if many == "" else "%s %s 마리를 키운다" % [p, many]), topic = "daily", importance = 0.75, confidence = 0.9}]
	return []


static func _read_goal(text: String, today: String, who: String, _context: String) -> Array:
	if who != "user":
		return []
	var m := _rx("(?<![가-힣])(?:목표|꿈)(?:은|는|가|이)\\s*(.{2,40}?)(?:이야|야|이에요|예요|인데|거든|이다)?$").search(text)
	if m:
		return [{kind = "fact", attr = "goal", slot = "goal:main", value = m.get_string(1), text = "목표는 %s" % When.absolute(m.get_string(1), today), importance = 0.8, confidence = 0.85}]
	m = _rx("^(.{2,24}?)\\s*(?:포기했|접었|접기로|그만하기로|그만두기로|그만뒀|때려치|안 하기로)").search(text)
	if m:
		var what := _object(m.get_string(1))
		if what != "":
			return [{kind = "fact", attr = "goal", slot = "goal:" + key(what), value = "stop", text = "%s 그만뒀다" % Korean.josa(what, "은/는"), importance = 0.75, confidence = 0.85}]
	m = _rx("^(.{1,24}?)\\s*(준비하고 있|준비 ?중|준비한다|준비해(?=$|요)|준비하는|공부하고 있|공부 ?중|공부하는|배우고 있|배우는|배운다|배워(?=$|요)|시작했)").search(text)
	if m:
		var what := _object(m.get_string(1))
		var verb := m.get_string(2)
		if what != "" and not (what in ["시험", "공부", "발표", "일", "수업", "회의", "면접", "방학", "학기"]):
			var line := "준비한다" if verb.begins_with("준비") else "공부한다" if verb.begins_with("공부") else "시작했다" if verb == "시작했" else "배운다"
			return [{kind = "fact", attr = "goal", slot = "goal:" + key(what), value = "on", text = "%s %s" % [Korean.josa(what, "을/를"), line], importance = 0.65, confidence = 0.85}]
	return []


# ---------- 좋아하는 것과 싫어하는 것 ----------
static func _read_taste(text: String, _today: String, who: String, _context: String) -> Array:
	var like := false
	var verb := ""
	var plain := false # '커피가 좋아'처럼 대상에 이/가가 붙는 꼴
	if _has(text, "[가-힣]기 ?싫"):
		return [] # '과제 하기 싫다'는 취향이 아니라 지금 기분이다
	var m := _rx("^(.*?)\\s*(싫어|질색|별로(?:야|더라|예요|인)|못 ?먹|안 ?먹|못 ?마|안 ?마[셔시]|못 ?타|극혐|무서워|무서운|끊었|끊기로|질렸|안 ?좋아|좋아하지 ?않|좋아하진 ?않)").search(text)
	if m:
		verb = m.get_string(2).replace(" ", "")
		plain = _has(text, "(?:싫어|무서워|질렸|안 ?좋아)(?:요|어)?$|별로|질색")
	else:
		m = _rx("^(.*?)\\s*(?:좋아해|좋아하(?!던)|좋아함|좋아한|최애|사랑해|사랑하는|즐겨|덕후|팬이|환장)|^(.*?)에\\s?(?:완전 |푹 |요즘 )?(?:빠졌|빠져|꽂혔|꽂혀)").search(text)
		if not m:
			m = _rx("^(.*?[가-힣](?:이|가))\\s(?:제일 |더 |진짜 |너무 |정말 )?(?:좋아|좋더라)(?:요)?$").search(text)
			plain = true
		like = m != null
	if not m:
		return []
	var head := m.get_string(1) + (m.get_string(2) if like and m.get_group_count() > 1 else "")
	# '민수가 커피 좋아해'의 민수
	if who == "user":
		var other := _rx("^([가-힣]{2,4})(?:이|가)\\s+\\S").search(head)
		if other and not (other.get_string(1) in SELF) and not Korean.is_stop(other.get_string(1)) and not (other.get_string(0).split(" ")[0] in ENDS_WITH_I):
			who = Korean.stem(other.get_string(1))
			head = head.substr(other.get_end() - 1)
	var one := _object(head, who, plain)
	if one == "" or one in NOT_TASTE or (one.length() == 1 and not (one in ["비", "눈", "술", "빵", "차", "꽃", "책", "봄", "떡", "개", "회", "파", "귤", "밤", "콩", "굴"])):
		return []
	var target := Korean.josa(one, "을/를")
	var value := "like"
	var line := "%s 좋아한다" % target
	if like:
		if _has(text, "제일|가장|최애"):
			line = "%s 제일 좋아한다" % target
	elif verb.ends_with("먹") or verb.contains("마") or verb == "못타":
		value = "cannot"
		line = "%s %s %s" % [target, verb[0], "먹는다" if verb.ends_with("먹") else "탄다" if verb == "못타" else "마신다"]
	elif verb.begins_with("무서"):
		value = "fear"
		line = "%s 무서워한다" % target
	elif verb.begins_with("끊"):
		value = "quit"
		line = "%s 끊었다" % target
	else:
		value = "hate"
		line = "%s 싫어한다" % target if verb != "질렸" else "%s 이제 질렸다" % Korean.josa(one, "은/는")
	return [{kind = "fact", attr = "taste", about = who, slot = "taste:%s:%s" % [who, _rx("\\s?(?:것|거|음식|종류)$").sub(one, "").replace(" ", "_")], value = value, text = _lead(who) + line, topic = "taste" if who == "user" else "people", importance = 0.65, confidence = 0.9}]


## 좋아하거나 배우는 대상의 이름만 남긴다. '나는 매운 거 진짜' → '매운 거'
static func _object(head: String, who := "user", plain := false) -> String:
	var list := Array(head.strip_edges().split(" ", false))
	while not list.is_empty() and (list[-1] in ADVERBS or list[-1] in SELF):
		list.pop_back()
	if list.is_empty():
		return ""
	var last: String = list.pop_back()
	var core := last
	if not (last in ENDS_WITH_I):
		for tail: String in ["이랑", "을", "를", "은", "는", "도", "만", "랑", "이", "가"]:
			if not last.ends_with(tail) or last.length() <= tail.length():
				continue
			var body := last.left(last.length() - tail.length())
			if tail in ["을", "은", "이", "이랑"] and not Korean.closed(body) or tail in ["를", "는", "가", "랑"] and Korean.closed(body):
				continue
			if tail in ["이", "가"] and not plain or tail in ["이", "가", "도", "만", "랑"] and body.length() < 2:
				continue
			core = body
			break
	if core in SELF or core == who or core in Korean.data().people or core in ADVERBS:
		return ""
	if core in ["거", "걸", "건"]:
		core = "것"
	var light: bool = core in LIGHT
	var took := 0
	while not list.is_empty() and took < 2:
		var w: String = list[-1]
		if w in SELF or w in ADVERBS or Korean.stem(w) in Korean.data().people or Korean.stem(w) == who or Korean.stem(w) in ADVERBS:
			break
		if not light and (Korean.stem(w) != w or _has(w, "(?:고|서|에|로|면|게|지)$")):
			break
		core = w + " " + core
		list.pop_back()
		took += 1
	return "" if core == "것" else core.strip_edges()


# ---------- 그 밖의 이야기 ----------
## 정해진 틀은 없지만 나중에 꺼내면 반가울 이야기. 사용자의 말을 그대로 둔다
static func _read_story(text: String, today: String, who: String, _context: String) -> Array:
	var past := _has(text, PAST)
	var many := Korean.keys(text).size()
	if _has(text, "원래") and _plan_noun(text) != "":
		return [] # 바뀌기 전의 일정을 말하는 앞부분이다. 바뀐 날은 뒤에 나온다
	if _has(text, "(?:같이|우리)\\s?.{0,20}(?:하자|가자|보자|먹자|하기로|가기로|보기로|먹기로)|약속(?:하자|했|이다|이야)|내기(?:하자|했)"):
		return [said(text, today, {kind = "promise", attr = "promise", about = "both", topic = "together", importance = 0.75}, past)]
	if many >= 2 and _has(text, "매일|매주|매달|맨날|항상|(?<![가-힣])늘\\s|보통은?\\s|주로|습관|버릇|[가-힣]마다(?:\\s|$)|원래\\s"):
		return [said(text, today, {kind = "fact", attr = "habit", about = who, importance = 0.55}, past)]
	if many >= 2 and _has(text, "합격|떨어졌|붙었|망했|망쳤|이겼|(?<![가-힣])졌어|헤어졌|싸웠|화해|고백했|차였|혼났|칭찬|(?<![가-힣])상\\s?받|1등|일등|당첨|잃어버렸|처음으로|드디어|다녀왔|갔다\\s?왔|만났|태어났|결혼|돌아가셨|들어갔|졸업했|입대했|제대했|샀어|선물\\s?받|우승|탈락|뽑혔|사귀|사귄"):
		var big := _has(text, "합격|헤어졌|돌아가셨|태어났|결혼|1등|일등|우승|고백|사귀|졸업|입대|당첨")
		return [said(text, today, {kind = "event", attr = "event", about = who, importance = 0.75 if big else 0.55})]
	if many >= 2 and _has(text, "고\\s?싶(?:어|다|은데|거든|었)") and not _has(text, "자고\\s?싶|쉬고\\s?싶|집에\\s?가고|눕고"):
		return [said(text, today, {kind = "fact", attr = "wish", about = who, importance = 0.55, confidence = 0.75}, past)]
	if past and many >= 2 and not _has(text, TRIVIAL) and not When.find(text, today, true).is_empty():
		return [said(text, today, {kind = "event", attr = "event", about = who, importance = 0.4, confidence = 0.75})]
	if who != "user" and many >= 3 and not _has(text, TRIVIAL):
		return [said(text, today, {kind = "fact", attr = "person", about = who, topic = "people", importance = 0.5, confidence = 0.75}, past)]
	return []

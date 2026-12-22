extends RefCounted
## 적어도 되는 말인지 가린다. 여기서 막힌 글은 어디에도 남기지 않고, 까닭의 이름만 돌려준다.
##   secret     비밀번호, 카드 번호처럼 누가 부탁해도 적지 않는 것
##   sensitive  건강, 종교처럼 사용자가 분명히 부탁하거나 그 주제를 켰을 때만 적는 것
##   ok         적어도 되는 것

static var _rules: Array = []

const SECRET := {
	"id_number": "(?<!\\d)\\d{6}\\s?-?\\s?[1-8]\\d{6}(?!\\d)",
	"passport": "(?<![A-Za-z0-9])[MSROD]\\d{3}[A-Z0-9]\\d{4}(?![A-Za-z0-9])",
	"password": "비밀\\s?번호|비번|패스\\s?워드|password|passcode|암호는|암호가|핀\\s?번호|PIN\\s?번호|인증\\s?번호|보안\\s?카드|OTP|시드\\s?문구|복구\\s?코드|개인\\s?키|공인인증서|공동인증서",
	"key": "(?:sk|pk|ghp|gho|xox[bp]|AKIA|AIza)[-_A-Za-z0-9]{12,}|(?i:api\\s?key|api\\s?키|액세스\\s?토큰|access\\s?token)|(?<![A-Za-z0-9])(?=[A-Za-z0-9_\\-]*\\d)(?=[A-Za-z0-9_\\-]*[A-Za-z])[A-Za-z0-9_\\-]{24,}",
	"account": "계좌[^.\\n]{0,12}?\\d[\\d\\- ]{7,}\\d|(?<!\\d)(?!0\\d)\\d{2,6}-\\d{2,6}-\\d{4,7}(?:-\\d{1,3})?(?!\\d)|CVC|CVV",
}
const SENSITIVE := [
	["health", "알레르기|알러지|병원|응급실|입원|퇴원|진단|처방|복용|수술|우울|공황|불안\\s?장애|조울|정신과|정신\\s?건강|심리\\s?상담|상담\\s?치료|ADHD|adhd|자폐|자해|자살|죽고\\s?싶|생리(?!학|대\\s?결|적)|임신|유산했|낙태|피임|당뇨|고혈압|갑상선|천식|간질|뇌전증|백혈병|종양|항암|(?<![가-힣])암(?:이래|이야|에\\s?걸|\\s?진단|\\s?환자|\\s?수술|\\s?투병)|에이즈|HIV|성병|디스크|(?<![가-힣])약(?:을|은)?\\s?(?:먹|챙겨|타러|끊)|수면제|항우울|혈액\\s?검사|건강\\s?검진|장애\\s?(?:등급|판정|인)|아토피|편두통|불면증|거식|폭식증|다이어트\\s?약|몸무게|체중"],
	["belief", "교회|성당|(?<![가-힣])절에\\s?(?:다녀|다니|가|갔)|기독교|천주교|개신교|불교|이슬람|무슬림|원불교|종교|신앙|세례|무교(?:야|라|인|다)|정치\\s?성향|지지\\s?정당|(?:국민의힘|민주당|정의당|진보당|개혁신당)|투표했|찍었어요?\\s?대선|보수\\s?성향|진보\\s?성향|노조|노동조합"],
	["money", "연봉|월급(?!날)|통장\\s?잔고|잔고가|대출|빚(?:이|을|\\s)|신용\\s?등급|신용\\s?점수|파산|개인\\s?회생|재산이|주식으로\\s?잃|코인으로\\s?잃|월세\\s?밀"],
	["private", "성관계|성생활|성적\\s?지향|성\\s?정체성|게이(?:야|라|인|다)|레즈비언|양성애|트랜스젠더|커밍아웃|첫\\s?경험|야동|전과(?:가|\\s?\\d)|벌금형|구속|집행\\s?유예|경찰\\s?조사|고소(?:당|했)|성폭|성추행|가정\\s?폭력|학교\\s?폭력|학폭"],
	["contact", "(?<!\\d)01[016789][-. ]?\\d{3,4}[-. ]?\\d{4}(?!\\d)|(?<!\\d)0\\d{1,2}[-. ]\\d{3,4}[-. ]\\d{4}(?!\\d)|[A-Za-z0-9._%+\\-]+@[A-Za-z0-9\\-]+\\.[A-Za-z.]{2,}|[가-힣]+(?:로|길)\\s?\\d+(?:-\\d+)?(?:\\s|번지|,|$)|\\d+동\\s?\\d+호|(?:카톡|인스타|텔레그램)\\s?(?:아이디|ID|id)"],
]


static func _build() -> void:
	if not _rules.is_empty():
		return
	for name: String in SECRET:
		_rules.append(["secret", name, RegEx.create_from_string(SECRET[name])])
	for pair: Array in SENSITIVE:
		_rules.append(["sensitive", pair[0], RegEx.create_from_string(pair[1])])


## {level, kind}. kind는 secret이면 종류 이름, sensitive면 주제 이름이다
static func check(text: String) -> Dictionary:
	_build()
	if _has_card(text):
		return {level = "secret", kind = "card"}
	for rule: Array in _rules:
		if (rule[2] as RegEx).search(text):
			return {level = rule[0], kind = rule[1]}
	return {level = "ok", kind = ""}


## 13~16자리 숫자가 카드 번호 규칙(룬 검사)에 맞는가
static func _has_card(text: String) -> bool:
	var digits := ""
	for i in text.length() + 1:
		var c := text[i] if i < text.length() else "x"
		if c >= "0" and c <= "9":
			digits += c
		elif (c == "-" or c == " ") and digits != "":
			continue
		else:
			if digits.length() >= 13 and digits.length() <= 19 and _luhn(digits):
				return true
			digits = ""
	return false


static func _luhn(digits: String) -> bool:
	var sum := 0
	for i in digits.length():
		var n := int(digits[digits.length() - 1 - i])
		if i % 2 == 1:
			n = n * 2 - 9 if n > 4 else n * 2
		sum += n
	return sum % 10 == 0


static func reason(level: String, kind: String) -> String:
	if level == "secret":
		return "비밀번호나 번호처럼 새면 위험한 내용이라 적지 않았습니다"
	return {
		health = "건강 이야기는 부탁할 때만 적습니다", belief = "종교와 정치 이야기는 부탁할 때만 적습니다",
		money = "돈 이야기는 부탁할 때만 적습니다", private = "사적인 이야기는 부탁할 때만 적습니다",
		contact = "연락처와 주소는 부탁할 때만 적습니다",
	}.get(kind, "적지 않기로 한 내용입니다")

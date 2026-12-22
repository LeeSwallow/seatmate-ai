extends RefCounted
## 형태소 분석기 없이 한국어를 다룬다. 조사와 어미를 떼어 줄기를 얻고, 글자 두 개씩(2-gram) 견주어 닮은 정도를 본다.

const Words := preload("../data/words.json") # 본 앱을 묶을 때도 함께 들어가도록 자원으로 부른다

const JOSA := ["에서부터", "으로부터", "이라고는", "에서는", "에서도", "에게서", "한테서", "까지는", "부터는", "이라고", "이라는", "이라서", "이라도", "으로는", "으로도", "에서", "에게", "한테", "께서", "으로", "까지", "부터", "마다", "보다", "처럼", "만큼", "이랑", "하고", "이나", "이란", "라고", "라는", "라서", "라도", "조차", "밖에", "에는", "에도", "이야", "이고", "인데", "이면", "이요", "입니다", "이에요", "예요", "이다", "은", "는", "이", "가", "을", "를", "에", "의", "와", "과", "도", "로", "랑", "만", "야", "요"]
## 받침이 있는 말 뒤에만 오는 것과 없는 말 뒤에만 오는 것
const AFTER_CLOSED := ["은", "이", "을", "과", "으로", "이랑", "이나", "이라고", "이라는", "이야", "이고", "이면", "이에요"]
const AFTER_OPEN := ["는", "가", "를", "와", "랑", "라고", "라는", "예요"]
const ENDINGS := ["었었어", "았었어", "하겠습니다", "했었어", "하려고", "했다고", "한다고", "했는데", "하는데", "했더니", "했대", "한대", "했어요", "했거든", "하거든", "했지", "하지", "했어", "했다", "한다", "하고", "하면", "해서", "해야", "해요", "하는", "하기", "했던", "할까", "하자", "하네", "하니", "했네", "했음", "해",
	"었는데", "았는데", "었거든", "았거든", "었어요", "았어요", "었다고", "았다고", "었대", "았대", "었다", "았다", "었어", "았어", "었지", "았지", "었던", "았던", "었네", "았네",
	"는데", "은데", "거든", "는다", "더라", "네요", "어요", "아요", "으면", "으려고", "려고", "으니까", "니까", "어서", "아서", "고는", "지만", "지는", "기로", "다고", "다는", "대요", "었", "았", "는", "은", "을", "던", "어", "아", "고", "지", "기", "네", "다", "면", "니", "자", "며", "게"]

static var _data: Dictionary = {}
static var _stop: Dictionary = {}
static var _concept: Dictionary = {} # 줄기 → [[묶음 번호, 넓은 말인가]]
static var _split: RegEx
static var _stem_cache: Dictionary = {}


static func data() -> Dictionary:
	if _data.is_empty():
		_data = Words.data if Words.data is Dictionary else {"stop": [], "concepts": [], "plan_nouns": [], "people": [], "pets": []}
		for w: String in _data.stop:
			_stop[w] = true
		for i: int in _data.concepts.size():
			for kind: String in ["ask", "words"]:
				for w: String in _data.concepts[i][kind]:
					for s: String in [w.to_lower(), stem(w.to_lower())]:
						var list: Array = _concept.get_or_add(s, [])
						if not list.any(func(x: Array) -> bool: return x[0] == i):
							list.append([i, kind == "ask"])
	return _data


static func release() -> void:
	_data = {}
	_stop = {}
	_concept = {}
	_stem_cache = {}
	_split = null


static func norm(text: String) -> String:
	return " ".join(text.strip_edges().to_lower().split(" ", false)).trim_suffix(".").trim_suffix("!")


static func words(text: String) -> PackedStringArray:
	if not _split:
		_split = RegEx.create_from_string("[가-힣]+|[A-Za-z]+|[0-9]+")
	var out := PackedStringArray()
	for m in _split.search_all(text.to_lower()):
		out.append(m.get_string())
	return out


static func is_hangul(text: String) -> bool:
	var c := text.unicode_at(text.length() - 1) if text != "" else 0
	return c >= 0xAC00 and c <= 0xD7A3


## 마지막 글자에 받침이 있는가
static func closed(word: String) -> bool:
	return is_hangul(word) and (word.unicode_at(word.length() - 1) - 0xAC00) % 28 != 0


static func josa(word: String, pair: String) -> String:
	var two := pair.split("/")
	var last := word.unicode_at(word.length() - 1) if word != "" else 0
	var shut := closed(word)
	if last >= 48 and last <= 57:
		shut = String.chr(last) in "013678"
	if pair == "으로/로" and is_hangul(word) and (last - 0xAC00) % 28 == 8:
		return word + "로"
	return word + (two[0] if shut else two[1])


## 조사나 어미를 한 번 떼어 낸 줄기. 떼면 뜻이 사라질 만큼 짧아지면 그대로 둔다
static func stem(word: String) -> String:
	if _stem_cache.has(word):
		return _stem_cache[word]
	var out := _strip(word)
	if _stem_cache.size() > 20000:
		_stem_cache.clear()
	_stem_cache[word] = out
	return out


static func _strip(word: String) -> String:
	if word.length() < 2 or not is_hangul(word):
		return word
	for tail: String in JOSA:
		if not word.ends_with(tail):
			continue
		var head := word.left(word.length() - tail.length())
		if head.length() == 0:
			continue
		if head.length() == 1 and not (tail in ["을", "를", "은", "는", "에서", "까지", "부터", "하고", "이랑", "으로", "이야", "이에요", "예요"]):
			continue
		if (tail in AFTER_CLOSED and not closed(head)) or (tail in AFTER_OPEN and closed(head)):
			continue
		return head
	for tail: String in ENDINGS:
		if word.ends_with(tail) and word.length() > tail.length():
			return word.left(word.length() - tail.length())
	return word


static func is_stop(word: String) -> bool:
	data()
	return _stop.has(word) or _stop.has(stem(word))


## 찾을 때 쓸 낱말 줄기. 뜻이 옅은 말은 뺀다
static func keys(text: String) -> PackedStringArray:
	data()
	var out := PackedStringArray()
	for w in words(text):
		var s := stem(w)
		if _stop.has(w) or _stop.has(s) or (w.length() == 1 and not is_hangul(w)):
			continue
		if not out.has(s):
			out.append(s)
	return out


static func grams(word: String) -> PackedStringArray:
	var out := PackedStringArray()
	if word.length() < 2:
		out.append(word)
		return out
	for i in word.length() - 1:
		out.append(word.substr(i, 2))
	return out


## 뜻이 이어지는 묶음. '좋아하는', '먹을'처럼 줄기가 조금 달라도 앞부분이 같으면 같은 말로 본다
static func concepts(key: String) -> Array:
	data()
	if _concept.has(key):
		return _concept[key]
	for n in [3, 2]:
		if key.length() > n and key.length() <= n + 2 and _concept.has(key.left(n)):
			return _concept[key.left(n)]
	return []


## 두 낱말이 얼마나 같은가. 1이면 같은 줄기, 0이면 남이다
static func word_match(a: String, b: String) -> float:
	if a == b:
		return 1.0
	var short_one := a if a.length() <= b.length() else b
	var long_one := b if a.length() <= b.length() else a
	if short_one.length() >= 2 and long_one.contains(short_one):
		return 0.9 if long_one.begins_with(short_one) or long_one.ends_with(short_one) else 0.7
	if short_one.length() >= 2:
		var ga := grams(a)
		var gb := grams(b)
		var hit := 0
		for g in ga:
			if gb.has(g):
				hit += 1
		var dice := 2.0 * hit / (ga.size() + gb.size())
		if dice >= 0.5:
			return dice * 0.75
	elif short_one.length() == 1 and long_one.length() == 2 and long_one.begins_with(short_one) and is_hangul(short_one):
		return 0.45
	return 0.0


## 두 문장이 닮은 정도(0~1). 글자 2-gram의 겹침
static func similar(a: String, b: String) -> float:
	var ga := _bag(a)
	var gb := _bag(b)
	if ga.is_empty() or gb.is_empty():
		return 0.0
	var both := 0
	for g: String in ga:
		if gb.has(g):
			both += 1
	return float(both) / float(ga.size() + gb.size() - both)


## a의 줄기 가운데 b에도 있는 비율. 모델이 적은 기억이 실제로 들은 말에서 나왔는지 볼 때 쓴다
static func covered(a: String, b: String) -> float:
	var ka := keys(a)
	if ka.is_empty():
		return 0.0
	var kb := keys(b)
	var sum := 0.0
	for x in ka:
		var best := 0.0
		for y in kb:
			best = maxf(best, word_match(x, y))
		sum += best
	return sum / ka.size()


static func _bag(text: String) -> Dictionary:
	var out := {}
	for w in words(text):
		for g in grams(stem(w)):
			out[g] = true
	return out


## 아니라는 뜻이 들어 있는가. '커피 좋아해'와 '커피 이제 안 마셔'를 가른다
static func negative(text: String) -> bool:
	var line := " " + text.strip_edges().trim_prefix("아니 ") + " "
	for w: String in [" 안 ", " 못 ", "않", "싫", "끊", "그만", "없", "아니야", "아니다", "아닌", "아니라", "별로", "질렸", "취소", "못하", "포기", "관뒀", "접었"]:
		if line.contains(w):
			return true
	return false


## 토큰 수 어림. 진짜 세는 함수가 없을 때 쓰며, 모자라게 세지 않도록 넉넉하게 잡는다(docs/modules/memory.md의 보정 결과)
static func tokens(text: String) -> int:
	var sum := 0.0
	for i in text.length():
		var c := text.unicode_at(i)
		if c >= 0xAC00 and c <= 0xD7A3:
			sum += 0.72
		elif c >= 48 and c <= 57:
			sum += 1.0
		elif (c >= 65 and c <= 90) or (c >= 97 and c <= 122):
			sum += 0.35
		elif c == 32:
			sum += 0.12
		else:
			sum += 0.9
	return ceili(sum)

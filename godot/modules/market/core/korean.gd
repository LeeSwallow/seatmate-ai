extends RefCounted
## 한국어 찾기. "ㅅㅌ"로 산타를, 아직 덜 친 "산탘"으로 산타 코트를 찾는다.

const CHO := "ㄱㄲㄴㄷㄸㄹㅁㅂㅃㅅㅆㅇㅈㅉㅊㅋㅌㅍㅎ"
const JONG := ["", "ㄱ", "ㄲ", "ㄱㅅ", "ㄴ", "ㄴㅈ", "ㄴㅎ", "ㄷ", "ㄹ", "ㄹㄱ", "ㄹㅁ", "ㄹㅂ", "ㄹㅅ", "ㄹㅌ", "ㄹㅍ", "ㄹㅎ", "ㅁ", "ㅂ", "ㅂㅅ", "ㅅ", "ㅆ", "ㅇ", "ㅈ", "ㅊ", "ㅋ", "ㅌ", "ㅍ", "ㅎ"]
const FIRST := 0xAC00
const LAST := 0xD7A3


## 띄어쓰기와 대소문자, 흔한 부호를 지운다
static func plain(text: String) -> String:
	var out := ""
	for c in text.to_lower():
		if not c in " \t\n-_·.,/()[]'\"":
			out += c
	return out


## 찾는 말이 들어 있는 자리. 없으면 -1. 둘 다 plain을 지난 글이어야 한다.
static func find(text: String, want: String) -> int:
	if want == "":
		return 0
	var ways := [want]
	var tail := _loosen(want)
	if tail != "":
		ways.append(tail)
	for way: String in ways:
		for at in text.length() - way.length() + 1:
			var ok := true
			for i in way.length():
				if not _same(text.unicode_at(at + i), way.unicode_at(i), i == way.length() - 1):
					ok = false
					break
			if ok:
				return at
	return -1


# want의 글자가 text의 글자와 맞는가. 첫소리만 적었거나 마지막 글자를 덜 쳤으면 그만큼만 본다
static func _same(have: int, want: int, last: bool) -> bool:
	if have == want:
		return true
	if have < FIRST or have > LAST:
		return false
	var h := have - FIRST
	var cho := CHO.find(String.chr(want))
	if cho >= 0:
		return h / 588 == cho
	if last and want >= FIRST and want <= LAST:
		var w := want - FIRST
		if w % 28 == 0:
			return h - h % 28 == w
	return false


# "산탘" → "산타ㅋ". 치는 도중에는 다음 글자의 첫소리가 받침으로 붙어 있다
static func _loosen(want: String) -> String:
	var c := want.unicode_at(want.length() - 1)
	if c < FIRST or c > LAST:
		return ""
	var i := c - FIRST
	var jong: String = JONG[i % 28]
	if jong == "":
		return ""
	var body := want.left(-1)
	if jong.length() == 2: # 겹받침은 뒤쪽만 넘어간다
		return body + String.chr(FIRST + i - i % 28 + JONG.find(jong[0])) + jong[1]
	return body + String.chr(FIRST + i - i % 28) + jong


## 받침이 있으면 true. 조사를 고를 때 쓴다
static func has_final(text: String) -> bool:
	if text == "":
		return false
	var c := text.unicode_at(text.length() - 1)
	if c >= FIRST and c <= LAST:
		return (c - FIRST) % 28 != 0
	return String.chr(c) in "013678lmnrLMNR"


## with("산타 코트", "을", "를") → "산타 코트를"
static func with(text: String, closed: String, open: String) -> String:
	return text + (closed if has_final(text) else open)

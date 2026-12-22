extends RefCounted
## 웹 버전(Study-Companion)의 data/companion.json에서 하린이 기억하던 것만 읽는다. 파일은 고치지 않는다.
## 일지는 사용자만 보는 글이고 대화 기록은 대화 모듈의 것이라 읽지 않는다.

const When := preload("when.gd")
const Korean := preload("korean.gd")
const Item := preload("item.gd")
const Capture := preload("capture.gd")
const Clause := preload("clause.gd")
const Privacy := preload("privacy.gd")


static func load_file(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file:
		return null
	return JSON.parse_string(file.get_as_text())


## 기억 후보의 목록. raw는 {rev, data} 또는 그 안의 data
static func read(raw: Variant, scopes: Dictionary, now: float) -> Array:
	var out: Array = []
	if not (raw is Dictionary):
		return out
	var data: Dictionary = raw.data if raw.get("data") is Dictionary else raw
	var here: String = str(data.get("place", "office"))
	if not (here in ["office", "campus"]):
		here = "office"
	_take(data.get("memories"), here, scopes, now, out)
	if data.get("parked") is Dictionary:
		for place: String in ["office", "campus"]:
			if place != here and data.parked.get(place) is Dictionary:
				_take(data.parked[place].get("memories"), place, scopes, now, out)
	return out


static func _take(list: Variant, place: String, scopes: Dictionary, now: float, out: Array) -> void:
	if not (list is Array):
		return
	for one: Variant in list:
		# 아주 예전에는 글만 저장했다
		var text := Item.tidy(one if one is String else str(one.get("text", "")) if one is Dictionary else "")
		if text == "":
			continue
		var at := float(one.get("at", 0)) / 1000.0 if one is Dictionary and (one.get("at") is float or one.get("at") is int) else 0.0
		var id: String = str(one.get("id", "")) if one is Dictionary else text.sha256_text().left(10)
		var day := When.day_of(at) if at > 0 else ""
		var c := {kind = "fact", text = text, importance = 0.55, confidence = 0.75}
		if day != "":
			# "금요일에 시험이 있다"의 금요일은 그 말을 들은 날부터 센다
			var got := Clause.read(text.trim_suffix("."), day)
			if not got.is_empty():
				c = got[0]
				c.said = false
				if c.get("op", "") != "new":
					c.erase("op")
			c.text = Item.tidy(When.absolute(text, day))
		else:
			c.confidence = 0.5 if not When.find(text, When.day_of(now)).is_empty() else 0.65 # 언제 들었는지 몰라 날짜를 알 수 없다
		c.merge({at = int(at), day = day, last_seen = int(at), place = place, scope = str(scopes.get(place, "harin")), asked = bool(one.get("asked", false)) if one is Dictionary else false, source = {type = "web", ref = "web:%s:%s" % [place, id], turn = ""}}, true)
		c.topic = Capture.topic_of(c.text, c.get("attr", ""))
		out.append(c)

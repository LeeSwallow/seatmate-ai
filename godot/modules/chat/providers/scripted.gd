extends "provider.gd"
## AI 없이 미리 적어 둔 대사로 대답한다. 인터넷도 돈도 들지 않고, 다른 방법이 실패했을 때도 이것이 대신한다.

static var _rules: Array = [] # [종류, RegEx]
static var _crisis: RegEx
static var _name: RegEx
var _last := ""


static func _read() -> void:
	if _crisis:
		return
	var data := Words.table("scripted")
	_crisis = RegEx.create_from_string(data.crisis)
	_name = RegEx.create_from_string("^(서하린|하린)\\s*(씨|아|님)?\\s*[,!~]*\\s+")
	for one: Array in data.kinds:
		_rules.append([one[0], RegEx.create_from_string(one[1])])


## 스스로를 해치고 싶다는 말인가. 어떤 방법으로 대화하든 가장 먼저 본다
static func is_crisis(text: String) -> bool:
	_read()
	return _crisis.search(text) != null


static func kind_of(text: String) -> String:
	if is_crisis(text):
		return "crisis"
	var said := text.strip_edges()
	var bare := _name.sub(said, "") # "하린 씨, 안녕하세요"처럼 부르는 말을 떼고도 본다
	for rule: Array in _rules:
		if rule[1].search(said) or rule[1].search(bare):
			return rule[0]
	return "chat"


func reply(turns: Array, _state: String) -> Dictionary:
	var kind := kind_of(turns[-1].text)
	var lines: Dictionary = Words.table("scripted").lines
	var place: String = options.get("place", "campus")
	var from: Dictionary = lines.get(place, lines.campus)
	if place == "office" and int(options.get("level", 1)) >= 3 and lines.office_close.has(kind):
		from = lines.office_close
	var choices: Array = from[kind]
	var fresh := choices.filter(func(l: Array) -> bool: return l[1] != _last)
	var line: Array = (fresh if fresh else choices).pick_random()
	_last = line[1]
	return {
		ok = true, safety = "crisis" if kind == "crisis" else "ok",
		beats = [{ text = line[1], emotion = line[0], motion = line[2] if line.size() > 2 and line[2] is String else "none" }],
	}

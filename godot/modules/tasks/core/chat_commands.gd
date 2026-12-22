extends RefCounted
## 대화창에 적은 또렷한 부탁을 할 일 명령으로 바꾼다. 웹 버전 shared/commands.ts의 할 일 부분을 옮겼다.
## 문장 전체가 맞을 때만 알아듣고, 아니면 {}를 주어 대화로 넘긴다.
##   {type = "add", text, due, at, ...} | {type = "move", id, due, at} | {type = "done", id} | {type = "list", due}

const When := preload("korean_when.gd")

const PLEASE := "(?:해|해요|해\\s*줘|해\\s*줘요|해\\s*주세요|해\\s*줄래요?|해\\s*놔|해\\s*둬)"
const ADD := "^(?:(?:오늘\\s*)?할\\s*일(?:에|로)?\\s+)?[\"'“]?(.+?)[\"'”]?(?:을|를)?\\s*(?:할\\s*일(?:에|로)\\s*)?(?:추가|등록)\\s*" + PLEASE + "$"
const DONE := "^[\"'“]?(.+?)[\"'”]?(?:을|를|은|는)?\\s*(?:다\\s*)?(?:끝냈어|끝났어|했어|완료했어|완료)요?$"
const MOVE := "\\s(?:미뤄|옮겨|바꿔|미룰래|변경\\s*해)\\s*(?:줘|줘요|주세요|줄래요?)?$"
const LIST := "^(?:(오늘|내일|모레|이번\\s*주)\\s*)?(?:(?:나|내|제)\\s*)?(?:할\\s*일|일정|뭐|뭘|일)(?:이|은|는|을)?\\s*(?:뭐|뭐가|얼마나|몇\\s*개|좀|더)?\\s*(?:남았(?:어|지|나)|남았더라|있(?:어|지|나|더라)|해야\\s*(?:해|하지|돼|되지)|알려\\s*줘|보여\\s*줘|읽어\\s*줘)(?:요|주세요)?$"


static func parse(input: String, tasks: Array, now: int) -> Dictionary:
	var said := input.strip_edges().rstrip(".!?~").strip_edges()
	var asked := RegEx.create_from_string(LIST).search(said)
	if asked:
		var due: String = When.parse(asked.get_string(1), now).due if asked.get_string(1) != "" else ""
		return {type = "list", due = due} if due != "" else {type = "list"}
	if input.contains("?"):
		return {}
	var add := RegEx.create_from_string(ADD).search(said)
	if add:
		var got := When.parse(add.get_string(1), now)
		if got.text == "":
			return {}
		got.type = "add"
		got.text = got.text.substr(0, 60)
		return got
	var move := RegEx.create_from_string(MOVE)
	if move.search(said):
		# 할 일 이름과 날짜의 경계는 목록에 있는 이름으로 찾는다
		var words := move.sub(said, "").split(" ", false)
		for i in range(1, words.size()):
			var got := When.parse(" ".join(words.slice(i)), now)
			if got.due == "" or got.text != "":
				continue
			var name := " ".join(words.slice(0, i))
			for tail in ["을", "를", "은", "는"]:
				name = name.trim_suffix(tail)
			var found := find(name, tasks)
			if not found.is_empty():
				return {type = "move", id = found.id, due = got.due, at = got.at} if got.at != "" else {type = "move", id = found.id, due = got.due}
		return {}
	var done := RegEx.create_from_string(DONE).search(said)
	if done:
		var found := find(done.get_string(1), tasks)
		if not found.is_empty():
			return {type = "done", id = found.id}
	return {}


## 하나로 좁혀질 때만 고른다
static func find(name: String, tasks: Array) -> Dictionary:
	var want := _squash(name)
	if want.length() < 2:
		return {}
	var found := tasks.filter(func(t: Dictionary) -> bool:
		if t.get("done") != null:
			return false
		var has := _squash(t.text)
		return has.contains(want) or want.contains(has))
	return found[0] if found.size() == 1 else {}


static func _squash(text: String) -> String:
	return RegEx.create_from_string("[\\s\"'“”.,!~]").sub(text, "", true).to_lower()

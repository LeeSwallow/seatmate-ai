extends RefCounted
## 인물 목록. people/<id>/manifest.json만 읽는다. 모델은 부를 때까지 건드리지 않는다.
## 폴더를 넣으면 저절로 나타난다. user://cast/<id>/에 넣은 것도 같은 규칙으로 읽는다.

const AGE_MIN := 22
const NEED := {
	id = TYPE_STRING, name = TYPE_STRING, age = TYPE_FLOAT, original = TYPE_BOOL, role = TYPE_STRING, places = TYPE_ARRAY,
	model = TYPE_DICTIONARY, personality = TYPE_DICTIONARY, speech = TYPE_DICTIONARY, relationship = TYPE_DICTIONARY,
	voice = TYPE_STRING, outfits = TYPE_DICTIONARY, motion = TYPE_DICTIONARY, eyes = TYPE_DICTIONARY,
	license = TYPE_DICTIONARY, credits = TYPE_ARRAY,
}
const LIMITS := { # 몸짓 값이 이 밖이면 사람처럼 보이지 않는다
	tempo = [0.5, 1.6], amplitude = [0.3, 1.6], breath = [0.0, 2.0], sway = [0.0, 2.0], lean = [-0.15, 0.2], tilt = [-0.15, 0.15], nod = [-0.15, 0.15], mouth = [0.5, 1.4],
}

var people: Dictionary[String, Dictionary] = {}
var problems: Array[Dictionary] = [] # { id, what }
var assets := ""
var _postures: Dictionary


func open(home: String, user_dir := "user://cast") -> void:
	people.clear()
	problems.clear()
	var info := read(home + "/module.json")
	assets = String(info.get("assets", "res://assets/cast"))
	_postures = read(home + "/data/postures.json")
	_scan(home + "/people", false)
	if user_dir != "" and DirAccess.dir_exists_absolute(user_dir):
		_scan(user_dir, true)


static func read(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK or not json.data is Dictionary:
		return {}
	return json.data


func _scan(folder: String, mine: bool) -> void:
	for d in DirAccess.get_directories_at(folder):
		if d.begins_with("_") or d.begins_with("."): # _template처럼 밑줄로 시작하면 건너뛴다
			continue
		var at := folder.path_join(d)
		var m := read(at + "/manifest.json")
		if m.is_empty():
			problems.append({ id = d, what = "manifest.json이 없거나 읽을 수 없다" })
			continue
		var wrong := check(m, _postures)
		if m.get("id", "") != d:
			wrong.append("폴더 이름(%s)과 id(%s)가 다르다" % [d, m.get("id", "")])
		if people.has(d):
			wrong.append("같은 id의 인물이 이미 있다")
		if not wrong.is_empty():
			for w in wrong:
				problems.append({ id = d, what = w })
			continue
		m.folder = at
		m.mine = mine
		var fit := read(at + "/fit.json")
		if not fit.is_empty():
			m.fit = fit
		people[d] = m


## 목록 파일이 규칙에 맞는지 본다. 맞으면 빈 목록을 돌려준다
static func check(m: Dictionary, postures := {}) -> Array[String]:
	var out: Array[String] = []
	for k: String in NEED:
		if not m.has(k):
			out.append("%s가 없다" % k)
		elif typeof(m[k]) != NEED[k]:
			out.append("%s의 꼴이 다르다" % k)
	if not out.is_empty():
		return out
	if not RegEx.create_from_string("^[a-z][a-z0-9_]{1,31}$").search(m.id):
		out.append("id는 영어 소문자, 숫자, 밑줄로 짓는다")
	if float(m.age) < AGE_MIN:
		out.append("나이는 %d살 이상이어야 한다" % AGE_MIN)
	if not m.original:
		out.append("실제 인물이나 남의 캐릭터를 본뜬 인물은 넣지 않는다")
	if String(m.model.get("lod0", "")) == "":
		out.append("model.lod0가 없다")
	for k: String in ["commercial", "modify", "redistribute"]:
		if m.license.get(k) != true:
			out.append("license.%s가 참이 아니면 앱에 넣을 수 없다" % k)
	if String(m.license.get("name", "")) == "" or (m.credits as Array).is_empty():
		out.append("이용 조건의 이름과 만든 이를 적는다")
	var allowed: Variant = m.outfits.get("allowed")
	if not allowed is Array or (allowed as Array).is_empty():
		out.append("outfits.allowed가 비었다")
	elif not m.outfits.get("default", "") in allowed:
		out.append("outfits.default는 allowed 가운데 하나여야 한다")
	for k: String in LIMITS:
		if m.motion.has(k) and (float(m.motion[k]) < LIMITS[k][0] or float(m.motion[k]) > LIMITS[k][1]):
			out.append("motion.%s는 %s~%s 사이여야 한다" % [k, LIMITS[k][0], LIMITS[k][1]])
	for need: String in ["to_user", "rules", "examples"]:
		if not m.speech.has(need):
			out.append("speech.%s가 없다" % need)
	var states: Array = m.relationship.get("states", [])
	if states.is_empty() or states.filter(func(s: Dictionary) -> bool: return s.get("id") == m.relationship.get("start")).is_empty():
		out.append("relationship.start는 states 가운데 하나여야 한다")
	if not postures.is_empty():
		for p: String in m.motion.get("postures", []):
			if not postures.postures.has(p):
				out.append("모르는 자세: %s" % p)
		for g: String in m.motion.get("gestures", []):
			if not postures.gestures.has(g):
				out.append("모르는 몸짓: %s" % g)
	return out


func find(id: String) -> Dictionary:
	return people.get(id, {})


func ids() -> Array[String]:
	var out: Array[String] = []
	out.assign(people.keys())
	out.sort()
	return out


## 어느 곳에 나오는 사람들인가
func at_place(place: String) -> Array[String]:
	return ids().filter(func(i: String) -> bool: return place in people[i].places)


## lod: 0 가까이, 1 멀리. 멀리 쓸 모델이 없으면 가까이 쓰는 것을 준다
func model_path(id: String, lod := 0) -> String:
	var m := find(id)
	if m.is_empty():
		return ""
	var file := String(m.model.get("lod%d" % lod, m.model.lod0))
	if file.begins_with("res://") or file.begins_with("user://"):
		return file
	return (m.folder if m.mine else assets).path_join(file)

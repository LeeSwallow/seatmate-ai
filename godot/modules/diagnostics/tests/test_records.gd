extends RefCounted
## 엔진 오류 받기, 기록 파일, 문제 모음.

const Kit := preload("kit.gd")
const LogBook := preload("../core/log_book.gd")
const ProblemBook := preload("../core/problem_book.gd")
const ServiceHost := preload("../core/service_host.gd")
const Privacy := preload("../core/privacy.gd")
const Wording := preload("../core/wording.gd")

var kit: Kit


## 문서가 있는 godot/ 폴더. 본 앱의 프로젝트가 바로 그 폴더이고, 옛 시험 프로젝트는 modules/diagnostics/dev에 있다.
func _root() -> String:
	var here := ProjectSettings.globalize_path("res://")
	return here if DirAccess.dir_exists_absolute(here.path_join("docs")) else here.path_join("../../..").simplify_path()


func _boom_key() -> Variant:
	var d := {}
	return d["우울한 날"]


func _boom_null() -> void:
	var n: Node = null
	n.queue_free()


func test_engine_errors() -> void:
	var diag := kit.start()
	for i in 100:
		_boom_null() # 매 프레임 나는 오류
	_boom_key()
	push_error("일기 저장 실패: hunter2")
	push_error("[NOTE.PAGE_LOST] 우울한 날 쪽이 없습니다")
	load("res://modules/character/missing.png")
	ResourceLoader.load_threaded_request("res://modules/market/gone.tscn")
	var thread := Thread.new()
	thread.start(func() -> void: push_error("다른 스레드 chocolate"))
	thread.wait_to_finish()
	await kit.until(func() -> bool: return ResourceLoader.load_threaded_get_status("res://modules/market/gone.tscn") != ResourceLoader.THREAD_LOAD_IN_PROGRESS, 5)
	ResourceLoader.load_threaded_get("res://modules/market/gone.tscn")
	diag._drain()
	var nulls: Dictionary = diag.book.problems.values().filter(func(p: Dictionary) -> bool: return str(p.where).ends_with("_boom_null"))[0]
	kit.ok("같은 오류 100번이 하나로 묶인다", nulls.count == 100, nulls)
	kit.ok("오류 난 자리가 남는다", nulls.where == "res://modules/diagnostics/tests/test_records.gd:_boom_null" and nulls.sample.line > 0, nulls)
	kit.ok("모듈 이름을 안다", nulls.module == "diagnostics")
	kit.ok("코드의 이름은 읽을 수 있다", str(nulls.text).contains("'queue_free'"), nulls.text)
	kit.ok("붙인 코드를 알아본다", "NOTE.PAGE_LOST" in kit.codes(diag), kit.codes(diag))
	var lost: Array = diag.book.problems.values().filter(func(p: Dictionary) -> bool: return p.code == "LOAD.FAILED")
	kit.ok("못 찾은 파일을 파일마다 하나로", lost.size() == 2, lost)
	kit.ok("파일이 있던 모듈로 적는다", lost.map(func(p: Dictionary) -> String: return p.module).all(func(m: String) -> bool: return m in ["character", "market"]), lost)
	await kit.stop(diag)
	kit.ok("새지 않는다", kit.leaks(kit.all_files(kit.here())).is_empty(), kit.leaks(kit.all_files(kit.here())))


func test_log_files() -> void:
	var book := LogBook.new()
	book.most_bytes = 2000
	book.most_files = 4
	book.open(kit.here(), "1.0.0", "20261222-1600-1")
	for i in 200:
		book.write(LogBook.Level.INFO, "app", "TEST.ROW", { count = i }, 1.8e9)
	book.write(LogBook.Level.DEBUG, "app", "TEST.HIDDEN", {}, 1.8e9)
	book.close()
	var files := book.files()
	kit.ok("파일 수를 넘기지 않는다", files.size() == 4, files)
	kit.ok("크기를 넘기지 않는다", Array(files).all(func(n: String) -> bool: return FileAccess.get_file_as_string(kit.here(n)).length() < 2300))
	var last := FileAccess.get_file_as_string(kit.here(files[-1]))
	kit.ok("마지막 줄이 남는다", last.contains("\"count\":199"), last.right(200))
	kit.ok("가벼운 것은 적지 않는다", not last.contains("TEST.HIDDEN"))
	var rows := Array(last.split("\n", false)).map(func(l: String) -> Variant: return JSON.parse_string(l))
	kit.ok("줄마다 JSON이다", rows.all(func(r: Variant) -> bool: return r is Dictionary and r.has_all(["t", "lv", "mod", "code", "v", "data"])))
	# 쓸 수 없는 곳: 폴더 자리에 파일이 있다
	kit.put(kit.here("blocked"), "x")
	var no := LogBook.new()
	no.open(kit.here("blocked/logs"), "1", "s")
	no.write(LogBook.Level.ERROR, "app", "TEST.ROW", {}, 1.8e9)
	kit.ok("파일에 못 써도 메모리에 남는다", no.broken and no.recent.size() == 1)


func _event(code: String, more: Dictionary = {}) -> Dictionary:
	var e := { code = code, module = "notes", level = 3, where = "res://modules/notes/a.gd:save", text = "", version = "1.0.0", data = {} }
	e.merge(more, true)
	return e


func test_problems() -> void:
	var book := ProblemBook.new()
	var a := book.report(_event("NOTE.X", { line = 10 }), 1000.0)
	var b := book.report(_event("NOTE.X", { line = 99, version = "1.0.1" }), 2000.0)
	var id: String = a.problem.id
	kit.ok("줄 번호가 달라도 같은 문제", id == b.problem.id and b.change == &"again" and b.problem.count == 2)
	kit.ok("처음과 마지막을 기억한다", b.problem.first_seen == 1000.0 and b.problem.last_seen == 2000.0 and b.problem.first_version == "1.0.0" and b.problem.last_version == "1.0.1")
	kit.ok("자리가 다르면 다른 문제", book.report(_event("NOTE.X", { where = "res://b.gd:load" }), 1.0).change == &"new")
	book.solve(id, "저장 폴더 권한을 고쳤다", "1.0.2", 3000.0)
	kit.ok("해결됨", book.problems[id].state == &"solved")
	kit.ok("예전 판에서 난 것은 다시 나타난 것이 아니다", book.report(_event("NOTE.X", { version = "1.0.1" }), 3500.0).change == &"again" and book.problems[id].state == &"solved")
	var again := book.report(_event("NOTE.X", { version = "1.0.10" }), 4000.0)
	kit.ok("고친 뒤에 또 나면 다시 나타남", again.change == &"back" and again.problem.state == &"back" and again.problem.back == 1)
	kit.ok("예전에 고친 방법을 꺼낸다", book.earlier_fix(id).get("note") == "저장 폴더 권한을 고쳤다" and book.earlier_fix(id).same)
	var near: String = book.report(_event("NOTE.X", { where = "res://modules/notes/c.gd:open" }), 5000.0).problem.id
	kit.ok("비슷한 문제의 방법도 꺼낸다", book.earlier_fix(near).get("note") == "저장 폴더 권한을 고쳤다" and not book.earlier_fix(near).same)
	kit.ok("다시 나타난 것이 맨 위", book.sorted()[0].id == id)
	# 저장했다가 읽기. 다음 판이 넣은 값도 그대로 있어야 한다
	var saved: Dictionary = JSON.parse_string(JSON.stringify(book.to_data()))
	saved.next_feature = { x = 1 }
	saved.problems[0].next_field = "keep"
	var other := ProblemBook.new()
	other.load_from(saved)
	var first: Dictionary = other.sorted()[0]
	kit.ok("저장하고 읽어도 같다", first.id == id and first.count == again.problem.count and first.state == &"back" and other.earlier_fix(id).same)
	kit.ok("모르는 값을 버리지 않는다", other.to_data().get("next_feature") != null and other.to_data().problems.any(func(p: Dictionary) -> bool: return p.get("next_field") == "keep"))
	other.load_from({ problems = [3, { id = "z", state = "이상함", fixes = null }, {}] })
	kit.ok("이상한 자료도 읽는다", other.problems.size() == 1 and other.problems.z.state == &"new" and other.problems.z.fixes == [])
	var many := ProblemBook.new()
	var keep: String = many.report(_event("OLD.FIXED"), 1.0).problem.id
	many.solve(keep, "방법", "1.0.0", 2.0)
	for i in 400:
		many.report(_event("NOTE.Y", { where = "res://%s.gd:f" % i }), 10.0 + i)
	kit.ok("300개를 넘지 않고 고친 방법은 남긴다", many.problems.size() == ProblemBook.MOST and many.problems.has(keep), many.problems.size())


func test_known_problems() -> void:
	var book := ProblemBook.new()
	book.known = [
		{ id = "k1", match = { code = "LOAD.FAILED", module = "market" }, title = "아는 문제", cause = "까닭", fix = "이렇게", source = "docs" },
		{ id = "k2", match = { code = "LLM.*" }, title = "고친 문제", fix = "새 판", state = "solved", solved_version = "2.0.0", source = "docs" },
	]
	var a := book.report(_event("LOAD.FAILED", { module = "market" }), 1.0)
	kit.ok("알려진 문제를 알아본다", a.change == &"known" and a.problem.title == "아는 문제" and book.earlier_fix(a.problem.id).by == "guide")
	kit.ok("다른 모듈은 새 문제", book.report(_event("LOAD.FAILED"), 1.0).change == &"new")
	kit.ok("고치기 전 판에서는 아는 문제", book.report(_event("LLM.EXITED", { version = "1.0.0" }), 1.0).problem.state == &"solved")
	kit.ok("고친 판에서 나면 다시 나타남", book.report(_event("LLM.PORT", { version = "2.0.0" }), 1.0).change == &"back")
	var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://modules/diagnostics/data/known_problems.json"))
	kit.ok("적어 둔 문제가 있다", file.problems.size() > 0, file.problems.size())
	for k: Dictionary in file.problems:
		var good: bool = k.has_all(["id", "match", "title", "cause", "fix", "source", "who"]) and k.who in ["user", "maker"] and k.cause and k.fix
		kit.ok("알려진 문제 %s의 칸" % k.get("id"), good and (k.title != "" or k.get("hint", false)) and (not k.match.is_empty() or k.title != ""))
		kit.ok("알려진 문제 %s의 문서가 있다" % k.get("id"), FileAccess.file_exists(_root().path_join(k.source)), k.source)
		if k.match.has("code"):
			kit.ok("알려진 문제 %s의 코드가 있다" % k.get("id"), Wording.Codes.data.codes.has(k.match.code), k.match.code)
	# 적어 둔 것이 진짜 서버의 말과 맞는지
	var signs: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://modules/diagnostics/data/services.json")).services
	for x: Array in [
		["llm", "llama_model_load: error loading model: done_getting_tensors: wrong number of tensors; expected 736, got 731", "no_model", "llm-raon-tensors"],
		["llm", "llama_model_load: error loading model: error loading model architecture: unknown model architecture: 'raon'", "no_model", "llm-old-program"],
		["llm", "gguf_init_from_file: failed to open GGUF file 'x.gguf'", "no_model", ""],
		["voice", "you have to install eunjeon. install it...", "no_program", "voice-korean-analyzer"],
	]:
		var sign := ServiceHost.sign_in(x[1], signs[x[0]].signs)
		var from_file := ProblemBook.new()
		from_file.known = file.problems
		var data := { service = x[0], reason = sign.get("reason", "") }
		if sign.has("kind"):
			data.kind = sign.kind
		var p: Dictionary = from_file.report(_event("%s.%s" % [x[0].to_upper(), x[2].to_upper()], { data = Privacy.fields(data) }), 1.0).problem
		kit.ok("서버의 말로 문제를 알아본다: %s" % (x[3] if x[3] else "모르는 까닭"), sign.get("reason") == x[2] and p.known_id == x[3], [sign, p.known_id])
	var tips := ProblemBook.new()
	tips.known = file.problems
	var tip := tips.report(_event("VOICE.MEMORY"), 1.0)
	kit.ok("그럴 수도 있는 까닭은 새 문제로 두고 도움말만 붙인다", tip.change == &"new" and tip.problem.title == "" and tips.earlier_fix(tip.problem.id).by == "hint")
	var plain := tips.report(_event("LLM.NO_MODEL"), 2.0)
	tips.report(_event("LLM.NO_MODEL", { data = { kind = "tensors" } }), 3.0)
	kit.ok("다른 문제에 적어 둔 방법을 권하지 않는다", tips.earlier_fix(plain.problem.id).is_empty(), tips.earlier_fix(plain.problem.id))
	var late: Dictionary = tips.report(_event("LLM.BAD_REPLY", { data = { reason = "too_slow" } }), 4.0).problem
	var odd: Dictionary = tips.report(_event("LLM.BAD_REPLY", { data = { reason = "not_json" } }), 4.0).problem
	kit.ok("까닭이 다르면 다른 문제다", late.id != odd.id and late.known_id == "llm-slow-reply" and odd.known_id == "", [late.known_id, odd.known_id])

extends RefCounted
## 알림, 상태 화면, 개발자 화면, 보고서, 켜기 전 점검 명령.

const Kit := preload("kit.gd")
const LogBook := preload("../core/log_book.gd")
const Wording := preload("../core/wording.gd")

var kit: Kit


func test_quiet_while_focusing() -> void:
	var diag := kit.start()
	var seen: Array = []
	diag.noticed.connect(func(n: Dictionary) -> void: seen.append(n))
	var bus: Object = diag._ctx.bus
	bus.publish(&"diagnostics.log", { level = "error", module = "app", code = "DISK.LOW" })
	kit.ok("평소에는 알린다", seen.size() == 1 and not seen[0].quiet and seen[0].title != "", seen)
	bus.publish(&"diagnostics.log", { level = "error", module = "app", code = "DISK.LOW" })
	kit.ok("같은 것을 되풀이해 알리지 않는다", seen.size() == 1)
	bus.publish(&"diagnostics.log", { level = "warn", module = "app", code = "PERF.HITCH" })
	kit.ok("작은 문제는 목록에만", seen.size() == 1)
	bus.publish(&"focus.started", { minutes = 25 })
	bus.publish(&"diagnostics.log", { level = "error", module = "llm", code = "LLM.EXITED" })
	bus.publish(&"diagnostics.log", { level = "error", module = "voice", code = "VOICE.EXITED" })
	kit.ok("집중 중에는 점만", seen.size() == 3 and seen.slice(1).all(func(n: Dictionary) -> bool: return n.get("dot", false)), seen)
	bus.publish(&"save.failed", { module = "notes" })
	kit.ok("저장 실패만 조용히 알린다", seen[3].get("quiet") == true and not seen[3].get("dot", false), seen[3])
	bus.publish(&"focus.finished", { minutes = 25 })
	kit.ok("끝나면 하나로 모아 알린다", seen.size() == 5 and str(seen[4].title).contains("2가지"), seen[4])
	await kit.stop(diag)


func test_report() -> void:
	var diag := kit.start()
	diag._ctx.bus.publish(&"diagnostics.log", { level = "error", module = "notes", code = "NOTE.SAVE", data = { title = "우울한 날", count = 3 } })
	diag.book.solve(kit.find(diag, "NOTE.SAVE").id, "chocolate 폴더를 옮겼다", "1.0.0", 1.0)
	var text: String = diag.make_report()
	kit.ok("보고서에 문제가 있다", text.contains("NOTE.SAVE") and text.contains("[컴퓨터]") and text.contains("[최근 기록]"))
	kit.ok("적은 메모는 빼고 알린다", not text.contains("chocolate") and text.contains("메모 1개는 뺐습니다"))
	kit.ok("원하면 메모도 넣는다", diag.make_report(true).contains("chocolate"))
	kit.ok("새지 않는다", kit.leaks(text).is_empty(), kit.leaks(text))
	var path: String = diag.save_report(text)
	kit.ok("파일로 저장한다", FileAccess.get_file_as_string(path) == text, path)
	await kit.stop(diag)


func test_screens() -> void:
	var diag := kit.start({ ui = true })
	for code: String in Wording.Codes.data.codes:
		diag.note(LogBook.Level.ERROR, "calendar", code, { service = "llm" })
	var list: Array = diag.book.sorted()
	diag.book.solve(list[0].id, "이렇게", "1.0.0", 1.0)
	diag.book.mark_known(list[1].id)
	diag._drain()
	var before := diag.book.problems.size()
	diag.open_center(list[2].id)
	await kit.tree.process_frame
	var center: Control = diag._center
	kit.ok("고른 문제가 열린다", center._picked == list[2].id)
	center._more = true
	for p: Dictionary in list:
		center._picked = p.id
		center._draw_all()
	center._show_report(true)
	center._run_checkup()
	center._show_body()
	diag.toggle_overlay()
	await kit.wait(0.4)
	var lines: Dictionary = diag._overlay.facts()
	kit.ok("개발자 화면의 글", str(lines["그래픽 메모리"]).contains("전체") and str(lines["최근 기록"]) != "", lines)
	diag.open_center()
	center.close()
	diag._drain()
	kit.ok("화면을 그리는 동안 오류가 없다", diag.book.problems.size() == before, kit.codes(diag).slice(before))
	await kit.stop(diag)


func test_plain_words() -> void:
	for code: String in Wording.Codes.data.codes:
		var words: Dictionary = Wording.Codes.data.codes[code]
		for key: String in ["title", "what", "works", "do"]:
			var text := str(words[key])
			kit.ok("쉬운 말(%s.%s)" % [code, key], text.length() > 3 and not ["API", "프로세스", "서버", "리소스", "예외", "null"].any(func(hard: String) -> bool: return text.contains(hard)), text)


func _check(args: PackedStringArray) -> Array:
	var out: Array = []
	var code := OS.execute(OS.get_executable_path(), PackedStringArray(["--headless", "--path", ProjectSettings.globalize_path("res://"), "-s", "res://modules/diagnostics/self_check.gd", "--", "--json"]) + args, out)
	for line in str(out[0]).split("\n"):
		if line.strip_edges().begins_with("{"):
			return [code, JSON.parse_string(line)]
	return [code, out[0]]


func test_self_check() -> void:
	var saves := kit.here("s")
	var good := _check([])
	kit.ok("괜찮으면 0", good[0] == 0 and good[1] is Dictionary and good[1].ok, good)
	kit.put(saves.path_join("tasks.json"), "{깨짐")
	kit.ok("저장 파일이 깨졌으면 1", _check(["--saves=" + saves])[0] == 1)
	kit.ok("점검은 파일을 고치지 않는다", FileAccess.get_file_as_string(saves.path_join("tasks.json")) == "{깨짐")
	kit.ok("필요한 서버가 없으면 1", _check(["--need=llm", "--llm=http://127.0.0.1:18611"])[0] == 1)
	kit.put(saves.path_join("tasks.json"), "{\"version\":1}")
	kit.ok("멀쩡하면 다시 0", _check(["--saves=" + saves])[0] == 0)

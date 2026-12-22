extends RefCounted
## 대화, 노트, 할 일, 기억, 계정 이름, 폴더 위치가 어디에도 남지 않는지.

const Kit := preload("kit.gd")
const Privacy := preload("../core/privacy.gd")

var kit: Kit


func test_messages() -> void:
	var same := "Resource file not found: res://missing.png (expected type: unknown)"
	var cases := {
		"Invalid access to property or key '우울한 날' on a base object of type 'Dictionary'.": "Invalid access to property or key '…' on a base object of type 'Dictionary'.",
		"Invalid access to property or key 'hunter2' on a base object of type 'Dictionary'.": "Invalid access to property or key '…' on a base object of type 'Dictionary'.",
		"Out of bounds get index '7' (on base: 'Array')": "Out of bounds get index '#' (on base: 'Array')",
		same: same,
	}
	for raw: String in cases:
		kit.ok("가린 글: " + raw.left(40), Privacy.message(raw) == cases[raw], Privacy.message(raw))
	kit.ok("코드에 있는 이름은 남는다", Privacy.message("Nonexistent function 'secretdiary' in base 'Nil'.", "\treturn d.secretdiary()").contains("'secretdiary'"))
	kit.ok("코드에 없는 이름은 가린다", not Privacy.message("Nonexistent function 'secretdiary' in base 'Nil'.", "\treturn d[key]").contains("secretdiary"))
	kit.ok("push_error의 글은 버린다", Privacy.engine("push_error", "hunter2 저장 실패", "").text == "")
	kit.ok("C++ 조건식은 남는다", Privacy.engine("open", "Condition \"err != OK\" is true. Returning: Ref<Resource>()", "Cannot open file 'C:/Users/kim/일기.txt'.").text.begins_with("Condition \"err != OK\" is true."))
	kit.ok("사용자 폴더는 확장자만", Privacy.path("user://notes/우울한 날.md") == "user://notes/….md", Privacy.path("user://notes/우울한 날.md"))
	kit.ok("집 폴더는 가린다", Privacy.path(OS.get_environment("USERPROFILE") + "\\일기.txt") == "<경로>")
	var once := Privacy.message("Cannot open file 'C:/Users/kim/a.txt' https://example.org/x")
	kit.ok("두 번 걸러도 같다", Privacy.message(once) == once, once)


func test_fields() -> void:
	var raw := {
		path = "res://a/b.png", ms = 12.5, title = "우울한 날", service = "llm", reason = "오늘 우울한 일",
		nested = { a = "일기" }, list = ["일기"], kind = "note chocolate", gpu = "NVIDIA GeForce RTX 5070 Ti",
	}
	raw["우울한 칸"] = 3
	var got := Privacy.fields(raw)
	kit.ok("짧은 이름은 목록의 낱말로만", Privacy.name_of("slow_start") == "slow_start" and Privacy.name_of("Seoyeon") == "…" and Privacy.name_of("chocolate") == "…" and Privacy.name_of("010-9876-5432") == "…")
	kit.ok("없는 모듈 이름은 남기지 않는다", Privacy.module("Seoyeon") == "app" and Privacy.module("llm") == "llm" and Privacy.module("diagnostics") == "diagnostics")
	kit.ok("정한 칸만 남는다", got == { path = "res://a/b.png", ms = 12.5, service = "llm", reason = "…", kind = "…", gpu = "NVIDIA GeForce RTX 5070 Ti" }, got)


## 비밀을 여러 모양의 글에 마구 섞어 넣는다.
func test_fuzz() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261222
	var shapes: PackedStringArray = [
		"Invalid call. Nonexistent function '%s' in base 'Node'.", "Cannot open file '%s'.", "%s", "Error: %s failed", "Assertion failed: %s",
		"Parse error at %s line 3", "user://%s/x.json", "http://%s/api", "C:\\Users\\%s\\x", "\"%s\": unexpected token", "[%s] text", "%s=%s",
	]
	var bad := PackedStringArray()
	for i in 6000:
		var words := PackedStringArray()
		for n in rng.randi_range(1, 4):
			words.append(Kit.SECRETS[rng.randi_range(0, Kit.SECRETS.size() - 1)])
		var raw := shapes[rng.randi_range(0, shapes.size() - 1)].replace("%s", " ".join(words))
		var out := "\n".join([
			Privacy.message(raw), Privacy.engine("x", raw, "").text, Privacy.engine("x", "Method/function failed.", raw).text, Privacy.engine("push_error", raw, "").text,
			Privacy.path(raw), Privacy.text_of(raw), Privacy.tag(raw), Privacy.fields({ reason = raw, path = raw, title = raw, gpu = "우울한 " + raw }),
		])
		if not kit.leaks(out).is_empty():
			bad.append("%s → %s" % [raw, out])
	kit.ok("6000번 섞어 넣어도 새지 않는다", bad.is_empty(), "%d번 샘: %s" % [bad.size(), bad.slice(0, 3)])


## 진짜로 돌리면서 모든 길에 비밀을 넣고, 남은 파일을 모두 뒤진다.
func test_every_way_in() -> void:
	var ctx := Kit.FakeCtx.make()
	var diag := kit.start({}, ctx)
	var secret := "우울한 일기 hunter2 Seoyeon 010-9876-5432 kim.private@example.org ひみつ biopsy"
	var home := OS.get_environment("USERPROFILE") + "\\Documents\\일기.txt"
	var inner := { reason = secret, path = home, title = secret, text = secret, kind = secret }
	inner["우울한"] = secret
	for name: StringName in diag._heard:
		if name in [&"diagnostics.open", &"diagnostics.overlay", &"theme.changed"]:
			continue
		ctx.bus.publish(name, {
			level = "error", module = secret, code = secret, data = inner,
			service = secret, reason = secret, stage = secret, kind = secret, name = secret, path = home, id = secret, text = secret, title = secret,
			ok = false, from = secret, step = secret, count = 2, ids = [secret],
		})
	ctx.bus.publish(&"diagnostics.log", { level = "error", module = "notes", code = "NOTE.SAVE", data = { reason = secret, path = home, file = "user://notes/" + secret + ".md", title = secret } })
	for name: StringName in [&"dialogue.say", &"note.saved", &"task.created", &"memory.added"]:
		ctx.bus.publish(name, { text = secret, title = secret, id = secret })
	push_error(secret)
	push_warning(secret)
	print(secret)
	printerr(secret)
	FileAccess.open(home, FileAccess.READ)
	load("user://notes/" + secret + ".tres")
	JSON.parse_string("{" + secret)
	_read_key({}, secret)
	_fail_with(secret)
	diag._drain()
	diag.save_report(diag.make_report())
	diag._save_book()
	await kit.stop(diag)
	var disk := kit.all_files(kit.here())
	kit.ok("(확인) 무언가는 적혔다", disk.count("\n") > 10, disk.count("\n"))
	kit.ok("기록과 보고서 파일에 새지 않는다", kit.leaks(disk).is_empty(), kit.leaks(disk))
	var kept := JSON.stringify(ctx.store.files)
	kit.ok("(확인) 문제 모음이 저장됐다", kept.contains("NOTE.SAVE"))
	kit.ok("문제 모음에 새지 않는다", kit.leaks(kept).is_empty(), kit.leaks(kept))
	var ours: Array = ctx.bus.sent.filter(func(x: Array) -> bool: return x[0] in [&"diagnostics.problem_changed", &"diagnostics.notice", &"diagnostics.fallback", &"diagnostics.health"])
	kit.ok("보낸 소식에 새지 않는다", not ours.is_empty() and kit.leaks(JSON.stringify(ours)).is_empty(), ours)


func _read_key(d: Dictionary, key: String) -> Variant:
	return d[key]


func _fail_with(text: String) -> void:
	assert(false, text)

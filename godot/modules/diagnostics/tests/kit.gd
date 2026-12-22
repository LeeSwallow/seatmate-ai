extends RefCounted
## 시험에 함께 쓰는 도구.

const Diagnostics := preload("../diagnostics.gd")
const Privacy := preload("../core/privacy.gd")
const FakeCtx := preload("fake_ctx.gd")

## 어디에도 남으면 안 되는 글. 한글, 영어, 섞인 것을 모두 넣는다.
const SECRETS: PackedStringArray = [
	"우울한", "비밀번호", "일기", "hunter2", "Seoyeon", "chocolate", "010-9876-5432", "9876", "kim.private", "example.org", "ひみつ", "biopsy",
]

var tree: SceneTree
var passed := 0
var failures := PackedStringArray()

var _dir := ""
var _section := ""


func _init(of: SceneTree) -> void:
	tree = of
	_dir = OS.get_user_data_dir().path_join("test-%d" % OS.get_process_id())


func enter(name: String) -> void:
	_section = name.trim_prefix("test_")
	DirAccess.make_dir_recursive_absolute(here())


func finish() -> void:
	_wipe(_dir)
	Privacy.release()


func here(name := "") -> String:
	return _dir.path_join(_section).path_join(name).trim_suffix("/")


func ok(what: String, good: bool, got: Variant = null) -> void:
	if good:
		passed += 1
	else:
		failures.append("%s / %s%s" % [_section, what, "" if got == null else " — " + str(got).left(500)])


func wait(s: float) -> void:
	await tree.create_timer(s).timeout


## 조건이 맞을 때까지 기다린다. 시간이 다 되면 false
func until(done: Callable, limit: float) -> bool:
	var end := Time.get_ticks_msec() + int(limit * 1000)
	while Time.get_ticks_msec() < end:
		if done.call():
			return true
		await tree.process_frame
	return done.call()


## 기록 폴더가 따로인 진단 모듈을 하나 연다. 컴퓨터 재기는 가짜 값으로 바꾼다.
func start(settings: Dictionary = {}, ctx: Dictionary = {}) -> Diagnostics:
	if ctx.is_empty():
		ctx = FakeCtx.make("2026-12-22 16:00")
	var all := { folder = here(), ui = false, version = "1.0.0", engine_log = here("engine/godot.log"), clean_engine_logs = true, machine_every = 9999.0 }
	all.merge(settings, true)
	ctx.settings = { diagnostics = all }
	var diag := Diagnostics.new()
	diag.machine.measure = func(_f: String) -> Dictionary: return { gpu_used_mb = 4000, gpu_total_mb = 16000, gpu_free_mb = 12000, disk_free_mb = 50000 }
	tree.root.add_child(diag)
	diag.setup(ctx)
	return diag


func stop(diag: Diagnostics) -> void:
	diag.teardown()
	diag.queue_free()
	await tree.process_frame


func codes(diag: Diagnostics) -> Array:
	return diag.book.problems.values().map(func(p: Dictionary) -> String: return p.code)


func find(diag: Diagnostics, code: String) -> Dictionary:
	for p: Dictionary in diag.book.problems.values():
		if p.code == code:
			return p
	return {}


## 보낸 소식 가운데 이 이름의 것
func sent(diag: Diagnostics, name: StringName) -> Array:
	return diag._ctx.bus.sent.filter(func(x: Array) -> bool: return x[0] == name).map(func(x: Array) -> Dictionary: return x[1])


## 글에 남은 비밀. 비어 있어야 한다.
func leaks(text: String) -> PackedStringArray:
	var out := PackedStringArray()
	for s in SECRETS:
		if text.containsn(s):
			out.append(s)
	var home := OS.get_environment("USERPROFILE")
	for name: String in [OS.get_environment("USERNAME"), home, home.replace("\\", "/"), home.replace("\\", "\\\\"), OS.get_environment("COMPUTERNAME")]:
		if name.length() > 2 and text.containsn(name):
			out.append("<계정이나 컴퓨터 이름>")
	return out


## 폴더 안의 파일 이름과 내용을 모두 이어 붙인다.
func all_files(where: String) -> String:
	var out := ""
	for name in DirAccess.get_files_at(where):
		out += name + "\n" + FileAccess.get_file_as_string(where.path_join(name)) + "\n"
	for name in DirAccess.get_directories_at(where):
		out += all_files(where.path_join(name))
	return out


func put(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	FileAccess.open(path, FileAccess.WRITE).store_string(text)


func files(where: String) -> Array:
	return Array(DirAccess.get_files_at(where))


func _wipe(where: String) -> void:
	for name in DirAccess.get_files_at(where):
		DirAccess.remove_absolute(where.path_join(name))
	for name in DirAccess.get_directories_at(where):
		_wipe(where.path_join(name))
	DirAccess.remove_absolute(where)

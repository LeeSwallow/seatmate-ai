extends RefCounted
## 앱이 켜질 수 있는 상태인지 하나씩 확인한다. 명령(self_check.gd)과 화면의 '지금 점검하기'가 함께 쓴다.
## 저장된 것은 읽기만 하고 고치지 않는다.

const SaveGuard := preload("save_guard.gd")
const MachineCheck := preload("machine_check.gd")
const ServiceHost := preload("service_host.gd")
const ModuleGuard := preload("module_guard.gd")
const Privacy := preload("privacy.gd")
const LEAST := [4, 8] # Godot 4.8

var rows: Array[Dictionary] = [] # { id, result: ok|warn|fail, title, text }


func add(id: String, result: StringName, title: String, text := "") -> void:
	rows.append({ id = id, result = result, title = title, text = text })


func failed() -> int:
	return rows.filter(func(r: Dictionary) -> bool: return r.result == &"fail").size()


func engine() -> void:
	var v := Engine.get_version_info()
	var ok: bool = v.major > LEAST[0] or (v.major == LEAST[0] and v.minor >= LEAST[1])
	add("engine", &"ok" if ok else &"fail", "Godot 판", "%s%s" % [v.string, "" if ok else " — 4.8 이상이 있어야 해요"])


func user_folder(folder: String) -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	var path := folder.path_join("write-test-%d.tmp" % OS.get_process_id())
	var file := FileAccess.open(path, FileAccess.WRITE)
	var ok := file != null and file.store_string("확인")
	if file:
		file.close()
	ok = ok and FileAccess.get_file_as_string(path) == "확인"
	DirAccess.remove_absolute(path)
	add("folder", &"ok" if ok else &"fail", "저장 폴더에 쓰기", "" if ok else "파일을 만들 수 없어요. 폴더 권한이나 백신을 확인해 주세요")


func machine(sample: Dictionary) -> void:
	var judged := MachineCheck.judge(sample)
	var free := int(sample.get("disk_free_mb", -1))
	var disk := { &"ok": &"ok", &"low": &"warn", &"full": &"fail" }.get(judged.disk, &"warn") as StringName
	add("disk", disk, "저장 공간", "%.1fGB 남음" % (free / 1024.0) if free >= 0 else "알 수 없어요")
	if judged.gpu == &"unknown":
		add("gpu", &"warn", "그래픽 메모리", "이 컴퓨터에서는 얼마나 남았는지 알 수 없어요. 앱은 그대로 쓸 수 있어요")
	else:
		add("gpu", &"ok" if judged.gpu == &"ok" else &"warn", "그래픽 메모리", "%.1fGB 남음" % (sample.gpu_free_mb / 1024.0))


func saves(folder: String) -> void:
	if folder == "":
		return
	var bad := PackedStringArray()
	var lost := PackedStringArray()
	var found := SaveGuard.sweep(folder)
	for one in found:
		if one.state == &"broken":
			(bad if one.copy else lost).append(str(one.name))
	if lost:
		add("saves", &"fail", "저장 파일", "되살릴 사본이 없는 깨진 파일: %s" % ", ".join(lost))
	elif bad:
		add("saves", &"warn", "저장 파일", "깨졌지만 앱을 켜면 되살아나요: %s" % ", ".join(bad))
	else:
		add("saves", &"ok", "저장 파일", "%d개 모두 읽을 수 있어요" % found.size())


## 우리 자료 파일이 서로 맞는지. 코드가 늘었는데 화면 글을 빠뜨리는 일을 막는다.
func own_data(folder: String) -> void:
	var codes: Variant = _read(folder.path_join("data/codes.json"))
	var known: Variant = _read(folder.path_join("data/known_problems.json"))
	var services: Variant = _read(folder.path_join("data/services.json"))
	if not (codes is Dictionary and known is Dictionary and services is Dictionary):
		add("data", &"fail", "문제 안내 자료", "JSON을 읽을 수 없어요")
		return
	var wrong := PackedStringArray()
	for code: String in codes.codes:
		for key in ["title", "what", "works", "do", "notice"]:
			if str(codes.codes[code].get(key, "")) == "":
				wrong.append("%s에 %s가 없어요" % [code, key])
	for id: String in services.services:
		for reason in ["EXITED", "NO_ANSWER", "SLOW_START", "MEMORY", "PORT", "NO_MODEL", "NO_PROGRAM", "LEAKY", "BAD_REPLY"]:
			if not codes.codes.has("%s.%s" % [id.to_upper(), reason]):
				wrong.append("%s.%s 안내가 없어요" % [id.to_upper(), reason])
		for arg: Variant in services.services[id].get("args", []):
			if str(arg).get_slice("=", 0) in ServiceHost.LEAKY:
				wrong.append("%s의 실행 옵션 %s는 대화를 기록해요" % [id, arg])
	var ids := {}
	for k: Dictionary in known.problems:
		# 스스로 알아챌 수 없는 문제(match가 빈 것)는 제목으로 알아봐야 한다
		if not k.get("match") is Dictionary or (k.match.is_empty() and str(k.get("title", "")) == "") or str(k.get("fix", "")) == "" or str(k.get("source", "")) == "" or ids.has(k.get("id")):
			wrong.append("알려진 문제 %s의 칸이 비었거나 번호가 겹쳐요" % k.get("id", "?"))
		ids[k.get("id")] = true
	add("data", &"fail" if wrong else &"ok", "문제 안내 자료", ", ".join(wrong) if wrong else "코드 %d개, 알려진 문제 %d개" % [codes.codes.size(), known.problems.size()])


## 엔진이 대화가 섞인 기록을 얼마나 남기는지.
func engine_log() -> void:
	if not ProjectSettings.get_setting_with_override("debug/file_logging/enable_file_logging"):
		add("engine_log", &"warn", "엔진 기록", "꺼져 있어서 갑자기 꺼진 까닭을 알 수 없어요")
	elif int(ProjectSettings.get_setting("debug/file_logging/max_log_files")) < 2:
		add("engine_log", &"warn", "엔진 기록", "max_log_files가 2보다 작아서 지난 충돌을 읽지 못해요")
	else:
		add("engine_log", &"ok", "엔진 기록")


## 모듈마다 목록 파일과 스크립트가 읽히는지. deep이면 가짜 자료로 한 번 열어 본다.
func modules(root: String, parent: Node = null, ctx: Dictionary = {}, logger: Object = null) -> void:
	for name in DirAccess.get_directories_at(root):
		if not FileAccess.file_exists(root.path_join(name).path_join("module.json")):
			add("module." + name, &"warn", name, "module.json이 아직 없어요")
	for folder in ModuleGuard.list(root):
		var name := folder.get_file()
		var info := ModuleGuard.read_info(folder)
		if info.has("stage"):
			add("module." + name, &"fail", name, "module.json이 깨졌거나 id, version, entry가 없어요")
			continue
		var lacking := (info.get("depends", []) as Array).filter(func(d: Variant) -> bool: return not DirAccess.dir_exists_absolute(root.path_join(str(d))))
		if not lacking.is_empty():
			add("module." + name, &"fail", name, "필요한 모듈이 없어요: %s" % ", ".join(lacking))
			continue
		var entry := folder.path_join(str(info.entry))
		var script := load(entry) as Script if ResourceLoader.exists(entry) else null
		if script == null or not script.can_instantiate():
			add("module." + name, &"fail", name, "%s를 읽을 수 없어요" % info.entry)
			continue
		var names := script.get_script_method_list().map(func(m: Dictionary) -> String: return m.name)
		if not ("setup" in names and "teardown" in names):
			add("module." + name, &"fail", name, "setup이나 teardown이 없어요")
			continue
		if parent and logger and name != "diagnostics":
			var opened := ModuleGuard.open(folder, ctx, logger, parent)
			if opened.node == null:
				var first: Dictionary = opened.errors[0] if opened.errors else {}
				add("module." + name, &"fail", name, "여는 중에 오류가 났어요 (%s:%s) %s" % [first.get("file", "?"), first.get("line", "?"), Privacy.engine(first.get("function", ""), first.get("code", ""), first.get("rationale", "")).text])
				continue
			opened.node.teardown()
			opened.node.queue_free()
		add("module." + name, &"ok", name, "%s%s" % [info.version, "" if parent == null else ", 열고 닫기 확인"])


## 서버에 한 번 물어본다. 준비된 대사가 있으므로 없어도 실패가 아니다. must면 실패로 친다.
func service(id: String, url: String, health: String, parent: Node, must := false) -> void:
	if url == "":
		add("service." + id, &"fail" if must else &"warn", id, "주소가 정해지지 않았어요. 준비된 것으로 대신해요")
		return
	var http := HTTPRequest.new()
	http.timeout = 4.0
	parent.add_child(http)
	var got: Array = [HTTPRequest.RESULT_REQUEST_FAILED, 0]
	if http.request(url + health) == OK:
		got = await http.request_completed
	http.queue_free()
	var ok: bool = got[0] == HTTPRequest.RESULT_SUCCESS and got[1] in range(200, 300)
	var text := "켜져 있어요" if ok else "모델을 읽는 중이에요" if got[1] == 503 else "꺼져 있어요. 준비된 것으로 대신해요"
	add("service." + id, &"ok" if ok else &"fail" if must else &"warn", id, text)


static func _read(path: String) -> Variant:
	var json := JSON.new()
	return json.data if json.parse(FileAccess.get_file_as_string(path)) == OK else null

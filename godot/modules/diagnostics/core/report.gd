extends RefCounted
## 남에게 보여 줄 보고서. 사람이 먼저 읽어 볼 수 있게 글로만 만든다. 어디로도 보내지 않는다.

const Privacy := preload("privacy.gd")
const Wording := preload("wording.gd")


static func build(diag: Node, with_notes := false) -> String:
	var now: float = diag.now_unix()
	var out: PackedStringArray = [
		"SeatMate 문제 보고서",
		"만든 때: %s" % Time.get_datetime_string_from_unix_time(int(now) + Time.get_time_zone_from_system().bias * 60, true),
		"",
		"대화, 노트, 할 일, 기억의 내용과 계정 이름, 폴더 위치는 들어 있지 않습니다. …는 가린 자리입니다.",
		"",
		"[컴퓨터]",
		"앱 %s" % diag.version,
	]
	var facts := Privacy.fields(machine_facts())
	for key: String in facts:
		out.append("%s: %s" % [key, facts[key]])
	var sample: Dictionary = diag.machine.last
	for key: String in sample:
		out.append("%s: %s" % [key, sample[key]])
	out.append_array(["", "[지금 상태]"])
	for id: String in diag.hosts:
		var watch: Object = diag.hosts[id].watch
		out.append("%s: %s%s" % [Wording.part(id), Wording.SERVICE_STATE[watch.state], " (까닭: %s)" % watch.reason if watch.reason else ""])
	out.append("저장 파일: %s / 가볍게 열기: %s" % [diag.health.saves, "예" if diag.safe_mode else "아니요"])

	var problems: Array = diag.book.sorted()
	out.append_array(["", "[문제 %d가지]" % problems.size()])
	var left_out := 0
	for p: Dictionary in problems:
		var words := Wording.of(p)
		out.append("")
		out.append("- %s [%s] %s" % [words.title, Wording.STATE[p.state], p.code])
		out.append("  번호 %s, %d번, 처음 %s, 마지막 %s, 앱 %s~%s" % [p.id, p.count, _day(p.first_seen), _day(p.last_seen), p.first_version, p.last_version])
		if p.where:
			out.append("  자리: %s (%s째 줄)" % [p.where, p.sample.get("line", 0)])
		if p.text:
			out.append("  엔진의 말: %s" % Privacy.gate(p.text))
		if p.sample.get("data"):
			out.append("  값: %s" % JSON.stringify(Privacy.fields(p.sample.data)))
		if p.cause:
			out.append("  알려진 까닭: %s" % p.cause)
		for fix: Dictionary in p.fixes:
			if fix.by == "me" and not with_notes:
				left_out += 1
			else:
				out.append("  고친 방법(%s): %s" % [_day(fix.at), Privacy.gate(fix.note)])
	if left_out > 0:
		out.append_array(["", "직접 적은 메모 %d개는 뺐습니다." % left_out])

	out.append_array(["", "[최근 기록]"])
	for row: Dictionary in diag.log_book.recent.slice(-80):
		out.append("%s %-5s %s %s %s%s" % [row.t, row.lv, row.mod, row.code, JSON.stringify(row.data) if row.data else "", " | " + row.text if row.get("text") else ""])
	return "\n".join(out) + "\n"


## 저장하고 파일의 위치를 돌려준다. 못 쓰면 빈 글.
static func save(folder: String, text: String, now: float) -> String:
	DirAccess.make_dir_recursive_absolute(folder)
	var local := Time.get_datetime_string_from_unix_time(int(now) + Time.get_time_zone_from_system().bias * 60)
	var path := folder.path_join("문제-보고서-%s.txt" % local.replace("-", "").replace(":", "").replace("T", "-"))
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return ""
	return path if file.store_string(text) else ""


static func machine_facts() -> Dictionary:
	return {
		engine = "Godot " + str(Engine.get_version_info().string),
		os = "%s %s" % [OS.get_name(), OS.get_version()],
		cpu = OS.get_processor_name(),
		gpu = RenderingServer.get_video_adapter_name(),
		ram_mb = int(OS.get_memory_info().get("physical", 0)) / 1048576,
	}


static func _day(at: float) -> String:
	return Time.get_datetime_string_from_unix_time(int(at) + Time.get_time_zone_from_system().bias * 60, true).left(16)

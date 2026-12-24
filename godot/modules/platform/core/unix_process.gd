extends RefCounted
## macOS와 Linux가 함께 쓰는 프로세스 다루기.


## 자식까지 끝낸다. 부모를 먼저 끝내면 자식의 부모 번호가 바뀌므로, 끝내기 전에 목록을 한 번에 읽어 둔다.
static func end_tree(pid: int) -> void:
	if pid <= 1: # 0과 음수는 kill에서 여러 프로세스를 뜻하고, 1은 시스템이다
		return
	var out: Array = []
	var all := {}
	if OS.execute("/bin/ps", ["-axo", "pid=,ppid="], out) == 0:
		all = children_in(str(out[0]))
	for one in family(pid, all):
		OS.kill(one)


## "번호 부모번호" 줄들 → { 부모번호: [자식 번호] }
static func children_in(text: String) -> Dictionary:
	var out := {}
	for line in text.split("\n", false):
		var parts := line.split(" ", false)
		if parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int():
			var parent := parts[1].to_int()
			if not out.has(parent):
				out[parent] = []
			out[parent].append(parts[0].to_int())
	return out


## 자기와 모든 자손. 자기가 맨 앞이다. 부모가 먼저 끝나야 자식을 다시 켜지 못한다
static func family(pid: int, children: Dictionary) -> Array[int]:
	var out: Array[int] = [pid]
	var at := 0
	while at < out.size():
		for child: int in children.get(out[at], []):
			if child > 1 and child not in out:
				out.append(child)
		at += 1
	return out

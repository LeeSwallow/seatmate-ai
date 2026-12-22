extends SceneTree
## motions/*.res와 expressions/*.tres를 훑어 data/manifest.json을 다시 만든다. 앱은 켤 때 이 목록만 읽는다.
## 사용: godot --headless --path dev -s res://modules/character/tools/build_manifest.gd

const VERSION := 1
const KEEP: Array[String] = ["label", "layer", "posture", "loop", "length", "priority", "tags", "emotions", "next", "hold", "cooldown", "zoom", "keep", "gesture", "parts", "props", "fade_in", "fade_out", "min_play", "gaze", "expression", "events", "when", "memory"]


func _init() -> void:
	quit(0 if build((get_script() as Script).resource_path.get_base_dir().get_base_dir()) else 1)


static func info_from_source(src: Dictionary) -> Dictionary:
	var info := {}
	for k in KEEP:
		if src.has(k):
			info[k] = src[k]
	info["source"] = src.get("source", "motions_src/%s.json" % src.id)
	return info


static func build(home: String) -> bool:
	var out := { version = VERSION, fallback = { motion = "sit_rest", expression = "neutral" }, gestures = {}, emotions = {}, motions = {}, expressions = {} }
	var ok := true
	for file in _files(home + "/motions", ["res", "tres"]):
		var path := "%s/motions/%s" % [home, file]
		var id := file.get_basename()
		var anim := ResourceLoader.load(path, "Animation", ResourceLoader.CACHE_MODE_IGNORE) as Animation
		if anim == null or not anim.has_meta(&"info"):
			printerr("목록에 넣지 못했다(동작이 아니거나 설명이 없다): ", file)
			ok = false
			continue
		var entry := motion_entry(anim, FileAccess.get_file_as_bytes(path).size())
		entry.file = "motions/" + file
		out.motions[id] = entry
		if entry.has("gesture"):
			out.gestures[entry.gesture] = id
	for file in _files(home + "/expressions", ["tres", "res"]):
		var path := "%s/expressions/%s" % [home, file]
		var id := file.get_basename()
		var x := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
		if x == null or not &"parts" in x:
			printerr("목록에 넣지 못했다(표정이 아니다): ", file)
			ok = false
			continue
		var entry := expression_entry(x, FileAccess.get_file_as_bytes(path).size())
		entry.file = "expressions/" + file
		out.expressions[id] = entry
		if x.kind == "emotion":
			out.emotions[id] = id
	# 다른 모듈이 부르는 다른 이름들. 없는 동작을 가리키면 뺀다
	var other: Variant = JSON.parse_string(FileAccess.get_file_as_string(home + "/data/aliases.json"))
	out.aliases = {}
	for name: String in (other as Dictionary if other is Dictionary else {}):
		if out.motions.has(other[name]):
			out.aliases[name] = other[name]
	var f := FileAccess.open(home + "/data/manifest.json", FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "  ") + "\n")
	f.close()
	print("목록: 동작 %d개, 표정 %d개" % [out.motions.size(), out.expressions.size()])
	return ok


static func motion_entry(anim: Animation, bytes: int) -> Dictionary:
	var entry: Dictionary = (anim.get_meta(&"info") as Dictionary).duplicate(true)
	entry.length = snappedf(anim.length, 0.001)
	entry.loop = anim.loop_mode != Animation.LOOP_NONE
	entry.size = bytes
	entry.tracks = anim.get_track_count()
	# 들고 있을 때 차지하는 크기. 압축한 동작은 압축된 채로 메모리에 남는다
	var packed: Variant = anim.get("_compression")
	entry.memory = var_to_bytes(packed).size() if packed is Dictionary and not (packed as Dictionary).is_empty() else bytes * 6
	return entry


static func expression_entry(x: Resource, bytes: int) -> Dictionary:
	return { label = x.label, kind = x.kind, tags = Array(x.tags), shapes = x.parts.keys(), motions = Array(x.motions), micro = Array(x.micro), hold = x.hold, mark = x.mark, size = bytes }


static func _files(dir: String, kinds: Array[String]) -> PackedStringArray:
	var out: PackedStringArray = []
	if DirAccess.dir_exists_absolute(dir):
		for f in DirAccess.get_files_at(dir):
			if kinds.has(f.get_extension()):
				out.append(f)
	return out

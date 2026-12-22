extends RefCounted
## 밖에서 만든 동작(GLB, VRMA)을 하린의 몸에 맞는 동작 파일로 바꾼다.
## 뼈 이름을 맞추고, T자가 아닌 처음 자세를 바로잡고, 1초에 24장으로 줄여 작은 .res로 저장한다.
## 편집기 없이 앱 안에서도 돈다. 그때는 user://character에 저장한다.

const Humanoid := preload("humanoid.gd")
const Glb := preload("glb.gd")
const Manifest := preload("../tools/build_manifest.gd")
const FPS := 24.0
const LONGEST := 120.0 # 이보다 긴 파일은 앞부분만 쓴다

## 뼈 이름의 별명. 소문자로 바꾸고 기호와 앞머리(mixamorig, J_Bip 등)를 뗀 뒤 찾는다
const ALIAS := {
	"Hips": ["hips", "pelvis", "hip"],
	"Spine": ["spine", "spine01", "spine1a"],
	"Chest": ["chest", "spine1", "spine02"],
	"UpperChest": ["upperchest", "spine2", "spine03"],
	"Neck": ["neck", "neck01"],
	"Head": ["head"],
	"Shoulder": ["shoulder", "clavicle", "collar"],
	"UpperArm": ["upperarm", "arm"],
	"LowerArm": ["lowerarm", "forearm"],
	"Hand": ["hand"],
	"UpperLeg": ["upperleg", "upleg", "thigh"],
	"LowerLeg": ["lowerleg", "leg", "calf", "shin"],
	"Foot": ["foot"],
	"Toes": ["toes", "toebase", "ball", "toe"],
}
const FINGER := { "Thumb": ["thumb"], "Index": ["index"], "Middle": ["middle"], "Ring": ["ring"], "Little": ["little", "pinky"] }
## VRMA에 든 표정을 이 묶음의 표정으로 옮긴다
const FACES := { "happy": "happy", "angry": "firm", "sad": "sulky", "relaxed": "gentle_smile", "surprised": "surprised" }

var body: Humanoid
var notes: PackedStringArray = []


func _init(skeleton: Skeleton3D) -> void:
	body = Humanoid.new(skeleton)


## options: id, label, layer, posture, parts, tags, emotions, loop, from, to, animation(번호), priority ...
func convert_file(path: String, options := {}) -> Animation:
	notes = []
	var glb := Glb.new()
	if not glb.open(path):
		notes.append(glb.error)
		return null
	var clip := glb.animation(int(options.get("animation", 0)))
	if clip.is_empty() or (clip.tracks as Dictionary).is_empty():
		notes.append("움직임이 들어 있지 않다")
		return null
	var map := bones_of(glb)
	for need: StringName in [&"Hips", &"Head", &"LeftUpperArm", &"RightUpperArm"]:
		if not map.has(need):
			notes.append("사람 뼈대로 읽을 수 없다. 못 찾은 뼈: %s" % need)
			return null
	return _bake(glb, clip, map, options)


## 사람 뼈 이름 → 파일의 뼈 번호
func bones_of(glb: Glb) -> Dictionary[StringName, int]:
	var out: Dictionary[StringName, int] = {}
	var ext: Dictionary = glb.json.get("extensions", {})
	var count := (glb.json.get("nodes", []) as Array).size()
	for name: String in ["VRMC_vrm_animation", "VRMC_vrm"]:
		var human: Variant = ext.get(name, {}).get("humanoid", {}).get("humanBones", {})
		if human is Dictionary:
			for bone: String in human:
				_put(out, Humanoid.from_vrm(bone), int(human[bone].get("node", -1)), count)
	var old: Variant = ext.get("VRM", {}).get("humanoid", {}).get("humanBones", [])
	if old is Array:
		for h: Dictionary in old:
			_put(out, _vrm0(String(h.get("bone", ""))), int(h.get("node", -1)), count)
	if out.is_empty():
		var table := _aliases()
		for i in count:
			var name := plain(glb.node_name(i))
			if table.has(name) and not out.has(table[name]):
				_put(out, table[name], i, count)
	return out


func _put(out: Dictionary[StringName, int], bone: StringName, node: int, count: int) -> void:
	if body.has(bone) and node >= 0 and node < count:
		out[bone] = node


## 옛 VRM(0.x)은 엄지 이름이 한 마디씩 밀려 있다
static func _vrm0(name: String) -> StringName:
	return Humanoid.from_vrm(name.replace("ThumbIntermediate", "Thumb#").replace("ThumbProximal", "ThumbMetacarpal").replace("Thumb#", "ThumbProximal"))


## "mixamorig:LeftForeArm", "J_Bip_L_LowerArm", "upperarm_l"을 "l/forearm", "l/lowerarm", "l/upperarm"으로 바꾼다
static func plain(raw: String) -> String:
	var low := raw.get_slice(":", raw.get_slice_count(":") - 1).to_lower()
	for head: String in ["mixamorig", "def-", "org-", "bip01", "bip001", "valvebiped", "j_bip_", "j_adj_", "armature_"]:
		low = low.trim_prefix(head)
	low = low.replace(" ", "_").replace("-", "_").replace(".", "_").trim_prefix("_")
	var side := ""
	for s: Array in [["left", "l"], ["right", "r"]]:
		if low.contains(s[0]):
			side = s[1]
			low = low.replace(s[0], "")
	if side == "":
		for s: String in ["l", "r"]:
			if low.ends_with("_" + s) or low.begins_with(s + "_") or low.contains("_%s_" % s):
				side = s
				low = ("_" + low + "_").replace("_%s_" % s, "_")
				break
	low = low.replace("_", "")
	if side == "" and low.begins_with("c") and (ALIAS.values() as Array).any(func(a: Array) -> bool: return a.has(low.substr(1))):
		low = low.substr(1) # J_Bip_C_Head
	return (side + "/" if side != "" else "") + low


## 뼈 이름 하나를 사람 뼈 이름으로 바꾼다. 모르면 빈 이름
static func alias_of(raw: String) -> StringName:
	return _aliases().get(plain(raw), &"")


static func _aliases() -> Dictionary[String, StringName]:
	var out: Dictionary[String, StringName] = {}
	for bone: String in ALIAS:
		if bone == "Hips" or Humanoid.CORE.has(StringName(bone)): # 좌우가 없는 뼈
			for a: String in ALIAS[bone]:
				out[a] = StringName(bone)
			continue
		for side: Array in [["l", "Left"], ["r", "Right"]]:
			for a: String in ALIAS[bone]:
				out["%s/%s" % [side[0], a]] = StringName(side[1] + bone)
	for finger: String in FINGER:
		var joints: Array = ["Metacarpal", "Proximal", "Distal"] if finger == "Thumb" else ["Proximal", "Intermediate", "Distal"]
		for side: Array in [["l", "Left"], ["r", "Right"]]:
			for a: String in FINGER[finger]:
				for j in 3:
					var bone := StringName(side[1] + finger + joints[j])
					for form: String in ["%s/%s%d", "%s/%s0%d", "%s/hand%s%d", "%s/f%s0%d"]:
						out[form % [side[0], a, j + 1]] = bone
					out["%s/%s%s" % [side[0], a, joints[j].to_lower()]] = bone
	return out


# ---- 자세 옮기기 ----

func _bake(glb: Glb, clip: Dictionary, map: Dictionary[StringName, int], options: Dictionary) -> Animation:
	var nodes := parent_first(glb)
	var rest: Array[Transform3D] = []
	rest.resize(nodes.size())
	for i in nodes:
		rest[i] = rest[glb.parent[i]] * glb.rest(i) if glb.parent[i] >= 0 else glb.rest(i)
	# 어느 쪽을 보고 있든 앞을 +Z로 돌린다
	var left := (rest[map[&"LeftUpperArm"]].origin - rest[map[&"RightUpperArm"]].origin).normalized()
	var top := rest[map[&"Head"]].origin - rest[map[&"Hips"]].origin
	var front := left.cross(top).normalized()
	var turned := Basis(left, front.cross(left).normalized(), front).get_rotation_quaternion().inverse()
	var fix := _straighten(rest, map, turned)
	var sk := body.skeleton
	var tall := (rest[map[&"Hips"]].origin - _floor(rest, map)).length()
	var scale := sk.get_bone_global_rest(body.index[&"Hips"]).origin.y / maxf(tall, 0.001)

	var layer: String = options.get("layer", "upper")
	var parts: Array = options.get("parts", Humanoid.PARTS.get(layer, Humanoid.PARTS.upper))
	var begin := clampf(float(options.get("from", 0.0)), 0, clip.length)
	var end := clampf(float(options.get("to", clip.length)), begin, begin + LONGEST)
	var anim := Animation.new()
	anim.length = maxf(end - begin, 1.0 / FPS)
	anim.loop_mode = Animation.LOOP_LINEAR if options.get("loop", false) else Animation.LOOP_NONE
	var tracks: Dictionary[StringName, int] = {}
	for bone in Humanoid.bones_in(parts):
		if body.has(bone) and map.has(bone):
			tracks[bone] = anim.add_track(Animation.TYPE_ROTATION_3D)
			anim.track_set_path(tracks[bone], NodePath("%%GeneralSkeleton:%s" % bone))
	var hips := -1
	if parts.has("hips"):
		hips = anim.add_track(Animation.TYPE_POSITION_3D)
		anim.track_set_path(hips, NodePath("%GeneralSkeleton:Hips"))
	if tracks.is_empty():
		notes.append("고른 부위(%s)에 맞는 뼈가 없다" % ", ".join(parts))
		return null

	var now: Array[Transform3D] = []
	now.resize(nodes.size())
	var chain := _chain()
	for k in int(floor(anim.length * FPS + 0.01)) + 1:
		var t := begin + k / FPS
		for i in nodes:
			var pose := glb.rest(i)
			var tr: Dictionary = clip.tracks.get(i, {})
			if tr.has("rotation"):
				pose.basis = Basis(Glb.sample(tr.rotation, "rotation", t)) * Basis.from_scale(pose.basis.get_scale())
			if tr.has("translation"):
				pose.origin = Glb.sample(tr.translation, "translation", t)
			now[i] = now[glb.parent[i]] * pose if glb.parent[i] >= 0 else pose
		var facing: Dictionary[StringName, Quaternion] = {}
		for bone in chain: # 부모부터. 파일에 없는 뼈는 부모를 따라간다
			var up: Quaternion = facing.get(chain[bone], Quaternion.IDENTITY)
			if not map.has(bone):
				facing[bone] = up
				continue
			var i := map[bone]
			var d := now[i].basis.get_rotation_quaternion() * rest[i].basis.get_rotation_quaternion().inverse()
			facing[bone] = (turned * d * turned.inverse() * fix[bone]).normalized()
			if tracks.has(bone):
				anim.rotation_track_insert_key(tracks[bone], k / FPS, body.pose_from_turn(body.index[bone], up.inverse() * facing[bone]))
		if hips >= 0:
			var at := sk.get_bone_global_rest(body.index[&"Hips"]).origin + turned * (now[map[&"Hips"]].origin - rest[map[&"Hips"]].origin) * scale
			anim.position_track_insert_key(hips, k / FPS, at / sk.motion_scale)
	anim.set_meta(&"info", _info(glb, clip, options, layer, parts, begin, end))
	return anim


static func parent_first(glb: Glb) -> PackedInt32Array:
	var out := PackedInt32Array()
	var done := {}
	for i in glb.parent.size():
		var line := PackedInt32Array()
		var at := i
		while at >= 0 and not done.has(at) and not line.has(at):
			line.append(at)
			at = glb.parent[at]
		for k in range(line.size() - 1, -1, -1):
			done[line[k]] = true
			out.append(line[k])
	return out


## 사람 뼈의 부모(없으면 빈 이름). 부모가 먼저 오는 순서다
func _chain() -> Dictionary[StringName, StringName]:
	var out: Dictionary[StringName, StringName] = {}
	var names: Dictionary[int, StringName] = {}
	for name: StringName in body.index:
		names[body.index[name]] = name
	var order := body.index.values()
	order.sort()
	for i: int in order:
		var up := body.skeleton.get_bone_parent(i)
		while up >= 0 and not names.has(up):
			up = body.skeleton.get_bone_parent(up)
		out[names[i]] = names.get(up, &"")
	return out


func _floor(rest: Array[Transform3D], map: Dictionary[StringName, int]) -> Vector3:
	for foot: StringName in [&"LeftFoot", &"LeftLowerLeg"]:
		if map.has(foot):
			var hip := rest[map[&"Hips"]].origin
			var up := (rest[map[&"Head"]].origin - hip).normalized()
			return hip + up * (rest[map[foot]].origin - hip).dot(up) * (1.08 if foot == &"LeftFoot" else 1.9)
	return Vector3.ZERO


## 처음 자세가 T자가 아니면(팔을 내린 A자 등) 팔다리마다 T자에서 얼마나 돌아가 있는지 잰다
func _straighten(rest: Array[Transform3D], map: Dictionary[StringName, int], turned: Quaternion) -> Dictionary[StringName, Quaternion]:
	var out: Dictionary[StringName, Quaternion] = {}
	var chain := _chain()
	var child: Dictionary[StringName, StringName] = {}
	for s: String in ["Left", "Right"]:
		var line: Array[String] = ["UpperArm", "LowerArm", "Hand", "MiddleProximal"]
		for k in 3:
			child[StringName(s + line[k])] = StringName(s + line[k + 1])
		child[StringName(s + "UpperLeg")] = StringName(s + "LowerLeg")
		child[StringName(s + "LowerLeg")] = StringName(s + "Foot")
		for f in Humanoid.FINGERS:
			child[StringName(s + f + "Proximal")] = StringName(s + f + "Intermediate")
			child[StringName(s + f + "Intermediate")] = StringName(s + f + "Distal")
	for bone in chain:
		var up: Quaternion = out.get(chain[bone], Quaternion.IDENTITY)
		out[bone] = up
		var to: StringName = child.get(bone, &"")
		if to == &"" or not map.has(bone) or not map.has(to) or not body.has(to):
			continue
		var mine := (body.skeleton.get_bone_global_rest(body.index[to]).origin - body.skeleton.get_bone_global_rest(body.index[bone]).origin).normalized()
		var theirs := (turned * (rest[map[to]].origin - rest[map[bone]].origin)).normalized()
		if mine.is_zero_approx() or theirs.is_zero_approx():
			continue
		var away := up * mine
		if away.angle_to(theirs) > 0.14 and away.dot(theirs) > -0.99: # 체형 차이(8도 안쪽)는 그대로 둔다
			out[bone] = (Quaternion(away, theirs) * up).normalized()
	return out


func _info(glb: Glb, clip: Dictionary, options: Dictionary, layer: String, parts: Array, begin: float, end: float) -> Dictionary:
	var info := { label = options.get("label", options.get("id", "")), layer = layer, posture = options.get("posture", "any"), parts = parts, priority = int(options.get("priority", 0 if layer in ["full", "additive"] else 30)), tags = options.get("tags", ["mine"]), emotions = options.get("emotions", []), source = options.get("source", "") }
	for k in Manifest.KEEP:
		if options.has(k):
			info[k] = options[k]
	var events: Array = info.get("events", []).duplicate(true)
	events.append_array(_faces(glb, clip, begin, end))
	if not events.is_empty():
		info.events = events
	return info


## VRMA의 표정 곡선에서 세게 짓는 구간을 찾아 "그 시각에 이 표정"으로 옮긴다
func _faces(glb: Glb, clip: Dictionary, begin: float, end: float) -> Array:
	var out: Array = []
	var preset: Variant = glb.json.get("extensions", {}).get("VRMC_vrm_animation", {}).get("expressions", {}).get("preset", {})
	if not preset is Dictionary:
		return out
	for name: String in preset:
		var tr: Dictionary = clip.tracks.get(int(preset[name].get("node", -1)), {})
		if not FACES.has(name) or not tr.has("translation"):
			continue
		var on := -1.0
		var peak := 0.0
		var t := begin
		while t <= end + 0.01:
			var w := clampf((Glb.sample(tr.translation, "translation", t) as Vector3).x, 0, 1)
			if w >= 0.35 and t < end:
				on = t if on < 0 else on
				peak = maxf(peak, w)
			elif on >= 0:
				out.append({ at = snappedf(on - begin, 0.01), face = FACES[name], weight = snappedf(peak, 0.01), hold = snappedf(maxf(t - on, 0.2), 0.01) })
				on = -1.0
				peak = 0.0
			t += 1.0 / FPS
	return out


# ---- 저장 ----

static func safe_id(raw: String) -> String:
	var out := ""
	for c in raw.to_lower().replace(" ", "_").replace("-", "_"):
		if c == "_" or (c >= "a" and c <= "z") or (c >= "0" and c <= "9"):
			out += c
	return out.left(40).trim_prefix("_")


## 앱 안에서 새 동작을 넣는다. user://character에 저장하고 목록에 적는다
func add_to_user(path: String, options: Dictionary, user_dir := "user://character") -> String:
	var id := safe_id(options.get("id", path.get_file().get_basename()))
	if id == "":
		notes.append("이름에 영어 소문자나 숫자가 하나는 있어야 한다")
		return ""
	options.id = id
	var anim := convert_file(path, options)
	if anim == null:
		return ""
	DirAccess.make_dir_recursive_absolute(user_dir.path_join("motions"))
	var file := "motions/%s.res" % id
	if save(anim, user_dir.path_join(file)) != OK:
		notes.append("저장하지 못했다")
		return ""
	var list_path := user_dir.path_join("manifest.json")
	var list: Variant = JSON.parse_string(FileAccess.get_file_as_string(list_path)) if FileAccess.file_exists(list_path) else null
	if not list is Dictionary:
		list = { version = 1, motions = {}, expressions = {} }
	var entry := Manifest.motion_entry(anim, FileAccess.get_file_as_bytes(user_dir.path_join(file)).size())
	entry.file = file
	list.motions[id] = entry
	var f := FileAccess.open(list_path, FileAccess.WRITE)
	f.store_string(JSON.stringify(list, "  ") + "\n")
	f.close()
	return id


static func save(anim: Animation, path: String) -> Error:
	anim.compress(8192, 120, 4.0)
	return ResourceSaver.save(anim, path, ResourceSaver.FLAG_COMPRESS)

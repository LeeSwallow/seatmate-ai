extends RefCounted
## 사람이 움직인 기록(clips_src/*.json)을 읽는다. 시각을 주면 그때 뼈의 회전(T자가 0)을 돌려준다.

var clips: Dictionary


func _init(path: String) -> void:
	clips = JSON.parse_string(FileAccess.get_file_as_string(path))


func duration(clip: String) -> float:
	return clips[clip].duration


## bone은 VRM 이름(leftUpperArm)이다. 기록에 없는 뼈면 null
func sample(clip: String, bone: String, time: float, loop := true) -> Variant:
	var c: Dictionary = clips.get(clip, {})
	if c.is_empty() or not c.bones.has(bone):
		return null
	var track: Array = c.bones[bone]
	var frames := int(c.frames)
	var length: float = c.duration
	var at := maxf(0.0, fmod(time, length) if loop else minf(time, length)) / length * frames
	var a := mini(int(at), frames - 1)
	var b := (a + 1) % frames if loop else mini(a + 1, frames - 1)
	return _read(track, a).slerp(_read(track, b), at - floorf(at))


## 첫 자세에서 얼마나 움직였는지만 돌려준다. 고개처럼 시선과 섞어 써야 하는 뼈에 쓴다
func change(clip: String, bone: String, time: float, from: float, loop: bool) -> Variant:
	var now: Variant = sample(clip, bone, time, loop)
	var start: Variant = sample(clip, bone, from, loop)
	return null if now == null or start == null else (start as Quaternion).inverse() * (now as Quaternion)


func _read(track: Array, i: int) -> Quaternion:
	return Quaternion(track[i * 4], track[i * 4 + 1], track[i * 4 + 2], track[i * 4 + 3]).normalized()


## 왼팔과 오른팔을 바꾼다
static func flip(q: Quaternion) -> Quaternion:
	return Quaternion(q.x, -q.y, -q.z, q.w)

## 사람이 움직인 기록(data/motions.json). 시각을 주면 그때 뼈의 회전을 돌려준다. (웹 character/motion.ts)

const Data := preload("../core/data.gd")

var _clips := {}

func _init() -> void:
	var raw: Dictionary = Data.of("motions")
	for clip: String in raw:
		var bones := {}
		for bone: String in raw[clip].bones:
			var flat: Array = raw[clip].bones[bone]
			var track: Array[Quaternion] = []
			for i in range(0, flat.size(), 4):
				track.append(Quaternion(flat[i], flat[i + 1], flat[i + 2], flat[i + 3]).normalized())
			bones[bone[0].to_upper() + bone.substr(1)] = track
		_clips[clip] = { duration = float(raw[clip].duration), frames = int(raw[clip].frames), bones = bones }

func names() -> Array:
	return _clips.keys()

func duration(clip: String) -> float:
	return _clips[clip].duration if _clips.has(clip) else 0.0

## 기록이 없으면 null
func sample(clip: String, bone: String, time: float, loop := true) -> Variant:
	if not _clips.has(clip) or not _clips[clip].bones.has(bone):
		return null
	var c: Dictionary = _clips[clip]
	var track: Array[Quaternion] = c.bones[bone]
	var at: float = maxf(0, fmod(time, c.duration) if loop else minf(time, c.duration)) / c.duration * c.frames
	var a := mini(int(at), c.frames - 1)
	var b: int = (a + 1) % c.frames if loop else mini(a + 1, c.frames - 1)
	return track[a].slerp(track[b], at - floorf(at))

## 첫 자세에서 얼마나 움직였는지만 돌려준다. 고개처럼 시선과 섞는 뼈에 쓴다
func change(clip: String, bone: String, time: float, from: float, loop: bool) -> Quaternion:
	var now: Variant = sample(clip, bone, time, loop)
	var start: Variant = sample(clip, bone, from, loop)
	return start.inverse() * now if now != null and start != null else Quaternion.IDENTITY

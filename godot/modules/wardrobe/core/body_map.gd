extends RefCounted
## 몸의 지도. 살갗의 점이 어느 부위의 어디쯤인지 숫자로 바꾼다.
## 옷 파일은 "이 부위의 이 칸은 옷에 덮인다"는 표를 가지고 있고, 여기서 그 칸의 면을 지워 살이 옷을 뚫지 않게 한다.
## 같은 셈이 tools/blender/outfits/engine/cover.py에 있다. 한쪽을 고치면 다른 쪽도 고친다.

const ROWS := 40 # 부위를 따라 가는 칸
const COLS := 16 # 둘레를 도는 칸
const PARTS := ["torso", "arm_l", "arm_r", "leg_l", "leg_r"]
const REACH := { torso = [-0.6, 1.4], arm = [-0.2, 3.0], leg = [-0.2, 3.2] }

## 점마다 칸 번호(부위 * ROWS * COLS + 줄 * COLS + 칸). 머리는 -1
static func locate(points: PackedVector3Array, bones: PackedInt32Array, weights: PackedFloat32Array, part_of_bone: PackedInt32Array, joints: Dictionary) -> PackedInt32Array:
	var out := PackedInt32Array()
	out.resize(points.size())
	var per := bones.size() / maxi(points.size(), 1)
	for i in points.size():
		var sum := [0.0, 0.0, 0.0, 0.0, 0.0, 0.0]
		for k in per:
			var b := bones[i * per + k]
			if b >= 0 and b < part_of_bone.size():
				sum[part_of_bone[b]] += weights[i * per + k]
		var best := 0
		for k in 6:
			if sum[k] > sum[best]:
				best = k
		out[i] = -1 if best == 5 else cell(points[i], best, joints)
	return out

static func cell(p: Vector3, part: int, j: Dictionary) -> int:
	var t := 0.0
	var a := 0.0
	var reach: Array
	if part == 0:
		t = (p.y - j.hips.y) / (j.neck.y - j.hips.y)
		a = atan2(p.z - j.hips.z, p.x)
		reach = REACH.torso
	elif part <= 2:
		var side := "l" if part == 1 else "r"
		var x: Array = [j["shoulder_" + side], j["elbow_" + side], j["wrist_" + side], j["finger_" + side]]
		var along := _along(p, x)
		t = along[0]
		var c: Vector3 = along[1]
		a = atan2(p.y - c.y, p.z - c.z)
		reach = REACH.arm
	else:
		var side := "l" if part == 3 else "r"
		var x: Array = [j["hip_" + side], j["knee_" + side], j["ankle_" + side], j["toe_" + side]]
		var along := _along(p, x)
		t = along[0]
		var c: Vector3 = along[1]
		a = atan2(p.z - c.z, p.x - c.x)
		reach = REACH.leg
	var row := clampi(int((t - reach[0]) / (reach[1] - reach[0]) * ROWS), 0, ROWS - 1)
	var col := clampi(int((a + PI) / TAU * COLS), 0, COLS - 1)
	return (part * ROWS + row) * COLS + col

## 꺾인 선을 따라 몇 번째 마디쯤인지(0~3)와 그 자리의 선 위의 점
static func _along(p: Vector3, x: Array) -> Array:
	var best := 1e9
	var out := [0.0, x[0]]
	for i in 3:
		var a: Vector3 = x[i]
		var d: Vector3 = x[i + 1] - a
		var t := (p - a).dot(d) / d.length_squared()
		if i > 0: t = maxf(t, 0.0)
		if i < 2: t = minf(t, 1.0)
		var q := a + d * t
		var far := p.distance_squared_to(q)
		if far < best:
			best = far
			out = [i + t, q]
	return out

static func part_of(bone: String) -> int:
	if bone.begins_with("J_Bip_L_"): bone = "Left" + bone.substr(8)
	if bone.begins_with("J_Bip_R_"): bone = "Right" + bone.substr(8)
	if bone in ["Head", "LeftEye", "RightEye", "J_Bip_C_Head"] or "Hair" in bone or "FaceEye" in bone:
		return 5
	var arm := false
	for w: String in ["UpperArm", "LowerArm", "Hand", "Thumb", "Index", "Middle", "Ring", "Little"]:
		arm = arm or (w in bone and not "Hood" in bone)
	var leg := "Leg" in bone or "Foot" in bone or "Toe" in bone
	if arm or leg:
		return (1 if arm else 3) + (0 if bone.begins_with("Left") else 1)
	return 0

## 뼈대가 T자로 섰을 때의 관절 자리
static func joints_of(at: Callable) -> Dictionary:
	var j := { hips = at.call("Hips"), neck = at.call("Neck") }
	for s: Array in [["l", "Left"], ["r", "Right"]]:
		j["shoulder_" + s[0]] = at.call(s[1] + "UpperArm")
		j["elbow_" + s[0]] = at.call(s[1] + "LowerArm")
		j["wrist_" + s[0]] = at.call(s[1] + "Hand")
		j["finger_" + s[0]] = at.call(s[1] + "MiddleDistal")
		j["hip_" + s[0]] = at.call(s[1] + "UpperLeg")
		j["knee_" + s[0]] = at.call(s[1] + "LowerLeg")
		j["ankle_" + s[0]] = at.call(s[1] + "Foot")
		j["toe_" + s[0]] = at.call(s[1] + "Toes")
	return j

## 옷 파일의 표({부위: 16진수 글}) → 칸마다 덮였는가
static func read_cover(table: Dictionary) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(PARTS.size() * ROWS * COLS)
	for i in PARTS.size():
		var text: String = table.get(PARTS[i], "")
		for r in mini(text.length() / 4, ROWS):
			var bits := text.substr(r * 4, 4).hex_to_int()
			for c in COLS:
				if bits & (1 << c):
					out[(i * ROWS + r) * COLS + c] = 1
	return out

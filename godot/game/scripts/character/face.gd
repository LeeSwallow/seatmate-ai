class_name Face
## 표정. VRoid 모델의 세부 모양(Fcl_*)을 직접 움직인다. (웹 face.ts)
## 'smirk'에 쓰는 한쪽 입꼬리 모양은 가져올 때 만든다(scripts/character/vrm_post_import.gd).

const PARTS := {
	happy = { all_joy = 1.0 }, angry = { all_angry = 1.0 }, sad = { all_sorrow = 1.0 }, relaxed = { all_fun = 1.0 }, surprised = { all_surprised = 1.0 },
	blink = { eye_close = 1.0 }, aa = { mth_a = 1.0 }, ih = { mth_i = 1.0 }, ou = { mth_u = 1.0 }, ee = { mth_e = 1.0 }, oh = { mth_o = 1.0 },
	smirk = { mth_fun_left = 1.0, eye_fun = 0.45, brw_fun = 0.5, eye_joy_l = 0.12 },
	grin = { mth_fun = 0.9, eye_fun = 0.6, brw_joy = 0.5 },
	pout = { mth_down = 0.35, mth_angry = 0.5, brw_angry = 0.4, eye_angry = 0.2 },
	soft = { mth_fun = 0.8, brw_joy = 0.5, eye_joy = 0.22 },
}

var _mesh: MeshInstance3D
var _shape := {} # 세부 모양 이름 → 번호
var _used := {} # 지난번에 움직인 모양
var missing: Array[String] = []

func _init(mesh: MeshInstance3D) -> void:
	_mesh = mesh
	for i in mesh.mesh.get_blend_shape_count():
		var name := str((mesh.mesh as ArrayMesh).get_blend_shape_name(i)).to_lower()
		var at := name.rfind("fcl_")
		if at >= 0:
			_shape[name.substr(at + 4)] = i
	for key: String in PARTS:
		for part: String in PARTS[key]:
			if not _shape.has(part):
				missing.append(part)

func show_face(weights: Dictionary) -> void:
	var sum := {}
	for key: String in weights:
		var w: float = weights[key]
		if w < 0.001:
			continue
		for part: String in PARTS[key]:
			if _shape.has(part):
				sum[_shape[part]] = minf(1.0, sum.get(_shape[part], 0.0) + PARTS[key][part] * w)
	for i: int in _used:
		if not sum.has(i):
			_mesh.set_blend_shape_value(i, 0)
	for i: int in sum:
		_mesh.set_blend_shape_value(i, sum[i])
	_used = sum

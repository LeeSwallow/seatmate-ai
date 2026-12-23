extends "preview.gd"
## 옷, 캐릭터, 동작, 표정의 미리보기. 캐릭터를 무대에 세우고 갈래마다 다른 조작을 붙인다.

const Doll := preload("doll.gd")
const Turntable := preload("turntable.gd")

var table: Turntable
var doll: Doll
var _pose := "stand"
var _variant := ""
var _compare := false
var _item := "" # 고른 동작이나 표정
var _found: Dictionary = {}
var _worn: Dictionary = {} # 견줄 옷
var _side: RefCounted # 견줄 옷을 부르는 표
var _seat: Node3D


func _who() -> Dictionary:
	if entry.kind == "character":
		return entry
	if entry.kind == "outfit" and not kit.catalog.fits(entry, kit.character.get("id", "")):
		for id: String in entry.item.payload.get("fits", []): # 지금 캐릭터에게 안 맞으면 맞는 캐릭터가 입어 보인다
			if kit.catalog.has(id):
				return kit.catalog.get_entry(id)
	return kit.character


func _outfit() -> Dictionary:
	if entry.kind == "outfit":
		return entry
	if entry.kind == "character":
		return kit.catalog.get_entry(entry.item.payload.get("outfit", ""))
	return kit.outfit


func _paths() -> Array:
	var who := _who()
	var out := []
	if who and who.item.payload.has("scene"):
		out.append(Validator.resolve(who.folder, who.item.payload.scene))
	if entry.kind == "outfit":
		var list: Array = entry.item.payload.get("variants", [])
		_variant = list[0].id if not list.is_empty() else ""
	out.append_array(Doll.files_of(_outfit(), _variant))
	return out


func _build(found: Dictionary) -> String:
	var who := _who()
	if who.is_empty() or not who.item.payload.has("scene"):
		return "캐릭터 모델이 없어 그림으로 보여 줍니다"
	_found = found
	doll = Doll.new()
	table = Turntable.new()
	table.tall = float(who.item.payload.get("height_cm", 160)) / 100.0
	table.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(table)
	table.put_in(doll)
	var wrong := doll.setup(found[Validator.resolve(who.folder, who.item.payload.scene)], kit.motion)
	if wrong != "":
		return wrong
	table.low = _how_low
	table.turning = kit.motion and entry.kind in ["outfit", "character"]
	wrong = doll.dress(_outfit(), found, _variant)
	if wrong != "" and entry.kind == "outfit":
		return wrong
	match entry.kind:
		"motion_pack", "expression_pack":
			table.set_view("upper" if entry.kind == "motion_pack" else "face")
			var rigged := doll.use_rig(table.camera)
			if rigged:
				_sit_on_stool()
			elif entry.kind == "motion_pack":
				return "캐릭터 모듈이 없어 동작을 재생할 수 없습니다"
			var list := _list()
			if not list.is_empty():
				put("item", list[0].id)
	table.settle()
	return ""


# 앉거나 숙여서 머리가 내려온 만큼 카메라도 내려간다
func _how_low() -> float:
	var standing := doll.skeleton.get_bone_global_rest(doll.skeleton.find_bone("Head")).origin.y
	return clampf(standing - doll.head.y, -0.2, 0.9)


func _list() -> Array:
	return entry.item.payload.get("motions" if entry.kind == "motion_pack" else "expressions", [])


func controls() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not ready_now:
		return out
	if entry.kind in ["motion_pack", "expression_pack"]:
		var items := _list().map(func(m: Dictionary) -> Dictionary: return {"id": m.id, "label": m.name})
		out.append({"id": "item", "label": "재생" if entry.kind == "motion_pack" else "표정", "type": "choice", "items": items, "value": _item, "again": true})
	else:
		var variants: Array = entry.item.payload.get("variants", [])
		if variants.size() > 1:
			out.append({"id": "variant", "label": "색", "type": "choice", "items": variants.map(func(v: Dictionary) -> Dictionary: return {"id": v.id, "label": v.name, "swatch": v.swatch}), "value": _variant})
		var skip: Array = _outfit().get("item", {}).get("payload", {}).get("skip_poses", []) # 옷감이 아직 버티지 못하는 자세
		var poses := doll.poser.poses.keys().filter(func(k: String) -> bool: return not k in skip).map(func(k: String) -> Dictionary: return {"id": k, "label": doll.poser.poses[k].label})
		if poses.size() > 1:
			out.append({"id": "pose", "label": "자세", "type": "choice", "items": poses, "value": _pose})
	out.append({"id": "view", "label": "거리", "type": "choice", "items": Turntable.VIEWS.keys().map(func(k: String) -> Dictionary: return {"id": k, "label": Turntable.VIEWS[k][0]}), "value": table.view})
	out.append({"id": "light", "label": "빛", "type": "choice", "items": Turntable.LIGHTS.keys().map(func(k: String) -> Dictionary: return {"id": k, "label": Turntable.LIGHTS[k].label}), "value": table.light})
	if entry.kind == "outfit" and kit.outfit and kit.outfit.id != entry.id and _who() == kit.character:
		out.append({"id": "compare", "label": "지금 옷과 비교", "type": "toggle", "value": _compare})
	return out


func put(id: String, value: Variant) -> void:
	match id:
		"pose":
			_pose = value
			doll.poser.take(value)
			if value == "sit":
				_sit_on_stool()
			elif _seat:
				_seat.visible = false
		"light":
			table.set_light(value)
		"view":
			table.set_view(value)
		"variant":
			_variant = value
			_wear(entry, value)
		"compare":
			_compare = value
			_wear(kit.outfit if value else entry, "" if value else _variant)
		"item":
			_item = value
			if entry.kind == "motion_pack":
				if doll.rig:
					doll.rig.play(value, {"force": true})
			elif doll.rig and _has_expression(value):
				doll.rig.express(value)
			else:
				for e: Dictionary in _list():
					if e.id == value:
						doll.express(e.get("shapes", {}))
	controls_changed.emit()


func _has_expression(id: String) -> bool:
	return doll.rig.library.manifest.get("expressions", {}).has(id)


# 다른 옷의 파일은 그때 부른다. 부르는 동안에는 입던 옷을 그대로 둔다
func _wear(outfit: Dictionary, variant: String) -> void:
	if _side:
		_side.cancel()
		_side = null
	var need := Doll.files_of(outfit, variant)
	if need.all(func(p: String) -> bool: return _found.has(p)):
		doll.dress(outfit, _found, variant)
		return
	_side = kit.loader.load_all(need)
	_side.done.connect(func(more: Dictionary) -> void:
		_side = null
		if ended:
			return
		_found.merge(more)
		doll.dress(outfit, _found, variant))
	_side.failed.connect(func(_m: String) -> void: _side = null)


func _sit_on_stool() -> void:
	if _seat == null:
		_seat = Node3D.new()
		var top := MeshInstance3D.new()
		var mesh := CylinderMesh.new()
		mesh.top_radius = 0.17
		mesh.bottom_radius = 0.17
		mesh.height = 0.05
		top.mesh = mesh
		var leg := MeshInstance3D.new()
		var post := CylinderMesh.new()
		post.top_radius = 0.025
		post.bottom_radius = 0.09
		post.height = 1.0
		leg.mesh = post
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("#927255")
		m.roughness = 0.7
		top.material_override = m
		leg.material_override = m
		top.name = "Top"
		leg.name = "Leg"
		_seat.add_child(top)
		_seat.add_child(leg)
		table.put_in(_seat)
	_seat.visible = true
	_place_stool()


# 의자는 엉덩이를 따라간다
func _process(_dt: float) -> void:
	if _seat and _seat.visible:
		_place_stool()


func _place_stool() -> void:
	var height: float = doll.poser.poses.sit.seat
	var at := Vector3.ZERO
	if doll.rig:
		at = doll.hips
		height = maxf(0.2, at.y - 0.1)
	_seat.get_node("Top").position = Vector3(at.x, height - 0.03, at.z - 0.06)
	_seat.get_node("Leg").position = Vector3(at.x, height * 0.5 - 0.03, at.z - 0.06)
	_seat.get_node("Leg").scale.y = height


func bytes() -> int:
	var seen := {}
	var total := Memory.of_node(self, seen)
	for path: String in _found: # 갈아입으려고 들고 있는 옷까지 센다
		total += Memory.of_resource(_found[path], seen)
	return total


func _release() -> void:
	if _side:
		_side.cancel()
	if doll:
		doll.release()
	_found.clear()

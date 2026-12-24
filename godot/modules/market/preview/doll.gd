extends Node3D
## 미리보기 속의 캐릭터. 본 앱의 캐릭터와 재질을 나눠 쓰지 않으므로 무엇을 입혀도 본 앱은 그대로다.
## 옷을 다 입기 전이나 옷을 못 입었을 때는 몸을 보여 주지 않고 기본 옷으로 돌린다.

const Poser := preload("poser.gd")
const Validator := preload("../schema/validator.gd")
const RIG := "res://modules/character/core/character_rig.gd"
const Look := preload("res://modules/look/look.gd")
# 살에만 곱하는 색(선형). 상점에는 밝은 곳을 눌러 주는 본 앱의 필름이 없어서, 흰 옷이 희게 보일 만큼 비추면 살이 먼저 하얘진다
const SKIN := Color(0.88, 0.82, 0.84)

var skeleton: Skeleton3D
var poser: Poser
var rig: Node # 캐릭터 모듈의 몸. 있으면 동작과 표정을 여기로 보낸다
var motion := true
var wearing := ""
var head := Vector3.ZERO # 지금 머리와 엉덩이의 자리. 동작 모듈이 움직인 뒤의 값이다
var hips := Vector3.ZERO
var _avatar: Node3D
var _slots: Array[Dictionary] = [] # { name, material, node, surface, main, shade }
var _extra: Array[Node] = [] # 옷 GLB에서 옮겨 온 것
var _hidden: Array[Dictionary] = []
var _face: MeshInstance3D
var _shapes: Dictionary[String, int] = {}
var _face_now: Dictionary[int, float] = {}
var _face_want: Dictionary[int, float] = {}


## 문제가 있으면 까닭을, 없으면 빈 글을 돌려준다
func setup(scene: PackedScene, move: bool) -> String:
	motion = move
	var made := scene.instantiate()
	if not made is Node3D:
		made.free()
		return "캐릭터 모델을 읽을 수 없습니다"
	_avatar = made
	add_child(_avatar)
	var found := _avatar.find_children("*", "Skeleton3D", true, false)
	if found.is_empty():
		return "사람 뼈대가 없는 캐릭터입니다"
	skeleton = found[0]
	for p: AnimationPlayer in _avatar.find_children("*", "AnimationPlayer", true, false):
		p.active = false
	_make_private()
	poser = Poser.new(skeleton)
	if not poser.ok():
		return "사람 뼈대가 없는 캐릭터입니다"
	skeleton.skeleton_updated.connect(_read_spots)
	_read_spots()
	return ""


# 동작 모듈은 SkeletonModifier3D로 움직여서, 마지막 자세는 이 신호 안에서만 읽을 수 있다
func _read_spots() -> void:
	head = skeleton.get_bone_global_pose(skeleton.find_bone("Head")).origin
	hips = skeleton.get_bone_global_pose(skeleton.find_bone("Hips")).origin


# 재질을 하나씩 새로 만들어 끼운다. 가져온 모델의 재질은 앱 전체가 함께 쓰기 때문이다
func _make_private() -> void:
	var copies := {}
	for node: MeshInstance3D in _avatar.find_children("*", "MeshInstance3D", true, false):
		node.extra_cull_margin = 0.4
		for i in node.mesh.get_surface_count():
			var m := node.get_active_material(i)
			if m == null:
				continue
			if not copies.has(m):
				var c := m.duplicate() as Material
				c.resource_name = m.resource_name
				if m.next_pass:
					c.next_pass = m.next_pass.duplicate()
				if c is ShaderMaterial: # 본 앱이 그 시각의 노출을 원래 재질에 적어 둔다. 베낀 뒤 가운데 값으로 되돌린다
					var t := Look.Tone.paint(c, c.resource_name)
					Look.Tone.expose(t, Look.Tone.still(), SKIN if t.kind in ["face", "skin", "line"] else Color.WHITE)
				if m.has_meta(&"plain"): # 하린이 다른 옷을 입고 있다. 처음 입고 온 옷으로 되돌려 두고 시작한다
					_paint(c, m.get_meta(&"plain")[0], m.get_meta(&"plain")[1])
				copies[m] = c
			var own: Material = copies[m]
			node.set_surface_override_material(i, own)
			_slots.append({"name": own.resource_name, "material": own, "node": node, "surface": i, "main": _read(own, "_MainTex"), "shade": _read(own, "_ShadeTexture")})
		if node.mesh.get_blend_shape_count() > _shapes.size():
			_face = node
			_shapes.clear()
			for i in node.mesh.get_blend_shape_count():
				_shapes[_plain(node.mesh.get_blend_shape_name(i))] = i


static func _plain(name: String) -> String:
	var n := name.to_lower()
	var at := n.rfind("fcl_")
	return n.substr(at + 4) if at >= 0 else n


static func _read(m: Material, name: String) -> Texture2D:
	if m is ShaderMaterial:
		return m.get_shader_parameter(name)
	return m.albedo_texture if m is BaseMaterial3D and name == "_MainTex" else null


# ── 옷 ──

## 옷을 입히는 데 필요한 파일
static func files_of(outfit: Dictionary, variant := "") -> Array:
	var out := []
	if outfit.is_empty():
		return out
	var p: Dictionary = outfit.item.payload
	if p.has("scene"):
		out.append(Validator.resolve(outfit.folder, p.scene))
	for set_: Dictionary in _textures(p, variant).values():
		for name: String in set_.values():
			out.append(Validator.resolve(outfit.folder, name))
	return out


static func _textures(p: Dictionary, variant: String) -> Dictionary:
	var out: Dictionary = p.get("textures", {}).duplicate(true)
	for v: Dictionary in p.get("variants", []):
		if v.id == variant:
			out.merge(v.get("textures", {}), true)
	return out


## 입힌다. 입을 수 없으면 기본 옷으로 돌아가고 까닭을 돌려준다
func dress(outfit: Dictionary, found: Dictionary, variant := "") -> String:
	undress()
	if outfit.is_empty():
		return ""
	wearing = outfit.id
	var p: Dictionary = outfit.item.payload
	for slot: String in _textures(p, variant):
		var set_: Dictionary = _textures(p, variant)[slot]
		if not set_.has("albedo"):
			continue
		var t: Texture2D = found.get(Validator.resolve(outfit.folder, set_.albedo))
		var hit := false
		for s in _slots:
			if t and s.name.contains(slot):
				_paint(s.material, t, t)
				hit = true
		if not hit and not p.has("scene"):
			undress()
			return "이 캐릭터에는 맞지 않는 옷입니다"
	if p.has("scene"):
		var wrong := _put_on(found.get(Validator.resolve(outfit.folder, p.scene)), p.get("hides", []))
		if wrong != "":
			undress()
			return wrong
	return ""


## 처음 입고 있던 옷으로 돌린다
func undress() -> void:
	wearing = ""
	for n in _extra:
		n.queue_free()
	_extra.clear()
	for h in _hidden:
		h.node.set_surface_override_material(h.surface, h.material)
	_hidden.clear()
	for s in _slots:
		_paint(s.material, s.main, s.shade)


# GLB의 옷 조각을 캐릭터의 뼈대로 옮긴다. 하나라도 뼈가 안 맞으면 입지 않는다
func _put_on(scene: Variant, hides: Array) -> String:
	if not scene is PackedScene:
		return "옷 파일을 읽을 수 없습니다"
	var made: Node = scene.instantiate()
	var parts := made.find_children("*", "MeshInstance3D", true, false)
	if parts.is_empty():
		made.free()
		return "옷 파일에 모델이 없습니다"
	for part: MeshInstance3D in parts:
		if part.skin == null:
			continue
		for i in part.skin.get_bind_count():
			var bone := part.skin.get_bind_name(i)
			if bone != &"" and skeleton.find_bone(bone) < 0:
				made.free()
				return "이 캐릭터의 뼈대에 맞지 않는 옷입니다(%s)" % bone
	for part: MeshInstance3D in parts:
		part.owner = null
		part.get_parent().remove_child(part)
		if part.skin:
			skeleton.add_child(part)
			part.skeleton = NodePath("..")
		else: # 모자처럼 뼈 하나에 붙는 것
			var hold := BoneAttachment3D.new()
			hold.bone_name = part.get_meta("bone", "Head")
			skeleton.add_child(hold)
			hold.add_child(part)
			_extra.append(hold)
			continue
		part.extra_cull_margin = 0.4
		_extra.append(part)
	made.free()
	var none := StandardMaterial3D.new()
	none.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	none.albedo_color = Color(0, 0, 0, 0)
	none.alpha_scissor_threshold = 0.5
	for s in _slots:
		for name: String in hides:
			if s.name.contains(name) and not s.name.contains("SKIN"): # 살갗은 숨기지 않는다. 몸이 비어 보인다
				_hidden.append(s)
				s.node.set_surface_override_material(s.surface, none)
	return ""


static func _paint(m: Material, main: Texture2D, shade: Texture2D) -> void:
	for layer: Material in [m, m.next_pass]:
		if layer is ShaderMaterial:
			layer.set_shader_parameter("_MainTex", main)
			layer.set_shader_parameter("_ShadeTexture", shade)
		elif layer is BaseMaterial3D:
			layer.albedo_texture = main


# ── 몸과 얼굴 ──

## 캐릭터 모듈의 몸을 잇는다. 없으면 false
func use_rig(camera: Camera3D) -> bool:
	if rig:
		return true
	if not ResourceLoader.exists(RIG):
		return false
	var script := load(RIG) as Script
	if script == null or not script.can_instantiate():
		return false
	rig = script.new()
	add_child(rig)
	if not rig.attach(_avatar, "res://modules/character", {"camera": camera, "user_dir": "user://market_preview_none", "keep_shapes": true}):
		rig.queue_free()
		rig = null
		return false
	return true


## shapes: { "Fcl_ALL_Joy" 또는 "all_joy": 0~1 }
func express(shapes: Dictionary) -> void:
	_face_want.clear()
	for name: String in shapes:
		var at: int = _shapes.get(_plain(name), -1)
		if at >= 0:
			_face_want[at] = float(shapes[name])


func _process(dt: float) -> void:
	if poser == null or rig:
		return
	poser.step(minf(dt, 0.1), motion)
	if _face == null:
		return
	var k := 1.0 - exp(-dt * 10.0) if motion else 1.0
	for i: int in _face_want:
		if not _face_now.has(i):
			_face_now[i] = 0.0
	for i: int in _face_now:
		_face_now[i] = lerpf(_face_now[i], _face_want.get(i, 0.0), k)
		_face.set_blend_shape_value(i, _face_now[i])
	var lid: int = _shapes.get("eye_close", -1)
	if lid >= 0 and _face_want.is_empty():
		_face.set_blend_shape_value(lid, poser.blink(motion))


func release() -> void:
	if rig:
		rig.detach()
		rig = null

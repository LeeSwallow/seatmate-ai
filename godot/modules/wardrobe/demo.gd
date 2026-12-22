extends Node
## 옷장의 시연이자 탈의실. 하린에게 옷을 입히고 정해 둔 자세로 세워 1920×1080으로 찍는다.
##
## 사진만 찍고 끝내기(README의 "탈의실"):
##   godot --path godot/modules/wardrobe/dev res://modules/wardrobe/demo.tscn -- --wear stripe_tee,straight_jeans --shots <폴더>
##   --wear     옷 폴더의 id. "id:색"으로 색을 고른다. 빼면 마켓의 첫 옷 차림
##   --item     마켓 항목의 id(outfit.varsity-jacket 등). --wear 대신 쓴다
##   --shots    찍은 그림을 둘 폴더. 빼면 창을 띄워 둔다
##   --views    찍을 구도. 빼면 typing,typing_side,asleep,raised,front,back
##              더 있는 것: hands(손목), feet(발), sit_front(책상을 치운 앉은 다리), sit_back(앉은 등)
##   --name     그림 이름의 앞머리. 빼면 --item이나 옷 id
##   --thumb    마켓의 대표 그림(480×600)을 이 경로에 쓴다
##   --colors   옷마다 파는 색을 하나도 빼지 않고 한 장씩 찍는다(--shots와 함께). 고르려면 "--colors stripe_tee,crew_socks".
##              구도는 옷의 자리에 맞춘다(COLOR_VIEW). --views를 주면 그 구도로 찍는다
##
## 창을 띄웠을 때: 1~6 구도, Q/W/E/R/T 옷 하나씩 입고 벗기, 0 기본 옷

const Module := preload("wardrobe_module.gd")
const Closet := preload("core/closet.gd")
const Poser := preload("core/poser.gd")
const Fake := preload("tests/fake_ctx.gd")
const AVATAR := "res://assets/character/character.vrm"
const DESK := "res://assets/props/lecture_desk.glb"
const SIZE := Vector2i(1920, 1080)

## 구도: 자세, 카메라 자리, 보는 곳, 화각. 좌표는 자리 기준(앞 +Z, 하린의 왼쪽 +X)
const VIEWS := {
	"typing": { pose = "typing", from = Vector3(-0.78, 1.28, 1.38), to = Vector3(0.02, 0.93, 0.16), fov = 34.0, label = "앉아서 타자" },
	"typing_side": { pose = "typing", from = Vector3(-1.75, 0.98, 0.42), to = Vector3(0.0, 0.78, 0.12), fov = 36.0, label = "앉아서 타자(옆)" },
	"asleep": { pose = "asleep", from = Vector3(0.95, 1.36, 1.2), to = Vector3(0.0, 0.86, 0.26), fov = 36.0, label = "책상에 엎드려 잠" },
	"raised": { pose = "raised", from = Vector3(0.55, 1.12, 3.0), to = Vector3(0.0, 1.0, 0.0), fov = 38.0, label = "두 팔 들기" },
	"front": { pose = "stand", from = Vector3(0.35, 0.98, 2.85), to = Vector3(0.0, 0.84, 0.0), fov = 36.0, label = "서기(앞)" },
	"back": { pose = "stand", from = Vector3(-0.35, 0.98, -2.85), to = Vector3(0.0, 0.84, 0.0), fov = 36.0, label = "서기(뒤)" },
	"hands": { pose = "typing", from = Vector3(-0.42, 1.12, 0.92), to = Vector3(0.0, 0.84, 0.3), fov = 32.0, label = "타자 치는 손목" },
	"feet": { pose = "stand", from = Vector3(0.42, 0.3, 0.78), to = Vector3(0.0, 0.08, 0.04), fov = 30.0, label = "발" },
	"neck": { pose = "stand", from = Vector3(0.1, 1.36, 0.62), to = Vector3(0.0, 1.26, 0.0), fov = 30.0, label = "목둘레 가까이" },
	"shoes": { pose = "stand", from = Vector3(0.32, 0.2, 0.55), to = Vector3(0.0, 0.05, 0.06), fov = 30.0, label = "신발 가까이" },
	"shoes_side": { pose = "stand", from = Vector3(-0.66, 0.17, 0.12), to = Vector3(-0.04, 0.05, 0.02), fov = 30.0, label = "신발 옆" },
	"sit_front": { pose = "typing", from = Vector3(0.25, 0.72, 1.6), to = Vector3(0.0, 0.55, 0.1), fov = 40.0, desk = false, label = "앉은 다리(책상을 치우고)" },
	"sit_back": { pose = "typing", from = Vector3(0.55, 1.05, -1.6), to = Vector3(0.0, 0.75, 0.0), fov = 38.0, label = "앉은 등과 허리" },
}
const DEFAULT_VIEWS := ["typing", "typing_side", "asleep", "raised", "front", "back"]
## 대표 그림의 틀: 옷의 자리에 따라 보는 높이(at), 거리(far), 카메라 높이(eye), 옆으로 비킨 몫(side)을 정한다(4:5, 세로 화각 30도).
## 양말과 운동화는 함께 입고 찍히므로 틀을 달리해 두 카드가 같은 그림이 되지 않게 한다
const THUMBS := {
	"upper": { at = 1.16, far = 1.75, eye = 1.3 },
	"lower": { at = 0.5, far = 2.15, eye = 0.75 },
	"ankle": { at = 0.115, far = 0.66, eye = 0.3, side = 0.2 },
	"feet": { at = 0.068, far = 0.46, eye = 0.23, side = 0.85 },
	"full": { at = 0.82, far = 3.35, eye = 0.95 },
}
## 색을 볼 때의 구도
const COLOR_VIEW := { top = "typing", outer = "typing", dress = "front", bottom = "front", socks = "feet", shoes = "shoes" }
const THUMB_OF := { top = "upper", outer = "upper", dress = "full", bottom = "lower", socks = "ankle", shoes = "feet" }
const KEYS := [KEY_Q, KEY_W, KEY_E, KEY_R, KEY_T, KEY_Y, KEY_U, KEY_I]

var view := SubViewport.new()
var world := Node3D.new()
var seat := Node3D.new() # 하린이 앉는 자리. 모든 좌표의 기준
var holder := Node3D.new() # 하린을 앉히거나 세울 때 옮기는 것
var camera := Camera3D.new()
var furniture := Node3D.new()
var chair := Node3D.new()
var desk: Node3D
var model: Node3D
var skeleton: Skeleton3D
var poser: Poser
var wardrobe: Module
var ctx: Dictionary
var label := Label.new()
var current := "front"
var _args := {}


func _ready() -> void:
	_args = _read_args()
	_build_stage()
	if not ResourceLoader.exists(AVATAR):
		_say("캐릭터 파일이 없습니다. dev/link.ps1을 먼저 돌리세요")
		return
	model = (load(AVATAR) as PackedScene).instantiate()
	holder.add_child(model)
	for p: AnimationPlayer in model.find_children("*", "AnimationPlayer", true, false):
		p.active = false
	for m: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		m.extra_cull_margin = 0.6
	skeleton = model.find_child("GeneralSkeleton", true, false)
	poser = Poser.new(skeleton)
	_tone(model)
	ctx = Fake.make()
	wardrobe = Module.new()
	add_child(wardrobe)
	wardrobe.setup(ctx)
	if not wardrobe.attach(model):
		_say("옷장에 캐릭터를 잇지 못했습니다")
		return
	_dress()
	show_view(str(_args.get("views", "front")).split(",")[0] if _args.has("shots") else "front")
	if _args.has("shots") or _args.has("thumb"):
		_shoot.call_deferred()


func _read_args() -> Dictionary:
	var out := {}
	var list := OS.get_cmdline_user_args()
	var i := 0
	while i < list.size():
		var a := list[i]
		if a.begins_with("--"):
			var k := a.substr(2)
			var v := "true"
			if "=" in k:
				v = k.get_slice("=", 1)
				k = k.get_slice("=", 0)
			elif i + 1 < list.size() and not list[i + 1].begins_with("--"):
				v = list[i + 1]
				i += 1
			out[k] = v
		i += 1
	return out


func _dress() -> void:
	var ok := false
	if _args.has("item"):
		var entry := _market_entry(str(_args.item))
		ok = not entry.is_empty() and wardrobe.wear_entry(entry, true)
	elif str(_args.get("wear", "")) == "none":
		wardrobe.reset()
		ok = true
	elif _args.has("wear"):
		ok = wardrobe.wear(Array(str(_args.wear).split(",", false)), {}, true)
	else:
		var first: Array = Closet.find().keys()
		first.sort()
		ok = first.is_empty() or wardrobe.wear(first, {}, true)
	if not ok:
		_say("옷을 입히지 못했습니다. 기본 옷으로 보여 줍니다")


## 마켓 폴더에서 항목 하나를 찾는다. 마켓 모듈 없이 item.json만 읽는다.
## 그림만 바꾸는 옷(카디건, 대학생룩, 오피스룩)은 마켓 모듈의 items에 있다
const MARKET_ITEMS := "res://modules/market/items/outfit"


func _market_entry(id: String) -> Dictionary:
	for root: String in Closet.ROOTS + [MARKET_ITEMS]:
		var found := _find_item(root, id, 0)
		if not found.is_empty():
			return found
	return {}


func _find_item(path: String, id: String, depth: int) -> Dictionary:
	var file := path.path_join("item.json")
	if FileAccess.file_exists(file):
		var item: Variant = JSON.parse_string(FileAccess.get_file_as_string(file))
		if item is Dictionary and item.get("id") == id:
			return { id = id, folder = path, payload = item.get("payload", {}) }
		return {}
	if depth > 3 or not DirAccess.dir_exists_absolute(path):
		return {}
	for sub in DirAccess.get_directories_at(path):
		var found := _find_item(path.path_join(sub), id, depth + 1)
		if not found.is_empty():
			return found
	return {}


# ── 무대 ──

func _build_stage() -> void:
	view.size = SIZE
	view.msaa_3d = Viewport.MSAA_4X
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.own_world_3d = true
	add_child(view)
	var shown := TextureRect.new()
	shown.texture = view.get_texture()
	shown.set_anchors_preset(Control.PRESET_FULL_RECT)
	shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shown.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var layer := CanvasLayer.new()
	add_child(layer)
	layer.add_child(shown)
	label.position = Vector2(24, 18)
	label.add_theme_font_size_override("font_size", 22)
	label.add_theme_color_override("font_color", Color("#3b3330"))
	layer.add_child(label)

	view.add_child(world)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#d8d1ca")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#efe6df")
	env.ambient_light_energy = 0.32
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.ssao_enabled = true
	env.ssao_radius = 0.6
	env.ssao_intensity = 1.2
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("#fff4e8")
	sun.light_energy = 0.62
	sun.shadow_enabled = true
	sun.shadow_blur = 1.5
	sun.directional_shadow_max_distance = 8.0
	sun.rotation = Vector3(deg_to_rad(-48), deg_to_rad(28), 0)
	world.add_child(sun)
	var fill := OmniLight3D.new()
	fill.light_color = Color("#e9eefc")
	fill.light_energy = 0.28
	fill.omni_range = 6.0
	fill.position = Vector3(-1.6, 1.8, 1.6)
	world.add_child(fill)
	var back := OmniLight3D.new()
	back.light_color = Color("#fff1e2")
	back.light_energy = 0.3
	back.omni_range = 6.0
	back.position = Vector3(1.2, 2.0, -2.2)
	world.add_child(back)

	var floor_ := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(12, 12)
	floor_.mesh = plane
	floor_.material_override = _paint("#bfb2a5", 0.9)
	world.add_child(floor_)
	world.add_child(seat)
	seat.add_child(holder)
	seat.add_child(furniture)
	world.add_child(camera)
	camera.current = true
	camera.near = 0.05

	# 책상: 본 앱의 세미나실과 같은 자리(game/scripts/stage/stage.gd의 DESK, _build_seats)
	if ResourceLoader.exists(DESK):
		desk = (load(DESK) as PackedScene).instantiate()
		desk.position = Vector3(0.36, 0, 0.5)
		furniture.add_child(desk)
	else:
		desk = _box(Vector3(1.9, 0.03, 0.8), Vector3(0.36, 0.73, 0.5), _paint("#c9a27a", 0.6), furniture)
	furniture.add_child(chair)
	var ply := _paint("#dcb586", 0.42)
	var steel := _paint("#aeb5c0", 0.35, 0.6)
	_box(Vector3(0.41, 0.014, 0.4), Vector3(0, 0.446, -0.02), ply, chair)
	var rest := _box(Vector3(0.4, 0.25, 0.013), Vector3(0, 0.79, -0.235), ply, chair)
	rest.rotation.x = -0.14
	for s in [-1, 1]:
		_box(Vector3(0.022, 0.9, 0.022), Vector3(s * 0.185, 0.45, -0.24), steel, chair)
		_box(Vector3(0.022, 0.43, 0.022), Vector3(s * 0.19, 0.215, 0.17), steel, chair)


func _box(size: Vector3, at: Vector3, m: Material, parent: Node3D) -> MeshInstance3D:
	var b := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	b.mesh = mesh
	b.material_override = m
	b.position = at
	parent.add_child(b)
	return b


static func _paint(hex: String, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(hex)
	m.roughness = rough
	m.metallic = metal
	return m


## 본 앱과 같은 만화풍 그늘(game/scripts/character/wardrobe.gd의 _tone). 옷은 윗옷 재질에서 이 값을 베껴 간다
static func _tone(root: Node) -> void:
	var seen := {}
	for node: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		for i in node.mesh.get_surface_count():
			var m := node.mesh.surface_get_material(i) as ShaderMaterial
			if m == null or seen.has(m):
				continue
			seen[m] = true
			var n := m.resource_name.to_lower()
			if "eye" in n:
				continue
			var hair := "hair" in n
			var skin := "skin" in n or "face" in n
			var toony := 0.7 if hair else 0.85
			var shift := 0.5 if "face" in n else 0.15 if skin else -0.05
			m.set_shader_parameter("_ShadeColor", Color("#8a6f86") if hair else Color("#f3c4b4") if skin else Color("#c8b3b8"))
			m.set_shader_parameter("_ShadeShift", -1 + toony - shift)
			m.set_shader_parameter("_ShadeToony", (toony + shift) / (2 - toony + shift))
			m.set_shader_parameter("_RimColor", Color("#5a4438") if hair else Color("#2c2420"))
			m.set_shader_parameter("_RimFresnelPower", 3.2 if hair else 5.0)
			m.set_shader_parameter("_RimLift", 0.02)
			m.set_shader_parameter("_RimLightingMix", 1.0)


# ── 구도 ──

func show_view(name: String) -> void:
	if not VIEWS.has(name):
		return
	current = name
	var v: Dictionary = VIEWS[name]
	poser.take(v.pose)
	var sit := poser.seated(v.pose)
	holder.position = Vector3(0, poser.drop(v.pose), -0.02 if sit else 0.0)
	_restart_hair()
	furniture.visible = sit
	desk.visible = v.get("desk", true)
	camera.fov = v.fov
	camera.position = v.from
	camera.look_at(v.to)
	var worn := ", ".join(wardrobe.garments) if not wardrobe.garments.is_empty() else "기본 옷"
	label.text = "%s · %s" % [v.label, worn]
	label.visible = not _args.has("shots")


## 자세를 갑자기 바꾸면 머리카락의 흔들리는 뼈가 앞 자세의 자리에서 튀어 머리에 걸린 채 선다.
## 새 자세에서 처음부터 다시 늘어뜨린다(godot-vrm의 vrm_secondary.gd는 colliders_changed가 켜지면 새로 세운다)
func _restart_hair() -> void:
	for node: Node in model.find_children("*", "", true, false):
		if "colliders_changed" in node and "spring_bones" in node:
			node.colliders_changed = true


func _say(text: String) -> void:
	label.text = text
	push_warning(text)


func _shoot() -> void:
	var out := str(_args.get("shots", ""))
	if out != "" and _args.has("colors"):
		await _shoot_colors(out)
	elif out != "":
		DirAccess.make_dir_recursive_absolute(out)
		var list := str(_args.get("views", ",".join(DEFAULT_VIEWS))).split(",", false)
		var tag := str(_args.get("name", _args.get("item", "_".join(wardrobe.garments) if not wardrobe.garments.is_empty() else "default")))
		for name in list:
			await _snap(name, out.path_join("%s_%s.png" % [tag, name]))
	if _args.has("thumb"):
		await _thumbnail(str(_args.thumb))
	get_tree().quit()


func _snap(name: String, path: String) -> void:
	show_view(name)
	for i in 40: # 머리카락의 흔들리는 뼈가 자리를 잡을 때까지
		await RenderingServer.frame_post_draw
	view.get_texture().get_image().save_png(path)
	print("찍음 ", path)


## 옷마다 파는 색을 모두 찍는다. 함께 입는 옷은 마켓에서 고를 때와 같다(item.json의 x-with)
func _shoot_colors(out: String) -> void:
	DirAccess.make_dir_recursive_absolute(out)
	var folders := Closet.find()
	var ids: Array = Array(str(_args.colors).split(",", false)) if str(_args.colors) != "true" else folders.keys()
	ids.sort()
	for id: String in ids:
		if not folders.has(id):
			push_error("옷 폴더가 없습니다: " + id)
			continue
		var wear := Closet.read(folders[id])
		var item: Variant = JSON.parse_string(FileAccess.get_file_as_string(str(folders[id]).path_join("item.json")))
		var goes: Array = item.get("payload", {}).get("x-with", []) if item is Dictionary else []
		var views := str(_args.get("views", COLOR_VIEW.get(str(wear.slot), "front"))).split(",", false)
		for color: String in wear.variants:
			if not wardrobe.wear(["%s:%s" % [id, color]] + goes, {}, true):
				push_error("옷을 입히지 못했습니다: %s:%s" % [id, color])
				continue
			for name in views:
				await _snap(name, out.path_join("%s_%s_%s.png" % [id, color, name]))


## 마켓 카드의 대표 그림. 서 있는 하린을 4:5로 담는다. 옷의 자리에 맞춰 상반신, 하반신, 발을 크게 담는다
func _thumbnail(path: String) -> void:
	show_view("front")
	view.size = Vector2i(960, 1200)
	var frame: Dictionary = THUMBS.full
	if not wardrobe.garments.is_empty():
		var wear := Closet.read(str(wardrobe.closet.get(wardrobe.garments[0], "")))
		frame = THUMBS[THUMB_OF.get(str(wear.get("slot", "")), "full")]
	camera.fov = 30.0
	camera.position = Vector3(frame.far * frame.get("side", 0.13), frame.eye, frame.far)
	camera.look_at(Vector3(0, frame.at, 0))
	label.visible = false
	for i in 6:
		await RenderingServer.frame_post_draw
	var img := view.get_texture().get_image()
	img.resize(480, 600, Image.INTERPOLATE_LANCZOS)
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if path.get_extension() == "webp":
		img.save_webp(path, true, 0.9)
	else:
		img.save_png(path)
	print("대표 그림 ", path)
	view.size = SIZE


func _unhandled_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or wardrobe == null:
		return
	var key: int = event.keycode
	if key >= KEY_1 and key <= KEY_6:
		show_view(DEFAULT_VIEWS[key - KEY_1])
	elif key == KEY_0:
		wardrobe.reset()
		show_view(current)
	elif key in KEYS:
		var all: Array = Closet.find().keys()
		all.sort()
		var i := KEYS.find(key)
		if i < all.size():
			var now := wardrobe.garments.duplicate()
			if all[i] in now:
				now.erase(all[i])
			else:
				now.append(all[i])
			if now.is_empty():
				wardrobe.reset()
			else:
				wardrobe.wear(now, {}, true)
			show_view(current)

extends SceneTree
## 명암을 화소로 잰다. 본 앱의 세 시각, 창 쪽으로 돌린 얼굴, 옷 맞춤 무대에서 같은 자리를 보고, 상점에서는 그려 입힌 치마와 흰 옷을 본다.
##   godot --path godot --audio-driver Dummy --resolution 320x180 --position 5000,5000 -s res://modules/look/tests/run.gd
## 그림을 그려야 하므로 창이 있어야 한다. --headless로 돌리면 재지 못했다고 알리고 1로 끝난다.
## 숫자는 손으로 본 그림(compare.png의 C)과 그 전의 평평한 그림 사이에 그은 선이다. 들었다고 끝이 아니다. 바꾼 뒤에는 그림도 본다.

const SIZE := Vector2i(960, 540)
const FLAT := 0.68 # 얼굴의 그늘/양지 밝기. 이보다 크면 평평하다
const MUDDY := 0.22 # 이보다 작으면 그늘이 새까맣다
const WHITE := 0.02 # 하얗게 날아간 살의 몫
const SAME := 0.06 # 무대가 달라도 양지의 살빛은 이만큼까지만 다르다(색마다, 화면 값)
const PALE := 0.84 # 흰 옷의 가운데값(화면 값). 이보다 어두우면 회색이나 분홍으로 보인다
const PINK := 0.012 # 흰 옷에서 빨강과 파랑의 평균이 초록보다 이만큼까지만 크다
const CREASE := 0.8 # 치마 가운데에서 가장 어두운 세로줄의 밝기(가운데값에 견준 몫). 이보다 작으면 반바지처럼 갈라져 보인다

var _wrong := 0


func _init() -> void:
	root.unfocusable = true
	_run.call_deferred()


func _run() -> void:
	if DisplayServer.get_name() == "headless":
		print("재지 못했다: 창 없이는 그림을 그리지 않는다. --headless를 빼고 다시 돌린다")
		quit(1)
		return
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	root.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	root.content_scale_size = SIZE
	var fitting := await _fitting() # 본 앱이 재질의 노출을 바꾸기 전에 잰다
	var day := await _app()
	var far := maxf(absf(fitting.lit.r - day.lit.r), maxf(absf(fitting.lit.g - day.lit.g), absf(fitting.lit.b - day.lit.b)))
	_ok(far <= SAME, "옷 맞춤과 본 앱의 낮이 같은 살빛이다 (차이 %.3f)" % far)
	_ok(await _skirts(), "치마를 끝까지 쟀다") # 도중에 스크립트가 틀리면 남은 검사가 조용히 빠진다
	_ok(await _whites(), "흰 옷을 끝까지 쟀다")
	print("명암 시험: %s" % ("모두 통과" if _wrong == 0 else "%d개 실패" % _wrong))
	quit(mini(_wrong, 1))


func _app() -> Dictionary:
	seed(5)
	var main: Node3D = (load("res://app/main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	main.rig.set_shot("close", true)
	await _wait(90)
	main.harin.set_process(false) # 같은 자세에서 시각만 바꾼다
	main.rig.set_process(false)
	var skeleton: Skeleton3D = main.harin.skeleton
	var day := {}
	for hour: float in [13.0, 18.3, 22.0]:
		main.set_hour(hour)
		await _wait(12)
		var seen := await _look(root, main.rig, skeleton)
		_judge("본 앱 %s시" % hour, seen)
		_ok(seen.neck <= seen.warm * 1.12, "본 앱 %s시: 목이 얼굴의 그늘보다 주황이 짙지 않다 (빨강/파랑 목 %.2f, 얼굴 %.2f)" % [hour, seen.neck, seen.warm])
		if hour == 13.0:
			day = seen
	main.set_hour(13.0)
	var head := skeleton.find_bone("Head")
	var straight := skeleton.get_bone_pose_rotation(head)
	for turn: int in [20, 35]: # 창 쪽으로 돌면 얼굴이 빛을 바로 받는다
		skeleton.set_bone_pose_rotation(head, straight * Quaternion(Vector3.UP, deg_to_rad(turn)))
		await _wait(12)
		_judge("본 앱 13시, 창 쪽으로 %d도" % turn, await _look(root, main.rig, skeleton))
	main.queue_free()
	await _wait(4)
	return day


func _fitting() -> Dictionary:
	var stage: Node = (load("res://modules/wardrobe/demo.tscn") as PackedScene).instantiate()
	root.add_child(stage)
	stage.show_view("neck")
	await _wait(60)
	var seen := await _look(stage.view, stage.camera, stage.skeleton)
	_judge("옷 맞춤", seen)
	stage.queue_free()
	await _wait(4)
	return seen


## 대학생룩과 오피스룩의 치마는 통 넓은 바지에 그린 것이다. 두 다리 사이를 가로질러 재서, 가랑이의 골이 비치지 않는지 본다
func _skirts() -> bool:
	var table: Control = load("res://modules/market/preview/turntable.gd").new()
	table.size = Vector2(600, 700)
	table.turning = false
	root.add_child(table)
	var doll: Node3D = load("res://modules/market/preview/doll.gd").new()
	table.put_in(doll)
	doll.setup(load("res://assets/character/character.vrm"), false)
	table.settle()
	for id: String in ["campus", "office"]:
		var folder := "res://modules/market/items/outfit/%s" % id
		var outfit := { id = id, folder = folder, item = JSON.parse_string(FileAccess.get_file_as_string(folder + "/item.json")) }
		var found := {}
		for path: String in doll.files_of(outfit):
			found[path] = load(path)
		_ok(doll.dress(outfit, found) == "", "상점: %s을 입었다" % outfit.item.name)
		for light: String in table.LIGHTS:
			table.set_light(light)
			await _wait(8)
			var worst := await _crease(table)
			_ok(worst >= CREASE, "상점의 %s, %s: 치마가 한 장의 천으로 보인다 (가장 어두운 세로줄 %.2f)" % [table.LIGHTS[light].label, outfit.item.name, worst])
	table.queue_free()
	await _wait(4)
	return true


## 상점에서 흰 티셔츠와 흰 운동화를 입혀 희게 보이는지, 그만큼 비추어도 얼굴이 하얗게 날아가지 않는지 본다
func _whites() -> bool:
	var Plans: Script = load("res://modules/wardrobe/core/plans.gd")
	var table: Control = load("res://modules/market/preview/turntable.gd").new()
	table.size = Vector2(900, 700)
	table.turning = false
	root.add_child(table)
	var doll: Node3D = load("res://modules/market/preview/doll.gd").new()
	table.put_in(doll)
	doll.setup(load("res://assets/character/character.vrm"), false)
	var dresser: Node = load("res://modules/wardrobe/core/dresser.gd").new()
	doll.add_child(dresser)
	var plan: Dictionary = Plans.new().of_garments("white", ["stripe_tee:white", "court_sneakers:white"])
	var found := {}
	for path: String in Plans.paths(plan):
		found[path] = Plans.load_now(path)
	var made: Dictionary = Plans.assemble(plan, found)
	_ok(dresser.setup(doll.skeleton) and not made.has("error"), "상점: 흰 티셔츠와 흰 운동화를 입었다")
	dresser.dress(made.get("set", {}))
	for light: String in table.LIGHTS:
		table.set_light(light)
		table.set_view("face")
		table.settle()
		await _wait(8)
		var seen := await _look(table.world, table.camera, doll.skeleton)
		_judge("상점의 %s" % table.LIGHTS[light].label, seen)
		_ok(seen.neck <= seen.warm * 1.12, "상점의 %s: 목이 얼굴의 그늘보다 주황이 짙지 않다 (빨강/파랑 목 %.2f, 얼굴 %.2f)" % [table.LIGHTS[light].label, seen.neck, seen.warm])
	table.set_light("day")
	table.set_view("upper")
	table.settle()
	await _wait(8)
	_pale("흰 티셔츠", await _patch(table, [_bone(doll, "Spine"), _bone(doll, "UpperChest")], 0.07))
	table.set_view("low")
	table.settle()
	await _wait(8)
	var shoes := await _patch(table, [_bone(doll, "LeftToes"), _bone(doll, "RightToes")], 0.03)
	_pale("흰 운동화", shoes)
	var floor_ := await _patch(table, [Vector3(-0.3, 0, 0.1), Vector3(-0.3, 0, 0.2)], 0.03)
	_ok(shoes.get_luminance() > floor_.get_luminance() + 0.03, "상점의 낮: 흰 운동화가 발판보다 희다 (운동화 %.2f, 발판 %.2f)" % [shoes.get_luminance(), floor_.get_luminance()])
	table.queue_free()
	await _wait(4)
	return true


func _pale(what: String, c: Color) -> void:
	var pink := (c.r + c.b) / 2.0 - c.g
	_ok(c.get_luminance() >= PALE and pink <= PINK, "상점의 낮: %s가 희게 보인다 (밝기 %.2f, 분홍 %.3f, #%s)" % [what, c.get_luminance(), pink, c.to_html(false)])


func _bone(doll: Node3D, name: String) -> Vector3:
	return doll.skeleton.global_transform * doll.skeleton.get_bone_global_pose(doll.skeleton.find_bone(name)).origin


## 화면에 옮긴 점들의 둘레(half m)에서 밝기가 가운데인 색. 외곽선과 봉제선은 어두운 쪽이라 가운데값에 들지 않는다
func _patch(table: Control, spots: Array, half: float) -> Color:
	await RenderingServer.frame_post_draw
	var picture: Image = table.world.get_texture().get_image()
	var all: Array[Color] = []
	for spot: Vector3 in spots:
		var at: Vector2 = table.camera.unproject_position(spot)
		var wide: float = at.distance_to(table.camera.unproject_position(spot + table.camera.global_basis.x * half))
		var box := Rect2i(Rect2(at - Vector2(wide, wide), Vector2(wide, wide) * 2.0)).intersection(Rect2i(Vector2i.ZERO, picture.get_size()))
		for y in range(box.position.y, box.end.y):
			for x in range(box.position.x, box.end.x):
				all.append(picture.get_pixel(x, y))
	if all.size() < 100:
		return Color.BLACK
	all.sort_custom(func(a: Color, b: Color) -> bool: return a.get_luminance() < b.get_luminance())
	return _mean(all.slice(int(all.size() * 0.45), int(all.size() * 0.55)))


## 엉덩이와 무릎의 가운데 높이에서, 두 다리뼈 사이의 세로줄마다 밝기를 재어 가장 어두운 것 / 가운데값
func _crease(table: Control) -> float:
	await RenderingServer.frame_post_draw
	var picture: Image = table.world.get_texture().get_image()
	var skeleton: Skeleton3D = table.world.find_children("*", "Skeleton3D", true, false)[0]
	var ends: Array[Vector2] = []
	for side: String in ["Right", "Left"]:
		var hip := skeleton.get_bone_global_pose(skeleton.find_bone(side + "UpperLeg")).origin
		var knee := skeleton.get_bone_global_pose(skeleton.find_bone(side + "LowerLeg")).origin
		ends.append(table.camera.unproject_position(skeleton.global_transform * ((hip + knee) / 2.0)))
	var row: Array[float] = []
	for x in range(int(minf(ends[0].x, ends[1].x)), int(maxf(ends[0].x, ends[1].x)) + 1):
		var sum := 0.0
		for y in range(-6, 7): # 청치마의 올이 튀지 않게 위아래로 고른다
			sum += picture.get_pixel(x, int(ends[0].y) + y).get_luminance()
		row.append(sum / 13.0)
	var low: float = row.min()
	row.sort()
	return low / row[row.size() / 2] if row.size() >= 20 else 0.0


func _judge(where: String, seen: Dictionary) -> void:
	_ok(seen.ratio < FLAT and seen.ratio > MUDDY, "%s: 얼굴에 그늘과 양지가 있다 (그늘/양지 %.2f)" % [where, seen.ratio])
	_ok(seen.white < WHITE, "%s: 살이 하얗게 날아가지 않는다 (%.1f%%)" % [where, seen.white * 100.0])


## 두 눈의 뼈를 화면에 옮겨 자를 삼고, 눈 아래부터 입까지의 살과 턱 아래의 목을 잰다
func _look(view: Viewport, camera: Camera3D, skeleton: Skeleton3D) -> Dictionary:
	await RenderingServer.frame_post_draw
	var picture := view.get_texture().get_image()
	var scale_ := float(picture.get_width()) / view.get_visible_rect().size.x
	var at := func(p: Vector3) -> Vector2: return camera.unproject_position(skeleton.global_transform * p) * scale_
	var left: Vector3 = skeleton.get_bone_global_pose(skeleton.find_bone("LeftEye")).origin
	var right: Vector3 = skeleton.get_bone_global_pose(skeleton.find_bone("RightEye")).origin
	var middle: Vector2 = at.call((left + right) / 2.0)
	var head := skeleton.get_bone_global_pose(skeleton.find_bone("Head"))
	var unit: float = middle.distance_to(at.call(head.origin)) # 눈에서 목뼈까지. 얼굴이 돌아도 거의 그대로다
	var skin := _skin(picture, Rect2(middle + Vector2(-0.75, 0.3) * unit, Vector2(1.5, 0.75) * unit))
	var neck: Vector2 = at.call(skeleton.get_bone_global_pose(skeleton.find_bone("Neck")).origin)
	var under := _skin(picture, Rect2(neck + Vector2(-0.3, -0.35) * unit, Vector2(0.6, 0.45) * unit))
	if skin.size() < 200 or under.size() < 40:
		_ok(false, "얼굴이나 목을 찾지 못했다 (%d, %d점)" % [skin.size(), under.size()])
		return { ratio = 1.0, white = 1.0, warm = 0.0, neck = 9.0, lit = Color.BLACK }
	skin.sort_custom(func(a: Color, b: Color) -> bool: return a.get_luminance() < b.get_luminance())
	var dark := _mean(skin.slice(int(skin.size() * 0.03), int(skin.size() * 0.15)))
	var lit := _mean(skin.slice(int(skin.size() * 0.8), int(skin.size() * 0.95)))
	var white := skin.filter(func(c: Color) -> bool: return minf(c.r, minf(c.g, c.b)) > 0.88).size()
	var deep := _mean(under)
	return { ratio = dark.srgb_to_linear().get_luminance() / lit.srgb_to_linear().get_luminance(), white = float(white) / skin.size(),
		warm = dark.r / dark.b, neck = deep.r / deep.b, lit = lit }


## 네모 안의 살빛 화소. 빛을 받은 머리칼(빨강 0.6 언저리), 외곽선, 옷은 어둡거나 푸르러서 빠진다
func _skin(picture: Image, area: Rect2) -> Array[Color]:
	var out: Array[Color] = []
	var box := Rect2i(area).intersection(Rect2i(Vector2i.ZERO, picture.get_size()))
	for y in range(box.position.y, box.end.y):
		for x in range(box.position.x, box.end.x):
			var c := picture.get_pixel(x, y)
			if c.r > 0.64 and c.r > c.g and c.g > c.b * 0.98 and c.g > c.r * 0.45:
				out.append(c)
	return out


func _mean(row: Array) -> Color:
	var sum := Color(0, 0, 0)
	for c: Color in row:
		sum += c
	return Color(sum.r / row.size(), sum.g / row.size(), sum.b / row.size())


func _wait(frames: int) -> void:
	for i in frames:
		await process_frame


func _ok(good: bool, what: String) -> void:
	if not good:
		_wrong += 1
	print("%s %s" % ["통과" if good else "실패", what])

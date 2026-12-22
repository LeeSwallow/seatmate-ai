extends SceneTree
## 새 모델의 맞춤값을 잰다. 앉은 높이, 손목과 손가락의 두께, 신발 바닥을 실제 모델의 점으로 재서 people/<id>/fit.json에 적는다.
## godot --headless --path <프로젝트> -s res://modules/cast/tools/measure_fit.gd -- <인물 id>

const Catalog := preload("../core/catalog.gd")
const Human := preload("../core/human.gd")
const Rig := preload("../core/person_rig.gd")
const Probe := preload("../core/skin_probe.gd")
const PRESS := 0.003 # 옷과 방석이 눌리는 깊이


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		print("인물 id를 적는다")
		quit(1)
		return
	var home := (get_script() as Script).resource_path.get_base_dir().get_base_dir()
	var catalog := Catalog.new()
	catalog.open(home)
	var entry := catalog.find(args[0])
	if entry.is_empty():
		print("없는 인물이다: ", args[0], " ", catalog.problems)
		quit(1)
		return
	var scene := load(catalog.model_path(args[0], 0)) as PackedScene
	var body := scene.instantiate()
	root.add_child(body)
	for p: AnimationPlayer in body.find_children("*", "AnimationPlayer", true, false):
		p.active = false
	var sk: Skeleton3D = body.find_children("*", "Skeleton3D", true, false)[0]
	var human := Human.new(sk)
	var rig := Rig.new()
	sk.add_child(rig)
	sk.move_child(rig, 0)
	var postures: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(home + "/data/postures.json"))
	rig.start(human, postures, {}, { breath = 0.0, sway = 0.0, tempo = 0.0 })
	var probe := Probe.new()
	sk.add_child(probe)
	var meshes := body.find_children("*", "MeshInstance3D", true, false)
	var fit := rig.fit
	for turn in 4:
		var flat := await _at(rig, probe, meshes, "sit_think")
		fit.seat_pad -= flat.seat + PRESS
		fit.palm = clampf(fit.palm - flat.wrist, 0.006, 0.05)
		var typing := await _at(rig, probe, meshes, "sit_type")
		fit.finger = clampf(fit.finger - typing.fingers, 0.002, 0.015)
		fit.sole -= minf(flat.left_foot, flat.right_foot)
	var out := {}
	for k: String in fit:
		out[k] = snappedf(fit[k], 0.0001)
	var path := String(entry.folder).path_join("fit.json")
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(out, "  ") + "\n")
	f.close()
	print(path, " ", out)
	for id: String in postures.postures:
		var c := await _at(rig, probe, meshes, id)
		print("  %-14s 의자 %6.1f  왼손 %6.1f  오른손 %6.1f  왼발 %5.1f  오른발 %5.1f (mm)" % [id, c.seat * 1000, c.left_hand * 1000, c.right_hand * 1000, c.left_foot * 1000, c.right_foot * 1000])
	quit()


func _at(rig: Rig, probe: Probe, meshes: Array[Node], id: String) -> Dictionary:
	rig.stand_or_sit(id, false)
	for i in 3:
		await process_frame
	return probe.contacts(meshes, rig.place)

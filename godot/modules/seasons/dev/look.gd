extends Node3D
## 찍어 보는 장면. godot --path modules/seasons/dev res://look.tscn -- shots=seat,wide hours=14,21 size=1920x1080 name=a
##   season=none 이면 묶음 없이, still=1 움직임 줄이기, calm=1 집중 중, all=0 남겨 둔 것 숨기기, wait=초

const Pack := preload("res://modules/seasons/core/pack.gd")
const Stage := preload("res://modules/seasons/core/stage.gd")

const MORE := {
	"tree": [[-0.55, 1.35, 0.35], [-1.3, 1.12, -0.95], 34], "treeback": [[-0.2, 1.3, -0.6], [-1.32, 1.15, -0.96], 30],
	"desk": [[0.10, 1.25, 0.55], [0.55, 0.78, -0.55], 40], "globe": [[0.45, 0.93, 0.08], [0.75, 0.80, -0.23], 26],
	"mine": [[0.1, 1.05, 1.42], [0.8, 0.80, 1.40], 40], "sill": [[0.3, 1.25, -0.3], [0.45, 1.05, -1.6], 60],
	"glass": [[0.7, 1.45, -0.75], [0.95, 1.40, -1.6], 40], "board": [[1.2, 1.7, 0.8], [3.8, 1.9, 0.75], 60], "ledge": [[0.2, 1.2, -1.15], [0.0, 0.98, -1.75], 45],
	"tablet": [[-0.2, 1.0, 1.42], [0.74, 1.0, 1.42], 30], "sofar": [[-3.55, 1.95, 3.55], [1.6, 1.05, -0.1], 48],
}

var args := {shots = "seat", hours = "14,21", size = "1920x1080", name = "a", season = "christmas", wait = "1.2", theme = ""}


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	var size := Vector2i(int(args.size.get_slice("x", 0)), int(args.size.get_slice("x", 1)))
	get_window().size = size
	var room: Node3D = preload("res://room.gd").new()
	add_child(room)
	if args.get("harin", "1") == "1":
		add_child(preload("res://harin.gd").new())
	var eye := Camera3D.new()
	eye.near = 0.05
	eye.environment = room.env
	add_child(eye)
	var stage: Stage = Stage.new()
	add_child(stage)
	if args.season != "none":
		var folder := {"christmas": "res://assets/christmas"}.get(args.season, "res://modules/seasons/packs/" + args.season) as String
		var pack: Pack = Pack.read(folder)
		for i in pack.issues:
			print("[묶음] ", i)
		var from := Time.get_ticks_msec()
		stage.open(pack, "campus", {all = args.get("all", "1") == "1", still = args.get("still", "0") == "1", settled = true})
		var missing: Array = await stage.opened
		print("놓는 데 %d ms, 없는 것 %s" % [Time.get_ticks_msec() - from, missing])
		room.season_light = pack.data.get("light", {})
	if args.has("shake"):
		stage.touch("snow_globe")
	for h: String in args.hours.split(","):
		room.set_hour(float(h))
		stage.set_air(air(room.light, args.get("calm", "0") == "1"))
		await get_tree().create_timer(float(args.wait)).timeout
		for shot: String in args.shots.split(","):
			var s: Array = MORE.get(shot, [])
			if s.is_empty():
				var d: Dictionary = room.layout.shots[shot]
				s = [d.from, d.to, d.fov]
			eye.position = Vector3(s[0][0], s[0][1], s[0][2])
			eye.look_at(Vector3(s[1][0], s[1][1], s[1][2]))
			eye.fov = s[2]
			for i in 4:
				await get_tree().process_frame
			await RenderingServer.frame_post_draw
			var file := "res://shots/%s_%s_%s.png" % [args.name, shot, h.replace(".", "_")]
			get_viewport().get_texture().get_image().save_png(file)
			print("%s  그리기 %d, 삼각형 %d, 그림 %.1f MB" % [file, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576.0])
	get_tree().quit()


static func air(light: Dictionary, calm := false) -> Dictionary:
	var r: Color = light.room * light.roomPower
	var o: Color = (light.bottom as Color).lerp(light.city, 0.4)
	return {night = light.night, calm = calm, room = Vector3(r.r, r.g, r.b), outside = Vector3(o.r, o.g, o.b)}

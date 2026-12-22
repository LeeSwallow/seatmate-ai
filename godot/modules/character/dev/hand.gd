extends SceneTree
# 손 모양마다 손끝의 자리(손 기준)를 재고 손을 크게 찍는다
const Baker := preload("res://modules/character/tools/baker.gd")
const H := preload("res://modules/character/core/humanoid.gd")
const Props := preload("res://modules/character/core/props.gd")
func _init() -> void: _run.call_deferred()
func _run() -> void:
	var a := {}
	for x in OS.get_cmdline_user_args(): a[x.split("=")[0]] = x.split("=")[1] if "=" in x else "1"
	var m: Node3D = load("res://avatar/character.vrm").instantiate(); root.add_child(m)
	var sk: Skeleton3D = m.find_children("*","Skeleton3D",true,false)[0]
	var b := Baker.new(sk, "res://modules/character/motions_src", "res://modules/character/clips_src/mesh2motion_retargeted.json")
	var names: PackedStringArray = a.grips.split(",")
	var S := 420
	var cams: Array[SubViewport] = []
	var dirs := [Vector3(0,-1,0.35), Vector3(-0.25,0.35,1), Vector3(-1,0.5,0.25), Vector3(0.2,1,0.25)]
	if not a.has("dry"):
		var e := WorldEnvironment.new(); e.environment = Environment.new(); e.environment.background_mode = 1; e.environment.background_color = Color("#8fa3b5"); e.environment.ambient_light_source = 2; e.environment.ambient_light_color = Color.WHITE; e.environment.ambient_light_energy = 0.5; root.add_child(e)
		var l := DirectionalLight3D.new(); l.light_energy = 0.5; l.rotation_degrees = Vector3(-50, 30, 0); root.add_child(l)
		for d in dirs:
			var v := SubViewport.new(); v.size = Vector2i(S,S); v.world_3d = root.world_3d; v.render_target_update_mode = SubViewport.UPDATE_ALWAYS; v.msaa_3d = 2; root.add_child(v); var c := Camera3D.new(); c.fov = 24; c.near = 0.02; v.add_child(c); cams.append(v)
			var hp := sk.get_bone_global_rest(sk.find_bone("RightHand")).origin + Vector3(-0.08,0,0)
			c.look_at_from_position(hp + d.normalized() * 0.6, hp, Vector3.UP if absf(d.normalized().y) < 0.9 else Vector3(0,0,1))
	var sheet := Image.create(S*dirs.size(), S*names.size(), false, Image.FORMAT_RGB8)
	var props := Props.new(b.body, "res://modules/character/data/props.json")
	sk.modifier_callback_mode_process = 2
	for k in names.size():
		var p := names[k].split("+")
		sk.reset_bone_poses()
		var q := b._grip(p[0], &"right")
		var d := H.digits(&"right")
		for i in 15: b.body.set_turn(b.body.index[d[i]], q[i])
		var hand: int = b.body.index[&"RightHand"]
		var inv := b.body.facing(hand).inverse()
		var o := b.body.spot(hand)
		var line := p[0]
		for f in H.FINGERS: line += "  %s=%s" % [f, (inv * (b.hands[&"right"].tip(f) - o)).snapped(Vector3.ONE*0.001)]
		var t: int = b.body.index[&"RightThumbDistal"]
		var tp := b.body.spot(t) + b.body.facing(t) * (sk.get_bone_global_rest(t).basis.y * 0.0).normalized()
		var tend := sk.get_bone_global_pose(sk.find_bone("J_Bip_R_Thumb3_end")).origin
		line += "  Thumb=%s web=%s" % [(inv * (tend - o)).snapped(Vector3.ONE*0.001), (inv * (b.body.spot(b.body.index[&"RightIndexProximal"]) - o)).snapped(Vector3.ONE*0.001)]
		print(line)
		if a.has("dry"): continue
		props.drop_all()
		if p.size() > 1: props.hold(p[1], "right")
		await process_frame; await process_frame; await RenderingServer.frame_post_draw
		for i in cams.size():
			var img := cams[i].get_texture().get_image(); img.convert(Image.FORMAT_RGB8); sheet.blit_rect(img, Rect2i(0,0,S,S), Vector2i(i*S,k*S))
	if not a.has("dry"): sheet.save_png("res://shots/hand.png")
	quit()

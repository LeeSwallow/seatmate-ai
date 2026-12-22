extends SceneTree
func _init():
	for n in ["sit_rest","sit_type","wave","stretch","nod","chin_rest"]:
		var a: Animation = load("res://motions_ref/%s.res" % n)
		if a == null: print(n, " 없음"); continue
		print("== ", n, " len ", a.length, " loop ", a.loop_mode, " tracks ", a.get_track_count(), " meta ", a.get_meta_list())
		var out := []
		for i in a.get_track_count():
			out.append("%s:%d:%d" % [a.track_get_path(i), a.track_get_type(i), a.track_get_key_count(i)])
		print(", ".join(out).left(2600))
		for i in a.get_track_count():
			var p := str(a.track_get_path(i))
			if not p.contains("Skeleton") or p.contains("Hips"): print("   ", p, " ", a.track_get_key_value(i, 0))
	quit()

extends SceneTree
## 화면 없이 도는 시험. 하나라도 틀리면 1로 끝난다.
##   pwsh -File modules/notes/tests/dev.ps1 test

const Fake := preload("fake_ctx.gd")
const Synth := preload("synth.gd")
const Stroke := preload("../core/stroke.gd")
const InkMath := preload("../core/ink_math.gd")
const Codec := preload("../core/ink_codec.gd")
const PageDoc := preload("../core/page_doc.gd")
const Library := preload("../core/library.gd")
const Shapes := preload("../core/shapes.gd")
const Templates := preload("../core/templates.gd")
const TextLayout := preload("../core/text_layout.gd")
const Journal := preload("../core/journal_import.gd")
const Pdf := preload("../core/pdf_export.gd")
const Renderer := preload("../view/page_renderer.gd")

const DIR := "res://.out/store-test"


## 시험 도중 난 오류도 실패로 친다. 스크립트가 멈춰도 통과로 보이는 일을 막는다.
const Watcher := preload("watcher.gd")

var _watcher := Watcher.new()
var _failed := 0
var _checks := 0
var _name := ""


func _init() -> void:
	var only := OS.get_cmdline_user_args()
	OS.add_logger(_watcher)
	for m in get_method_list():
		var n: String = m.name
		if n.begins_with("test_") and (only.is_empty() or n in only):
			_name = n
			var before := _failed
			var at := Time.get_ticks_usec()
			var errors := _watcher.errors
			call(n)
			ok(_watcher.errors == errors, "오류 %d개가 났다" % (_watcher.errors - errors))
			print("%s %s (%.1f ms)" % ["실패" if _failed > before else "통과", n, (Time.get_ticks_usec() - at) / 1000.0])
	print("확인 %d, 실패 %d" % [_checks, _failed])
	quit(1 if _failed > 0 else 0)


func ok(value: bool, what: String) -> void:
	_checks += 1
	if not value:
		_failed += 1
		printerr("  %s: %s" % [_name, what])


func eq(a: Variant, b: Variant, what: String) -> void:
	ok(a == b, "%s (%s != %s)" % [what, str(a).left(80), str(b).left(80)])


func near(a: float, b: float, by: float, what: String) -> void:
	ok(absf(a - b) <= by, "%s (%.4f, %.4f, 허용 %.4f)" % [what, a, b, by])


func same(a: Stroke, b: Stroke) -> bool:
	return a.id == b.id and a.order == b.order and a.tool == b.tool and a.color.to_rgba32() == b.color.to_rgba32() and a.width == b.width \
		and a.grain == b.grain and a.started == b.started and a.points == b.points and a.pressure == b.pressure and a.gaps == b.gaps \
		and a.tilt == b.tilt and a.xf == b.xf and JSON.stringify(a.fit) == JSON.stringify(b.fit) and JSON.stringify(a.extra) == JSON.stringify(b.extra)


func line(a: Vector2, b: Vector2, count := 21, width := 4.0) -> Stroke:
	var s := Stroke.new()
	s.width = width
	for i in count:
		s.points.append(Stroke.snap(a.lerp(b, float(i) / (count - 1))))
		s.pressure.append(0.5)
		s.gaps.append(0 if i == 0 else 80)
	InkMath.build(s)
	return s


func store() -> Fake.Store:
	var st := Fake.Store.new(DIR)
	st.wipe()
	return st


func library(st: Fake.Store) -> Library:
	var lib := Library.new()
	lib.setup(st, Fake.Clock.new())
	return lib


# ---------- 형식 ----------

func test_round_trip_is_exact() -> void:
	var y := Synth.new(3)
	var list := y.write("회의 준비 3/12", Vector2(100, 200))
	list[0].xf = Transform2D(0.3, Vector2(1.5, 1.5), 0.0, Vector2(40.25, -3.5))
	list[1].fit = {"kind": "line", "points": [[1.5, 2.0], [30.25, 2.0]]}
	list[2].extra = {"later": {"a": 1.0}, "글": "모르는 값"}
	list[3].pressure = PackedFloat32Array()
	list[3].tilt = PackedVector2Array()
	list[4].gaps[1] = 90000 # 9초를 멈춘 획
	var far := line(Vector2(0, 0), Vector2(2100, 2970), 3)
	list.append(far)
	var dot := Stroke.new()
	dot.points = PackedVector2Array([Vector2(5.5, 6.25)])
	list.append(dot)
	for i in list.size():
		list[i].id = i + 1
		list[i].order = i + 1
	var back := Codec.unpack_strokes(Codec.pack_strokes(list))
	eq(back.size(), list.size(), "획의 수")
	for i in back.size():
		ok(same(list[i], back[i]), "획 %d이 달라졌다" % i)


func test_building_never_touches_raw() -> void:
	var s := Synth.new(5).write("한", Vector2.ZERO)[1]
	var before := var_to_bytes([s.points, s.pressure, s.gaps, s.tilt])
	s.xf = Transform2D(1.0, Vector2(9, 9))
	InkMath.build(s)
	eq(var_to_bytes([s.points, s.pressure, s.gaps, s.tilt]), before, "그릴 모양을 만들며 원래 점을 바꿨다")


func test_frames_survive_damage() -> void:
	var y := Synth.new(4)
	var blob := Codec.header()
	for word: String in ["가나", "다라", "마바"]:
		blob.append_array(Codec.frame(Codec.Kind.STROKES, Codec.pack_strokes(y.write(word, Vector2.ZERO))))
	var clean := Codec.frames(blob)
	eq(clean.frames.size(), 3, "멀쩡한 파일")
	ok(not clean.damaged, "멀쩡한데 망가졌다고 한다")
	# 어디에서 잘려도 앞의 묶음은 읽고, 프로그램이 멈추지 않는다
	var sizes: Array[int] = [8]
	for f: Dictionary in clean.frames:
		sizes.append(sizes[-1] + Codec.HEAD + f.body.size())
	for cut in range(0, blob.size(), 37):
		var got := Codec.frames(blob.slice(0, cut))
		var whole := sizes.filter(func(at: int) -> bool: return at <= cut).size() - 1
		eq(got.frames.size(), maxi(whole, 0), "%d바이트에서 잘림" % cut)
	# 가운데가 깨지면 그 묶음만 버린다
	var hurt := blob.duplicate()
	hurt[sizes[1] + 40] ^= 0xFF
	var got := Codec.frames(hurt)
	eq(got.frames.size(), 2, "가운데가 깨진 파일")
	ok(got.damaged, "깨진 것을 모른다")


func test_unknown_values_survive_saving() -> void:
	var st := store()
	var lib := library(st)
	var b := lib.add_book("수업")
	var id := lib.add_page(b.id)
	lib.open_now(id)
	lib.doc.add(Synth.new().write("가", Vector2(300, 300)))
	lib.close()
	# 다음 판이 새 값과 새 묶음을 더해 저장했다고 하자
	var key := "notes-page-%s-a" % id
	var d: Dictionary = st.read(key)
	d.version = 2
	d.sticker = {"x": 3.0}
	var raw := Marshalls.base64_to_raw(d.ink)
	var frames: Array = Codec.frames(raw).frames
	var next := Codec.header()
	next.append_array(Codec.frame(frames[0].kind, frames[0].body))
	next.append_array(Codec.frame(77, "새 종류".to_utf8_buffer()))
	next.append_array(Codec.frame(frames[1].kind, frames[1].body))
	d.ink = Marshalls.raw_to_base64(next)
	st.write(key, d)
	lib = library(st)
	lib.open_now(id)
	ok(not lib.doc.damaged, "모르는 묶음을 망가진 것으로 본다")
	lib.doc.add(Synth.new().write("나", Vector2(400, 300)))
	lib.close()
	d = st.read("notes-page-%s-b" % id)
	eq(int(d.version), 2, "판 번호를 낮췄다")
	eq(d.get("sticker"), {"x": 3.0}, "모르는 값을 버렸다")
	ok(Codec.frames(Marshalls.base64_to_raw(d.ink)).frames.any(func(f: Dictionary) -> bool: return f.kind == 77), "모르는 묶음을 버렸다")


func test_old_versions_are_upgraded() -> void:
	var st := store()
	st.write("notes-index-a", {"gen": 1, "books": [{"id": "b", "title": "예전", "pages": ["p"]}], "pages": [{"id": "p", "title": "첫 쪽"}]})
	st.write("notes-page-p-a", {"gen": 1, "text": "예전 글", "ink": ""})
	var lib := library(st)
	eq(lib.title_of("p"), "첫 쪽", "예전 목록")
	lib.open_now("p")
	eq(lib.doc.plain_text(), "예전 글", "예전 글")
	lib.close()


# ---------- 계산 ----------

## 줄이기 전의 촘촘한 곡선이 줄인 선에서 얼마나 벗어나는지 잰다.
func test_simplification_error_is_bounded() -> void:
	var y := Synth.new(9)
	var worst := 0.0
	var before := 0
	var after := 0
	for text: String in ["강의 정리", "8369 25", "흐름 읽기"]:
		for s in y.write(text, Vector2.ZERO, 70.0, {"pace": 1.2}):
			var w := InkMath.weights(s, s.points, 1.0)
			var some := InkMath.gather(s.points, w, s.grain * InkMath.REACH)
			var full := InkMath.bend(InkMath.smooth(some[0], s.grain), some[1])
			var few := InkMath.trim(full, InkMath.TRIM_ERROR)
			before += full.size()
			after += few.size()
			for q in full:
				var best := INF
				for i in few.size() - 1:
					var a := Vector2(few[i].x, few[i].y)
					var b := Vector2(few[i + 1].x, few[i + 1].y)
					best = minf(best, Vector2(q.x, q.y).distance_to(Geometry2D.get_closest_point_to_segment(Vector2(q.x, q.y), a, b)))
				worst = maxf(worst, best)
	print("  점 %d → %d, 가장 큰 어긋남 %.4f (0.1mm)" % [before, after, worst])
	ok(worst <= InkMath.TRIM_ERROR + 0.001, "어긋남 %.4f" % worst)
	ok(after < before * 0.7, "점이 줄지 않았다")


func test_smoothing_stays_close_and_removes_steps() -> void:
	# 화면 픽셀에 걸려 계단이 된 비스듬한 선
	var raw := PackedVector2Array()
	var grain := 3.0
	for i in 120:
		raw.append((Vector2(i * 1.7, i * 0.45) / grain).round() * grain)
	var few := InkMath.gather(raw, raw, grain * InkMath.REACH)[0]
	var out := InkMath.smooth(few, grain)
	var rough := 0.0
	var fine := 0.0
	for i in range(1, raw.size() - 1):
		rough += absf((raw[i + 1] - raw[i]).angle_to(raw[i] - raw[i - 1]))
	for i in range(1, out.size() - 1):
		fine += absf((out[i + 1] - out[i]).angle_to(out[i] - out[i - 1]))
	for i in out.size():
		ok(out[i].distance_to(few[i]) <= grain + 0.001, "한도를 넘어 옮겼다")
		ok(absf(out[i].y - out[i].x * 0.45 / 1.7) < grain * 0.6, "선에서 벗어났다")
	print("  꺾임의 합 %.2f → %.2f" % [rough, fine])
	ok(fine < rough * 0.15, "떨림이 줄지 않았다 (%.2f → %.2f)" % [rough, fine])
	eq([out[0], out[-1]], [raw[0], raw[-1]], "처음과 끝은 그대로여야 한다")


## 쓰는 중에는 나눠서 그린다. 굳은 부분이 다 쓴 뒤의 모양과 같아야 획이 튀지 않는다.
func test_live_parts_match_the_finished_stroke() -> void:
	var s := Synth.new(2).trace(PackedVector2Array([Vector2(0, 0), Vector2(300, 80), Vector2(120, 260), Vector2(420, 330), Vector2(500, 60)]), {"pace": 2.0})
	var w := InkMath.weights(s, s.points, 1.0)
	var whole := InkMath.bend(InkMath.smooth(s.points, s.grain), w)
	var part := InkMath.bend(InkMath.smooth(s.points.slice(60, 141), s.grain), w.slice(60, 141), 8, 72)
	var worst := 0.0
	for q in part:
		var best := INF
		for r in whole:
			best = minf(best, Vector2(q.x, q.y).distance_to(Vector2(r.x, r.y)))
		worst = maxf(worst, best)
	ok(worst < 0.01, "%.4f만큼 다르다" % worst)


func test_strip_covers_the_stroke() -> void:
	var s := line(Vector2(0, 0), Vector2(100, 0), 11, 10.0)
	eq(s.mesh_points.size(), s.mesh_uv.size(), "점과 uv의 수")
	eq(s.mesh_shape.size(), s.mesh_points.size() * 4, "모양 값의 수")
	eq(s.mesh_colors.size(), s.mesh_points.size(), "색의 수")
	eq(s.mesh_points[0], s.mesh_points[1], "이어 붙일 때 끊기는 점(앞)")
	eq(s.mesh_points[-1], s.mesh_points[-2], "이어 붙일 때 끊기는 점(뒤)")
	ok(s.line.size() == 2, "곧은 선은 점 둘이면 된다 (%d)" % s.line.size())
	near(s.box.size.x, 100 + s.radii[0] * 2, 0.01, "둘레의 너비")


# ---------- 지우개와 올가미 ----------

func test_covered_span_is_exact() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for _i in 400:
		var p := Vector2(rng.randf_range(-50, 50), rng.randf_range(-50, 50))
		var q := Vector2(rng.randf_range(-50, 50), rng.randf_range(-50, 50))
		var a := Vector2(rng.randf_range(-30, 30), rng.randf_range(-30, 30))
		var b := a if rng.randf() < 0.2 else a + Vector2(rng.randf_range(-20, 20), rng.randf_range(-20, 20))
		var r := rng.randf_range(2, 20)
		var span := InkMath.covered(p, q, a, b, r)
		for k in 41: # 촘촘히 찍어 본 답과 맞춘다
			var t := k / 40.0
			var v := p.lerp(q, t)
			var d := v.distance_to(Geometry2D.get_closest_point_to_segment(v, a, b))
			if absf(d - r) < 0.05:
				continue
			if (d < r) != (t >= span.x and t <= span.y):
				ok(false, "t=%.2f d=%.2f r=%.2f 구간=%s" % [t, d, r, span])
				return
	ok(true, "")


func test_area_eraser_keeps_the_rest() -> void:
	var s := line(Vector2(0, 0), Vector2(200, 0))
	s.order = 7
	var pieces: Array = InkMath.split(s, Vector2(100, -30), Vector2(100, 30), 10.0)
	eq(pieces.size(), 2, "가운데를 지우면 둘로 나뉜다")
	var wide: float = 10.0 + s.width * 0.5 * float(InkMath.pen(0).thin)
	near(pieces[0].points[-1].x, 100 - wide, 0.05, "왼쪽 끝")
	near(pieces[1].points[0].x, 100 + wide, 0.05, "오른쪽 끝")
	eq(pieces[0].order, 7, "겹치는 순서")
	for i in pieces[0].points.size() - 1:
		eq(pieces[0].points[i], s.points[i], "남은 점은 그대로여야 한다")
	eq(pieces[1].pressure.size(), pieces[1].points.size(), "필압의 수")
	eq(InkMath.split(s, Vector2(100, 40), Vector2(160, 40), 10.0), null, "닿지 않으면 그대로다")
	eq(InkMath.split(s, Vector2(-20, 0), Vector2(220, 0), 10.0), [], "다 덮으면 사라진다")
	var end: Array = InkMath.split(s, Vector2(200, 0), Vector2(200, 0), 15.0)
	eq(end.size(), 1, "끝만 지우면 하나가 남는다")
	eq(s.points.size(), 21, "원래 획은 바뀌지 않는다")


func test_area_eraser_after_moving_and_on_shapes() -> void:
	var s := line(Vector2(0, 0), Vector2(200, 0))
	s.xf = Transform2D(0.0, Vector2(2, 2), 0.0, Vector2(50, 500))
	InkMath.build(s)
	var pieces: Array = InkMath.split(s, Vector2(250, 480), Vector2(250, 520), 20.0)
	eq(pieces.size(), 2, "옮기고 키운 획")
	for p: Stroke in pieces:
		InkMath.build(p)
		near(p.line[0].y, 500, 0.05, "옮긴 자리")
	var ring := line(Vector2(0, 0), Vector2(1, 0), 3)
	ring.fit = {"kind": "ellipse", "center": [100, 100], "radius": [60, 60], "angle": 0.0}
	InkMath.build(ring)
	var arc: Array = InkMath.split(ring, Vector2(160, 100), Vector2(160, 100), 12.0)
	ok(arc.size() in [1, 2], "원의 한쪽을 지운다 (%d)" % arc.size())
	for p: Stroke in arc:
		InkMath.build(p)
		for v in p.line:
			near(v.distance_to(Vector2(100, 100)), 60, 0.6, "남은 호의 반지름")
			ok(v.distance_to(Vector2(160, 100)) > 12.0, "지운 자리에 남았다")


func test_stroke_eraser_touch() -> void:
	var s := line(Vector2(0, 0), Vector2(100, 100), 21, 6.0)
	ok(InkMath.touches(s, Vector2(0, 100), Vector2(100, 0), 1.0), "가로지르면 닿는다")
	ok(not InkMath.touches(s, Vector2(60, 0), Vector2(100, 40), 5.0), "떨어져 있으면 닿지 않는다")


func test_lasso_picks_by_share() -> void:
	var s := line(Vector2(0, 0), Vector2(100, 0), 21)
	s.fit = {} # 점이 고르게 있도록 줄이지 않은 선으로 잰다
	s.line = s.points
	var loop := PackedVector2Array([Vector2(-10, -10), Vector2(52, -10), Vector2(52, 10), Vector2(-10, 10)])
	near(InkMath.inside(s, loop), 11 / 21.0, 0.001, "절반을 조금 넘게 든다")
	eq(InkMath.inside(s, PackedVector2Array([Vector2(200, 0), Vector2(300, 0), Vector2(300, 50)])), 0.0, "밖")


func test_shapes_are_recognized() -> void:
	var y := Synth.new(21)
	var hand := func(way: Array) -> PackedVector2Array:
		var v := PackedVector2Array()
		for p: Array in way:
			v.append(Vector2(p[0], p[1]))
		return y.trace(v, {"round": 0.02, "pace": 6.0}).points
	var f: Dictionary = Shapes.recognize(hand.call([[0, 0], [150, 4], [300, 6]]))
	eq(f.get("kind"), "line", "직선")
	near(float(f.points[0][1]), float(f.points[1][1]), 0.001, "거의 가로인 선은 가로로 맞춘다")
	f = Shapes.recognize(hand.call([[0, 0], [298, 6], [302, 196], [4, 204], [2, 6]]))
	eq(f.get("kind"), "poly", "네모")
	eq(f.get("points", []).size(), 4, "네모의 모서리")
	f = Shapes.recognize(hand.call([[150, 0], [300, 240], [0, 236], [148, 4]]))
	eq(f.get("points", []).size(), 3, "세모")
	var ring := []
	for i in 25:
		var a := TAU * i / 24.0
		ring.append([200 + cos(a) * 100 * (1 + 0.03 * sin(3 * a)), 200 + sin(a) * 96])
	f = Shapes.recognize(hand.call(ring))
	eq(f.get("kind"), "ellipse", "원")
	near(float(f.radius[0]), float(f.radius[1]), 0.001, "거의 둥글면 원으로 맞춘다")
	for word: String in ["를", "한", "3", "ㅅ"]:
		for s in y.write(word, Vector2.ZERO):
			var g := Shapes.recognize(s.points)
			ok(g.is_empty() or g.kind in ["line", "ellipse"], "글씨 %s를 %s로 본다" % [word, g.get("kind")])


# ---------- 되돌리기 ----------

func test_undo_and_redo() -> void:
	var doc := PageDoc.new()
	var y := Synth.new()
	doc.add(y.write("가나다", Vector2(100, 100)))
	var n := doc.strokes.size()
	doc.add(y.write("라마바", Vector2(100, 200)))
	var all := doc.strokes.size()
	var victim: Stroke = doc.strokes.values()[3]
	doc.remove([victim])
	var moved := victim.copy() as Stroke
	eq(doc.strokes.size(), all - 1, "지운 뒤")
	doc.undo()
	ok(doc.strokes.has(victim.id), "되살아난다")
	moved.xf = Transform2D(0.0, Vector2(30, 0))
	InkMath.build(moved)
	doc.replace([victim], [moved], "옮기기")
	eq(doc.strokes[victim.id].xf.origin.x, 30.0, "옮긴 뒤")
	doc.undo()
	eq(doc.strokes[victim.id].xf.origin.x, 0.0, "옮기기를 되돌린 뒤")
	doc.undo()
	eq(doc.strokes.size(), n, "획 더하기를 되돌린 뒤")
	doc.redo()
	doc.redo()
	eq(doc.strokes.size(), all, "다시 한 뒤")
	eq(doc.strokes[victim.id].xf.origin.x, 30.0, "옮기기를 다시 한 뒤")
	doc.undo()
	doc.add(y.write("사", Vector2(0, 0)))
	ok(not doc.can_redo(), "새로 쓰면 다시 하기가 비워진다")


func test_groups_keep_order_and_index() -> void:
	var doc := PageDoc.new()
	var y := Synth.new(8)
	doc.add(y.fill(700))
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	for _i in 60:
		var list := doc.strokes.values()
		var s: Stroke = list[rng.randi() % list.size()]
		var piece: Variant = InkMath.split(s, s.line[0], s.line[0], 6.0)
		var came: Array[Stroke] = []
		for p: Stroke in (piece if piece != null else []):
			InkMath.build(p)
			came.append(p)
		doc.replace([s] as Array[Stroke], came, "지우기")
	for _i in 25:
		doc.undo()
	var seen := 0
	var last: Stroke = null
	for g in doc.groups:
		for s in g.strokes:
			ok(last == null or PageDoc._before(last, s), "순서가 어긋났다")
			ok(doc.strokes.get(s.id) == s, "목록과 묶음이 다르다")
			ok(g.box.grow(0.01).encloses(s.box), "묶음의 둘레가 작다")
			last = s
			seen += 1
	eq(seen, doc.strokes.size(), "묶음 안 획의 수")
	var area := Rect2(300, 300, 400, 200)
	var found := doc.near(area)
	var expected := doc.strokes.values().filter(func(s: Stroke) -> bool: return s.box.intersects(area, true))
	eq(found.size(), expected.size(), "가까운 획 찾기")


# ---------- 저장과 되살리기 ----------

func test_saving_and_reopening() -> void:
	var st := store()
	var lib := library(st)
	var b := lib.add_book("자료구조")
	var id := lib.add_page(b.id, {"title": "3주차"})
	lib.open_now(id)
	var y := Synth.new()
	lib.doc.add(y.fill(300))
	lib.doc.add([y.trace(PackedVector2Array([Vector2(100, 100), Vector2(500, 100)]), {"tool": Stroke.Tool.MARKER, "color": Color("#ffe45c"), "width": 48.0})])
	lib.doc.set_blocks([{"id": "t", "x": 280.0, "y": 240.0, "w": 900.0, "text": "이진 탐색 트리", "size": 46}])
	var before := lib.doc.strokes.duplicate()
	lib.close()
	lib = library(st)
	eq(lib.title_of(id), "3주차", "제목")
	lib.open_now(id)
	eq(lib.doc.strokes.size(), before.size(), "획의 수")
	for k: int in before:
		if not same(before[k], lib.doc.strokes[k]):
			ok(false, "획 %d이 달라졌다" % k)
			break
	eq(lib.doc.plain_text(), "이진 탐색 트리", "글")
	eq(lib.search("ㅌㄹ").size(), 1, "첫소리로 찾기")
	eq(lib.search("탐색 3주차").size(), 1, "낱말 여럿으로 찾기")
	eq(lib.search("없는 말").size(), 0, "없는 낱말")


func test_crash_between_strokes_loses_nothing() -> void:
	var st := store()
	var lib := library(st)
	var id := lib.add_page(lib.add_book("노트").id)
	lib.open_now(id)
	var y := Synth.new()
	lib.doc.add(y.write("저장된 글", Vector2(300, 300)))
	lib.save_now()
	lib.doc.add(y.write("아직", Vector2(300, 400)))
	lib.doc.remove([lib.doc.strokes.values()[0]])
	lib.doc.undo()
	lib.doc.remove([lib.doc.strokes.values()[2]])
	var ids := lib.doc.strokes.keys()
	ids.sort()
	# 닫지 않고 새로 연다. 갑자기 꺼진 것과 같다
	var next := library(st)
	next.open_now(id)
	var got := next.doc.strokes.keys()
	got.sort()
	eq(got, ids, "꺼지기 전의 획")
	ok(not next.doc.damaged, "잃은 것이 없다")
	next.close()
	lib.doc = null


func test_truncated_page_file_is_recovered() -> void:
	var y := Synth.new()
	for cut: float in [0.0, 0.3, 0.7, 0.97]:
		var st := store()
		var lib := library(st)
		var id := lib.add_page(lib.add_book("노트").id)
		lib.open_now(id)
		lib.doc.add(y.fill(150))
		lib.save_now() # 1번째 저장 → a
		lib.doc.add(y.write("두 번째 저장", Vector2(300, 900)))
		lib.save_now() # 2번째 저장 → b
		lib.doc.add(y.write("그 뒤", Vector2(300, 1000)))
		var ids := lib.doc.strokes.keys()
		ids.sort()
		# 가장 새로운 파일이 쓰다 말고 잘렸다
		var path := st.path_of("notes-page-%s-b" % id)
		var bytes := FileAccess.get_file_as_bytes(path)
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_buffer(bytes.slice(0, int(bytes.size() * cut)))
		f.close()
		var next := library(st)
		next.open_now(id)
		var got := next.doc.strokes.keys()
		got.sort()
		eq(got, ids, "%d%%에서 잘린 파일" % int(cut * 100))
		next.close()
		next = library(st)
		next.open_now(id)
		eq(next.doc.strokes.size(), ids.size(), "되살린 뒤 다시 저장")
		next.close()
		lib.doc = null


func test_truncated_ink_and_wal() -> void:
	# 저장소가 잘린 필기를 그대로 돌려줄 때. 자리가 하나뿐이면 읽을 수 있는 데까지 읽는다
	var st := store()
	var lib := library(st)
	var id := lib.add_page(lib.add_book("노트").id)
	lib.open_now(id)
	lib.doc.add(Synth.new().fill(320)) # 묶음 다섯
	lib.save_now()
	var key := "notes-page-%s-a" % id
	var d: Dictionary = st.read(key)
	d.ink = String(d.ink).left(int(d.ink.length() * 0.7) + 1)
	st.write(key, d)
	st.write("notes-wal-" + id, {"version": 1, "base": 1, "before": "", "ops": ""})
	lib.doc = null
	var next := library(st)
	var told := []
	next.trouble.connect(func(m: String) -> void: told.append(m))
	next.open_now(id)
	ok(next.doc.strokes.size() >= 128 and next.doc.strokes.size() < 320, "앞쪽 획 (%d)" % next.doc.strokes.size())
	eq(told.size(), 1, "잃은 것이 있으면 알린다")
	next.close()
	# 이어 적기가 잘리면 마지막 획만 잃는다
	st = store()
	lib = library(st)
	id = lib.add_page(lib.add_book("노트").id)
	lib.open_now(id)
	var y := Synth.new()
	for i in 5:
		lib.doc.add([y.trace(PackedVector2Array([Vector2(100, 100 + i * 50), Vector2(400, 120 + i * 50)]))])
	d = st.read("notes-wal-" + id)
	d.ops = String(d.ops).left(d.ops.length() - 30)
	st.write("notes-wal-" + id, d)
	lib.doc = null
	next = library(st)
	next.open_now(id)
	eq(next.doc.strokes.size(), 4, "마지막 획만 잃는다")
	next.close()


func test_damaged_index_falls_back() -> void:
	var st := store()
	var lib := library(st)
	var b := lib.add_book("하나")
	lib.add_page(b.id, {"title": "쪽"})
	var gen := lib._index_gen
	var f := FileAccess.open(st.path_of("notes-index-" + ("a" if gen % 2 else "b")), FileAccess.WRITE)
	f.store_string("{\"version\":1,\"bo")
	f.close()
	var next := library(st)
	eq(next.books.size(), 1, "바로 앞 목록으로 돌아간다")


func test_pages_trash_and_links() -> void:
	var lib := library(store())
	var b := lib.add_book("노트")
	var p1 := lib.add_page(b.id, {"title": "하나"})
	var p2 := lib.add_page(b.id, {"title": "둘"})
	lib.move_page(p2, 0)
	eq(b.pages, [p2, p1], "순서 바꾸기")
	lib.link(p1, {"kind": "task", "id": "t1", "title": "과제"})
	lib.link(p1, {"kind": "task", "id": "t1", "title": "과제"})
	lib.link(p1, {"kind": "day", "date": "2026-12-22"})
	eq(lib.pages[p1].links.size(), 2, "같은 것은 한 번만 잇는다")
	eq(lib.linked("task", "t1"), [p1] as Array[String], "할 일로 찾기")
	eq(lib.linked("day", "2026-12-22"), [p1] as Array[String], "날로 찾기")
	lib.remove_page(p2)
	eq(b.pages, [p1], "지우기")
	lib.restore_page(p2)
	eq(b.pages, [p2, p1], "되살리기")


# ---------- 옮기기와 내보내기 ----------

func test_journal_import() -> void:
	var st := store()
	var path := DIR.path_join("companion.json")
	var web := {"rev": 3.0, "data": {"version": 1, "journal": [
		{"id": "e1", "day": "2026-12-20", "at": 1782000000000.0, "edited": 1782000000000.0, "text": "발표 자료를 반쯤 만들었다.\n내일 마저 한다."},
		{"id": "e2", "day": "2026-12-20", "at": 1782010000000.0, "edited": 1782010000000.0, "text": "저녁에 도서관."},
		{"id": "e3", "day": "2026-12-21", "at": 1782080000000.0, "edited": 1782080000000.0, "text": "긴 글 ".repeat(700)},
		{"id": "e4", "day": "2026-12-21", "at": 1782081000000.0, "edited": 1782081000000.0, "text": ""},
	]}}
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(web))
	f.close()
	var hash_before := FileAccess.get_sha256(path)
	var time_before := FileAccess.get_modified_time(path)
	var lib := library(st)
	var got := Journal.run(lib, path)
	eq([got.added, got.updated], [3, 0], "옮긴 글")
	eq(FileAccess.get_sha256(path), hash_before, "원본이 바뀌었다")
	eq(FileAccess.get_modified_time(path), time_before, "원본의 고친 때가 바뀌었다")
	var b := lib.book(got.book)
	ok(b.private, "일지는 나만 본다")
	eq(b.pages.size(), 2, "하루에 한 페이지")
	eq(lib.title_of(b.pages[0]), "2026년 12월 20일", "제목")
	lib.open_now(b.pages[0])
	eq(lib.doc.blocks.map(func(x: Dictionary) -> String: return x.text), web.data.journal.slice(0, 2).map(func(x: Dictionary) -> String: return x.text), "글의 내용")
	ok(TextLayout.box(lib.doc.blocks[0]).end.y <= float(lib.doc.blocks[1].y), "글이 겹친다")
	# 여기서 고친 글은 지키고, 원본에서만 고친 글은 따라간다
	var mine: Array[Dictionary] = []
	mine.assign(lib.doc.blocks.duplicate(true))
	mine[0].text = "내가 고친 글"
	lib.doc.set_blocks(mine)
	lib.close()
	web.data.journal[0].text = "원본도 고침"
	web.data.journal[0].edited += 5000.0
	web.data.journal[1].text = "저녁에 도서관. 자리가 없었다."
	web.data.journal[1].edited += 5000.0
	web.data.journal.append({"id": "e5", "day": "2026-12-19", "at": 1781900000000.0, "edited": 1781900000000.0, "text": "하루 앞의 글"})
	f = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(web))
	f.close()
	got = Journal.run(lib, path)
	eq([got.added, got.updated, got.kept], [1, 1, 1], "다시 옮긴 결과")
	eq(lib.title_of(b.pages[0]), "2026년 12월 19일", "날짜 순서")
	lib.open_now(b.pages[1])
	eq(lib.doc.blocks[0].text, "내가 고친 글", "고친 글을 덮었다")
	eq(lib.doc.blocks[1].text, "저녁에 도서관. 자리가 없었다.", "원본을 따라가지 않았다")
	lib.close()
	eq(Journal.run(lib, DIR.path_join("없는 파일.json")).has("error"), true, "없는 파일")


func test_pdf_is_well_formed() -> void:
	var doc := PageDoc.new()
	doc.template = "cornell"
	var y := Synth.new()
	doc.add(y.write("필기 확인", Vector2(660, 420), 70.0, {"tool": Stroke.Tool.FOUNTAIN, "width": 8.0}))
	doc.add([y.trace(PackedVector2Array([Vector2(660, 460), Vector2(1000, 460)]), {"tool": Stroke.Tool.MARKER, "color": Color("#ffe45c"), "width": 48.0})])
	doc.set_blocks([{"id": "t", "x": 660.0, "y": 700.0, "w": 1200.0, "text": "친 글은 찾을 수 있다 BST 2^n", "size": 46, "step": 80.0}])
	var pdf := Pdf.new()
	pdf.add_page(doc)
	pdf.add_page(doc)
	var bytes := pdf.finish("필기")
	ok(bytes.slice(0, 5).get_string_from_ascii() == "%PDF-", "머리글")
	ok(bytes.size() < 400_000, "글꼴을 줄이지 않았다 (%d바이트)" % bytes.size())
	# 표에 적힌 자리마다 물건이 있는가
	var tail := bytes.slice(bytes.size() - 40).get_string_from_ascii()
	var table := int(tail.get_slice("startxref\n", 1).get_slice("\n", 0))
	var rows := bytes.slice(table).get_string_from_ascii().split("\n")
	eq(rows[0], "xref", "찾기 표")
	for i in range(1, int(rows[1].get_slice(" ", 1))):
		var at := int(rows[i + 2].left(10))
		eq(bytes.slice(at, at + 12).get_string_from_ascii().get_slice(" ", 0), str(i), "물건 %d의 자리" % i)
	var out := FileAccess.open("res://.out/notes-test.pdf", FileAccess.WRITE)
	out.store_buffer(bytes)
	out.close()


func test_templates_are_valid() -> void:
	for t: Dictionary in Templates.all():
		var size := Templates.size_of("a4")
		var d := Templates.drawing(t.id, size)
		for l: Dictionary in d.lines:
			ok(Rect2(Vector2.ZERO, size).grow(0.1).has_point(l.a) and Rect2(Vector2.ZERO, size).grow(0.1).has_point(l.b), "%s의 선이 종이를 벗어난다" % t.id)
		var r := Templates.rule(t.id, size)
		ok(r.right > r.left and r.bottom > r.first, "%s의 글 자리" % t.id)


# ---------- 끌 때 ----------

## 페이지 그림의 조각은 창의 뷰포트에 매달린다. 하나라도 놓지 않고 앱이 꺼지면 고돗 4.8이 끝날 때 죽는다(exit 139).
## 찍는 중이든 아니든 어느 길로 놓아도 Renderer.alive가 처음으로 돌아와야 한다.
## 정말로 창을 띄워 끄는 확인은 tests/exit_check.gd가 한다(pwsh -File tests/dev.ps1 quit).
func test_page_pictures_are_let_go() -> void:
	var rs := RenderingServer
	var start := Renderer.alive
	var doc := PageDoc.new()
	doc.add([line(Vector2(100, 100), Vector2(1900, 2800))] as Array[Stroke])
	var host := rs.viewport_create()
	var made := func() -> Renderer:
		var one := Renderer.new(doc, host)
		one.update(Rect2(Vector2.ZERO, doc.size))
		return one
	var got: Array[Image] = []
	var keep := func(image: Image) -> void: got.append(image)
	# 찍는 중에 페이지를 넘기면, 다 찍을 때까지 남았다가 스스로 놓는다
	var r: Renderer = made.call()
	ok(r.memory_mb() > 0.0, "조각을 만든다")
	r.snapshot(0.05, keep)
	ok(not r.let_go(), "찍는 중이면 바로 놓지 않는다")
	eq(Renderer.alive, start + 1, "찍을 때까지 남는다")
	rs.frame_post_draw.emit()
	ok(got.is_empty() and not r.is_freed(), "한 프레임 뒤에는 아직 찍는 중이다")
	rs.frame_post_draw.emit()
	ok(got.size() == 1 and r.is_freed(), "두 프레임 뒤에 그림을 넘기고 놓는다")
	ok(not rs.frame_post_draw.is_connected(r._develop), "다 찍으면 프레임 소식을 끊는다")
	eq(Renderer.alive, start, "넘긴 페이지의 그림이 남지 않는다")
	# 찍는 중에 화면째로 없어지면 찍던 것을 버리고 모두 놓는다
	got.clear()
	r = made.call()
	r.snapshot(0.05, keep)
	r.let_go()
	r.free_all()
	r.free_all()
	eq(Renderer.alive, start, "찍던 것이 있어도 모두 놓는다. 두 번 불러도 된다")
	rs.frame_post_draw.emit()
	rs.frame_post_draw.emit()
	ok(got.is_empty(), "놓은 뒤에는 그림을 넘기지 않는다")
	# 누구도 놓지 않고 손을 떼면 지워질 때 놓는다
	r = made.call()
	r.snapshot(0.05, keep)
	r = null
	eq(Renderer.alive, start, "붙든 곳이 없어지면 스스로 놓는다")
	rs.frame_post_draw.emit()
	rs.frame_post_draw.emit()
	ok(got.is_empty(), "지워진 뒤에는 그림을 넘기지 않는다")
	rs.free_rid(host)


# ---------- 속도 ----------

func test_speed() -> void:
	var y := Synth.new(1)
	var list := y.fill(5000)
	var doc := PageDoc.new()
	doc.add(list)
	var at := Time.get_ticks_usec()
	for i in 200:
		InkMath.build(list[i * 7])
	var build := (Time.get_ticks_usec() - at) / 200.0
	at = Time.get_ticks_usec()
	for i in 200:
		var one := y.trace(PackedVector2Array([Vector2(100 + i, 100), Vector2(200 + i, 160)]))
		doc.add([one])
	var add := (Time.get_ticks_usec() - at) / 200.0
	at = Time.get_ticks_usec()
	for i in 200:
		var p := Vector2(80 + i * 9.0, 80 + i * 12.0)
		for s in doc.near(Rect2(p, Vector2.ZERO).grow(30)):
			InkMath.touches(s, p, p + Vector2(9, 12), 20)
	var probe := (Time.get_ticks_usec() - at) / 200.0
	var st := store()
	var lib := library(st)
	var id := lib.add_page(lib.add_book("노트").id)
	lib.open_now(id)
	lib.doc.add(y.fill(5000))
	at = Time.get_ticks_usec()
	lib.save_now()
	var first := (Time.get_ticks_usec() - at) / 1000.0
	lib.doc.add(y.write("더", Vector2(100, 100)))
	at = Time.get_ticks_usec()
	lib.save_now()
	var again := (Time.get_ticks_usec() - at) / 1000.0
	lib.close()
	lib = library(st)
	at = Time.get_ticks_usec()
	lib.open_now(id)
	var open_time := (Time.get_ticks_usec() - at) / 1000.0
	print("  획 5000개: 모양 만들기 %.0f us, 획 더하기 %.0f us, 지우개 한 번 %.0f us, 첫 저장 %.0f ms, 다음 저장 %.0f ms, 열기 %.0f ms, 파일 %.0f KB" % [build, add, probe, first, again, open_time, FileAccess.get_file_as_bytes(st.path_of("notes-page-%s-a" % id)).size() / 1024.0])
	ok(build < 400, "모양 만들기")
	ok(add < 3000, "획 더하기")
	ok(probe < 3000, "지우개")
	ok(again < 200, "다음 저장")
	ok(open_time < 1500, "열기")
	lib.close()

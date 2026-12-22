extends SceneTree
## godot_console --headless --path modules/market/dev -s res://modules/market/tests/run.gd
## 실패하면 1로 끝난다.

const Fake := preload("fake_ctx.gd")
const Market := preload("../market.gd")
const Validator := preload("../schema/validator.gd")
const Korean := preload("../core/korean.gd")
const Catalog := preload("../core/catalog.gd")
const Shelf := preload("../core/shelf.gd")
const Thumbs := preload("../core/thumbs.gd")
const Preview := preload("../preview/preview.gd")
const Provider := preload("../providers/provider.gd")

const TMP := "user://market_test"
var passed := 0
var broken: Array[String] = []
var _made: Array[Node] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	for name: String in get_method_list().map(func(m: Dictionary) -> String: return m.name):
		if name.begins_with("test_"):
			_wipe(TMP)
			await call(name)
			for n in _made:
				if is_instance_valid(n):
					n.teardown()
					n.queue_free()
			_made.clear()
			await process_frame
	_wipe(TMP)
	print("\n통과 %d, 실패 %d" % [passed, broken.size()])
	for b in broken:
		print("  실패: ", b)
	quit(1 if broken else 0)


func ok(value: bool, what: String) -> void:
	if value:
		passed += 1
	else:
		broken.append(what)
		print("  실패: ", what)


func same(a: Variant, b: Variant, what: String) -> void:
	ok(a == b, "%s (나온 값 %s, 바란 값 %s)" % [what, str(a), str(b)])


# ── 도우미 ──
func _wipe(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for d in DirAccess.get_directories_at(path):
		_wipe(path.path_join(d))
	for f in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(f))
	DirAccess.remove_absolute(path)


func _item(id: String, more := {}) -> Dictionary:
	var kind := id.get_slice(".", 0)
	var payload: Dictionary = {
		"outfit": {"builtin": "x", "fits": ["*"]}, "theme": {"options": {}}, "note_template": {"template": "ruled"},
		"motion_pack": {"motions": [{"id": "wave", "name": "손 흔들기"}]}, "minigame": {"game": "cans"}, "character": {"age": 24, "original": true},
	}.get(kind, {})
	var out := {
		"schema": "seatmate.item/1", "id": id, "kind": kind, "version": "1.0.0", "name": id.get_slice(".", 1), "summary": "시험", "released": "2026-12-01",
		"credits": [{"name": "시험", "role": "만듦"}], "license": {"name": "직접 만듦", "commercial": true, "modify": true, "redistribute": true}, "payload": payload,
	}
	out.merge(more, true)
	return out


func _write(folder: String, item: Variant) -> String:
	var path := TMP.path_join(folder)
	DirAccess.make_dir_recursive_absolute(path)
	var f := FileAccess.open(path.path_join("item.json"), FileAccess.WRITE)
	f.store_string(item if item is String else JSON.stringify(item))
	return path


func _market(ctx := {}, settings := {}) -> Market:
	if ctx.is_empty():
		ctx = Fake.make("2026-12-22 10:00")
	ctx.settings = {"market": settings}
	var m := Market.new()
	m._roots = [TMP.path_join("shipped")]
	m._user_root = TMP.path_join("mine")
	m._feeds = false
	root.add_child(m)
	_made.append(m)
	m.setup(ctx)
	return m


func _has(result: Dictionary, at: String, part: String) -> bool:
	return result.errors.any(func(e: Dictionary) -> bool: return e.at == at and (e.message + e.fix).contains(part))


func _wait(until: Callable, seconds := 5.0) -> bool:
	var end := Time.get_ticks_msec() + seconds * 1000
	while not until.call() and Time.get_ticks_msec() < end:
		await process_frame
	return until.call()


# ── 찾아 읽기 ──
func test_scan() -> void:
	_write("shipped/a/coat", _item("outfit.coat"))
	_write("shipped/b/deep/er/night", _item("theme.night"))
	_write("shipped/dev/hidden", _item("outfit.hidden"))
	_write("mine/scarf", _item("outfit.scarf"))
	var m := _market()
	ok(m.catalog.has("outfit.coat") and m.catalog.has("theme.night"), "모듈 폴더의 항목이 나타난다")
	ok(not m.catalog.has("outfit.hidden"), "dev 폴더는 건너뛴다")
	ok(m.catalog.has("outfit.scarf") and not m.catalog.get_entry("outfit.scarf").shipped, "직접 넣은 폴더도 나타난다")
	_write("mine/late", _item("outfit.late"))
	m.rescan()
	ok(m.catalog.has("outfit.late"), "폴더를 넣고 다시 찾으면 나타난다")
	_write("shipped/a/twin", _item("outfit.coat"))
	m.rescan()
	same(m.catalog.problems.size(), 1, "같은 id는 문제로 알린다")


func test_standin_steps_aside() -> void:
	_write("shipped/a", _item("outfit.coat", {"name": "진짜"}))
	_write("shipped/b", _item("outfit.coat", {"name": "대역", "x-standin": true}))
	var m := _market()
	same(m.catalog.get_entry("outfit.coat").item.name, "진짜", "진짜 항목이 먼저다")
	same(m.catalog.problems.size(), 0, "대역은 조용히 물러난다")
	_write("shipped/a", _item("outfit.coat", {"name": "대역", "x-standin": true}))
	_write("shipped/b", _item("outfit.coat", {"name": "진짜"}))
	m.rescan()
	same(m.catalog.get_entry("outfit.coat").item.name, "진짜", "늦게 찾아도 진짜 항목이 먼저다")


func test_real_items_are_valid() -> void:
	var c := Catalog.new()
	c.scan(["res://modules", "res://assets"], TMP)
	ok(c.entries.size() >= 15, "들어 있는 항목을 읽는다 (%d개, %.1fms)" % [c.entries.size(), c.scan_ms])
	for p in c.problems:
		print(Validator.describe(p))
	same(c.problems.size(), 0, "들어 있는 항목에 고칠 것이 없다")
	for id in c.entries:
		same(int(c.entries[id].item.get("price", 0)), 0, "%s은 무료다" % id)
		var art := Thumbs.path_of(c.entries[id])
		ok(art == "" or Validator.exists(art), "%s의 카드 그림이 있다 %s" % [id, art])
		for other: String in c.entries[id].item.get("goes_with", []):
			if not c.has(other):
				print("  알림: %s의 어울리는 것 %s이 아직 없습니다" % [id, other])


# ── 잘못된 목록 ──
func test_bad_manifest_messages() -> void:
	var path := _write("bad", '{\n "schema": "seatmate.item/1",\n "id": "outfit.x"\n "kind": "outfit" }')
	var r := Validator.check_folder(path)
	ok(not r.ok and r.errors[0].message.contains("번째 줄"), "깨진 JSON은 몇째 줄인지 알린다: %s" % Validator.line(r.errors[0]))
	var item := _item("outfit.Coat", {"summary": "", "price": -3})
	item.erase("license")
	r = Validator.check(item, path)
	ok(_has(r, "id", "outfit.santa-coat처럼"), "id를 적는 법을 알려 준다")
	ok(_has(r, "license", "빠졌습니다"), "빠진 항목을 알린다")
	ok(_has(r, "summary", "비어"), "빈 글을 알린다")
	ok(_has(r, "price", "0 이상"), "값은 0 이상이다")
	r = Validator.check(_item("outfit.x", {"payload": {"scene": "coat.glb"}}), path)
	ok(_has(r, "payload.scene", "파일이 없습니다: coat.glb"), "없는 파일의 이름을 알린다")
	r = Validator.check(_item("outfit.x", {"payload": {"scene": "../../secret.glb"}}), path)
	ok(_has(r, "payload.scene", "폴더 밖"), "폴더 밖의 파일은 쓸 수 없다")
	r = Validator.check(_item("outfit.x", {"license": {"name": "NC", "commercial": false, "modify": true, "redistribute": true}}), path)
	ok(_has(r, "license.commercial", "앱에 넣을 수 없습니다"), "상업 이용이 안 되는 자료는 넣지 않는다")
	r = Validator.check(_item("character.x", {"payload": {"age": 19, "original": true}}), path)
	ok(_has(r, "payload.age", "22 이상"), "캐릭터는 22살 이상이다")
	r = Validator.check(_item("outfit.x", {"license": {"name": "샘플", "commercial": true, "modify": true, "redistribute": "free"}}), path)
	ok(r.ok and r.warnings.any(func(w: Dictionary) -> bool: return w.at == "license.redistribute"), "돈 받고 나눠 줄 수 없는 자료는 확인하라고 알린다")
	r = Validator.check(_item("character.x", {"payload": {"age": 25, "original": false}}), path)
	ok(not r.ok, "직접 만든 캐릭터만 넣는다")
	r = Validator.check(_item("hat.x", {"payload": {}}), path)
	ok(_has(r, "kind", "모르는 갈래"), "모르는 갈래를 알린다")
	r = Validator.check(_item("outfit.x", {"colour": 1}), path)
	ok(r.ok and r.warnings.any(func(w: Dictionary) -> bool: return w.at == "colour"), "모르는 이름은 알림만 하고 받는다")
	r = Validator.check(_item("outfit.x", {"tags": "겨울"}), path)
	ok(_has(r, "tags", "목록 자리"), "형식이 다르면 무엇을 적을 자리인지 알린다")


func test_feeds_from_other_modules() -> void:
	var m := Market.new()
	root.add_child(m)
	_made.append(m)
	m.setup(Fake.make("2026-12-22 10:00"))
	if ResourceLoader.exists("res://modules/notes/core/templates.gd"):
		var papers: Array = load("res://modules/notes/core/templates.gd").all()
		same(m.catalog.query({"kind": "note_template"}).size(), papers.size(), "노트 모듈의 속지가 모두 나온다")
	if ResourceLoader.exists("res://modules/minigames/core/registry.gd"):
		for id: String in ["minigame.cans", "minigame.doodle", "minigame.refs", "minigame.sill"]:
			ok(m.catalog.has(id), "미니게임 모듈의 게임이 나온다: " + id)
			var e: Dictionary = m.catalog.get_entry(id)
			ok(Thumbs.path_of(e) != "", "%s 카드에 그림이 있다" % id)
			ok(e.item.has("released") and "rest" in e.item.get("collections", []), "%s은 게임 폴더의 item.json으로 나오고 '쉬는 시간' 모음에 든다" % id)
	same(m.catalog.problems.size(), 0, "함께 온 항목은 모두 읽힌다 " + str(m.catalog.problems.map(func(p: Dictionary) -> Array: return [p.folder, p.errors])))


func test_user_folder_runs_no_code() -> void:
	var path := _write("mine/x", _item("outfit.x", {"payload": {"fits": ["*"], "scene": "demo.tscn"}}))
	FileAccess.open(path.path_join("demo.tscn"), FileAccess.WRITE).store_string("[gd_scene format=3]")
	ok(_has(Validator.check_folder(path, false), "payload.scene", "코드"), "직접 넣은 폴더의 장면 파일은 열지 않는다")
	var m := _market()
	ok(not m.catalog.has("outfit.x") and m.catalog.problems.size() == 1, "그런 항목은 문제 목록으로 간다")


# ── 한국어 찾기 ──
func test_korean_search() -> void:
	var t := Korean.plain("눈 오는 날의 산타 코트")
	ok(Korean.find(t, "ㅅㅌㅋㅌ") >= 0, "첫소리만으로 찾는다")
	ok(Korean.find(t, "산ㅌ") >= 0, "글자와 첫소리를 섞어 찾는다")
	ok(Korean.find(t, "산탘") >= 0, "치는 도중의 글자로도 찾는다")
	ok(Korean.find(t, "산타코") >= 0, "띄어쓰기가 달라도 찾는다")
	ok(Korean.find(t, "크리스마스") < 0, "없는 말은 찾지 않는다")
	ok(Korean.find("코트", "코ㅌ") >= 0 and Korean.find("콛", "코") >= 0, "덜 친 글자는 앞부분만 본다")
	ok(Korean.find("앉기", "안") < 0 and Korean.find("닭", "달ㄱ") < 0, "다른 받침은 다른 글자다")
	same(Korean.with("산타 코트", "을", "를"), "산타 코트를", "조사: 받침 없음")
	same(Korean.with("카디건", "을", "를"), "카디건을", "조사: 받침 있음")
	var m := _market()
	for i: Array in [["outfit.santa", "산타 코트", ["크리스마스"]], ["outfit.knit", "산뜻한 니트", ["겨울"]], ["theme.fir", "전나무", ["크리스마스"]]]:
		m.catalog.add(_item(i[0], {"name": i[1], "tags": i[2]}), TMP)
	var ids := func(want: Dictionary) -> Array: return m.catalog.query(want).map(func(e: Dictionary) -> String: return e.id)
	same(ids.call({"text": "ㅋㄹㅅㅁㅅ"}).size(), 2, "꼬리표도 첫소리로 찾는다")
	same(ids.call({"text": "크리스마스 산타"}), ["outfit.santa"], "두 낱말은 모두 맞아야 한다")
	same(ids.call({"text": "ㅅㄸ"}), ["outfit.knit"], "된소리 첫소리")
	same(ids.call({"text": "산타", "kind": "theme"}), [], "갈래와 함께 거른다")


func test_filters_and_sort() -> void:
	var m := _market()
	m.catalog.add(_item("outfit.old", {"name": "나", "released": "2026-01-01", "size": {"disk_mb": 1}}), TMP)
	m.catalog.add(_item("outfit.new", {"name": "가", "released": "2026-12-20", "size": {"disk_mb": 9}}), TMP)
	m.catalog.add(_item("outfit.other", {"name": "다", "released": "2026-12-01", "size": {"disk_mb": 5}, "payload": {"builtin": "x", "fits": ["character.mina"]}}), TMP)
	var ids := func(want: Dictionary) -> Array: return m.catalog.query(want).map(func(e: Dictionary) -> String: return e.id)
	same(ids.call({}), ["outfit.new", "outfit.other", "outfit.old"], "최근 등록순")
	same(ids.call({"sort": "name"}), ["outfit.new", "outfit.old", "outfit.other"], "이름순")
	same(ids.call({"sort": "size"}), ["outfit.old", "outfit.other", "outfit.new"], "용량순")
	same(ids.call({"new_since": m.new_since()}), ["outfit.new", "outfit.other"], "새로 들어온 것")
	same(ids.call({"fits": "character.harin"}), ["outfit.new", "outfit.old"], "지금 캐릭터에 맞는 것")
	m.open("outfit.old")
	same(ids.call({"owned": m.shelf.owns}), ["outfit.old"], "연 것만 보기")


# ── 열기 ──
func test_everything_opens_free() -> void:
	var ctx := Fake.make("2026-12-22 10:00")
	var m := _market(ctx)
	m.catalog.add(_item("outfit.pricey", {"price": 500}), TMP)
	same(m.shelf.data.points, 0, "포인트가 없다")
	same(m.gate.check("outfit.pricey").state, "open", "값이 적혀 있어도 무료다")
	same(m.gate.check("outfit.pricey").label, "무료", "값 대신 무료라고 보인다")
	var r := m.open("outfit.pricey")
	ok(r.ok and r.fresh, "한 번에 열린다: %s" % r.message)
	same(m.shelf.data.points, 0, "포인트를 쓰지 않는다")
	ok(ctx.store.files.market.owned.has("outfit.pricey"), "연 기록을 저장한다")
	ok(&"market.unlocked" in ctx.bus.names(), "열었다고 알린다")
	ok(m.use("outfit.pricey").ok, "연 것은 바로 쓴다")
	ok(not m.use("outfit.none").ok, "없는 것은 쓰지 못한다")
	m.take_back("outfit.pricey")
	ok(not m.shelf.owns("outfit.pricey") and m.shelf.used("outfit") == ["outfit.cardigan"], "연 것을 되돌리면 입은 것도 돌아온다")


func test_points_when_free_mode_is_off() -> void:
	var ctx := Fake.make("2026-12-22 10:00")
	ctx.store.files["market"] = {"version": 1, "points": 120, "owned": {"outfit.had": {"at": 1, "price": 0}}}
	var m := _market(ctx, {"free_mode": false})
	for i: Array in [["outfit.had", 100], ["outfit.a", 100], ["outfit.b", 100], ["outfit.zero", 0]]:
		m.catalog.add(_item(i[0], {"price": i[1]}), TMP)
	same(m.gate.check("outfit.had").state, "owned", "무료일 때 연 것은 그대로 가진다")
	ok(m.open("outfit.a").ok and m.shelf.data.points == 20, "포인트로 연다")
	var r := m.open("outfit.b")
	ok(not r.ok and r.message.contains("80점"), "모자라면 얼마나 모자라는지 알린다")
	ok(m.open("outfit.zero").ok, "값이 0이면 연다")
	m.take_back("outfit.a")
	same(m.shelf.data.points, 120, "되돌리면 포인트도 돌아온다")
	ctx.bus.publish(&"focus.finished", {"minutes": 25})
	same(m.shelf.data.points, 145, "집중한 만큼 쌓인다")


func test_use_and_undo() -> void:
	var ctx := Fake.make("2026-12-22 10:00")
	var m := _market(ctx)
	for id: String in ["outfit.a", "outfit.b", "motion_pack.a", "motion_pack.b", "minigame.a"]:
		m.catalog.add(_item(id), TMP)
		m.open(id)
	m.use("outfit.a")
	var r := m.use("outfit.b")
	same(m.shelf.used("outfit"), ["outfit.b"], "옷은 하나만 입는다")
	var sent: Dictionary = ctx.bus.sent[-1][1]
	ok(ctx.bus.sent[-1][0] == &"market.use" and sent.id == "outfit.b" and sent.previous == ["outfit.a"] and sent.payload.has("builtin"), "쓰는 것과 앞의 것을 알린다")
	r.undo.call()
	same(m.shelf.used("outfit"), ["outfit.a"], "되돌리면 앞의 옷을 입는다")
	same(ctx.bus.sent[-1][1].id, "outfit.a", "되돌린 것도 알린다")
	m.use("motion_pack.a")
	m.use("motion_pack.b")
	same(m.shelf.used("motion_pack"), ["motion_pack.a", "motion_pack.b"], "동작은 여러 개 켠다")
	r = m.use("motion_pack.a")
	same(m.shelf.used("motion_pack"), ["motion_pack.b"], "다시 누르면 꺼진다")
	r.undo.call()
	same(m.shelf.used("motion_pack").size(), 2, "끈 것도 되돌린다")
	m.use("minigame.a")
	ok(ctx.bus.sent[-1][0] == &"minigame.start" and ctx.bus.sent[-1][1].id == "cans", "게임은 바로 시작한다")
	ctx.bus.publish(&"market.current", {"kind": "outfit", "id": "outfit.b"})
	same(m.shelf.used("outfit"), ["outfit.b"], "다른 곳에서 바꾼 옷을 따라간다")


# ── 저장 ──
func test_migration() -> void:
	var web := Shelf.upgrade({"outfit": "campus", "hair": "brown", "speed": "fast"})
	same(int(web.version), 1, "웹 앱의 설정을 지금 판으로 바꾼다")
	ok(web.owned.has("outfit.campus") and web.owned.has("outfit.office") and web.used.outfit == "outfit.campus", "입던 옷을 이어받는다")
	same(web.hair, "brown", "모르는 값은 남긴다")
	var newer := Shelf.upgrade({"version": 7, "owned": {"outfit.a": {"at": 3, "price": 0, "gift": true}}, "wishlist2": [1]})
	ok(int(newer.version) == 7 and newer.wishlist2 == [1] and newer.owned["outfit.a"].gift, "더 새로운 판의 값은 버리거나 낮추지 않는다")
	var odd := Shelf.upgrade({"version": 1, "owned": ["outfit.a", 5], "used": "x", "liked": null, "points": "많음"})
	ok(odd.owned.keys() == ["outfit.a"] and odd.used == {} and odd.liked == [] and odd.points == 0, "망가진 값은 기본값으로 읽는다")
	var ctx := Fake.make("2026-12-22 10:00")
	var m := _market(ctx)
	m.catalog.add(_item("outfit.a"), TMP)
	m.open("outfit.a")
	m.use("outfit.a")
	m.shelf.toggle_like("outfit.a")
	var again := Shelf.new(ctx.store, m.catalog.kinds)
	ok(again.owns("outfit.a") and again.uses("outfit", "outfit.a") and again.likes("outfit.a"), "껐다 켜도 남아 있다")


# ── 미리보기 ──
class FakePreview extends Preview:
	static var alive := 0
	var weight := 0
	var slow := false
	var ends := 0

	func _init(mb: float, wait := false) -> void:
		weight = int(mb * 1048576)
		slow = wait
		alive += 1

	func begin(e: Dictionary, k: Dictionary) -> void:
		entry = e
		kit = k
		if not slow:
			_finish.call_deferred({})

	func _build(_f: Dictionary) -> String:
		kit.ctx.store.write("theme", {"version": 1, "mode": "dark"}) # 일부러 저장을 건드려 본다
		kit.ctx.store.write("market", {})
		kit.ctx.bus.publish(&"market.use", {"kind": "outfit"})
		return ""

	func bytes() -> int:
		return weight

	func _notification(what: int) -> void:
		if what == NOTIFICATION_PREDELETE:
			alive -= 1


class FakeProvider extends Provider:
	var weights := {}
	var slow := false

	func _init() -> void:
		kind = "outfit"

	func preview(e: Dictionary) -> Preview:
		return FakePreview.new(weights.get(e.id, 10.0), slow)


func test_preview_changes_nothing() -> void:
	var ctx := Fake.make("2026-12-22 10:00")
	ctx.store.files["theme"] = {"version": 1, "mode": "light", "scale": 1.25}
	var m := _market(ctx)
	m.providers["outfit"] = FakeProvider.new()
	m.catalog.add(_item("outfit.a"), TMP)
	m.open("outfit.a")
	var before := JSON.stringify(ctx.store.files)
	var sent: int = ctx.bus.sent.size()
	var host := Control.new()
	root.add_child(host)
	m.stage.show(m.catalog.get_entry("outfit.a"), host)
	ok(await _wait(func() -> bool: return m.stage.state == "shown"), "미리보기가 뜬다")
	same(JSON.stringify(ctx.store.files), before, "미리보기가 저장을 건드려도 진짜 저장은 그대로다")
	same(ctx.bus.sent.size(), sent, "미리보기의 소식은 앱으로 새지 않는다")
	m.stage.leave()
	same(m.stage.state, "empty", "닫으면 비워진다")
	same(JSON.stringify(ctx.store.files), before, "닫아도 저장은 그대로다")
	same(m.shelf.used("outfit"), ["outfit.cardigan"], "입던 옷도 그대로다")
	host.queue_free()


func test_preview_memory_limit() -> void:
	var m := _market()
	var p := FakeProvider.new()
	m.providers["outfit"] = p
	var host := Control.new()
	root.add_child(host)
	for i in 6:
		m.catalog.add(_item("outfit.n%d" % i), TMP)
		p.weights["outfit.n%d" % i] = 120.0
	m.catalog.add(_item("outfit.huge"), TMP)
	m.catalog.add(_item("outfit.told", {"size": {"vram_mb": 900}}), TMP)
	p.weights["outfit.huge"] = 400.0
	var limit := 288 * 1048576
	var over := false
	for i in 6:
		m.stage.show(m.catalog.get_entry("outfit.n%d" % i), host)
		await _wait(func() -> bool: return m.stage.state == "shown")
		over = over or m.stage.held > limit
	ok(not over and m.stage.peak <= limit, "여러 개를 이어 봐도 한도를 넘지 않는다 (가장 컸을 때 %.0fMB)" % (m.stage.peak / 1048576.0))
	await process_frame
	await process_frame
	ok(FakePreview.alive <= 2, "한도 안에서 지금 것과 앞의 것만 남는다")
	for i in 4:
		p.weights["outfit.n%d" % i] = 20.0
		m.stage.show(m.catalog.get_entry("outfit.n%d" % i), host)
		await _wait(func() -> bool: return m.stage.state == "shown")
	await process_frame
	await process_frame
	same(FakePreview.alive, 3, "가벼우면 앞의 둘을 남겨 두고 바로 돌아간다")
	m.stage.show(m.catalog.get_entry("outfit.huge"), host)
	await _wait(func() -> bool: return m.stage.state != "loading")
	ok(m.stage.state == "failed" and m.stage.message.contains("400MB"), "하나가 너무 크면 그림으로 대신한다: %s" % m.stage.message)
	m.stage.show(m.catalog.get_entry("outfit.told"), host)
	ok(m.stage.state == "failed", "크다고 적힌 것은 불러오지도 않는다")
	m.stage.leave()
	m.stage.clear()
	await process_frame
	await process_frame
	same(FakePreview.alive, 0, "마켓을 닫으면 모두 놓는다")
	same(m.stage.held, 0, "들고 있는 크기가 0이다")
	host.queue_free()


func test_leaving_cancels_loading() -> void:
	var m := _market()
	var p := FakeProvider.new()
	p.slow = true
	m.providers["outfit"] = p
	m.catalog.add(_item("outfit.a"), TMP)
	var host := Control.new()
	root.add_child(host)
	m.stage.show(m.catalog.get_entry("outfit.a"), host)
	same(m.stage.state, "loading", "불러오는 중")
	m.stage.leave()
	await process_frame
	await process_frame
	same(FakePreview.alive, 0, "불러오는 도중에 떠나면 바로 버린다")
	var ticket: RefCounted = m.loader.load_all(["res://assets/character/character.vrm"])
	var arrived := [false]
	ticket.done.connect(func(_f: Dictionary) -> void: arrived[0] = true)
	ticket.cancel()
	ok(await _wait(func() -> bool: return m.loader.waiting() == 0, 30.0), "취소한 파일도 끝까지 받아서 놓는다")
	ok(not arrived[0] and ticket.found.is_empty(), "취소한 결과는 건네지 않는다")
	ok(not ResourceLoader.has_cached("res://assets/character/character.vrm"), "취소한 파일이 메모리에 남지 않는다")
	var lost: RefCounted = m.loader.load_all(["res://none.glb"])
	var said := [""]
	lost.failed.connect(func(t: String) -> void: said[0] = t)
	await _wait(func() -> bool: return said[0] != "")
	ok(said[0].contains("none.glb"), "없는 파일은 이름과 함께 알린다")
	host.queue_free()


func test_other_modules_plug_in() -> void:
	var ctx := Fake.make("2026-12-22 10:00")
	var made := FakeProvider.new()
	ctx.bus.subscribe(&"market.ask_providers", func(_d: Dictionary) -> void: ctx.bus.publish(&"market.provide", {"provider": made}))
	var m := _market(ctx)
	same(m.providers["outfit"], made, "모듈이 건넨 미리보기를 쓴다")
	ctx.bus.publish(&"market.provide", {"provider": "엉뚱한 값"})
	same(m.providers["outfit"], made, "엉뚱한 값은 받지 않는다")


# ── 급하게 만드는 글 (조사 문서 docs/research/market.md의 M12, C13과 같은 낱말 목록을 쓴다) ──
const URGENCY := "res://modules/market/schema/urgency_words.txt"
const URGENCY_SAMPLES := "res://modules/market/tests/fixtures/urgency_samples.txt"


func _lines(path: String) -> PackedStringArray:
	var text := FileAccess.get_file_as_string(path)
	ok(text != "" and not text.contains("\r"), "%s를 LF 줄바꿈으로 읽는다 (CRLF면 grep -f가 아무것도 찾지 못한다)" % path.get_file())
	var out := PackedStringArray()
	for l in text.split("\n"):
		if l.strip_edges() != "":
			out.append(l)
	return out


func _urgency() -> RegEx:
	var re := RegEx.new()
	re.compile("(?i)(" + "|".join(_lines(URGENCY)) + ")")
	return re


# 글이 든 곳을 모두 돌며 낱말이 걸린 것을 모은다
func _scan_text(where: String, v: Variant, re: RegEx, out: Array[String]) -> void:
	if v is Dictionary:
		for k: Variant in v:
			_scan_text("%s.%s" % [where, k], v[k], re, out)
	elif v is Array:
		for i in v.size():
			_scan_text("%s[%d]" % [where, i], v[i], re, out)
	elif v is String and re.search(v) != null:
		out.append("%s: %s" % [where, v])


## 마켓이 보여 주는 글: 항목(다른 모듈이 넘긴 것과 직접 넣은 것까지), 모음, 갈래
func _urgent_text(m: Market, re: RegEx) -> Array[String]:
	var out: Array[String] = []
	for id: String in m.catalog.entries:
		_scan_text(id, m.catalog.entries[id].item, re, out)
	for id: String in m.catalog.collections:
		_scan_text("모음 " + id, m.catalog.collections[id], re, out)
	for k: String in m.catalog.kinds:
		_scan_text("갈래 " + k, m.catalog.kinds[k], re, out)
	return out


func test_no_urgency_words() -> void:
	var re := _urgency()
	ok(re.is_valid(), "낱말 목록이 정규식으로 읽힌다")
	var samples := _lines(URGENCY_SAMPLES)
	for s in samples:
		ok(re.search(s) != null, "보기 글을 잡는다: " + s)
	var m := Market.new()
	root.add_child(m)
	_made.append(m)
	m.setup(Fake.make("2026-12-22 10:00"))
	ok(m.catalog.entries.size() >= 15, "함께 온 항목과 다른 모듈의 항목을 읽었다 (%d개)" % m.catalog.entries.size())
	var hits := _urgent_text(m, re)
	ok(hits.is_empty(), "마켓 글에 급하게 만드는 낱말이 없다 " + str(hits))
	# 직접 넣은 항목도 본다. 심을 말은 보기 글에서 가져와 이 파일에 낱말이 남지 않게 한다
	_write("mine/coat", _item("outfit.coat", {"name": samples[samples.size() - 1] + " 코트"}))
	var mine := _market()
	ok(mine.catalog.has("outfit.coat"), "심은 항목이 목록에 들어온다")
	same(_urgent_text(mine, re).size(), 1, "직접 넣은 항목의 낱말도 잡는다")

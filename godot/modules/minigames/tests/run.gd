extends SceneTree
## 미니게임 시험. 하나라도 틀리면 1로 끝난다. 게임은 화면 없이 빠르게 끝까지 돌려 본다.

const Day := preload("../core/day_kit.gd")
const Seed := preload("../core/seed_kit.gd")
const Plan := preload("../core/day_plan.gd")
const Records := preload("../core/records.gd")
const Registry := preload("../core/registry.gd")
const Loader := preload("../core/loader.gd")
const Module := preload("../minigames_module.gd")
const Matcher := preload("../games/doodle/matcher.gd")
const Stage := preload("../ui/stage.gd")
const Fake := preload("fake_ctx.gd")
const Catch := preload("catch.gd")
const Look := preload("../../theme/theme_builder.gd")
const HOME := "res://modules/minigames"

var _catch := Catch.new()
var _bad := 0
var _count := 0


func ok(yes: bool, what: String) -> void:
	_count += 1
	if not yes:
		_bad += 1
		printerr("  틀림: ", what)


func _initialize() -> void:
	OS.add_logger(_catch)
	_run.call_deferred()


func _run() -> void:
	_seeds()
	_plan()
	_levels()
	_records()
	_registry()
	await _loading()
	await _autoplay()
	await _cans_rules()
	await _refs_rules()
	await _refs_format()
	await _sill_rules()
	await _doodle_rules()
	await _doodle_page()
	_matcher()
	await _input()
	await _module()
	await _user_game()
	await _screen()
	await _shelf_layout()
	await _shelf_live()
	await _play_live_scale()
	ok(_catch.errors.is_empty(), "실행 중 오류: %s" % [_catch.errors.slice(0, 5)])
	print("미니게임 시험 %d개 중 %d개 틀림" % [_count, _bad])
	quit(1 if _bad else 0)


# ---------- 씨앗 ----------
func _seeds() -> void:
	# 값을 박아 둔다. 엔진이나 코드가 바뀌어 이 수가 달라지면 예전 날의 문제도 바뀐다는 뜻이다
	var s := Seed.new(12345)
	var got := [s.next(), s.next(), s.next()]
	ok(got == [4207900869, 1317490944, 2079646450], "정해 둔 씨앗의 처음 세 수: %s" % [got])
	ok(Seed.daily("2026-12-22", "cans") == Seed.daily("2026-12-22", "cans"), "같은 날 같은 게임은 같은 씨앗")
	var seen := {}
	for i in 400:
		for id in ["cans", "refs", "sill", "doodle"]:
			seen[Seed.daily(Day.add("2026-01-01", i), id)] = true
	ok(seen.size() == 1600, "날과 게임이 다르면 씨앗도 다르다(%d)" % seen.size())
	# 이웃한 씨앗끼리도 닮지 않는다
	var sum := 0.0
	var buckets := [0, 0, 0, 0, 0, 0]
	for i in 6000:
		var r := Seed.new(i)
		sum += r.unit()
		buckets[r.below(6)] += 1
	ok(absf(sum / 6000 - 0.5) < 0.02 and buckets.min() > 850 and buckets.max() < 1150, "고르게 나온다: %.3f %s" % [sum / 6000, buckets])
	var list := range(10)
	var mixed := Seed.new(3).shuffled(list)
	ok(mixed != list and list == range(10), "섞어도 원래 목록은 그대로")
	mixed.sort()
	ok(mixed == list and Seed.new(-5).below(0) == 0 and Seed.new().pick([]) == null, "빠지는 것 없이 섞는다")


func _plan() -> void:
	var ids := ["cans", "doodle", "refs", "sill"]
	var count := {}
	var last := ""
	for i in 800:
		var id := Plan.game_for(Day.add("2026-01-01", i), ids)
		ok(id != last, "이틀 이어서 같은 게임이 나오지 않는다") if id == last else null
		_bad += int(id == last)
		last = id
		count[id] = count.get(id, 0) + 1
	ok(count.values().max() - count.values().min() <= 2, "모두 고르게 나온다: %s" % [count])
	ok(Plan.game_for("2026-12-22", ids) == Plan.game_for("2026-12-22", ["sill", "refs", "cans", "doodle"]), "폴더를 읽은 순서와 상관없다")
	ok(Plan.game_for("2026-12-22", []) == "" and Plan.game_for("2026-12-22", ["a"]) == "a", "게임이 없거나 하나일 때")
	ok(Plan.game_for("2026-12-22", ["a", "b"]) != Plan.game_for("2026-12-23", ["a", "b"]), "둘이면 번갈아")


func _levels() -> void:
	ok(Plan.next_level(1, "great", "great") == 2 and Plan.next_level(3, "great", "great") == 3, "두 번 이어 아주 잘하면 오른다")
	ok(Plan.next_level(1, "great", "good") == 1 and Plan.next_level(2, "good", "great") == 2, "한 번으로는 그대로")
	ok(Plan.next_level(2, "done", "") == 1 and Plan.next_level(1, "done", "done") == 1, "어려워하면 내린다")


func _records() -> void:
	var s := Records.fresh()
	ok(not Records.add(s, "cans", "2026-12-20", 60, "good", "한 줄", 1), "첫 기록은 기록 경신이라고 하지 않는다")
	ok(Records.add(s, "cans", "2026-12-22", 80, "good", "더 나은 줄", 1) and s.games.cans == {plays = 2, best = 80, level = 1, last = "good"}, "더 잘하면 알려 준다: %s" % [s.games.cans])
	Records.add(s, "cans", "2026-12-22", 30, "done", "못한 줄", 1)
	ok(s.days["2026-12-22"].cans.line == "더 나은 줄", "하루에 여러 번 하면 가장 잘한 것만 남긴다")
	Records.add(s, "refs", "2028-03-01", 10, "done", "", 1)
	ok(s.days.keys() == ["2028-03-01"] and s.games.cans.plays == 3, "아주 오래된 날은 지우고 게임 기록은 남긴다")
	var old := Records.load_state(JSON.parse_string(JSON.stringify({version = 7, games = {cans = {plays = 3.0, best = -4, level = 9, last = "win", mine = 1}, broken = 3}, days = {"2026-12-22": {cans = {score = 3}}, "엉터리": {}, "2026-12-23": 1}, sound = "예", future = [1]})))
	ok(old.version == 7 and old.games.cans == {plays = 3, best = 0, level = 3, last = "", mine = 1.0} and not old.games.has("broken") and old.days.size() == 1 and old.sound == true and old.future == [1.0], "깨진 값만 버리고 모르는 값은 남긴다: %s" % [old])
	for junk: Variant in [null, [], "", 3, {games = 3, days = "x"}]:
		ok(Records.load_state(junk).games == {}, "읽을 수 없으면 새로 시작한다")


# ---------- 목록 ----------
func _registry() -> void:
	var r := Registry.new()
	r.scan()
	ok(r.ids().slice(0) == ["cans", "doodle", "refs", "sill"], "네 게임이 보인다: %s" % [r.ids()])
	ok(r.issues.is_empty(), "목록 파일이 모두 바르다: %s" % [r.issues])
	for id: String in r.games:
		var m: Dictionary = r.games[id]
		ok(m.controls.size() == 3, "%s: 펜, 마우스, 키보드로 모두 할 수 있다" % id)
		ok(FileAccess.file_exists(m.folder.path_join("demo.tscn")) and ResourceLoader.exists(m.folder.path_join("icon.png")) and FileAccess.file_exists(m.folder.path_join("item.json")), "%s: 마켓에 쓸 것" % id)
	var good := {id = "x", name = "이름", about = "설명", entry = "game.gd", minutes = 2.0, controls = ["mouse", "keyboard"], how = ["하나"]}
	DirAccess.make_dir_recursive_absolute("user://check/x")
	_store("user://check/x/game.gd", "extends Control")
	for x: Array in [
		[{}, ""], [{id = "y"}, "폴더 이름과 같아야"], [{name = ""}, "'name'"], [{entry = "none.gd"}, "none.gd"], [{minutes = 10}, "1에서 3"], [{controls = ["touch"]}, "mouse"], [{controls = ["mouse"]}, "키보드로는"],
		[{how = []}, "한 줄에서 세 줄"], [{levels = ["하나"]}, "세 개"], [{color = 1}, "모르는 이름"],
	]:
		var k := Registry.new()
		var m := good.duplicate(true)
		m.merge(x[0], true)
		k.check(m, "user://check/x")
		var text := " ".join(k.issues.map(func(i: Dictionary) -> String: return i.text))
		ok(x[1] in text if x[1] != "" else k.issues.is_empty(), "%s 때 알려 준다: %s" % [x[0], text])
	_store("user://check/x/manifest.json", "{ \"id\": \"x\",\n \"name\" }")
	DirAccess.make_dir_recursive_absolute("user://check/empty")
	var b := Registry.new()
	b.scan(["user://check"])
	ok(b.games.is_empty() and b.issues.size() == 2 and "번째 줄" in b.issues[1].where, "깨진 폴더가 있어도 멈추지 않는다: %s" % [b.issues])
	for f in ["x/game.gd", "x/manifest.json", "x", "empty", ""]:
		DirAccess.remove_absolute("user://check/" + f)


func _store(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


# ---------- 불러오기 ----------
func load_game(id: String) -> RefCounted:
	var r := Registry.new()
	r.scan()
	var l := Loader.new()
	l.start(r.games[id])
	for i in 600:
		if l.ready():
			break
		await process_frame
	ok(l.ready() and l.error == "", "%s를 불러온다: %s" % [id, l.error])
	return l


func _loading() -> void:
	for id in ["cans", "refs", "sill", "doodle"]:
		var l: RefCounted = await load_game(id)
		ok(l.art.size() >= 1 and l.sounds.size() == 8 and l.lines.size() >= 5, "%s의 그림 %d장, 소리 %d개" % [id, l.art.size(), l.sounds.size()])
		var held := _weigh(id, l.art)
		var g: Control = l.make()
		g.start_run(1, 1, "2026-12-22")
		g.free()
		l.drop()
		l = null
		await process_frame
		ok(held.all(func(w: WeakRef) -> bool: return w.get_ref() == null), "%s를 닫으면 그림이 메모리에서 나간다" % id)


# 그림을 붙들지 않게 따로 떼어 잰다
func _weigh(id: String, art: Dictionary) -> Array:
	var bytes := 0
	var out := []
	for name: String in art:
		bytes += art[name].get_width() * art[name].get_height() * 4
		out.append(weakref(art[name]))
	print("  %s 그림 %d장, %.1f MB" % [id, art.size(), bytes / 1048576.0])
	return out


## 게임 하나를 만들어 트리에 붙인다
func begin(l: RefCounted, seed_value: int, level: int, alone := false) -> Control:
	var g: Control = l.make()
	root.add_child(g)
	g.set_process(false)
	g.autoplay = alone
	g.start_run(seed_value, level, "2026-12-22", 14)
	return g


## 혼자 놀게 하고 끝날 때까지 돌린다. [결과, 걸린 초, 한 말의 수]
func play(l: RefCounted, seed_value: int, level: int) -> Array:
	var g := begin(l, seed_value, level, true)
	var got := []
	var said := []
	g.finished.connect(func(r: Dictionary) -> void: got.append(r))
	g.said.connect(func(x: Dictionary) -> void: said.append(x.text))
	var steps := 0
	while got.is_empty() and steps < 60 * 400:
		g.step(1.0 / 60.0)
		steps += 1
	var out := [got[0] if got else {}, g.time, said]
	g.free()
	return out


func _autoplay() -> void:
	for id in ["cans", "refs", "sill", "doodle"]:
		var l: RefCounted = await load_game(id)
		var times := []
		var outcomes := {}
		for level in [1, 2, 3]:
			for s in 6:
				var a := play(l, s * 7919 + 11, level)
				ok(not a[0].is_empty(), "%s 난이도 %d 씨앗 %d가 끝난다" % [id, level, s])
				if a[0].is_empty():
					continue
				times.append(a[1])
				outcomes[a[0].outcome] = outcomes.get(a[0].outcome, 0) + 1
				ok(a[0].score >= 0 and a[0].score <= 100 and a[0].line != "" and a[2].size() >= 2, "%s의 결과 %s" % [id, a[0]])
				ok(a[2].all(func(t: String) -> bool: return not "{" in t and t.length() <= 90), "%s의 말에 빈칸이 없다: %s" % [id, a[2]])
				if s == 0:
					var b := play(l, s * 7919 + 11, level)
					ok(JSON.stringify(b) == JSON.stringify(a), "%s: 씨앗이 같으면 똑같이 흘러간다" % id)
		print("  %s 혼자 놀기 %d번: %.0f~%.0f초, %s" % [id, times.size(), times.min(), times.max(), outcomes])
		ok(times.max() <= 180.0 and times.min() >= 5.0, "%s는 3분 안에 끝난다: %s" % [id, times])
		l.drop()


# ---------- 게임마다 ----------
func run_until(g: Control, test: Callable, seconds := 20.0) -> bool:
	for i in int(seconds * 60):
		if test.call():
			return true
		g.step(1.0 / 60.0)
	return test.call()


func _cans_rules() -> void:
	var l: RefCounted = await load_game("cans")
	var g := begin(l, 5, 1)
	var first: Array = g.tray.duplicate()
	ok(first.size() == 7, "쉬움은 일곱 개")
	# 가운데에 맞춰 놓으면 쌓이고, 일부러 밖에 놓으면 그 캔만 떨어진다
	run_until(g, func() -> bool: return absf(g.hang_x() - g.FLOOR.x) < 2.0)
	g.key(&"act")
	run_until(g, func() -> bool: return g.stack.size() == 1)
	ok(g.stack.size() == 1 and g.tray.size() == 6, "하나 쌓았다")
	run_until(g, func() -> bool: return g._hang.visible and absf(g.hang_x() - g.stack[0].x) > g.stack[0].r * 1.5)
	g.pointer(&"down", Vector2(400, 400), 0.5, false)
	run_until(g, func() -> bool: return g.falling.size() == 1)
	ok(g.stack.size() == 1 and g.falling.size() == 1 and g.tray.size() == 5, "밖에 놓은 캔만 떨어진다")
	run_until(g, func() -> bool: return g.falling.is_empty())
	ok(g.falling.is_empty(), "떨어진 캔은 굴러 나간다")
	# 번갈아 끝에 걸치면 무게중심이 버티고, 한쪽으로만 밀면 무너진다
	g.stack = []
	for x: float in [0.0, 0.8, 1.6]:
		g.stack.append({name = "coffee", x = 600.0 + 17.0 * x, y = 0.0, r = 17.5, h = 44.0, node = Sprite2D.new()})
	ok(g._weakest().x >= 1.0 and g._weakest().y == 1.0, "한쪽으로만 밀면 무너진다: %s" % g._weakest())
	g.stack[2].x = 600.0
	ok(g._weakest().x < 1.0, "반대로 놓으면 버틴다: %s" % g._weakest())
	for c: Dictionary in g.stack:
		c.node.free()
	g.stack = []
	# 고르기
	g.key(&"left")
	ok(g.pick == g.tray.size() - 1, "왼쪽으로 끝까지 가면 돌아온다")
	g.pointer(&"down", g._slot(0).get_center(), 0.5, false)
	ok(g.pick == 0 and g.hold.is_empty(), "캔을 누르면 고르기만 한다")
	g.free()
	var other := begin(l, 6, 1)
	ok(other.tray != first, "씨앗이 다르면 캔도 다르다")
	other.free()
	l.drop()


func _refs_rules() -> void:
	var l: RefCounted = await load_game("refs")
	var g := begin(l, 9, 3)
	for level in [1, 2, 3]:
		for s in 60: # 어떤 씨앗이든 답이 하나로 정해지고 처음부터 맞아 있지 않다
			var t := begin(l, s, level)
			var right: Array = t.sorted(t.cards)
			var keys := right.map(func(c: Dictionary) -> String: return "%s %d %s" % [c.name, c.year, c.title])
			var unique := {}
			for k: String in keys:
				unique[k] = true
			var names: Array = t.cards.map(func(c: Dictionary) -> String: return c.name)
			var same: bool = names.any(func(n: String) -> bool: return names.count(n) > 1)
			ok(unique.size() == keys.size() and t.misplaced(t.cards, right).size() >= 3 and (same == (level > 1)), "씨앗 %d 난이도 %d: %s" % [s, level, keys]) if s % 6 == 0 or unique.size() != keys.size() or same != (level > 1) else null
			t.free()
	# 옮겨야 하는 가장 적은 수
	var a := {name = "가", year = 2001, title = ""}
	var b := {name = "나", year = 2001, title = ""}
	var c := {name = "나", year = 2003, title = ""}
	var d := {name = "다", year = 1999, title = ""}
	ok(g.sorted([d, c, b, a]) == [a, b, c, d], "이름, 연도 차례")
	ok(g.misplaced([d, a, b, c], [a, b, c, d]) == [0] and g.misplaced([a, b, c, d], [a, b, c, d]) == [], "맨 앞 하나만 옮기면 된다")
	# 키보드만으로 끝까지
	var got := []
	g.finished.connect(func(r: Dictionary) -> void: got.append(r))
	g.step(0.1)
	g.key(&"act")
	g.at = g.cards.size()
	g.by_key = true
	g.key(&"act")
	ok(g.tries == 1 and g.cards.any(func(x: Dictionary) -> bool: return x.mark), "틀린 줄에 표시한다")
	for turn in 2:
		var right: Array = g.sorted(g.cards)
		for i in right.size():
			while g.cards[i] != right[i]:
				g.at = g.cards.find(right[i])
				g.key(&"act")
				while g.at > i:
					g.key(&"up")
				g.key(&"act")
		g.key(&"next")
		g.key(&"act")
		run_until(g, func() -> bool: return g.sheet == turn + 1, 3.0)
	ok(got.size() == 1 and got[0].score == 89 and got[0].detail.first == 1, "키보드로 두 장을 마친다: %s" % [got])
	g.free()
	# 펜으로 끌기
	var p := begin(l, 9, 1)
	var top: Dictionary = p.cards[0]
	p.pointer(&"down", Vector2(600, p._y(0) + 20), 0.7, false)
	for y in range(0, 5):
		p.pointer(&"move", Vector2(600, p._y(y) + 24), 0.7, false)
	p.pointer(&"up", Vector2(600, p._y(4) + 24), 0.7, false)
	ok(p.cards.find(top) == 4 and p.grabbed == -1, "끌어서 다섯째 자리로")
	p.free()
	l.drop()


## 학위논문 양식: 국내 문헌을 가나다순으로 먼저, 국외 문헌은 그 뒤에 ABC순. 글자 차례대로만 놓으면 틀린다
func _refs_format() -> void:
	var l: RefCounted = await load_game("refs")
	var bad := []
	for level in [1, 2, 3]:
		for s in 30:
			var t := begin(l, s, level)
			for sheet in 2:
				t.sheet = sheet
				t._deal()
				var right: Array = t.sorted(t.cards)
				var far: Array = right.filter(func(c: Dictionary) -> bool: return c.abroad).map(func(c: Dictionary) -> String: return c.name)
				var abc := far.duplicate()
				abc.sort()
				var plain: Array = t.cards.duplicate()
				plain.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.name < b.name if a.name != b.name else a.year < b.year if a.year != b.year else a.title < b.title)
				var fine: bool = t.cards.size() == t.COUNT[level - 1][sheet] and far.size() == t.ABROAD[level - 1][sheet] and not t.abroad_first(right) and far == abc and plain != right and t.misplaced(t.cards, right).size() >= mini(3, t.cards.size() - 2)
				if not fine:
					bad.append("난이도 %d 씨앗 %d %d장: %s" % [level, s, sheet + 1, right.map(func(c: Dictionary) -> String: return c.name)])
			ok(t.rules().size() == level + 1, "난이도 %d의 쪽지에는 규칙 %d개" % [level, level + 1]) if s == 0 else null
			t.free()
	ok(bad.is_empty(), "장마다 국외 문헌이 섞이고, 국내 문헌 뒤에 ABC순이 맞는 차례다: %s" % [bad.slice(0, 3)])
	# 국외 문헌을 앞에 두면 처음 한 번은 규칙을 짚어 주고, 그다음부터는 몇 개 옮기면 되는지 말한다
	var g := begin(l, 2, 1)
	var said := []
	g.said.connect(func(x: Dictionary) -> void: said.append(x.text))
	var right: Array = g.sorted(g.cards)
	g.cards = right.slice(right.size() - 1) + right.slice(0, right.size() - 1)
	var hints: Array = g.lines.abroad.map(func(x: Dictionary) -> String: return x.text)
	g.check()
	g.check()
	ok(said.size() == 2 and said[0] in hints and said[1] not in hints and g.state == &"play", "국외 문헌이 앞에 있으면 한 번 짚어 준다: %s" % [said])
	# 이름과 제목이 줄에, 규칙이 쪽지에 들어간다
	var w: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(HOME + "/games/refs/words.json"))
	var bold: Font = g.font(620)
	var thin: Font = g.font(450)
	var widest := func(texts: Array, f: Font, px: int) -> float:
		return texts.map(func(t: String) -> float: return f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x).max()
	var near: Array = []
	for f: String in w.families:
		for n: String in w.givens:
			near.append("%s%s (2020)" % [f, n])
	var abroad: Array = []
	for f: String in w.abroad.families:
		for n: String in w.abroad.initials:
			abroad.append("%s, %s (2020)" % [f, n])
	var room: float = g.WIDE - 70.0 # 이름 앞 손잡이 40, 사이 12, 오른쪽 여백
	var fits := [
		widest.call(near, bold, 19) + widest.call(w.titles, thin, 19), widest.call(abroad, bold, 19) + widest.call(w.abroad.titles, thin, 19),
		widest.call(w.journals.map(func(j: String) -> String: return j + ", 30(4), 89–134"), thin, 15), widest.call(w.abroad.journals.map(func(j: String) -> String: return j + ", 30(4), 89–134"), thin, 15),
	]
	ok(fits.max() <= room, "가장 긴 이름과 제목도 한 줄에 들어간다: %s / %.0f" % [fits, room])
	var note: float = widest.call(g.RULES, g.hand(), g.NOTE_PX) + 18.0
	ok(note <= g.NOTE.size.x - 6.0 and 50.0 + 42.0 * g.RULES.size() + 10.0 <= g.NOTE.size.y, "규칙 네 줄이 쪽지에 들어간다: %.0f / %.0f" % [note, g.NOTE.size.x])
	ok(_plain_words(g.LABELS.values()), "단추 글에 존댓말이 섞이지 않는다: %s" % [g.LABELS.values()])
	g.free()
	l.drop()


## 단추 글은 반말이나 "-기"로 쓴다. 해요체, 합쇼체로 끝나면 거짓
func _plain_words(texts: Array) -> bool:
	return texts.all(func(t: String) -> bool: return not (t.ends_with("요") or t.ends_with("니다") or t.ends_with("세요")))


func _sill_rules() -> void:
	var l: RefCounted = await load_game("sill")
	for level in [1, 2, 3]:
		for s in 40:
			var g := begin(l, s, level)
			var was: Array = g.slots.duplicate()
			var things := was.filter(func(t: String) -> bool: return t != "")
			var unique := {}
			for t: String in things:
				unique[t] = true
			g._change()
			var differ := range(was.size()).filter(func(i: int) -> bool: return was[i] != g.slots[i])
			var want: Array = g.changed.duplicate()
			want.sort()
			var fine: bool = differ == want and differ.size() == (2 if level == 3 else 1) and unique.size() == things.size() and g.slots.count("professor") == 1 and was.find("professor") == g.slots.find("professor")
			ok(fine, "씨앗 %d 난이도 %d: %s → %s, 답 %s" % [s, level, was, g.slots, want]) if not fine or s % 10 == 0 else null
			g.free()
	var g := begin(l, 3, 1)
	g.key(&"act") # 다 봤어
	ok(g.state == &"closing", "다 봤다고 하면 커튼을 닫는다")
	run_until(g, func() -> bool: return g.state == &"find")
	var not_it := range(g.slots.size()).filter(func(i: int) -> bool: return i not in g.changed)
	for i in 3:
		g.answer(not_it[i])
	ok(g.state == &"tell" and g.points == [20] and g.found == g.changed, "세 번 헤매면 알려 주고 넘어간다")
	run_until(g, func() -> bool: return g.state == &"look" and g.round_at == 1, 8.0)
	ok(g.round_at == 1 and g.curtain == 0.0, "다음 문제로 넘어간다")
	run_until(g, func() -> bool: return g.state == &"find", 16.0)
	ok(g.state == &"find", "가만히 있어도 커튼이 닫힌다")
	while g.at != g.changed[0]:
		g.key(&"right")
	g.key(&"act")
	ok(g.points == [20, 100], "키보드로 찾는다")
	g.free()
	l.drop()


func _doodle_rules() -> void:
	var l: RefCounted = await load_game("doodle")
	var g := begin(l, 4, 1)
	ok(g.words.size() == 4 and g.pool.size() == 12, "쉬움은 네 개를 그리고 열두 개에서 떠올린다")
	g.done()
	ok(g.state == &"draw", "아무것도 안 그렸으면 넘어가지 않는다")
	# 압력, 되돌리기, 지우개
	g.pointer(&"down", Vector2(700, 200), 0.2, false)
	g.pointer(&"move", Vector2(760, 260), 0.9, false)
	g.pointer(&"up", Vector2(760, 260), 0.0, false)
	ok(g.strokes.size() == 1 and g.strokes[0].press[1] > g.strokes[0].press[0] and g.strokes[0].line.size() == 2, "세게 누르면 굵어진다: %s" % [g.strokes])
	g.pointer(&"down", Vector2(900, 500), 0.5, false)
	g.pointer(&"up", Vector2(900, 500), 0.5, false)
	g.pointer(&"down", Vector2(700, 200), 0.5, true)
	g.pointer(&"up", Vector2(700, 200), 0.5, true)
	ok(g.strokes.size() == 1 and g.strokes[0].line[0] == Vector2(900, 500), "지우개는 닿은 획만 지운다")
	g.key(&"back")
	ok(g.strokes.is_empty(), "되돌리기")
	g.pointer(&"down", Vector2(300, 300), 0.5, false)
	ok(g.strokes.is_empty(), "종이 밖에는 그려지지 않는다")
	# 키보드로 긋기
	g.key(&"act")
	g.key(&"right")
	for i in 60:
		g.step(1.0 / 60.0)
	g.key(&"right", false)
	g.key(&"act")
	ok(g.strokes.size() == 1 and g.strokes[0].line.size() > 20, "키보드로도 그린다")
	g.free()
	# 남기는 그림은 작다
	var a := play(l, 77, 3)
	var size_of := JSON.stringify(a[0].detail).length()
	ok(a[0].detail.doodle.strokes.size() > 0 and size_of < 6000, "달력에 남기는 낙서 %d바이트" % size_of)
	l.drop()


## 단추와 그리는 곳 밑은 모두 종이다. 공책 그림을 직접 보고 스프링 고리나 표지에 걸치지 않았는지 본다
func _doodle_page() -> void:
	var l: RefCounted = await load_game("doodle")
	var g := begin(l, 4, 1)
	var img: Image = (l.art.bg_notebook as Texture2D).get_image()
	if img.is_compressed():
		img.decompress()
	var k: float = img.get_width() / g.SIZE.x
	var paper: Color = img.get_pixel(int(g.PAPER.get_center().x * k), int(g.PAPER.get_center().y * k))
	for pair: Array in [["되돌리기", g.UNDO], ["다 그렸어", g.DONE], ["그리는 곳", g.PAPER]]:
		var r: Rect2 = pair[1]
		var worst := 0.0
		for y in range(int(r.position.y * k), int(r.end.y * k), 2):
			for x in range(int(r.position.x * k), int(r.end.x * k), 2):
				var c := img.get_pixel(x, y)
				worst = maxf(worst, Vector3(c.r - paper.r, c.g - paper.g, c.b - paper.b).length())
		ok(worst < 0.2, "%s 밑은 모두 종이다(종이와 가장 다른 색 %.2f, 고리는 0.6쯤)" % [pair[0], worst])
	ok(g.UNDO.position.x - g.RING >= 12.0 and not g.PAPER.intersects(g.UNDO) and not g.PAPER.intersects(g.DONE), "되돌리기는 고리에서 떨어져 있고, 그리는 곳은 단추에 닿지 않는다")
	ok(_plain_words(g.LABELS.values()), "낙서의 단추와 안내에 존댓말이 섞이지 않는다: %s" % [g.LABELS.values()])
	# 줄인 낙서는 그리는 곳의 비율 그대로다
	g.pointer(&"down", g.PAPER.position, 0.5, false)
	for i in 12:
		g.pointer(&"move", g.PAPER.end, 0.5, false)
	g.pointer(&"up", g.PAPER.end, 0.5, false)
	var line: Array = g._keep(false).strokes[0]
	var xs := range(0, line.size(), 2).map(func(i: int) -> int: return line[i])
	var ys := range(1, line.size(), 2).map(func(i: int) -> int: return line[i])
	var wide: int = ceili(g.PAPER.size.x * 100.0 / g.PAPER.size.y)
	ok(line.slice(0, 2) == [0, 0] and xs.max() <= wide and xs.max() >= wide - 2 and ys.max() <= 100 and ys.max() >= 99, "낙서는 그리는 곳 높이를 100으로 줄여 남긴다: %s" % [line])
	g.free()
	l.drop()


# ---------- 낙서 알아보기 ----------
## 본보기를 사람이 그린 것처럼 흔든다: 기울기, 크기, 비율, 손떨림, 획 순서와 방향, 덜 그린 획
func _shake(strokes: Array, r: RefCounted, rough: float) -> Array:
	var turn: float = r.between(-0.2, 0.2) * rough
	var wide: Vector2 = Vector2(r.between(1.0 - 0.22 * rough, 1.0 + 0.22 * rough), 1.0) * r.between(0.5, 3.0)
	var out := []
	for s: PackedVector2Array in strokes:
		var push := Vector2(r.between(-5, 5), r.between(-5, 5)) * rough
		var line := PackedVector2Array()
		var drift := Vector2.ZERO
		for i in s.size():
			drift = drift * 0.7 + Vector2(r.between(-2.2, 2.2), r.between(-2.2, 2.2)) * rough
			line.append(((s[i] + push + drift - Vector2(50, 50)) * wide).rotated(turn) + Vector2(400, 300))
		if r.chance(0.5):
			line.reverse()
		if line.size() > 12 and r.chance(0.4 * rough):
			line = line.slice(0, int(line.size() * 0.88))
		out.append(line)
	return r.shuffled(out)


func _matcher() -> void:
	var m := Matcher.new()
	m.open(HOME + "/games/doodle/shapes.json")
	ok(m.words.size() == 32, "그릴 것 %d개" % m.words.size())
	var ids := {}
	for w: Dictionary in m.words:
		ids[w.id] = true
		ids[w.name] = true
		ok(w.forms.all(func(f: Dictionary) -> bool: return f.x.size() >= 30), "%s의 본보기" % w.name)
	ok(ids.size() == m.words.size() * 2, "이름이 겹치지 않는다")
	# 스스로와 견주면 거의 0
	ok(m.rank(m.words[3].strokes[0], m.words)[0].word == m.words[3] and m.rank(m.words[3].strokes[0], m.words)[0].far < 0.01, "똑같은 그림")
	for rough: float in [0.6, 1.0, 1.5]:
		var r := Seed.new(int(rough * 100))
		var first := 0
		var third := 0
		var all := 0
		var missed := {}
		for w: Dictionary in m.words:
			for f: Array in w.strokes:
				for i in 6:
					var got := m.rank(_shake(f, r, rough), m.words)
					all += 1
					first += int(got[0].word == w)
					var top := got.slice(0, 3).any(func(x: Dictionary) -> bool: return x.word == w)
					third += int(top)
					if got[0].word != w:
						missed["%s→%s" % [w.name, got[0].word.name]] = missed.get("%s→%s" % [w.name, got[0].word.name], 0) + 1
		print("  낙서 흔들기 %.1f: 바로 맞힘 %.1f%%, 셋 안에 %.1f%% (%d장) %s" % [rough, 100.0 * first / all, 100.0 * third / all, all, missed if missed.size() < 8 else ""])
		ok(first / float(all) >= {0.6: 0.97, 1.0: 0.93, 1.5: 0.85}[rough] and third / float(all) >= {0.6: 0.99, 1.0: 0.98, 1.5: 0.92}[rough], "흔들어 그려도 알아본다(%.1f)" % rough)
	# 엉뚱한 낙서에는 자신 있게 말하지 않는다
	var r := Seed.new(8)
	var sure := 0
	for i in 60:
		var line := PackedVector2Array()
		var p := Vector2(200, 200)
		for k in 60:
			p = (p + Vector2(r.between(-40, 40), r.between(-40, 40))).clamp(Vector2.ZERO, Vector2(400, 400))
			line.append(p)
		sure += int(m.rank([line], m.words)[0].far < 0.11)
	ok(sure <= 2, "마구 그은 것 60장 가운데 %d장에만 자신 있어 한다" % sure)
	ok(Matcher.dots([]).is_empty() and Matcher.dots([PackedVector2Array([Vector2(3, 3)])]).is_empty(), "점 하나는 그림으로 치지 않는다")


# ---------- 입력 ----------
func _input() -> void:
	var l: RefCounted = await load_game("doodle")
	var stage := Stage.new()
	stage.size = Vector2(600, 400)
	root.add_child(stage)
	var g: Control = l.make()
	stage.put(g, l.sounds)
	g.start_run(1, 1, "2026-12-22")
	await process_frame
	ok(stage.area() == Rect2(0, 20, 600, 360), "가운데에 비율대로 놓는다: %s" % stage.area())
	ok(stage.to_game(Vector2(0, 20)) == Vector2.ZERO and stage.to_game(Vector2(600, 380)).is_equal_approx(Vector2(1200, 720)), "창의 자리를 게임의 자리로 바꾼다")
	var press := func(at: Vector2, down: bool, button := MOUSE_BUTTON_LEFT) -> void:
		var ev := InputEventMouseButton.new()
		ev.button_index = button
		ev.position = at
		ev.pressed = down
		stage._gui_input(ev)
	var slide := func(at: Vector2, pressure: float, flipped := false) -> void:
		var ev := InputEventMouseMotion.new()
		ev.position = at
		ev.pressure = pressure
		ev.pen_inverted = flipped
		stage._gui_input(ev)
	press.call(Vector2(400, 200), true)
	ok(g.strokes.is_empty(), "멈춰 있으면 입력을 받지 않는다")
	stage.running = true
	slide.call(Vector2(400, 200), 0.9)
	press.call(Vector2(400, 200), true)
	slide.call(Vector2(420, 220), 0.9)
	press.call(Vector2(420, 220), false)
	ok(g.strokes.size() == 1 and g.strokes[0].press[0] > 0.8, "펜의 압력이 전해진다")
	press.call(Vector2(440, 200), true)
	slide.call(Vector2(460, 220), 0.0)
	press.call(Vector2(460, 220), false)
	ok(g.strokes.size() == 2 and is_equal_approx(g.strokes[1].press[0], 0.5), "압력을 모르는 마우스는 보통 굵기")
	slide.call(Vector2(400, 200), 0.6, true)
	press.call(Vector2(400, 200), true)
	press.call(Vector2(400, 200), false)
	ok(g.strokes.size() == 1, "펜을 뒤집으면 지우개")
	press.call(Vector2(440, 200), true, MOUSE_BUTTON_RIGHT)
	press.call(Vector2(440, 200), false, MOUSE_BUTTON_RIGHT)
	ok(g.strokes.is_empty(), "오른쪽 단추도 지우개")
	stage.running = false
	var t: float = g.time
	for i in 5:
		await process_frame
	ok(g.time == t, "멈추면 시간이 흐르지 않는다")
	stage.clear()
	stage.free()
	l.drop()


# ---------- 모듈 ----------
func _module() -> void:
	var ctx := Fake.make("2026-12-22 14:00")
	var m := Module.new()
	root.add_child(m)
	m.setup(ctx)
	var bus: RefCounted = ctx.bus
	var sent := func(name: StringName) -> Array: return bus.sent.filter(func(x: Array) -> bool: return x[0] == name).map(func(x: Array) -> Dictionary: return x[1])
	bus.publish(&"calendar.range_opened", {from = "2026-12-20", to = "2026-12-26"})
	var days: Dictionary = sent.call(&"minigames.daily")[0].days
	ok(days.size() == 7 and days["2026-12-22"].today and not days["2026-12-22"].done and ResourceLoader.exists(days["2026-12-22"].icon), "날마다의 게임을 알려 준다")
	bus.publish(&"minigame.start", {})
	ok(m.run.id == days["2026-12-22"].id and m.run.seed == Seed.daily("2026-12-22", m.run.id) and m.run.difficulty == 1 and m.run.daily, "비워 부르면 오늘의 문제")
	ok(sent.call(&"minigames.opened").size() == 1, "열었다고 알린다")
	m.close()
	ok(sent.call(&"minigame.finished")[0].outcome == "skipped" and m.state.games.get(days["2026-12-22"].id, {}).get("plays", 0) == 0, "도중에 닫으면 기록하지 않는다")
	bus.publish(&"minigame.start", {id = "cans", seed = 1734850000123.0, difficulty = 1})
	ok(m.run.id == "cans" and not m.run.daily and m.run.seed == 1734850000123, "마켓처럼 씨앗을 주면 그대로 쓴다")
	m.finish({score = 90, outcome = "great", line = "캔 7개", detail = {cans = 7}})
	ok(ctx.store.read("minigames").games.cans.best == 90, "끝나자마자 저장한다")
	bus.sent.clear()
	m.again()
	ok(sent.call(&"minigame.finished")[0].again == true and m.run.id == "cans" and m.run.seed != 1734850000123, "한 번 더는 다른 문제다")
	m.finish({score = 88, outcome = "great", line = "캔 7개", detail = {}})
	m.close()
	var last: Dictionary = sent.call(&"minigame.finished")[-1]
	ok(last.score == 88 and last.outcome == "great" and last.date == "2026-12-22" and not last.again and m.state.games.cans.level == 2, "두 번 이어 잘하면 다음에는 조금 어렵게: %s" % [last])
	# 집중 시간
	bus.publish(&"minigame.start", {id = "refs"})
	bus.publish(&"focus.started", {minutes = 25})
	ok(m.run.is_empty(), "집중을 시작하면 닫는다")
	bus.sent.clear()
	bus.publish(&"minigame.start", {id = "refs"})
	ok(m.run.is_empty() and sent.call(&"minigames.refused")[0].why == "focus", "집중 중에는 열지 않는다")
	bus.publish(&"focus.finished", {minutes = 25})
	bus.publish(&"minigame.start", {id = "none"})
	ok(sent.call(&"minigames.refused")[-1].why == "missing", "없는 게임")
	m.teardown()
	ok(bus.heard.values().all(func(x: Array) -> bool: return x.is_empty()), "내리면 듣지 않는다")
	m.free()


## games/_template를 그대로 복사해 user://minigames에 넣으면 게임이 된다
func _user_game() -> void:
	var to := "user://minigames/my-first"
	DirAccess.make_dir_recursive_absolute(to)
	for f in ["game.gd", "lines.json", "manifest.json"]:
		_store(to.path_join(f), FileAccess.get_file_as_string(HOME + "/games/_template/" + f).replace("\"id\": \"_template\"", "\"id\": \"my-first\""))
	var r := Registry.new()
	r.scan()
	ok(r.games.has("my-first") and r.issues.is_empty(), "사용자 폴더의 게임이 보인다: %s" % [r.issues])
	ok(not r.games.has("_template") and "my-first" not in r.ids(true), "본보기는 목록에 나오지 않고, daily가 false면 날마다의 게임에 끼지 않는다")
	if r.games.has("my-first"):
		var l := Loader.new()
		l.start(r.games["my-first"])
		while not l.ready():
			await process_frame
		var a := play(l, 3, 2)
		ok(l.error == "" and a[0].get("outcome") == "great", "본보기를 끝까지 한다: %s %s" % [l.error, a[0]])
		l.drop()
	for f in ["game.gd", "lines.json", "manifest.json", ""]:
		DirAccess.remove_absolute(to.path_join(f).trim_suffix("/"))


func _screen() -> void:
	var ctx := Fake.make("2026-12-22 14:00")
	var m := Module.new()
	root.add_child(m)
	m.setup(ctx)
	var host := SubViewport.new()
	host.size = Vector2i(1280, 720)
	root.add_child(host)
	var s: Control = m.make_screen()
	host.add_child(s)
	await process_frame
	ok(s._shelf != null and s._play == null, "처음에는 고르는 화면")
	for id in ["cans", "refs", "sill", "doodle"]:
		ctx.bus.publish(&"minigame.start", {id = id})
		for i in 300:
			await process_frame
			if s._play._state == &"ready":
				break
		ok(s._play._state == &"ready", "%s의 설명 카드" % id)
		var before: Array = s._play.stage.game.get_children()
		s._play.play()
		await process_frame
		ok(s._play.stage.running and not s._play._cover.visible, "%s를 시작한다" % id)
		s._play.pause()
		ok(not s._play.stage.running and s._play._cover.visible, "멈춘다")
		s._play.play()
		s._play.stage.game.finish(70, "한 줄")
		await process_frame
		await process_frame
		ok(s._play._state == &"done" and m.result.score == 70 and before.size() >= 0, "결과 카드")
		m.again()
		for i in 300:
			await process_frame
			if s._play._state == &"ready":
				break
		ok(s._play._state == &"ready" and m.result.is_empty(), "한 번 더")
		m.close()
		await process_frame
		ok(s._play == null and s._shelf != null, "닫으면 고르는 화면으로")
	m.teardown()
	m.free()
	host.queue_free()
	await process_frame


## 게임 고르는 책장은 창의 폭을 고루 쓴다. 오른쪽만 비거나 마지막 줄에 카드 하나만 남지 않는다
func _shelf_layout() -> void:
	var Screen := preload("../ui/games_screen.gd")
	ok(Screen.plan_columns(1864, 4) == 4 and Screen.plan_columns(1224, 4) == 2 and Screen.plan_columns(744, 4) == 1 and Screen.plan_columns(1224, 4, 1.5) == 2, "폭에 맞춰 한 줄의 카드 수를 정한다")
	ok(Screen.plan_columns(1224, 5) == 3 and Screen.plan_columns(1864, 7) == 4 and Screen.plan_columns(0, 4) == 1 and Screen.plan_columns(1864, 0) == 1, "마지막 줄에 하나만 남지 않게 고르게 나눈다")
	for want: Array in [[Vector2i(1920, 1080), 4], [Vector2i(1280, 720), 2], [Vector2i(3840, 2160), 4], [Vector2i(800, 900), 1]]:
		var ctx := Fake.make("2026-12-22 14:00")
		var m := Module.new()
		root.add_child(m)
		m.setup(ctx)
		var host := SubViewport.new()
		host.size = want[0]
		root.add_child(host)
		var s: Control = m.make_screen()
		host.add_child(s)
		for i in 4:
			await process_frame
		var boxes: Array = s._grid.get_children().map(func(c: Control) -> Rect2: return c.get_global_rect())
		var frame: Rect2 = s._frame.get_global_rect()
		var left: float = boxes.map(func(b: Rect2) -> float: return b.position.x).min() - frame.position.x
		var right: float = frame.end.x - boxes.map(func(b: Rect2) -> float: return b.end.x).max()
		var widths: Array = boxes.map(func(b: Rect2) -> float: return roundf(b.size.x))
		ok(s._grid.columns == want[1] and absf(left - right) <= 2.0 and widths.max() - widths.min() <= 1.0 and widths.max() <= Screen.CARD_MOST + 1.0, "%s: 한 줄에 %d개, 양옆 여백 %.0f와 %.0f, 카드 폭 %s" % [want[0], s._grid.columns, left, right, widths])
		m.teardown()
		m.free()
		host.queue_free()
		await process_frame


## 책장을 열어 둔 채로 창 크기와 글자 크기를 바꾼다. 늘 지금 폭과 지금 글자 크기로 다시 놓이고, 어떤 단추도 창 밖으로 나가지 않는다
func _shelf_live() -> void:
	var Screen := preload("../ui/games_screen.gd")
	var ctx := Fake.make("2026-12-22 14:00")
	var m := Module.new()
	root.add_child(m)
	m.setup(ctx)
	ctx.bus.publish(&"theme.changed", {theme = Look.build({scale = 1.0})})
	var host := SubViewport.new()
	host.size = Vector2i(1920, 1080)
	root.add_child(host)
	var s: Control = m.make_screen()
	host.add_child(s)
	for i in 4:
		await process_frame
	for want: Array in [[Vector2i(1920, 1080), 4], [Vector2i(1280, 720), 2], [Vector2i(1500, 800), 2], [Vector2i(800, 900), 1], [Vector2i(1920, 1080), 4], [Vector2i(800, 600), 1], [Vector2i(1280, 720), 2]]:
		host.size = want[0]
		for i in 4:
			await process_frame
		var bad := _shelf_faults(s, host)
		ok(s._grid.columns == want[1] and bad == "", "열어 둔 채 창을 %s로 바꾼다: 한 줄에 %d개 %s" % [want[0], s._grid.columns, bad])
	# 카드가 화면을 밀어 넓히지 않는다. 밀면 창을 줄여도 화면이 카드 폭에 붙들린다
	ok(s._grid.get_combined_minimum_size().x > 700.0 and s.get_combined_minimum_size().x < 100.0, "카드 줄은 %.0f이 필요해도 화면은 %.0f까지 좁아질 수 있다" % [s._grid.get_combined_minimum_size().x, s.get_combined_minimum_size().x])
	# 글자를 키우고 줄이면 처음 한 번에 바로 맞는다. 한 박자 늦게 예전 크기로 놓이지 않는다
	host.size = Vector2i(1920, 1080)
	for want: Array in [[1.5, 2], [1.0, 4], [1.5, 2], [1.4, 2], [1.0, 4]]:
		ctx.bus.publish(&"theme.changed", {theme = Look.build({scale = want[0]})})
		for i in 4:
			await process_frame
		var least: float = s._grid.get_child(0).custom_minimum_size.x
		var bad := _shelf_faults(s, host)
		ok(s._grid.columns == want[1] and is_equal_approx(least, Screen.CARD * want[0]) and bad == "", "열어 둔 채 글자를 %d%%로: 한 줄에 %d개, 가장 좁은 폭 %.0f %s" % [roundi(want[0] * 100), s._grid.columns, least, bad])
	# 줄 수가 바뀌는 언저리의 폭에서도, 세로 막대가 있든 없든 넘치지 않는다
	for k: float in [1.0, 1.5]:
		ctx.bus.publish(&"theme.changed", {theme = Look.build({scale = k})})
		var faults := []
		for high: int in [700, 1400]:
			for wide: int in range(2600, 640, -7):
				host.size = Vector2i(wide, high)
				await process_frame
				await process_frame
				var bad := _shelf_faults(s, host)
				if bad != "":
					faults.append("%dx%d %s" % [wide, high, bad])
		ok(faults.is_empty(), "글자 %d%%에서 창을 2600부터 640까지 줄여도 넘치지 않는다: %d곳 %s" % [roundi(k * 100), faults.size(), faults.slice(0, 3)])
	m.teardown()
	m.free()
	host.queue_free()
	await process_frame


## 책장이 창에 맞지 않는 까닭. 맞으면 빈 글
func _shelf_faults(s: Control, host: SubViewport) -> String:
	if absf(s.size.x - host.size.x) > 0.5:
		return "화면 폭 %.0f" % s.size.x
	var bar: HScrollBar = s._shelf.get_h_scroll_bar()
	if bar.max_value > bar.page + 0.5 or s._shelf.scroll_horizontal != 0:
		return "옆으로 %.0f 넘침" % (bar.max_value - bar.page)
	for b: Button in s.find_children("*", "Button", true, false):
		var r := b.get_global_rect()
		if r.position.x < 0.0 or r.end.x > host.size.x:
			return "'%s' 단추가 %.0f~%.0f" % [b.text, r.position.x, r.end.x]
	return ""


## 게임을 하는 중에 글자 크기를 바꿔도 바로 지금 크기로 놓인다
func _play_live_scale() -> void:
	var ctx := Fake.make("2026-12-22 14:00")
	var m := Module.new()
	root.add_child(m)
	m.setup(ctx)
	ctx.bus.publish(&"theme.changed", {theme = Look.build({scale = 1.0})})
	var host := SubViewport.new()
	host.size = Vector2i(1280, 720)
	root.add_child(host)
	var s: Control = m.make_screen()
	host.add_child(s)
	ctx.bus.publish(&"minigame.start", {id = "refs"})
	for i in 300:
		await process_frame
		if s._play._state == &"ready":
			break
	s._play.play()
	await process_frame
	var tops := []
	for k: float in [1.0, 1.5, 1.0]:
		ctx.bus.publish(&"theme.changed", {theme = Look.build({scale = k})})
		for i in 3:
			await process_frame
		tops.append(roundi(s._play.stage.position.y))
		var side: Rect2 = s._play._side.get_global_rect()
		ok(s._play._state == &"play" and absf(s._play._head.size.y - (60.0 * k - 8.0)) < 0.5 and side.end.x <= host.size.x, "노는 중에 글자를 %d%%로: 윗줄 높이 %.0f, 옆자리 끝 %.0f" % [roundi(k * 100), s._play._head.size.y, side.end.x])
	ok(tops[1] > tops[0] and tops[2] == tops[0], "무대도 윗줄을 따라 내려갔다가 돌아온다: %s" % [tops])
	m.close()
	await process_frame
	m.teardown()
	m.free()
	host.queue_free()
	await process_frame

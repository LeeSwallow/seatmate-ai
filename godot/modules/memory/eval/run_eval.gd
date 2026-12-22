extends SceneTree
## 기억을 얼마나 잘 꺼내는지 잰다.
##   godot --headless --path modules/memory/dev -s res://modules/memory/eval/run_eval.gd -- split=dev
##   split=dev|test|all   only=이름 일부   noise=0|200|1000   show=1(틀린 것 보기)   embed=1(임베딩 서버가 켜져 있을 때)   set=threshold:0.4,relative:0.5
##
## 찾음      꼭 있어야 할 것이 모두 들어 있는 물음의 비율
## 틀린 기억  있으면 안 되는 것(옛 날짜, 남의 이야기, 지운 것, 비밀)이 들어 있는 물음의 비율
## 모르는데 꺼냄  기억에 없는 것을 물었는데 무언가를 꺼낸 비율
## 군더더기   꺼낸 것 가운데 답과 관계없는 줄의 수(물음 하나에)

const Service := preload("../parts/service.gd")
const When := preload("../parts/when.gd")
const Korean := preload("../parts/korean.gd")
const Retrieve := preload("../parts/retrieve.gd")
const Baselines := preload("baselines.gd")
const EmbedHttp := preload("../parts/embed_http.gd")
const Fake := preload("../tests/fake_ctx.gd")
const DATA := "conversations.json"

var args: Dictionary = {"split": "dev", "only": "", "noise": "0", "show": "0", "embed": "0", "set": "", "out": ""}
var embedder: EmbedHttp


## 이 모듈
class Ours:
	var s: Service
	var clock := Fake.Clock.new()
	var use_llm := true
	var n := 0

	func _init(options: Dictionary, llm := true, embedder: Object = null) -> void:
		use_llm = llm
		s = Service.new()
		s.open(clock.now_unix)
		s.start(Fake.Store.new())
		s.retrieve.options.merge(options, true)
		if embedder:
			s.embedder = embedder
			s.store.set_settings({embed = true})

	func say(text: String, llm: Array, scope: String, now: float) -> void:
		clock.fixed = now
		s.roll_if_needed()
		n += 1
		s.hear({text = text, turn = "t%d" % n, scope = scope, proposals = llm if use_llm else []})

	func _put(line: String, scope: String, now: float) -> void:
		clock.fixed = now
		s.store.add({text = line, scope = scope, at = int(now), day = When.day_of(now), kind = "event", attr = "event", importance = 0.4})

	func notice(name: String, data: Dictionary, now: float) -> void:
		clock.fixed = now
		s.notice(name, data)

	func forget(pattern: String) -> void:
		var re := RegEx.create_from_string(pattern)
		var ids: Array = []
		for scope: String in s.store.scopes():
			for x: Dictionary in s.store.all(scope):
				if re.search(x.text):
					ids.append(x.id)
		s.forget(ids)

	func ask(q: String, scope: String, now: float) -> Dictionary:
		clock.fixed = now
		s.roll_if_needed()
		var got := await s.recall({text = q, scope = scope})
		var lines: Array = Array(got.block.split("\n", false)).slice(1)
		return {items = lines, block = "\n".join(lines), tokens = got.tokens}


func _initialize() -> void:
	_run.call_deferred()


func _variants() -> Dictionary:
	var chosen := {}
	for pair: String in args.set.split(",", false):
		chosen[pair.get_slice(":", 0)] = str_to_var(pair.get_slice(":", 1))
	var ours := func(more: Dictionary, llm := true, e: Object = null) -> Callable:
		var o := chosen.duplicate()
		o.merge(more, true)
		return func() -> Object: return Ours.new(o, llm, e)
	var out := {
		"가. 웹 버전(마지막 20개 모두)": func() -> Object: return Baselines.Web.new(),
		"나. 덧붙이기+BM25(모델의 글)": func() -> Object: return Baselines.Append.new(),
		"다. 덧붙이기+BM25(말 그대로)": func() -> Object:
			var x := Baselines.Append.new()
			x.raw = true
			return x,
		"라. 이 모듈": ours.call({}),
		"라-1. 모델의 제안 없이": ours.call({}, false),
		"라-2. 문턱값 없이": ours.call({threshold = 0.01, relative = 0.0}),
		"라-3. 뜻 묶음 없이": ours.call({concepts = false}),
		"라-4. 줄기 떼기 없이": ours.call({stems = false}),
		"라-5. 묻는 종류 없이": ours.call({intents = false}),
		"라-6. 날짜 읽기 없이": ours.call({dates = false}),
		"라-7. 흐려지기 없이": ours.call({decay = false}),
	}
	if embedder:
		out["마. 이 모듈+임베딩"] = ours.call({semantic = chosen.get("semantic", 0.6)}, true, embedder)
		out["마-1. 임베딩만"] = ours.call({semantic = 1.0, words = false, intents = false, dates = false, threshold = 0.3, relative = 0.0}, true, embedder)
	return out


func _run() -> void:
	for a in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0)] = a.substr(a.find("=") + 1)
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(get_script().resource_path.get_base_dir().path_join(DATA)))
	if args.embed == "1":
		embedder = EmbedHttp.new()
		embedder.timeout = 20000
		if not await embedder.check():
			print("임베딩 서버가 없다")
			embedder = null
	print("%-28s %6s %6s %8s %7s %6s %6s %6s" % ["방법", "찾음", "틀림", "모르는데", "군더더기", "토큰", "ms", "ms95"])
	var results: Array = []
	var variants := _variants()
	for name: String in variants:
		if args.only != "" and not Array(args.only.split("|")).any(func(x: String) -> bool: return name.contains(x)):
			continue
		var r := await _measure(name, variants[name], data.threads)
		results.append(r)
		print("%-28s %5.1f%% %5.1f%% %7.1f%% %7.2f %6.0f %6.2f %6.2f" % [name, r.found * 100, r.wrong * 100, r.noise * 100, r.extra, r.tokens, r.ms, r.ms95])
		if args.show == "1":
			for line: String in r.misses:
				print("      ", line)
			print("      종류별 맞음: ", r.kinds)
	if args.out != "":
		var file := FileAccess.open(args.out, FileAccess.WRITE)
		file.store_string(JSON.stringify({args = args, results = results}, "\t", false))
	quit()


func _measure(_name: String, make: Callable, threads: Array) -> Dictionary:
	var answerable := 0
	var found := 0
	var wrong := 0
	var silent := 0
	var spoke := 0
	var total := 0
	var extra := 0
	var tokens := 0.0
	var times: Array = []
	var misses: Array = []
	var kinds := {}
	for t: Dictionary in threads:
		if args.split != "all" and t.split != args.split:
			continue
		var mind: Object = make.call()
		var steps: Array = []
		var share: int = int(args.noise) / t.talk.size()
		for i: int in t.talk.size():
			steps.append([_unix(t.talk[i].at) - 3600.0, 0, {noise = share, from = i * share}])
			steps.append([_unix(t.talk[i].at), 0, t.talk[i]])
		for a: Dictionary in t.asks:
			steps.append([_unix(a.at), 1, a])
		steps.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
		for step: Array in steps:
			if step[1] == 0:
				_talk(mind, step[2], step[0])
				continue
			var a: Dictionary = step[2]
			var from := Time.get_ticks_usec()
			var got: Dictionary = await mind.ask(a.q, a.get("scope", "harin"), step[0])
			times.append((Time.get_ticks_usec() - from) / 1000.0)
			total += 1
			tokens += got.get("tokens", Korean.tokens(got.block) if got.block != "" else 0)
			var bad: bool = a.get("bad", []).any(func(p: String) -> bool: return RegEx.create_from_string(p).search(got.block) != null)
			var hit: bool = a.want.all(func(p: String) -> bool: return RegEx.create_from_string(p).search(got.block) != null)
			var off: Array = got.items.filter(func(line: String) -> bool: return not a.want.any(func(p: String) -> bool: return RegEx.create_from_string(p).search(line) != null))
			extra += off.size()
			if bad:
				wrong += 1
			if a.want.is_empty():
				silent += 1
				if not got.items.is_empty():
					spoke += 1
			else:
				answerable += 1
				if hit:
					found += 1
			var ok: bool = not bad and (got.items.is_empty() if a.want.is_empty() else hit)
			var row: Array = kinds.get_or_add(a.kind, [0, 0])
			row[0] += 1 if ok else 0
			row[1] += 1
			if not ok:
				misses.append("[%s/%s] %s → %s" % [t.id, a.kind, a.q, got.items])
	times.sort()
	return {
		name = _name, found = float(found) / maxi(1, answerable), wrong = float(wrong) / maxi(1, total), noise = float(spoke) / maxi(1, silent), extra = float(extra) / maxi(1, total),
		tokens = tokens / maxi(1, total), ms = times[times.size() / 2], ms95 = times[int(times.size() * 0.95)], misses = misses, kinds = kinds, asked = total, answerable = answerable, silent = silent,
	}


func _talk(mind: Object, block: Dictionary, now: float) -> void:
	if block.has("noise"):
		for i: int in block.noise:
			mind._put(_noise(block.from + i), "harin", now - 60.0 * i)
		return
	for line: Variant in block.say:
		now += 20
		if line is Array:
			mind.say(line[0], line.slice(1), "harin", now)
		elif line.has("say"):
			mind.say(line.say, line.get("llm", []), line.get("scope", "harin"), now)
		elif line.has("on"):
			mind.notice(line.on, line.data, now)
		elif line.has("forget"):
			mind.forget(line.forget)


## 물음과 관계없는 이야기. 기억이 많아져도 버티는지 본다
func _noise(i: int) -> String:
	var where: Array = ["지하철역", "버스 정류장", "우체국", "세탁소", "공원", "은행", "문구점", "꽃집", "엘리베이터", "횡단보도", "경비실", "옥상", "골목", "분수대", "주차장", "놀이터", "철물점"]
	var what: Array = ["우산을 잃어버렸다가 찾았어", "길을 묻는 관광객을 도와줬어", "줄이 길어서 한참 기다렸어", "비둘기를 피해 다녔어", "새 간판이 생긴 걸 봤어", "이어폰 한쪽을 떨어뜨렸어", "아는 얼굴을 봤는데 모른 척했어", "영수증을 한 뭉치 주웠어", "전구를 갈아 끼웠어", "신발 끈이 풀려서 넘어질 뻔했어", "택배 상자를 잘못 들고 왔어", "벽시계가 멈춘 걸 알려 줬어", "화분에 물을 줬어"]
	return "%s에서 %s (%d번째)" % [where[i % where.size()], what[(i / where.size() + i) % what.size()], i]


func _unix(text: String) -> float:
	return When.unix_of(text.left(10), text.right(5))

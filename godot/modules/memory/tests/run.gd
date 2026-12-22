extends SceneTree
## 기억 모듈의 시험. 하나라도 틀리면 0이 아닌 값으로 끝난다.
##   godot --headless --path modules/memory/dev -s res://tests/run.gd
##   뒤에 -- 이름을 붙이면 그 이름이 든 시험만 돈다

const Fake := preload("fake_ctx.gd")
const Entry := preload("../memory.gd")
const Service := preload("../parts/service.gd")
const When := preload("../parts/when.gd")
const Korean := preload("../parts/korean.gd")
const Privacy := preload("../parts/privacy.gd")
const Capture := preload("../parts/capture.gd")
const Consolidate := preload("../parts/consolidate.gd")
const Retrieve := preload("../parts/retrieve.gd")
const Embedder := preload("../parts/embedder.gd")
const WebImport := preload("../parts/web_import.gd")
const Item := preload("../parts/item.gd")

const TODAY := "2026-12-22" # 화요일

var _name := ""
var _bad := 0
var _good := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var only := " ".join(OS.get_cmdline_user_args())
	var done := {}
	for m: Dictionary in get_method_list():
		if not m.name.begins_with("test_") or (only != "" and not m.name.contains(only)) or done.has(m.name):
			continue
		done[m.name] = true
		_name = m.name
		var before := _bad
		await call(m.name)
		print("%s %s" % ["  ok  " if _bad == before else "  실패", m.name.trim_prefix("test_")])
	print("\n%d개 맞음, %d개 틀림" % [_good, _bad])
	quit(1 if _bad > 0 or _good == 0 else 0)


# ---------- 도우미 ----------
func check(ok: bool, what: String) -> void:
	if ok:
		_good += 1
	else:
		_bad += 1
		printerr("    틀림 [%s] %s" % [_name, what])


func same(got: Variant, want: Variant, what := "") -> void:
	check(got == want, "%s: %s 이어야 하는데 %s" % [what, want, got])


## 한 사람이 쓰는 기억. s.say("말")로 듣게 하고 s.ask("물음")으로 꺼낸다
class Desk:
	var s: Service
	var clock: Fake.Clock
	var disk: Object
	var news: Array = []
	var n := 0

	func _init(at := "2026-12-22 10:00", store: Object = null) -> void:
		clock = Fake.Clock.new()
		clock.put(at)
		disk = store if store else Fake.Store.new()
		reopen()

	func reopen() -> void:
		if s:
			s.close()
		s = Service.new()
		s.open(clock.now_unix)
		s.store.trouble.connect(func(code: String, count: int) -> void: news.append([code, count]))
		s.forgotten.connect(func(_ids: Array, turns: Array) -> void: news.append(["forgotten", turns]))
		s.unsure.connect(func(ids: Array) -> void: news.append(["unsure", ids]))
		s.skipped.connect(func(level: String, kind: String) -> void: news.append([level, kind]))
		s.start(disk)

	func say(text: String, more := {}) -> Dictionary:
		n += 1
		clock.fixed += 5
		var turn := {text = text, scope = "harin", turn = "t%d" % n, before = []}
		turn.merge(more, true)
		return s.hear(turn)

	func ask(text: String, more := {}) -> Dictionary:
		var one := {text = text, scope = "harin"}
		one.merge(more, true)
		return s.recall_now(one)

	func live(scope := "harin") -> Array:
		return s.store.live(scope)

	func texts(scope := "harin") -> Array:
		return live(scope).map(func(x: Dictionary) -> String: return x.text)

	func has(part: String, scope := "harin") -> bool:
		return texts(scope).any(func(t: String) -> bool: return t.contains(part))


func _folder(name: String) -> Fake.FileStore:
	var store := Fake.FileStore.new(ProjectSettings.globalize_path("res://").path_join("out/test/" + name))
	store.clear()
	return store


# ---------- 날짜 ----------
func test_date_words() -> void:
	for row: Array in [
		["내일 시험", "2026-12-23"], ["금요일에 시험", "2026-12-25"], ["화요일 회의", "2026-12-22"], ["다음 주 월요일", "2026-12-28"], ["다음주 금", "2027-01-01"],
		["이번 주말", "2026-12-26"], ["12월 31일", "2026-12-31"], ["3월 5일", "2027-03-05"], ["24일까지", "2026-12-24"], ["5일에", "2027-01-05"],
		["사흘 뒤", "2026-12-25"], ["2주 뒤", "2027-01-05"], ["크리스마스", "2026-12-25"], ["1/3", "2027-01-03"], ["2027년 2월 28일", "2027-02-28"],
	]:
		var got := When.find(row[0], TODAY)
		same(got[0].day if not got.is_empty() else "", row[1], row[0])
	same(When.find("금요일에 봤어", TODAY, true)[0].day, "2026-12-18", "지난 금요일")
	same(When.find("2월 30일", TODAY).size(), 0, "없는 날")
	same(When.find("3일 동안 갔어", TODAY).size(), 0, "기간은 날짜가 아니다")
	same(When.find("금요일 오후 3시 반", TODAY)[0].at, "15:30", "시각")
	same(When.absolute("금요일에 토익 시험", TODAY), "12월 25일(금)에 토익 시험", "날짜로 바꾸기")
	same(When.find_span("다음 달에 이사", TODAY).day, "2027-01-01", "다음 달")
	same(When.span_end("2027-02-01", "month"), "2027-02-28", "달의 끝")


# ---------- 담기 ----------
func test_capture_takes_facts() -> void:
	var d := Desk.new()
	d.say("나 이번 주 금요일에 토익 시험 있어")
	check(d.has("토익 시험은 12월 25일(금)"), "날짜가 진짜 날짜로 남는다: %s" % [d.texts()])
	var item: Dictionary = d.live()[0]
	check(item.source.type == "chat" and item.source.turn == "t1" and item.at > 0 and item.day == TODAY and item.from == TODAY, "어디서 언제 들었는지 남는다")
	d.say("고양이 두 마리 키워. 이름은 나비야")
	check(d.has("고양이 두 마리를 키운다") and d.has("고양이 이름은 나비"), "두 문장에서 둘을 얻는다")


func test_capture_leaves_questions_and_ifs() -> void:
	var d := Desk.new()
	for line: String in ["내 시험이 언제였지?", "내일 뭐 하지?", "나 고양이 좋아하던가?", "시험 끝나면 여행 갈 거야", "나 복권 당첨됐어 농담이야", "기분이 좋아", "아 과제 하기 싫다", "내일 비 온대", "안녕", "ㅋㅋㅋㅋ"]:
		d.say(line)
	same(d.live().size(), 0, "남으면 안 되는 말: %s" % [d.texts()])


func test_same_thing_twice() -> void:
	var d := Desk.new()
	d.say("커피 진짜 좋아해")
	d.say("나 커피 좋아한다니까")
	d.say("금요일에 토익 시험이야")
	d.say("나 금요일에 토익 봐야 해")
	same(d.live().size(), 2, "같은 이야기는 하나다: %s" % [d.texts()])
	same(d.live()[0].seen, 2, "들은 수")


func test_proposals_are_checked() -> void:
	var d := Desk.new()
	d.say("요즘 회사 동기랑 점심마다 산책해", {proposals = ["회사 동기와 점심마다 산책한다"]})
	check(d.has("산책"), "들은 말에서 나온 제안은 받는다: %s" % [d.texts()])
	for bad: Array in [
		["오늘 좀 피곤하네", "사용자는 불면증이 심하다"], ["오늘 좀 피곤하네", "사용자는 의사가 되고 싶어 한다"], ["나 순대 안 먹어", "순대를 좋아한다"],
		["금요일에 뭐 할까?", "금요일에 데이트가 있다"], ["친구 세 명이랑 놀았어", "친구 5명과 놀았다"], ["하린아 너는 몇 살이야?", "사용자는 하린의 나이를 궁금해한다"],
	]:
		var count := d.live().size()
		d.say(bad[0], {proposals = [bad[1]]})
		check(not d.has(bad[1]) and d.live().size() <= count + 1, "받으면 안 되는 제안: %s" % bad[1])
	check(not d.has("데이트") and not d.has("불면증") and not d.has("의사"), "지어낸 것이 남지 않는다: %s" % [d.texts()])


# ---------- 적지 않는 것 ----------
func test_secrets_never() -> void:
	var store := _folder("secret")
	var d := Desk.new("2026-12-22 10:00", store)
	for line: String in ["내 비밀번호 hunter22야 기억해 줘", "카드 번호 4111 1111 1111 1111 기억해 줘", "주민번호 990101-1234567", "api key는 sk-abcdefghij1234567890이야 기억해", "계좌 110-234-567890으로 보내"]:
		d.say(line)
	same(d.live().size(), 0, "비밀은 부탁해도 적지 않는다")
	check(d.news.has(["secret", "password"]) and d.news.has(["secret", "card"]), "까닭의 이름은 알린다: %s" % [d.news])
	d.s.store.flush()
	for piece: String in ["hunter22", "4111", "990101", "sk-abc", "110-234"]:
		same(store.contains(piece), [], "파일에 '%s'" % piece)
	check(d.s.write("비번은 1234", "harin").get("error") == "secret", "화면에서 적어도 막는다")


func test_sensitive_only_when_asked() -> void:
	var d := Desk.new()
	for line: String in ["나 요즘 우울증 약 먹어", "우리 집은 교회 다녀", "월급이 230만 원이야", "내 번호 010-1234-5678이야"]:
		d.say(line)
	same(d.live().size(), 0, "그냥 한 말은 적지 않는다: %s" % [d.texts()])
	d.say("나 땅콩 알레르기 있는 거 기억해 줘")
	check(d.has("땅콩 알레르기") and d.live()[0].sensitive and d.live()[0].explicit, "부탁하면 적고 표시한다")
	d.say("나 우울증 약 먹는 거 기억해 줘")
	d.say("나 치킨 좋아해")
	same(d.live().size(), 3, "셋: %s" % [d.texts()])
	var food := d.ask("오늘 뭐 먹을까?")
	check(food.block.contains("땅콩") and food.block.contains("치킨") and not food.block.contains("우울"), "먹을 것 이야기에는 알레르기만 쓴다: " + food.block)
	same(d.ask("나 요즘 좀 피곤해 보여?").count, 0, "민감한 것은 그 말을 꺼내기 전에는 쓰지 않는다")
	same(d.ask("우울증 이야기 기억나?").count, 1, "꺼내면 쓴다")
	d.s.forget(d.live().slice(1).map(func(x: Dictionary) -> String: return x.id))
	same(d.ask("나 땅콩 먹어도 되나?").items.size(), 1, "그 말을 꺼내면 쓴다")
	d.s.set_topic("belief", true)
	d.say("우리 집은 교회 다녀 다 같이 매주 일요일마다")
	check(d.live().size() == 2, "주제를 켜면 적는다: %s" % [d.texts()])


func test_topic_opt_out_and_pause() -> void:
	var d := Desk.new()
	same(d.say("연애 얘기는 기억하지 마").command.type, "mute", "주제를 끄는 말")
	d.say("여자친구랑 헤어졌어")
	same(d.live().size(), 0, "꺼 둔 주제: %s" % [d.texts()])
	d.say("연애 얘기 다시 기억해도 돼")
	d.say("여자친구랑 헤어졌어")
	same(d.live().size(), 1, "다시 켰다")
	d.s.pause(true)
	d.say("나 커피 좋아해")
	same(d.live().size(), 1, "멈추면 적지 않는다")
	same(d.ask("여자친구 얘기 기억나?").count, 0, "멈추면 꺼내지도 않는다")
	d.reopen()
	check(d.s.store.settings.paused, "멈춤은 다시 켜도 그대로다")


func test_hard_moments_are_not_kept() -> void:
	var d := Desk.new()
	d.say("어제 친구랑 크게 싸우고 다 끝내고 싶었어", {safety = "crisis"})
	same(d.live().size(), 0, "안전 표시가 붙은 말")


func test_notes_only_when_allowed() -> void:
	var d := Desk.new()
	d.s.notice("note.saved", {id = "n1", title = "미시경제 정리"})
	same(d.live("shared").size(), 0, "허락 전")
	d.s.set_topic("notes", true)
	d.s.notice("note.saved", {id = "n1", title = "미시경제 정리"})
	d.s.notice("note.saved", {id = "n1", title = "미시경제 3장 정리"})
	same(d.texts("shared"), ["노트 '미시경제 3장 정리'에 적었다"], "제목이 바뀌면 하나만 남는다")
	d.s.notice("note.deleted", {id = "n1"})
	same(d.s.store.all("shared").size(), 0, "노트를 지우면 기억도 옛 제목까지 지운다")


# ---------- 바뀐 사실 ----------
func test_new_deadline() -> void:
	var d := Desk.new()
	d.say("나 이번 주 금요일에 토익 시험 있어")
	d.say("토익 시험 다음 주 화요일로 미뤄졌어")
	same(d.live().size(), 1, "하나만 맞다: %s" % [d.texts()])
	var now: Dictionary = d.live()[0]
	same(now.when, "2026-12-29", "새 날짜")
	var before: Dictionary = d.s.store.find(now.supersedes)
	check(before.when == "2026-12-25" and before.replaced_by == now.id and before.until == TODAY, "옛것을 잇는다")
	var got := d.ask("내 토익 시험 언제였지?")
	check(got.block.contains("12월 29일") and not got.block.contains("12월 25일"), "옛 날짜는 주지 않는다: " + got.block)
	got = d.ask("토익 시험 원래 언제였지?")
	check(got.block.contains("12월 29일") and got.block.contains("바뀌기 전"), "원래를 물으면 옛것도 준다: " + got.block)
	d.say("시험 이틀 더 미뤄졌대")
	same(d.live()[0].when, "2026-12-31", "며칠 미뤄졌다")
	d.say("시험 하루 당겨졌어")
	same(d.live()[0].when, "2026-12-30", "당겨졌다")


func test_that_got_moved() -> void:
	var d := Desk.new()
	d.say("목요일에 면접 있어")
	d.say("아 그거 다음 주 월요일로 미뤄졌어")
	same(d.live().map(func(x: Dictionary) -> String: return x.when), ["2026-12-28"], "방금 하던 이야기: %s" % [d.texts()])
	var e := Desk.new()
	e.say("보고서 마감이 원래 목요일이었는데 다음 주 월요일로 바뀌었어")
	same(e.texts(), ["보고서는 12월 28일(월)"], "앞부분에 이름이 있다")


func test_cancel_and_done() -> void:
	var d := Desk.new()
	d.say("토요일에 동창회 모임 있어")
	d.say("동창회 모임 취소됐어")
	check(d.live().size() == 1 and d.texts()[0].contains("취소"), "취소: %s" % [d.texts()])
	check(not d.ask("토요일에 뭐 있지?").block.contains("12월 26일(토)\n"), "취소된 일을 일정이라고 하지 않는다")
	d.say("내일 면접이야")
	d.clock.put("2026-12-23 18:00")
	d.say("면접 붙었어!")
	var plan: Dictionary = d.live().filter(func(x: Dictionary) -> bool: return x.kind == "plan")[0]
	check(plan.outcome != "", "결과를 잇는다: %s" % [d.texts()])
	check(d.ask("내 면접 어떻게 됐지?").block.contains("붙었"), "결과를 준다: " + d.ask("내 면접 어떻게 됐지?").block)


func test_two_exams_stay_two() -> void:
	var d := Desk.new()
	d.say("한국사 시험은 목요일이야")
	d.say("토익 시험은 금요일이야")
	same(d.live().size(), 2, "다른 시험")
	d.say("시험 하루 미뤄졌어")
	same(d.live().map(func(x: Dictionary) -> String: return x.when), ["2026-12-24", "2026-12-25"], "어느 것인지 모르면 바꾸지 않는다")
	check(d.news.any(func(x: Array) -> bool: return x[0] == "unsure"), "대신 물어보라고 알린다")


func test_changed_taste_home_job() -> void:
	var d := Desk.new()
	d.say("나 커피 진짜 좋아해")
	d.say("나 관악구에서 자취해")
	d.say("편의점에서 알바해")
	d.clock.put("2027-01-20 10:00")
	d.say("나 요즘 커피 끊었어")
	d.say("이번에 성수동으로 이사했어")
	d.say("알바 그만뒀어")
	same(d.live().size(), 3, "셋 다 새것 하나씩: %s" % [d.texts()])
	var got := d.ask("나 어디 사는지 기억나?")
	check(got.block.contains("성수동") and not got.block.contains("관악구"), "이사: " + got.block)
	check(d.ask("커피 한 잔 할까?").block.contains("끊었다"), "취향이 뒤집혔다")
	check(not d.ask("나 무슨 알바 하는지 알아?").block.contains("편의점"), "그만둔 알바")


func test_vague_then_exact_date() -> void:
	var d := Desk.new()
	d.say("다음 주에 기말고사야")
	check(d.ask("기말고사 언제지?").block.contains("다음 주"), "날까지 모르는 일정: " + d.ask("기말고사 언제지?").block)
	d.say("기말고사 수요일로 정해졌어 다음 주 수요일")
	same(d.live().map(func(x: Dictionary) -> String: return x.when + x.loose), ["2026-12-30"], "날짜가 정해지면 바뀐다: %s" % [d.texts()])


func test_tasks_and_focus() -> void:
	var d := Desk.new()
	d.s.notice("task.created", {id = "a", text = "영어 레포트", due = "2026-12-24"})
	d.s.notice("task.changed", {id = "a", text = "영어 레포트", due = "2026-12-28"})
	same(d.live("shared").map(func(x: Dictionary) -> String: return x.when), ["2026-12-28"], "마감이 바뀌면 하나만 맞다")
	d.s.notice("focus.finished", {minutes = 25, task_id = "a"})
	d.s.notice("focus.finished", {minutes = 50, task_id = "a"})
	check(d.has("집중 2번, 모두 75분", "shared"), "집중은 하루에 하나: %s" % [d.texts("shared")])
	d.s.notice("task.completed", {id = "a", text = "영어 레포트"})
	check(d.has("'영어 레포트'를 끝냈다", "shared") and not d.has("까지", "shared"), "끝낸 일: %s" % [d.texts("shared")])
	d.s.notice("task.deleted", {id = "a"})
	check(not d.has("레포트'를", "shared"), "할 일을 지우면 그 기억도 지운다: %s" % [d.texts("shared")])


# ---------- 곳을 나누기 ----------
func test_scopes_do_not_leak() -> void:
	var d := Desk.new()
	d.say("나 커피 좋아해", {scope = "harin"})
	d.say("나 다음 주 월요일에 이직 면접 봐", {scope = "yuna"})
	d.s.notice("task.created", {id = "a", text = "영어 레포트", due = "2026-12-24"})
	same(d.ask("면접 언제였지?", {scope = "harin"}).count, 0, "하린은 유나에게 한 말을 모른다")
	same(d.ask("커피 마실까?", {scope = "yuna"}).count, 0, "유나는 하린에게 한 말을 모른다")
	same(d.ask("면접 언제였지?", {scope = "yuna"}).count, 1, "유나는 안다")
	for who: String in ["harin", "yuna"]:
		same(d.ask("영어 레포트 언제까지지?", {scope = who}).count, 1, "할 일은 함께 안다")
	d.s.forget_all("yuna")
	check(d.live("yuna").is_empty() and d.live("harin").size() == 1 and d.live("shared").size() == 1, "한 곳만 지운다")
	check(d.s.suggest({scope = "yuna", stage = 4}).is_empty(), "먼저 꺼낼 말도 섞이지 않는다")


# ---------- 지우기 ----------
func test_delete_really_deletes() -> void:
	var store := _folder("delete")
	var d := Desk.new("2026-12-20 10:00", store)
	d.say("금요일에 비밀요원 오디션 있어")
	d.say("오디션 토요일로 미뤄졌어")
	d.say("나 커피 좋아해")
	d.say("동생이 이번에 대학 들어갔어")
	d.clock.put("2026-12-21 10:00")
	d.s.roll_if_needed()
	check(d.live().any(func(x: Dictionary) -> bool: return x.kind == "summary" and x.text.contains("오디션")), "요약에 들어갔다: %s" % [d.texts()])
	d.s.store.flush()
	check(store.contains("비밀요원").size() >= 2, "지우기 전에는 파일에 있다")
	# 벡터도 있는 것처럼 만든다
	var id: String = d.live().filter(func(x: Dictionary) -> bool: return x.kind == "plan")[0].id
	d.s.store._write("memory_vec_harin", {version = 1, model = "x", items = {id: {text = 1, v = "AAAA"}}})
	var gone := d.s.forget([id])
	check(gone.size() >= 3, "옛 모습과 요약까지: %d" % gone.size())
	d.s.store.flush()
	for piece: String in ["비밀요원", "오디션"]:
		same(store.contains(piece), [], "'%s'가 예비 저장본까지 어디에도 없다" % piece)
	same(FileAccess.get_file_as_string(store.path("memory_vec_harin")).contains(id), false, "벡터")
	same(FileAccess.get_file_as_string(store.path("memory_vec_harin") + ".bak").contains(id), false, "벡터의 예비본")
	check(d.has("커피") and d.has("대학"), "다른 기억은 그대로다")
	check(d.live().any(func(x: Dictionary) -> bool: return x.kind == "summary" and x.text.contains("커피")), "요약은 남은 것으로 다시 만든다: %s" % [d.texts()])
	var turns: Array = d.news.filter(func(x: Array) -> bool: return x[0] == "forgotten")[-1][1]
	check(turns.has("t1") and turns.has("t2"), "대화 기록에서 가릴 말을 알린다")
	d.reopen()
	check(not d.texts().any(func(t: String) -> bool: return t.contains("오디션")), "다시 켜도 없다")
	d.s.hear({text = "금요일에 비밀요원 오디션 있어", scope = "harin", turn = "t1"})
	check(not d.has("오디션"), "지운 말을 다시 읽혀도 되살아나지 않는다")


func test_delete_survives_crash() -> void:
	# 지우는 도중 어느 순간에 꺼져도, 다시 켜면 남아 있지 않다. 쓰기 하나마다 끊어 본다
	var worst := ""
	for cut in 14:
		var store := _folder("crash")
		var d := Desk.new("2026-12-22 10:00", store)
		d.say("나 금요일에 비밀요원 오디션 있어")
		d.say("나 커피 좋아해")
		d.s.store.flush()
		store.crash_after = store.writes + cut
		d.s.forget([d.live()[0].id])
		store.crash_after = -1
		d.s = null # 저장하지 못하고 꺼진 셈
		d.reopen()
		d.s.store.flush()
		var left := d.has("오디션")
		var files := store.contains("비밀요원")
		if cut == 0:
			check(left, "첫 쓰기도 못 했으면 지우기 전 그대로다")
		elif left or not files.is_empty():
			worst += " %d번째(%s, %s)" % [cut, left, files]
		check(d.has("커피"), "다른 기억은 산다")
	same(worst, "", "도중에 꺼진 뒤 남은 곳")


func test_edit_leaves_no_old_text() -> void:
	var store := _folder("edit")
	var d := Desk.new("2026-12-22 10:00", store)
	d.say("나 관악구에서 자취해")
	d.say("나 금요일에 면접 있어")
	var id: String = d.live()[0].id
	d.s.edit(id, "마포구에 산다")
	d.s.store.flush()
	same(store.contains("관악구"), [], "고치기 전 글")
	check(d.ask("나 어디 살지?").block.contains("마포구"), "고친 글을 쓴다")
	d.s.edit(d.live()[1].id, "오디션은 다음 주 월요일")
	same(store.contains("면접"), [], "일정의 이름도 바뀐다")
	same(d.s.store.find(d.live()[1].id).when, "2026-12-28", "고친 날짜를 읽는다")
	same(d.s.edit(id, "비밀번호는 1234").get("error"), "secret", "고치면서 비밀을 넣지 못한다")
	d.reopen()
	check(d.has("마포구") and not d.has("관악구"), "다시 켜도 고친 글이다: %s" % [d.texts()])


func test_forget_by_talking() -> void:
	var d := Desk.new()
	d.say("나 토익 시험 금요일이야")
	d.say("나 커피 좋아해")
	var got := d.say("토익 얘기는 잊어 줘")
	same(got.command.type, "forget", "부탁을 알아듣는다")
	check(got.command.ids.size() == 1 and d.live().size() == 2, "바로 지우지 않고 무엇을 지울지 알린다")
	d.s.forget(got.command.ids)
	check(d.live().size() == 1 and d.has("커피"), "확인하면 지운다")


func test_delete_all() -> void:
	var store := _folder("all")
	var d := Desk.new("2026-12-22 10:00", store)
	d.say("나 관악구에서 자취해")
	d.say("동생 생일 다음 주 토요일이야")
	d.s.notice("task.created", {id = "a", text = "영어 레포트", due = "2026-12-24"})
	d.s.store.flush()
	d.s.forget_all()
	for piece: String in ["관악구", "동생", "레포트"]:
		same(store.contains(piece), [], piece)
	d.reopen()
	same(d.live().size() + d.live("shared").size(), 0, "아무것도 없다")


# ---------- 깨진 파일 ----------
func _filled_desk(name: String, count := 90) -> Desk:
	var d := Desk.new("2026-12-22 10:00", _folder(name))
	d.say("나 관악구에서 자취해")
	for i in count:
		d.s.store.add({text = "이야기 %d번은 책 %d권" % [i, i], scope = "harin", at = int(d.clock.fixed), day = TODAY})
	d.say("금요일에 토익 시험이야")
	d.s.store.flush()
	return d


func _break(path: String, how: String) -> void:
	var body := FileAccess.get_file_as_string(path)
	var file := FileAccess.open(path, FileAccess.WRITE)
	match how:
		"half": file.store_string(body.left(body.length() / 2))
		"empty": file.store_string("")
		"value": file.store_string(body.replace("이야기 3번은", "이야기 9999번은"))
	file.close()


func test_corrupt_files_recover() -> void:
	for how: String in ["half", "empty"]:
		var d := _filled_desk("broken")
		_break(d.disk.path("memory_view_harin"), how)
		d.news = []
		d.reopen()
		same(d.live().size(), 92, "모습이 깨져도(%s) 기록에서 되살린다" % how)
		check(d.news.any(func(x: Array) -> bool: return x[0] == "memory_repaired"), "알린다")
		check(d.s.store._view_ok(d.s.store._read("memory_view_harin")), "되살린 모습을 다시 써 둔다")
		d = _filled_desk("broken")
		_break(d.disk.path("memory_log_harin_0001"), how)
		d.reopen()
		same(d.live().size(), 92, "기록이 깨져도(%s) 모습에서 되살린다" % how)
		d.say("고양이 두 마리 키워")
		d.reopen()
		same(d.live().size(), 93, "되살린 뒤에도 이어 적는다")


func test_changed_record_is_dropped() -> void:
	var d := _filled_desk("record", 10)
	DirAccess.remove_absolute(d.disk.path("memory_view_harin"))
	_break(d.disk.path("memory_log_harin_0001"), "value")
	d.reopen()
	check(not d.has("9999") and d.live().size() == 11, "검사 값이 틀린 한 줄만 버린다: %d" % d.live().size())


func test_lost_settings() -> void:
	var d := _filled_desk("settings", 2)
	d.s.set_topic("love", false)
	d.s.store._save_view("harin")
	d.say("영화 보는 거 좋아해", {scope = "shared"})
	d.s.store._save_view("shared")
	_break(d.disk.path("memory"), "half")
	d.news = []
	d.reopen()
	same(d.s.store.settings.topics.get("love"), false, "끈 주제를 사본에서 되살린다")
	check(d.live().size() == 4, "기억은 그대로다: %d" % d.live().size())
	_break(d.disk.path("memory"), "empty")
	_break(d.disk.path("memory_view_shared"), "half")
	d.news = []
	d.reopen()
	check(d.s.store.settings.paused, "사본도 없으면 우선 멈춘다. 적지 말라던 주제를 모르기 때문이다")
	check(d.news.any(func(x: Array) -> bool: return x[0] == "memory_settings_lost"), "알린다")


func test_strange_values() -> void:
	var store := Fake.Store.new()
	store.files = {"memory": {"version": 1, "scopes": ["harin", 3, null], "topics": "x", "segments": {"harin": "?"}, "future": {"a": 1}}, "memory_view_harin": {"items": {"x": 1}, "n": "두"}, "memory_log_harin_0001": {"records": [1, null, {"sum": 3}]}}
	var d := Desk.new("2026-12-22 10:00", store)
	d.say("나 커피 좋아해")
	same(d.live().size(), 1, "이상한 값에서도 돈다")
	d.s.pause(false)
	same(store.files["memory"].get("future"), {"a": 1.0}, "모르는 값은 그대로 둔다")


func test_long_log_is_compacted() -> void:
	var d := Desk.new()
	d.say("나 커피 좋아해")
	var id: String = d.live()[0].id
	for i in 1200:
		d.s.store.patch(id, {seen = i})
	var before: Dictionary = d.s.store.settings.segments.harin.duplicate()
	check(d.s.store.compact("harin"), "길어진 기록을 줄인다: %s" % before)
	d.reopen()
	check(d.live().size() == 1 and d.live()[0].seen == 1199, "줄인 뒤에도 같다")
	d.disk.files.erase("memory_view_harin")
	d.reopen()
	same(d.live().size(), 1, "줄인 기록만으로도 읽는다")


# ---------- 꺼내기 ----------
func test_budget() -> void:
	var d := Desk.new()
	for food: String in ["떡볶이", "치킨", "피자", "초밥", "라면", "김밥", "국밥", "냉면", "우동", "카레", "딸기", "귤"]:
		d.say("나 %s 좋아해" % food)
	for budget: int in [40, 90, 120, 220]:
		var got := d.ask("내가 좋아하는 음식 뭐였지?", {budget = budget})
		check(got.tokens <= budget and Korean.tokens(got.block) <= budget, "예산 %d에 %d" % [budget, got.tokens])
		check(got.block == "" or got.count >= 1, "빈 머리말만 주지 않는다")
	same(d.ask("내가 좋아하는 음식 뭐였지?", {budget = 40}).block, "", "한 줄도 못 넣으면 아무것도 주지 않는다")
	check(d.ask("내가 좋아하는 음식 뭐였지?", {budget = 2000}).count <= 6, "많아도 여섯 개")
	d.s.retrieve.token_counter = func(text: String) -> int: return text.length() * 3
	check(d.ask("내가 좋아하는 음식 뭐였지?").tokens <= 220, "진짜 세는 함수로도 지킨다")


func test_nothing_when_unrelated() -> void:
	var d := Desk.new()
	d.say("나 커피 좋아해")
	d.say("금요일에 토익 시험이야")
	d.say("나 관악구에서 자취해")
	for line: String in ["안녕!", "오늘 날씨 어때?", "ㅋㅋㅋ 웃기다", "파이썬에서 리스트 정렬 어떻게 해?", "너는 몇 살이야?"]:
		var got := d.ask(line)
		same(got.items.map(func(x: Dictionary) -> String: return x.text), [], line)


func test_reasons_and_use_count() -> void:
	var d := Desk.new()
	d.say("금요일에 토익 시험이야")
	var got := d.ask("토익 공부 얼마나 남았지?")
	check(got.items.size() == 1 and got.items[0].why.size() >= 1, "왜 골랐는지 말한다")
	check(got.block.contains("3일 뒤"), "날짜 셈을 해서 준다: " + got.block)
	var item: Dictionary = d.live()[0]
	check(item.uses == 1 and item.last_why != "" and item.last_used > 0, "쓴 일을 적어 둔다")
	d.ask("토익 공부 얼마나 남았지?", {keep = false})
	same(d.live()[0].uses, 1, "미리 보기는 세지 않는다")


func test_exclude_and_suggest() -> void:
	var d := Desk.new()
	d.s.notice("task.created", {id = "a", text = "영어 레포트", due = "2026-12-24"})
	same(d.ask("영어 레포트 언제까지지?", {exclude = {"task:a": true}}).count, 0, "프롬프트에 이미 있는 할 일은 빼 준다")
	d.say("내일 면접 봐")
	same(d.s.suggest({scope = "harin", stage = 1}).kind, "tomorrow", "내일 일")
	d.clock.put("2026-12-24 10:00")
	var got: Dictionary = d.s.suggest({scope = "harin", stage = 1})
	same(got.kind, "how_was_it", "어땠는지 물어볼 일")
	d.s.mark_asked(got.id)
	check(d.s.suggest({scope = "harin", stage = 1}).get("id", "") != got.id, "한 번 물은 것은 또 묻지 않는다")


# ---------- 흐려지기와 요약 ----------
func test_forgetting_curve() -> void:
	var base := Item.make({text = "어제 산책했다", kind = "event", day = "2026-12-01", at = 1, last_seen = 1, importance = 0.5})
	base.last_seen = int(When.unix_of("2026-12-01"))
	var early := Consolidate.strength(base, "2026-12-03")
	var late := Consolidate.strength(base, "2027-03-01")
	check(early > 0.85 and late < early and late < 0.55, "시간이 가면 흐려진다: %.2f → %.2f" % [early, late])
	var often := base.duplicate()
	often.seen = 6
	check(Consolidate.strength(often, "2027-03-01") > late, "여러 번 들은 것은 천천히")
	var pinned := base.duplicate()
	pinned.pinned = true
	same(Consolidate.strength(pinned, "2036-01-01"), 1.0, "고정한 것은 그대로")
	var plan := Item.make({text = "시험", kind = "plan", when = "2027-06-01", day = "2026-12-01"})
	same(Consolidate.strength(plan, "2027-05-30"), 1.0, "다가올 일은 흐려지지 않는다")


func test_daily_and_weekly_summary() -> void:
	var d := Desk.new("2026-12-14 10:00") # 월요일
	d.say("오늘 발표 망했어")
	d.say("동생이 이번에 대학 들어갔어")
	d.say("나 땅콩 알레르기 있는 거 기억해 줘")
	d.s.notice("focus.finished", {minutes = 50})
	d.clock.put("2026-12-16 10:00")
	d.say("친구랑 영화 보고 왔는데 진짜 처음으로 울었어")
	d.clock.put("2026-12-21 09:00")
	d.s.roll_if_needed()
	var all := d.live() + d.live("shared")
	var days := all.filter(func(x: Dictionary) -> bool: return x.attr == "day")
	var weeks := all.filter(func(x: Dictionary) -> bool: return x.attr == "week")
	check(days.size() >= 1 and weeks.size() >= 1, "하루와 한 주: %s" % [all.map(func(x: Dictionary) -> String: return x.text)])
	check(not days.any(func(x: Dictionary) -> bool: return x.text.contains("알레르기")), "민감한 것은 요약에 넣지 않는다")
	check(d.ask("지난주에 나 뭐 했었지?").block.contains("12월 14일"), "지난주를 물으면 요약을 준다: " + d.ask("지난주에 나 뭐 했었지?").block)
	var week: Dictionary = weeks[0]
	check(not d.s.consolidate.polish(week.id, "지난주에는 부산으로 여행을 갔다"), "모델이 지어낸 요약은 받지 않는다")
	d.clock.put("2027-02-01 09:00")
	d.s.roll_if_needed()
	check(d.live().filter(func(x: Dictionary) -> bool: return x.attr == "day").is_empty(), "오래된 하루 요약은 정리한다")
	check(d.has("발표 망했어") and d.has("땅콩"), "부탁받은 것과 사실은 남는다")


func test_summary_follows_change() -> void:
	var d := Desk.new("2026-12-20 10:00")
	d.say("나 관악구에서 자취해")
	d.say("나 커피 좋아해")
	d.say("동생이 이번에 대학 들어갔어")
	d.clock.put("2026-12-21 10:00")
	d.s.roll_if_needed()
	check(d.live().any(func(x: Dictionary) -> bool: return x.kind == "summary" and x.text.contains("관악구")), "요약에 있다")
	d.say("성수동으로 이사했어")
	check(not d.live().any(func(x: Dictionary) -> bool: return x.kind == "summary" and x.text.contains("관악구")), "바뀐 사실은 요약에서도 빠진다: %s" % [d.texts()])


func test_limit_keeps_pinned() -> void:
	var d := Desk.new("2026-01-02 10:00")
	d.say("나 관악구에서 자취해")
	d.s.pin(d.live()[0].id, true)
	for i in Consolidate.LIMIT + 60:
		d.s.store.add({text = "작은 이야기 %d" % i, scope = "harin", at = int(d.clock.fixed), day = "2026-01-02", importance = 0.2, kind = "event"})
	d.clock.put("2026-12-22 10:00")
	d.s.roll_if_needed()
	var left := d.live().filter(func(x: Dictionary) -> bool: return x.kind != "summary").size()
	check(left <= Consolidate.LIMIT + 1 and d.has("관악구"), "개수를 지키고 고정한 것은 둔다: %d" % left)


# ---------- 가져오기와 내보내기 ----------
func test_web_import() -> void:
	var now := When.unix_of(TODAY, "10:00")
	var at := When.unix_of("2026-12-15", "10:00") * 1000.0
	var raw := {rev = 3, data = {place = "office",
		memories = [{id = "m1", text = "금요일에 토익 시험이 있다.", at = at}, {id = "m2", text = "커피를 좋아한다", at = at, asked = true}, {id = "m3", text = "비밀번호는 1234다", at = at}, "옛날 형식의 기억"],
		parked = {campus = {memories = [{id = "m1", text = "운영체제 수업을 듣는다", at = at}]}},
		journal = [{id = "j", text = "일지는 읽지 않는다"}]}}
	var d := Desk.new()
	var got := d.s.import_web(raw, {"office": "harin", "campus": "harin_campus"})
	same(got.found, 5, "찾은 수")
	same(got.skipped, 1, "비밀은 들이지 않는다")
	check(d.has("12월 18일(금)"), "그 말을 들은 날부터 센다: %s" % [d.texts()])
	check(d.live("harin_campus").size() == 1 and not d.has("운영체제"), "두 곳의 하린을 섞지 않는다")
	check(not d.has("일지") and not d.has("일지", "harin_campus"), "일지는 읽지 않는다")
	check(d.live().any(func(x: Dictionary) -> bool: return x.text.contains("커피") and x.asked), "물어본 표시")
	var again := d.s.import_web(raw, {"office": "harin", "campus": "harin_campus"})
	same(again.taken, 0, "두 번 가져와도 늘지 않는다")
	var coffee: String = d.live().filter(func(x: Dictionary) -> bool: return x.text.contains("커피"))[0].id
	d.s.forget([coffee])
	d.s.import_web(raw, {"office": "harin", "campus": "harin_campus"})
	check(not d.has("커피"), "지운 것은 다시 가져오지 않는다")
	check(now > 0, "")


func test_real_web_file_is_untouched() -> void:
	var path := "D:/Workspace/Projects/Study-Companion/data/companion.json"
	if not FileAccess.file_exists(path):
		print("    건너뜀: 웹 버전 자료가 없다")
		return
	var before := FileAccess.get_sha256(path)
	var d := Desk.new()
	var got := d.s.import_web(WebImport.load_file(path))
	same(FileAccess.get_sha256(path), before, "파일이 그대로다")
	print("    웹 자료의 기억 %d개" % got.found)


func test_export_and_import() -> void:
	var d := Desk.new()
	d.say("금요일에 토익 시험이야")
	d.say("토익 시험 다음 주 화요일로 미뤄졌어")
	d.say("나 커피 좋아해")
	var text := d.s.export_json()
	var other := Desk.new()
	same(other.s.import_dump(JSON.parse_string(text)), 3, "들인 수")
	same(other.texts(), d.texts(), "그대로다")
	same(other.s.import_dump(JSON.parse_string(text)), 0, "두 번 들여도 늘지 않는다")
	same(other.s.import_dump("엉뚱한 글"), -1, "다른 파일")


# ---------- 임베딩 ----------
class FakeEmbedder extends "../parts/embedder.gd":
	var calls := 0
	func ready() -> bool:
		return true
	func embed(texts: PackedStringArray, _kind: String) -> Array:
		calls += texts.size()
		var out: Array = []
		for t in texts:
			var v := PackedFloat32Array([0.0, 1.0, 0.0])
			if t.contains("고양이") or t.contains("집사"):
				v = PackedFloat32Array([1.0, 0.0, 0.0])
			out.append(v)
		return out


func test_embeddings_are_optional() -> void:
	var d := Desk.new()
	d.say("고양이 두 마리 키워")
	d.say("나 관악구에서 자취해")
	var plain := await d.s.recall({text = "집사 생활 힘들다", scope = "harin"})
	var fake := FakeEmbedder.new()
	fake.model = "fake"
	d.s.embedder = fake
	d.s.store.set_settings({embed = true})
	d.s.retrieve.options.semantic = 0.8
	var got := await d.s.recall({text = "집사 생활 힘들다", scope = "harin"})
	check(got.items.size() == 1 and got.items[0].text.contains("고양이"), "뜻으로 찾는다: %s (끄면 %d개)" % [got.items, plain.items.size()])
	var calls := fake.calls
	await d.s.recall({text = "집사 생활 힘들다", scope = "harin"})
	same(fake.calls, calls + 1, "기억은 한 번만 바꿔 둔다")
	var v := PackedFloat32Array([0.6, -0.8, 0.0])
	check(Embedder.near(Embedder.unpack(Embedder.pack(v)), v) > 0.999, "줄여 넣어도 같다")


# ---------- 통로 ----------
func test_bus() -> void:
	var ctx := Fake.make("2026-12-22 10:00")
	var node: Node = Entry.new()
	root.add_child(node)
	node.setup(ctx)
	check(ctx.bus.names().has(&"memory.ready"), "준비됐다고 알린다")
	ctx.bus.publish(&"memory.heard", {text = "금요일에 토익 시험이야", turn = "c1", safety = "ok"})
	same(ctx.bus.last(&"memory.added").count, 1, "들은 말")
	ctx.bus.publish(&"memory.ask", {text = "토익 언제더라?", token = "q1"})
	var got: Dictionary = ctx.bus.last(&"memory.block")
	check(got.token == "q1" and got.block.contains("토익"), "물으면 답한다")
	var direct := []
	ctx.bus.publish(&"memory.ask", {text = "토익 언제더라?", reply = func(d: Dictionary) -> void: direct.append(d)})
	same(direct.size(), 1, "함수로도 받는다")
	ctx.bus.publish(&"memory.forget", {ids = [got.items[0].id]})
	same(ctx.bus.last(&"memory.forgotten").turns, ["c1"], "지운 뒤 가릴 말을 알린다")
	ctx.bus.publish(&"memory.set", {topics = {"love": false}, paused = true})
	same(ctx.bus.last(&"memory.settings").paused, true, "멈춤을 알린다")
	ctx.bus.publish(&"focus.finished", {minutes = 25, task_id = ""})
	var before: int = ctx.bus.heard.values().reduce(func(a: int, b: Array) -> int: return a + b.size(), 0)
	node.teardown()
	var after: int = ctx.bus.heard.values().reduce(func(a: int, b: Array) -> int: return a + b.size(), 0)
	check(before > 10 and after == 0, "끝내면 듣지 않는다: %d → %d" % [before, after])
	var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://modules/memory/module.json"))
	for pair: Array in ctx.bus.sent:
		var name := String(pair[0])
		check(name in info.emits or name in info.listens, "module.json에 없는 이름 %s" % name)
	for name: StringName in ctx.bus.heard:
		check(String(name) in info.listens, "module.json의 listens에 없는 이름 %s" % name)
	node.free()


func test_trouble_has_no_content() -> void:
	var store := _folder("trouble")
	var d := Desk.new("2026-12-22 10:00", store)
	d.say("나 관악구에서 자취해")
	d.s.store.flush()
	_break(store.path("memory_view_harin"), "half")
	var ctx := Fake.make("2026-12-22 10:00", store)
	var node: Node = Entry.new()
	root.add_child(node)
	node.setup(ctx)
	ctx.bus.publish(&"memory.ask", {text = "나 어디 살지?"})
	var got: Dictionary = ctx.bus.last(&"memory.trouble")
	same(got.keys(), [&"code", &"count"], "번호와 수만 있다")
	check(not JSON.stringify(got).contains("관악"), "내용이 없다")
	node.teardown()
	node.free()


# ---------- 빠르기 ----------
func test_speed_with_many() -> void:
	var d := Desk.new()
	for i in 800:
		d.s.store.add({text = "작은 이야기 %d번은 책 %d권을 읽은 일" % [i, i * 7], scope = "harin", at = int(d.clock.fixed), day = TODAY})
	d.say("금요일에 토익 시험이야")
	d.ask("토익 언제지?")
	var from := Time.get_ticks_usec()
	for i in 20:
		d.ask("토익 시험 언제였지? 책 이야기도 해 줘")
	var ms := (Time.get_ticks_usec() - from) / 20000.0
	from = Time.get_ticks_usec()
	d.say("나 커피 좋아해")
	var hear := (Time.get_ticks_usec() - from) / 1000.0
	print("    800개에서 꺼내기 %.1f ms, 듣기 %.1f ms" % [ms, hear])
	d.s.store.flush()
	from = Time.get_ticks_usec()
	d.s.store._save_view("harin")
	print("    모습 저장 %.1f ms" % ((Time.get_ticks_usec() - from) / 1000.0))
	check(ms < 60.0, "꺼내기가 너무 느리다: %.1f ms" % ms)

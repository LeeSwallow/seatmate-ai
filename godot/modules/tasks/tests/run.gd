extends SceneTree
## 할 일 모듈 시험. 하나라도 틀리면 1로 끝난다.

const Day := preload("../core/day.gd")
const Repeat := preload("../core/repeat.gd")
const When := preload("../core/korean_when.gd")
const Book := preload("../core/book.gd")
const Views := preload("../core/views.gd")
const Web := preload("../core/web_import.gd")
const Commands := preload("../core/chat_commands.gd")
const Module := preload("../tasks_module.gd")
const Fake := preload("fake_ctx.gd")
const Catch := preload("../../theme/tests/catch.gd")

const TODAY := "2026-12-22" # 화요일

var _catch := Catch.new()
var _bad := 0
var _count := 0
var _part := ""


func ok(yes: bool, what: String) -> void:
	_count += 1
	if not yes:
		_bad += 1
		printerr("  틀림 [%s] %s" % [_part, what])


func same(got: Variant, want: Variant, what: String) -> void:
	ok(got == want, "%s: %s 이어야 하는데 %s" % [what, want, got])


func _initialize() -> void:
	OS.add_logger(_catch)
	_run.call_deferred()


func _run() -> void:
	for part: Array in [["날짜", _days], ["말로 적기", _parse], ["대화 명령", _commands], ["되풀이", _repeat], ["장부", _book], ["되돌리기", _undo], ["화면별 묶음", _views], ["웹에서 가져오기", _web], ["저장과 이전 판", _saved], ["모듈", _module], ["화면", _screen], ["상세 저장", _detail_save], ["글쇠만으로", _keyboard]]:
		_part = part[0]
		await part[1].call()
	_part = "오류"
	ok(_catch.errors.is_empty(), "실행 중 오류: %s" % "\n    ".join(_catch.errors.slice(0, 6)))
	print("할 일 시험 %d개 중 %d개 틀림" % [_count, _bad])
	quit(1 if _bad else 0)


func _here(path: String) -> String:
	return (Book as Script).resource_path.get_base_dir().path_join("..").path_join(path).simplify_path()


func _new(at := "14:00") -> Book:
	var b := Book.new()
	b.clock = Fake.make("%s %s" % [TODAY, at]).clock
	return b


# ---------- 날짜 ----------
func _days() -> void:
	same(Day.add("2026-12-31", 1), "2027-01-01", "해 넘기기")
	same(Day.add("2028-03-01", -1), "2028-02-29", "윤년")
	same(Day.weekday(TODAY), 1, "화요일")
	same(Day.add_months("2026-01-31", 1), "2026-02-28", "없는 날은 그 달의 마지막 날")
	same(Day.add_months("2026-12-10", 2), "2027-02-10", "달로 해 넘기기")
	same(Day.between("2026-12-22", "2027-01-05"), 14, "날 수")
	for bad: Variant in ["2026-02-30", "2026-13-01", "26-1-1", "", null, 3]:
		ok(not Day.is_day(bad), "날짜가 아니다: %s" % [bad])
	same(Day.clock_name("00:10"), "오전 12:10", "자정 읽기")
	same(Day.clock_name("15:00"), "오후 3:00", "오후 읽기")
	same(Day.name_of("2026-12-23", TODAY), "내일", "내일")
	same(Day.name_of("2027-01-05", TODAY), "2027년 1월 5일 (화)", "내년")
	same(Day.length_name(135), "2시간 15분", "길이")
	same([Day.hour_name(0), Day.hour_name(12), Day.hour_name(22), Day.hour_name(24)], ["오전 12시", "오후 12시", "오후 10시", "자정"], "시간표의 시각")
	same([Day.span_name(840, 75), Day.span_name(690, 50), Day.span_name(1380, 60)], ["오후 2:00~3:15", "오전 11:30~오후 12:20", "오후 11:00~자정"], "언제부터 언제까지")
	var ms := Day.ms_of(TODAY, "23:59")
	same([Day.day_of(ms), Day.clock_of(ms)], [TODAY, "23:59"], "이 컴퓨터의 시각으로 오간다")


# ---------- 말로 적기 ----------
func _parse() -> void:
	# [적은 말, 남는 이름, 날짜, 시각, 그 밖에 확인할 것]
	var cases := [
		["내일 3시 세미나 발표 자료 #논문", "세미나 발표 자료", "2026-12-23", "15:00", {tags = ["논문"]}],
		["금요일까지 보고서", "보고서", "2026-12-25", ""],
		["보고서 금요일까지", "보고서", "2026-12-25", ""],
		["교수님께 내일까지 메일 보내기", "교수님께 메일 보내기", "2026-12-23", ""],
		["월요일 오전 9시 반 출근 보고", "출근 보고", "2026-12-28", "09:30"],
		["다음 주 수요일 치과", "치과", "2026-12-30", ""],
		["다음주 월 발표", "발표", "2026-12-28", ""],
		["다다음 주 월요일 개강", "개강", "2027-01-04", ""],
		["12월 24일 케이크 찾기", "케이크 찾기", "2026-12-24", ""],
		["3일에 월세 내기", "월세 내기", "2027-01-03", ""],
		["1월 5일 신년 모임", "신년 모임", "2027-01-05", ""],
		["저녁 7시 운동", "운동", TODAY, "19:00"],
		["2026-12-20 18:30 저녁 약속", "저녁 약속", "2026-12-20", "18:30"],
		["내일모레 준비", "준비", "2026-12-24", ""],
		["12/24 케이크", "케이크", "2026-12-24", ""],
		["사흘 뒤 병원", "병원", "2026-12-25", ""],
		["2주 뒤 재검", "재검", "2027-01-05", ""],
		["두 달 뒤 여권 갱신", "여권 갱신", "2027-02-22", ""],
		["논문 초고 이번 주까지", "논문 초고", "2026-12-27", ""],
		["논문 초고 다음 주까지", "논문 초고", "2027-01-03", ""],
		["이번 달 말까지 정산", "정산", "2026-12-31", ""],
		["월말까지 정산", "정산", "2026-12-31", ""],
		["주말에 청소", "청소", "2026-12-26", ""],
		["세 시 상담", "상담", TODAY, "15:00"],
		["3시 30분 회의", "회의", TODAY, "15:30"],
		["정오에 점심 약속", "점심 약속", "2026-12-23", "12:00"],
		["내일 자정까지 과제 제출", "과제 제출", "2026-12-23", "23:59"],
		["오늘 밤 12시까지 과제 제출", "과제 제출", TODAY, "23:59"],
		["9시 회의록 정리", "회의록 정리", TODAY, "21:00"],
		["오전 9시 회의록 정리", "회의록 정리", "2026-12-23", "09:00"],
		["30분 뒤 전화하기", "전화하기", TODAY, "14:30"],
		["2시간 뒤 약 먹기", "약 먹기", TODAY, "16:00"],
		["3시부터 5시까지 조별 회의", "조별 회의", TODAY, "15:00", {block = {start = "15:00", minutes = 120, day = TODAY}}],
		["내일 오후 2~4시 실험", "실험", "2026-12-23", "14:00", {block = {start = "14:00", minutes = 120, day = "2026-12-23"}}],
		["내일 11시부터 1시까지 아르바이트", "아르바이트", "2026-12-23", "11:00", {block = {start = "11:00", minutes = 120, day = "2026-12-23"}}],
		["내일 9시~18시 워크숍", "워크숍", "2026-12-23", "09:00", {block = {start = "09:00", minutes = 540, day = "2026-12-23"}}],
		["선행연구 읽기 뽀모 4", "선행연구 읽기", "", "", {est = 4}],
		["1시간 반 독서", "독서", "", "", {est = 4}],
		["내일 3시 1시간 상담", "상담", "2026-12-23", "15:00", {est = 3, block = {start = "15:00", minutes = 60, day = "2026-12-23"}}],
		["보고서 초안 ! #회사 #급함", "보고서 초안", "", "", {important = true, tags = ["회사", "급함"]}],
	]
	var now := Day.ms_of(TODAY, "14:00")
	for c: Array in cases:
		var got := When.parse(c[0], now)
		same([got.text, got.due, got.at], [c[1], c[2], c[3]], c[0])
		if c.size() > 4:
			for key: String in c[4]:
				same(got[key], c[4][key], "%s의 %s" % [c[0], key])
	# 날짜처럼 보이지만 이름인 말은 건드리지 않는다
	for text in ["일정 정리", "오늘의 운세 글쓰기", "3일치 빨래", "2월 30일 확인", "1일 1식 하기", "논문 2/3 정리", "지난 금요일 회의록", "회의 30분 전에 자료 인쇄", "한시 낭송 연습", "시간표 짜기", "월드컵 보기", "토론 준비", "C#으로 숙제", "25시 편의점"]:
		var got := When.parse(text, now)
		same([got.text, got.due, got.at, got.est], [text, "", "", 0], text)
	# 되풀이
	for c: Array in [
		["매주 월요일 9시 랩미팅", "랩미팅", "2026-12-28", {every = "week", step = 1, days = [0]}],
		["매주 월수금 운동", "운동", "2026-12-23", {every = "week", step = 1, days = [0, 2, 4]}],
		["격주 화요일 스터디", "스터디", TODAY, {every = "week", step = 2, days = [1]}],
		["평일마다 영어 단어", "영어 단어", TODAY, {every = "week", step = 1, days = [0, 1, 2, 3, 4]}],
		["매일 약 먹기", "약 먹기", TODAY, {every = "day", step = 1}],
		["3일마다 화분 물 주기", "화분 물 주기", TODAY, {every = "day", step = 3}],
		["매달 말일 카드값", "카드값", "2026-12-31", {every = "month", step = 1, date = -1}],
		["매월 25일 월세", "월세", "2026-12-25", {every = "month", step = 1, date = 25}],
		["매주 일정 정리", "일정 정리", TODAY, {every = "week", step = 1, days = [1]}],
	]:
		var got := When.parse(c[0], now)
		var rule: Dictionary = got.repeat.duplicate()
		rule.erase("from")
		same([got.text, got.due, rule], [c[1], c[2], c[3]], c[0])
	same(When.parse("매일 9시 약", now).due, "2026-12-23", "오늘 시각이 지난 되풀이는 내일부터")
	# 칩을 떼면 글로 돌아간다
	var kept := When.parse("내일 배움 카드 신청", now, {skip = ["내일"]})
	same([kept.text, kept.due], ["내일 배움 카드 신청", ""], "뗀 조각은 글로 남는다")
	same(When.parse("내일 3시 회의", now, {skip = ["3시"]}).text, "3시 회의", "하나만 떼기")
	var project := When.parse("서론 고치기 @졸업", now, {projects = ["졸업논문", "영어 회화"]})
	same([project.text, project.project], ["서론 고치기", "졸업논문"], "프로젝트 앞부분만 적기")
	same(When.parse("메일 a@b 보내기 @없음", now, {projects = ["졸업논문"]}).text, "메일 a@b 보내기 @없음", "모르는 프로젝트는 글로 둔다")
	var marks: Array = When.parse("내일 3시 회의 #팀", now).marks
	same(marks.map(func(m: Dictionary) -> String: return m.kind), ["due", "at", "tag"], "읽은 자리를 차례로 알려 준다")
	same("내일 3시 회의 #팀".substr(marks[1].from, marks[1].to - marks[1].from), "3시", "읽은 자리의 위치")
	same(When.parse("", now).text, "", "빈 글")


func _commands() -> void:
	var now := Day.ms_of("2026-12-16", "10:00") # 웹 시험과 같은 날. 수요일
	var tasks := [{id = "a1", text = "분기 보고서"}, {id = "b2", text = "회의 자료 정리"}, {id = "c3", text = "빨래하기", done = 5}]
	var add := Commands.parse("내일 3시에 회의 추가해 줘", tasks, now)
	same([add.get("type"), add.get("text"), add.get("due"), add.get("at")], ["add", "회의", "2026-12-17", "15:00"], "추가")
	add = Commands.parse("할 일에 금요일까지 세금 계산서 추가해줘", tasks, now)
	same([add.get("type"), add.get("text"), add.get("due")], ["add", "세금 계산서", "2026-12-18"], "할 일에 추가")
	same(Commands.parse("보고서 금요일로 미뤄 줘", tasks, now), {type = "move", id = "a1", due = "2026-12-18"}, "미루기")
	same(Commands.parse("회의 자료 정리를 다음 주 월요일로 옮겨주세요", tasks, now), {type = "move", id = "b2", due = "2026-12-21"}, "옮기기")
	same(Commands.parse("보고서 다 끝냈어", tasks, now), {type = "done", id = "a1"}, "끝내기")
	for text in ["빨래 금요일로 미뤄 줘", "분위기 좀 바꿔 줘", "빨래하기 끝냈어", "뭐 해?", "오늘 뭐 먹었어?", "일 재미있어?", "추가하지 마"]:
		same(Commands.parse(text, tasks, now), {}, text)
	for text in ["오늘 뭐 남았어?", "할 일 뭐 있어?", "오늘 할 일 알려줘", "할 일 뭐 남았어요?"]:
		same(Commands.parse(text, tasks, now).get("type"), "list", text)


# ---------- 되풀이 ----------
func _repeat() -> void:
	var day := {every = "day", step = 1}
	same(Repeat.next(day, "2026-12-31"), "2027-01-01", "매일")
	same(Repeat.next({every = "day", step = 3, from = "2026-12-20"}, "2026-12-20"), "2026-12-23", "사흘마다")
	same(Repeat.next({every = "day", step = 3, from = "2026-12-20"}, "2026-12-25"), "2026-12-26", "사흘마다는 처음 정한 날을 따른다")
	var mwf := {every = "week", step = 1, days = [0, 2, 4], from = "2026-12-21"}
	same([Repeat.next(mwf, "2026-12-21"), Repeat.next(mwf, "2026-12-23"), Repeat.next(mwf, "2026-12-25")], ["2026-12-23", "2026-12-25", "2026-12-28"], "월수금")
	var two := {every = "week", step = 2, days = [1], from = TODAY}
	same([Repeat.next(two, TODAY), Repeat.next(two, "2026-12-30")], ["2027-01-05", "2027-01-05"], "격주")
	var last := {every = "month", step = 1, date = 31, from = "2027-01-31"}
	same([Repeat.next(last, "2027-01-31"), Repeat.next(last, "2027-02-28"), Repeat.next(last, "2027-03-31")], ["2027-02-28", "2027-03-31", "2027-04-30"], "31일은 짧은 달을 지나도 31일로 돌아온다")
	same(Repeat.next({every = "month", step = 1, date = -1, from = "2028-01-31"}, "2028-01-31"), "2028-02-29", "마지막 날과 윤년")
	same(Repeat.next({every = "day", step = 1, until = TODAY}, TODAY), "", "끝나는 날")
	same(Repeat.first(mwf, "2026-12-23"), "2026-12-23", "그날도 센다")
	for bad: Variant in [null, "매일", {}, {every = "year"}, {every = "week", days = "월"}]:
		var got := Repeat.clean(bad)
		ok(got.is_empty() or got.days == [], "깨진 규칙: %s" % [bad])
	same(Repeat.clean({every = "week", step = 0.0, days = [4.0, 0.0, 9, 4]}), {every = "week", step = 1, days = [0, 4]}, "파일에서 읽은 소수")
	for c: Array in [[day, "매일"], [mwf, "매주 월·수·금"], [two, "격주 화"], [{every = "week", days = [0, 1, 2, 3, 4]}, "평일마다"], [{every = "month", date = -1}, "매달 마지막 날"], [{every = "month", step = 2, date = 5}, "2달마다 5일"]]:
		same(Repeat.describe(c[0]), c[1], "읽는 말")

	var b := _new()
	var t := b.add("랩미팅", {due = "2026-12-15", at = "09:00", repeat = {every = "week", step = 1, days = [1]}, steps = [{id = "s", text = "자료", done = true}], pick = TODAY})
	b.finish(t.id)
	same(b.tasks.size(), 2, "끝내면 다음 것 하나만 생긴다")
	var next: Dictionary = b.tasks[1]
	same([next.due, next.at, next.done, next.steps[0].done, next.pick], ["2026-12-29", "09:00", null, false, ""], "지난주 것을 오늘 끝내면 다음 주로 간다")
	b.undo()
	same([b.tasks.size(), b.tasks[0].done], [1, null], "되돌리면 다음 것도 사라진다")
	var early := b.add("월세", {due = "2027-01-31", repeat = {every = "month", step = 1, date = 31}})
	b.finish(early.id)
	same(b.tasks[-1].due, "2027-02-28", "미리 끝내도 정한 날을 건너뛰지 않는다")


# ---------- 장부 ----------
func _book() -> void:
	var b := _new()
	same([b.add("  ").is_empty(), b.why], [true, "할 일 이름이 없습니다"], "빈 이름")
	var a := b.add("  참고문헌\n 정리 ")
	same([a.text, a.state], ["참고문헌 정리", "inbox"], "이름을 다듬고 정리함에 둔다")
	same([b.add("참고문헌 정리").is_empty(), b.why], [true, "이미 있는 할 일입니다"], "겹치는 일")
	ok(not b.add("참고문헌 정리", {due = "2026-12-24"}).is_empty(), "날짜가 다르면 다른 일이다")
	same(b.tasks[1].state, "next", "날짜가 있으면 할 일로 간다")
	# 오늘은 세 가지까지
	var ids := []
	for i in 4:
		ids.append(b.add("일 %d" % i).id)
	for i in 3:
		ok(b.pick(ids[i], true), "%d번째 고르기" % (i + 1))
	same(b.find(ids[0]).state, "next", "고르면 정리함에서 나온다")
	ok(not b.pick(ids[3], true) and b.why.contains("세 가지까지"), "네 번째는 고를 수 없다")
	ok(b.pick(ids[0], false) and b.pick(ids[3], true), "하나를 빼면 들어간다")
	b.clock.put("2026-12-23 09:00")
	same(b.picks().size(), 0, "다음 날이면 저절로 비워진다")
	b.clock.put("2026-12-22 14:00")
	# 하는 중 한도
	b.set_setting("wip", 2)
	ok(b.move(ids[0], {state = "doing"}) and b.move(ids[1], {state = "doing"}), "두 개까지")
	ok(not b.move(ids[2], {state = "doing"}) and b.why.contains("2개까지"), "한도를 넘으면 받지 않는다")
	same(b.find(ids[2]).state, "next", "받지 않은 일은 그대로")
	ok(b.move(ids[0], {state = "doing"}, ids[2]), "이미 하는 중인 일은 자리만 옮긴다")
	b.finish(ids[0])
	ok(b.move(ids[2], {state = "doing"}), "하나를 끝내면 자리가 난다")
	# 차례
	b = _new()
	for name in ["가", "나", "다"]:
		b.add("일 " + name)
	b.move(b.tasks[2].id, {}, b.tasks[0].id)
	same(b.tasks.map(func(t: Dictionary) -> String: return t.text), ["일 다", "일 가", "일 나"], "앞으로 옮기기")
	b.move(b.tasks[0].id, {}, "end")
	same(b.tasks[-1].text, "일 다", "맨 뒤로 옮기기")
	# 시간표
	var id: String = b.tasks[0].id
	b.edit(id, {est = 3})
	var block := b.put_block(id, TODAY, 15 * 60)
	same(b.find(id).blocks[0].minutes, 75, "예상 횟수만큼 길이를 잡는다")
	b.put_block(id, TODAY, 16 * 60, 50, block)
	same([b.find(id).blocks.size(), b.find(id).blocks[0].start, b.find(id).blocks[0].minutes], [1, "16:00", 50], "같은 칸을 고친다")
	same(b.free_slot(TODAY, 60), 14 * 60, "비어 있으면 지금부터")
	same(b.free_slot(TODAY, 150), 16 * 60 + 50, "사이가 모자라면 그 뒤로")
	same(b.free_slot("2026-12-24", 60), 8 * 60, "다른 날은 하루가 시작할 때부터")
	b.put_block(id, TODAY, 23 * 60 + 50, 60)
	same(b.find(id).blocks[1].start, "23:45", "마지막 칸은 자정 앞에서 시작한다")
	same(b.find(id).blocks[1].minutes, 15, "자정을 넘지 않는다")
	# 단계
	b.add_step(id, "읽기")
	b.add_step(id, "쓰기")
	var step: String = b.find(id).steps[1].id
	b.move_step(id, step, -1)
	same(b.find(id).steps[0].text, "쓰기", "단계 순서")
	b.edit(id, {tags = ["논문"]})
	b.promote_step(id, step)
	same([b.find(id).steps.size(), b.tasks[1].text, b.tasks[1].tags], [1, "쓰기", ["논문"]], "단계를 할 일로 꺼낸다")
	# 예상과 실제
	same(b.pace(), 0.0, "모자라면 말하지 않는다")
	for i in 3:
		var t := b.add("끝낸 일 %d" % i, {est = 2})
		for k in [2, 3, 5][i]:
			b.log_focus(t.id, 25)
		b.finish(t.id)
	same(b.pace(), 1.5, "가운데 값으로 셈한다")
	# 프로젝트
	var templates: Array = JSON.parse_string(FileAccess.get_file_as_string(_here("data/templates.json"))).templates
	for t: Dictionary in templates:
		var book := _new()
		var p := book.add_project("내 " + t.name, t, {color = t.color})
		ok(not p.is_empty() and p.parts.size() == t.parts.size() and book.tasks.all(func(x: Dictionary) -> bool: return x.project == p.id and x.part != ""), "틀: %s" % t.name)
		var size := book.tasks.size()
		book.undo()
		same([book.projects.size(), book.tasks.size()], [0, 0], "프로젝트와 할 일 %d개를 한 번에 되돌린다" % size)
	var p := b.add_project("졸업논문")
	ok(b.add_project("졸업논문").is_empty() and b.why == "이미 있는 프로젝트입니다", "같은 이름의 프로젝트")
	b.edit(id, {project = p.id})
	b.remove_project(p.id)
	same([b.projects.size(), b.find(id).project], [0, ""], "프로젝트를 지워도 할 일은 남는다")


func _undo() -> void:
	var b := _new()
	same(b.undo(), "", "되돌릴 것이 없다")
	var a := b.add("가")
	var c := b.add("나")
	b.edit(a.id, {text = "가가", due = "2026-12-30", tags = ["하나"]})
	b.remove(a.id)
	var full := b.to_data()
	same([b.undo(), b.tasks.size(), b.tasks[0].text], ["삭제", 2, "가가"], "지운 것이 제자리로 온다")
	same([b.undo(), b.find(a.id).text, b.find(a.id).due], ["수정", "가", ""], "고친 것이 돌아온다")
	b.undo()
	b.undo()
	same(b.tasks.size(), 0, "처음까지")
	while b.redo() != "":
		pass
	same(b.to_data().tasks, full.tasks, "다시 하면 끝 모습과 같다")
	b.undo()
	ok(not b.edit(a.id, {text = "가가"}), "바뀐 것이 없으면 기록하지 않는다")
	# 되돌려도 집중 기록은 남는다
	b.edit(a.id, {note = "메모"})
	b.log_focus(a.id, 25)
	b.undo()
	same([b.find(a.id).note, b.find(a.id).focus.size()], ["", 1], "집중 기록은 되돌리지 않는다")
	# 알림의 실행 취소는 그 일만 되돌린다
	var d := b.add("다")
	b.finish(a.id)
	var entry := b.last_change()
	b.edit(d.id, {note = "딴 일"})
	ok(b.undo_entry(entry) and b.find(a.id).done == null and b.find(d.id).note == "딴 일", "사이에 딴 일을 해도 그것만 되돌린다")
	b.finish(a.id)
	entry = b.last_change()
	b.reopen(a.id)
	b.edit(a.id, {text = "가가가"})
	ok(not b.undo_entry(entry) and b.why != "", "그 뒤에 바뀐 일은 되돌리지 않고 까닭을 말한다")
	ok(not b.undo_entry({}), "빈 기록")
	# 못 한 일은 기록에 남지 않는다
	b.set_setting("wip", 1)
	b.move(a.id, {state = "doing"})
	var before := b.last_change()
	ok(not b.move(c.id, {state = "doing"}) and b.last_change() == before, "거절된 일은 되돌릴 거리로 남지 않는다")
	for i in 80:
		b.edit(a.id, {note = str(i)})
	var steps := 0
	while b.undo() != "":
		steps += 1
	same(steps, Book.UNDO, "되돌리기는 %d번까지" % Book.UNDO)


# ---------- 화면별 묶음 ----------
# 프로젝트는 맨 앞의 할 일 하나만 '다음'에 오른다
func _queue() -> void:
	var b := _new()
	var p := b.add_project("논문", {parts = [{name = "하나", tasks = ["첫째", "둘째"]}, {name = "둘", tasks = ["셋째", "넷째", "다섯째"]}]})
	var id := func(text: String) -> String: return b.tasks.filter(func(t: Dictionary) -> bool: return t.text == text)[0].id
	var shown := func() -> Array: return Views.groups(b).next.map(func(t: Dictionary) -> String: return t.text)
	same(shown.call(), ["첫째"], "맨 앞 하나만 보인다")
	same(Views.queued(b).size(), 4, "나머지는 기다린다")
	same(Views.groups(b, true).next.size(), 5, "펴면 모두 보인다")
	b.finish(id.call("첫째"))
	same(shown.call(), ["둘째"], "끝내면 다음 것이 올라온다")
	b.edit(id.call("넷째"), {due = TODAY})
	b.edit(id.call("다섯째"), {important = true})
	b.move(id.call("셋째"), {state = "doing"})
	same(shown.call(), ["둘째", "셋째", "넷째", "다섯째"], "날짜, 중요, 하는 중은 가려지지 않는다")
	b.move(id.call("셋째"), {}, id.call("둘째"))
	b.move(id.call("셋째"), {state = "next"})
	same(shown.call(), ["둘째", "넷째", "다섯째"], "앞 단계가 먼저다")
	same(Views.board(b).next.size(), 3, "보드에서도 접힌다")
	same(Views.today(b).next.map(func(t: Dictionary) -> String: return t.text), ["다섯째", "둘째"], "오늘 화면에서도 접힌다")
	same(b.put_block(id.call("첫째"), TODAY, 900), "", "끝낸 일은 시간표에 넣지 않는다")
	ok(p.id != "" and b.why != "", "까닭이 있다")


func _views() -> void:
	_queue()
	var b := _new()
	var names := func(list: Array) -> Array: return list.map(func(t: Dictionary) -> String: return t.text)
	b.add("정리 전")
	b.add("오늘 마감", {due = TODAY})
	b.add("지난 마감", {due = "2026-12-20"})
	b.add("내일 마감", {due = "2026-12-23"})
	b.add("먼 마감", {due = "2027-01-20", important = true})
	b.add("날짜 없음", {state = "next"})
	b.add("중요", {state = "next", important = true})
	b.add("기다림", {state = "waiting"})
	b.add("언젠가", {state = "later"})
	var done := b.add("끝낸 일", {state = "next"})
	b.finish(done.id)
	b.pick(b.tasks[1].id, true)
	var t := Views.today(b)
	same([names.call(t.picks), names.call(t.due), names.call(t.next), names.call(t.done)], [["오늘 마감"], ["지난 마감"], ["중요", "내일 마감", "날짜 없음"], ["끝낸 일"]], "오늘")
	var g := Views.groups(b)
	same(names.call(g.next), ["오늘 마감", "지난 마감", "날짜 없음", "중요"], "다음 할 일")
	same(names.call(g.planned), ["내일 마감", "먼 마감"], "예정은 날짜순")
	same([names.call(g.inbox), names.call(g.waiting), names.call(g.later)], [["정리 전"], ["기다림"], ["언젠가"]], "나머지 묶음")
	var m := Views.matrix(b)
	same([names.call(m.now), names.call(m.plan)], [[], ["먼 마감", "중요"]], "중요한 일")
	same(names.call(m.quick), ["지난 마감", "오늘 마감", "내일 마감"], "급하기만 한 일")
	var board := Views.board(b)
	same([board.next.size(), names.call(board.waiting), names.call(board.done)], [6, ["기다림"], ["끝낸 일"]], "진행 보드")
	# 모든 일은 할 일 화면의 한 묶음에만 들어간다
	var seen := []
	for key: String in g:
		seen.append_array(g[key].map(func(x: Dictionary) -> String: return x.id))
	same(seen.size(), b.tasks.size(), "빠지거나 겹치는 일이 없다")
	# 겹치는 시간표
	for spec: Array in [[0, 540, 120], [1, 600, 60], [2, 640, 30], [3, 720, 60]]:
		b.put_block(b.tasks[spec[0]].id, TODAY, spec[1], spec[2])
	var line := Views.timeline(b, TODAY)
	same(line.map(func(x: Dictionary) -> Array: return [x.lane, x.lanes]), [[0, 3], [1, 3], [2, 3], [0, 1]], "겹치면 나란히 놓는다")
	same(Views.filtered(b.tasks, "없는 태그").size(), 0, "태그 고르기")


# ---------- 웹에서 가져오기 ----------
func _web() -> void:
	var path := _here("tests/data/web_companion.json")
	var before := FileAccess.get_sha256(path)
	var got := Web.read(path, TODAY)
	same([got.ok, got.open, got.done, got.logs, got.skipped], [true, 4, 1, 2, 3], "가져온 수")
	var b := _new()
	b.add("원래 있던 일")
	same(b.add_many(got.tasks, "웹에서 가져오기"), 5, "모두 넣는다")
	var t := b.find("t1")
	same([t.state, t.focus.size(), t.created], ["next", 2, 1797120000000], "집중 기록과 적은 때를 지킨다")
	same([b.find("t2").by, b.find("t2").due, b.find("t2").at], ["harin", "2026-12-24", "15:00"], "하린이 적은 일과 날짜")
	same([b.find("t4").due, b.find("t4").at], ["", ""], "읽을 수 없는 날짜는 떼고 일은 남긴다")
	same([b.find("t5").due, b.find("t5").mood], [TODAY, "나중 판에서 생긴 값"], "시각만 있던 일은 오늘, 모르는 값은 그대로")
	ok("분기 보고서" in Views.today(b).next.map(func(x: Dictionary) -> String: return x.text), "날짜 없던 일이 오늘 화면에 보인다")
	same(b.add_many(got.tasks), 0, "두 번 가져와도 늘지 않는다")
	b.undo()
	same(b.tasks.size(), 1, "한 번에 되돌린다")
	same(FileAccess.get_sha256(path), before, "원본이 그대로다")
	same(Web.read("res://없는 파일.json", TODAY).ok, false, "없는 파일")
	var wrong := "user://wrong.json"
	var file := FileAccess.open(wrong, FileAccess.WRITE)
	file.store_string("{\"tasks\": 3}")
	file.close()
	same([Web.read(wrong, TODAY).ok, Web.read(wrong, TODAY).why], [false, "할 일이 들어 있지 않은 파일입니다"], "다른 파일")
	DirAccess.remove_absolute(wrong)
	# 이 컴퓨터에 진짜 저장 파일이 있으면 열어 보기만 한다. 내용은 적지 않고 수만 센다
	var real := OS.get_environment("SEATMATE_WEB_DATA")
	if real != "":
		var hash := FileAccess.get_sha256(real)
		var read := Web.read(real, TODAY)
		print("  실제 저장 파일: 할 일 %d개, 완료 %d개, 집중 기록 %d개 %s" % [read.open, read.done, read.logs, read.why])
		ok(read.ok and FileAccess.get_sha256(real) == hash, "진짜 파일도 읽기만 한다")


func _saved() -> void:
	var b := _new()
	b.add("하나", {due = TODAY, at = "15:00", repeat = {every = "week", days = [1]}, block = {day = TODAY, start = "15:00", minutes = 50}, steps = [{id = "s", text = "단계", done = true}]})
	b.add_project("논문")
	b.log_focus(b.tasks[0].id, 25)
	var trip: Variant = JSON.parse_string(JSON.stringify(b.to_data()))
	var c := _new()
	c.load_from(trip)
	var a_text := JSON.stringify(c.to_data(), "", true)
	var b_text := JSON.stringify(b.to_data(), "", true)
	var at := 0
	while at < a_text.length() and a_text[at] == b_text.substr(at, 1):
		at += 1
	ok(a_text == b_text, "파일에 다녀와도 같다: %s | %s" % [a_text.substr(maxi(0, at - 60), 120), b_text.substr(maxi(0, at - 60), 120)])
	c.load_from({version = 99, tasks = [{id = "x", text = "앞날의 일", state = "새 상태", glow = 3}, "깨짐", {id = "y"}], theme = "모르는 값", settings = {wip = "셋", later = true}})
	var data := c.to_data()
	same([data.tasks.size(), data.tasks[0].state, data.tasks[0].glow, data.theme, data.settings.wip, data.settings.later], [1, "next", 3, "모르는 값", 3, true], "모르는 값은 지키고 깨진 값만 고친다")
	c.load_from(null)
	same(c.tasks, [], "저장한 것이 없을 때")


# ---------- 모듈 ----------
func _module() -> void:
	var ctx := Fake.make("%s 14:00" % TODAY)
	var m := Module.new()
	root.add_child(m)
	m.setup(ctx)
	ctx.bus.publish(&"task.request", {action = "add", text = "내일 3시 치과", by = "harin"})
	same([m.book.tasks.size(), m.book.tasks[0].by, m.book.tasks[0].due], [1, "harin", "2026-12-23"], "하린이 적는다")
	var id: String = m.book.tasks[0].id
	ok(ctx.bus.names().has(&"task.created"), "만들었다고 알린다")
	ok(m.templates().size() >= 4 and m.templates().all(func(x: Dictionary) -> bool: return x.name != "" and not x.parts.is_empty()), "프로젝트 틀을 읽는다")
	var talk: Array = []
	for kind: String in ["empty", "over", "past", "done"]:
		m.polite = true
		talk.append(m.note(kind, TODAY, {plan = "3시간", left = "2시간"}))
		m.polite = false
		talk.append(m.note(kind, TODAY, {plan = "3시간", left = "2시간"}))
	ok(talk.all(func(x: String) -> bool: return x != "" and not x.contains("{")), "하린의 한마디가 채워진다: %s" % [talk])
	ok(talk[0] != talk[1], "높임과 반말이 다르다")
	same(m.note("없는 것", TODAY), "", "모르는 상황이면 말하지 않는다")
	ctx.bus.publish(&"task.request", {action = "say", text = "치과 24일로 미뤄 줘"})
	same(m.book.find(id).due, "2026-12-24", "대화로 날짜를 옮긴다")
	ctx.bus.publish(&"task.request", {action = "say", text = "오늘 날씨 어때"})
	same(ctx.bus.last(&"task.refused").get("said"), "오늘 날씨 어때", "할 일 부탁이 아니면 대화로 돌려준다")
	ctx.bus.publish(&"focus.started", {minutes = 25, task_id = id})
	same(m.focusing.get("task_id"), id, "집중하는 일을 안다")
	ctx.bus.publish(&"focus.finished", {minutes = 25, task_id = id})
	same([m.book.find(id).focus.size(), m.focusing], [1, {}], "끝낸 집중을 적는다")
	ctx.bus.publish(&"task.request", {action = "done", id = id})
	ok(ctx.bus.names().has(&"task.completed") and m.book.find(id).done != null, "끝냈다고 알린다")
	ctx.bus.publish(&"task.request", {action = "list"})
	same(ctx.bus.last(&"task.listed").count, 0, "남은 일을 알려 준다")
	m.focus_on(m.book.add("집중할 일", {state = "next"}).id)
	same(ctx.bus.last(&"task.focus_requested").minutes, 25, "집중을 부탁한다")
	# 시간표의 칸이 시작되면 한 번만 알린다
	m.book.put_block(m.book.tasks[1].id, TODAY, 14 * 60 + 5, 50)
	m.tick()
	ok(ctx.bus.last(&"task.block_started").is_empty(), "아직 아니다")
	ctx.clock.put("%s 14:05" % TODAY)
	m.tick()
	m.tick()
	same(ctx.bus.names().count(&"task.block_started"), 1, "시작할 때 한 번")
	m.save_now()
	var saved: Dictionary = ctx.store.read("tasks")
	same([int(saved.version), saved.tasks.size()], [1, 2], "저장한다")
	m.teardown()
	var count: int = ctx.bus.names().size()
	ctx.bus.publish(&"task.request", {action = "add", text = "내린 뒤"})
	same(ctx.bus.names().size(), count + 1, "내린 뒤에는 대답하지 않는다")
	m.queue_free()


# ---------- 화면: 글쇠와 끌기로만 써 본다 ----------
func _screen() -> void:
	var path := _here("tests/screen_test.gd")
	if ResourceLoader.exists(path):
		await load(path).new().run(self)


# ---------- 상세에서 고친 글: Enter 없이 닫아도 남는다 ----------
func _detail_save() -> void:
	await preload("detail_save_test.gd").new().run(self)


# ---------- 글쇠만으로: 빈 화면, Esc, 알림 자리, 시간표 따라가기 ----------
func _keyboard() -> void:
	await preload("keyboard_test.gd").new().run(self)

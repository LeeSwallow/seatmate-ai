extends RefCounted
## 시연과 화면 시험에 쓰는 보기 자료.

const Day := preload("../core/day.gd")


static func fill(b: RefCounted) -> void:
	var today: String = b.today()
	var templates: Array = JSON.parse_string(FileAccess.get_file_as_string((Day as Script).resource_path.get_base_dir().path_join("../data/templates.json").simplify_path())).templates
	var thesis: Dictionary = b.add_project("졸업논문", templates[0], {color = "plum", due = Day.add(today, 40)})
	var talk: Dictionary = b.add_project("세미나 발표", templates[1], {color = "coral", due = Day.add(today, 1)})
	var by_name := func(text: String) -> Dictionary:
		for t: Dictionary in b.tasks:
			if t.text == text:
				return t
		return {}
	# 이미 해 온 일
	for spec: Array in [["관심 주제 세 개 적기", 1], ["연구 질문 한 문장으로 쓰기", 3], ["핵심 논문 10편 고르기", 5], ["하고 싶은 말 한 문장", 1], ["순서 잡기", 2]]:
		var t: Dictionary = by_name.call(spec[0])
		for i in spec[1]:
			b.log_focus(t.id, 25)
		b.finish(t.id)
	var read: Dictionary = by_name.call("한 편씩 읽고 표로 정리")
	for i in 3:
		b.log_focus(read.id, 25)
	b.edit_step(read.id, read.steps[0].id, {done = true})
	b.move(read.id, {state = "doing"})
	var slides: Dictionary = by_name.call("자료 만들기")
	b.log_focus(slides.id, 25)
	b.edit(slides.id, {important = true, due = Day.add(today, 1), at = "15:00", tags = ["세미나"]})
	b.move(slides.id, {state = "doing"})
	b.move(by_name.call("지도교수 면담 잡기").id, {state = "waiting"})
	b.edit(by_name.call("선행연구 장 초고").id, {due = Day.add(today, 6), important = true})
	# 그 밖의 할 일
	b.add("회계 원리 과제 3", {due = today, at = "18:00", est = 2, tags = ["회계"], important = true})
	b.add("도서관 책 반납", {due = Day.add(today, -1)}, "harin")
	b.add("영어 단어 30개", {due = today, est = 1, repeat = {every = "week", step = 1, days = [0, 1, 2, 3, 4]}, tags = ["영어"]})
	b.add("랩미팅", {due = today, at = "16:30"})
	b.add("조별 과제 역할 나누기", {due = Day.add(today, 2), tags = ["회계"]})
	b.add("자취방 관리비 내기", {due = Day.add(today, 9), repeat = {every = "month", step = 1, date = -1}})
	b.add("교수님께 추천서 부탁드리기", {state = "next", important = true})
	b.add("노트북 배터리 교체 알아보기", {state = "later"})
	b.add("통계 책 5장 다시 보기", {state = "next", est = 3, tags = ["논문"]})
	for text in ["겨울 계절학기 신청 기간 확인", "동아리 송년회 장소 후보 세 곳 찾아서 단체방에 올리기", "치과 예약", "엄마 생신 선물"]:
		b.add(text)
	b.pick(slides.id, true)
	b.pick(by_name.call("회계 원리 과제 3").id, true)
	b.put_block(slides.id, today, 14 * 60, 75)
	b.put_block(by_name.call("회계 원리 과제 3").id, today, 17 * 60, 50)
	b.put_block(read.id, today, 19 * 60 + 30, 100)
	b.put_block(by_name.call("순서 잡기").id, today, 11 * 60, 50)
	b.load_from(b.to_data()) # 여기까지는 되돌리기에 남기지 않는다

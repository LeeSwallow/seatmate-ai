extends RefCounted
## 시연과 화면 확인에 쓰는 예시 노트. 글씨는 synth.gd가 지어낸 것이다.

const Synth := preload("synth.gd")
const Library := preload("../core/library.gd")
const PageDoc := preload("../core/page_doc.gd")
const Shapes := preload("../core/shapes.gd")
const InkMath := preload("../core/ink_math.gd")
const Templates := preload("../core/templates.gd")

const RED := Color("#b3261e")
const BLUE := Color("#1f4fb0")
const DARK := Color("#1d2430")


static func fill(lib: Library) -> void:
	var tree := lib.add_book("자료구조", {"color": "#3f6fb5"})
	var seminar := lib.add_book("세미나", {"color": "#3a8a6d"})
	var first := lib.add_page(tree.id, {"title": "이진 탐색 트리", "template": "ruled"})
	_lecture(lib.open_now(first))
	lib.link(first, {"kind": "day", "date": lib.today()})
	lib.link(first, {"kind": "task", "id": "t1", "title": "과제 3 풀기"})
	var second := lib.add_page(tree.id, {"title": "해시 테이블", "template": "cornell"})
	_cornell(lib.open_now(second))
	var third := lib.add_page(tree.id, {"title": "", "template": "grid"})
	_grid(lib.open_now(third))
	lib.add_page(tree.id, {"title": "시험 범위", "template": "dot"})
	var talk := lib.add_page(seminar.id, {"title": "12월 발표 준비", "template": "seminar"})
	_seminar(lib.open_now(talk))
	lib.close()


static func _block(id: String, at: Vector2, w: float, text: String, more := {}) -> Dictionary:
	var b := {"id": id, "x": at.x, "y": at.y, "w": w, "text": text, "size": 46, "step": 80.0, "color": "#1d2430", "font": "dodum"}
	b.merge(more, true)
	return b


static func _lines(doc: PageDoc, y: Synth, at: Vector2, step: float, size: float, options: Dictionary, texts: Array) -> void:
	for i in texts.size():
		doc.add(y.write(texts[i], at + Vector2(0, step * i), size, options))


static func _shape(doc: PageDoc, y: Synth, fit: Dictionary, options: Dictionary) -> void:
	var s := y.trace(PackedVector2Array([Vector2.ZERO, Vector2(10, 0)]), options)
	s.fit = fit
	InkMath.build(s)
	doc.add([s])


static func _lecture(doc: PageDoc) -> void:
	var y := Synth.new(11)
	var pen := {"tool": 0, "width": 4.5, "color": DARK}
	var rule := Templates.rule("ruled", doc.size)
	var line := func(n: int) -> float: return rule.first + rule.step * n - 58.0
	doc.add([y.trace(PackedVector2Array([Vector2(300, line.call(1) + 30), Vector2(1010, line.call(1) + 32)]), {"tool": 3, "color": Color("#ffe45c"), "width": 48.0})])
	_lines(doc, y, Vector2(300, line.call(1)), rule.step, 54.0, pen, ["왼쪽은 작고 오른쪽은 크다", "찾기는 높이만큼 걸린다"])
	_lines(doc, y, Vector2(300, line.call(4)), rule.step, 54.0, {"tool": 1, "width": 6.5, "color": BLUE}, ["한쪽으로 기울면 느려진다"])
	doc.set_blocks([
		_block("a", Vector2(rule.left, rule.first + rule.step * 5), 1500, "삭제는 세 경우로 나눈다. 자식이 없으면 바로 지우고, 하나면 그 자식을 올린다. 둘이면 오른쪽에서 가장 작은 값을 가져온다."),
	], "글")
	var root := Vector2(1050, 1330)
	var nodes := [root, root + Vector2(-300, 210), root + Vector2(300, 210), root + Vector2(-450, 420), root + Vector2(-150, 420), root + Vector2(450, 420)]
	for pair: Array in [[0, 1], [0, 2], [1, 3], [1, 4], [2, 5]]:
		var way: Vector2 = (nodes[pair[1]] - nodes[pair[0]]).normalized() * 62.0
		_shape(doc, y, Shapes.line(nodes[pair[0]] + way, nodes[pair[1]] - way), pen)
	for i in nodes.size():
		_shape(doc, y, {"kind": "ellipse", "center": [nodes[i].x, nodes[i].y], "radius": [62.0, 62.0], "angle": 0.0}, {"tool": 0, "width": 4.5, "color": RED if i == 4 else DARK})
		doc.add(y.write(["8", "3", "12", "1", "6", "15"][i], nodes[i] + Vector2(-26 if [8, 3, 12, 1, 6, 15][i] < 10 else -48, -34), 58.0, {"tool": 0, "width": 4.5, "color": RED if i == 4 else DARK}))
	doc.add(y.write("6을 지우면 바로 끝", Vector2(1130, 1890), 50.0, {"tool": 2, "width": 5.0, "color": Color("#3a3f4a")}))
	doc.add([y.trace(PackedVector2Array([Vector2(1110, 1905), Vector2(1010, 1890), Vector2(930, 1830)]), {"tool": 2, "width": 5.0, "color": Color("#3a3f4a")})])


static func _cornell(doc: PageDoc) -> void:
	var y := Synth.new(5)
	var rule := Templates.rule("cornell", doc.size)
	_lines(doc, y, Vector2(rule.left + 20, rule.first + 22), rule.step, 52.0, {"tool": 0, "width": 4.5, "color": DARK}, ["값을 줄여서 칸 번호로 쓴다", "같은 칸에 모이면 충돌", "", "사슬로 잇거나 옆 칸으로", "꽉 차면 느려진다"])
	_lines(doc, y, Vector2(130, rule.first + 22), rule.step * 3, 48.0, {"tool": 0, "width": 4.5, "color": RED}, ["충돌", "해결"])


static func _grid(doc: PageDoc) -> void:
	var y := Synth.new(8)
	_lines(doc, y, Vector2(260, 320), 100, 54.0, {"tool": 1, "width": 6.5, "color": DARK}, ["높이가 다르면", "한 바퀴 돌린다"])
	_shape(doc, y, {"kind": "poly", "points": [[300, 700], [900, 700], [900, 1100], [300, 1100]]}, {"tool": 0, "width": 7.0, "color": BLUE})


static func _seminar(doc: PageDoc) -> void:
	var y := Synth.new(21)
	var rule := Templates.rule("seminar", doc.size)
	_lines(doc, y, Vector2(rule.left + 20, rule.first + 22), rule.step, 52.0, {"tool": 1, "width": 6.5, "color": DARK}, ["주제를 먼저 말한다", "그림은 세 장까지"])

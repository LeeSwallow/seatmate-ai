extends "../../core/minigame.gd"
## 참고문헌 정리. 뒤섞인 줄을 끌어서 학위논문 양식대로 놓는다.
## 국내 문헌을 먼저 저자 가나다순으로, 국외 문헌은 그 뒤에 성의 ABC순으로 놓는다. 그냥 글자 차례로 늘어놓으면 영문이 앞에 와서 틀린다.
## 보통부터는 같은 사람의 글(이른 해 먼저), 어려움에서는 같은 해의 글(제목 가나다순)이 섞인다.
## 틀린 줄을 세지 않고 "몇 개만 옮기면 되는지"를 알려 준다. 가장 적게 옮기는 수라서 거의 다 맞았으면 하나라고 나온다.

const LEFT := 300.0
const WIDE := 606.0
const TOP := 78.0
const ROW := 62.0 # 줄 사이
const TALL := 54.0
const DONE := Rect2(478, 652, 250, 48)
const NOTE := Rect2(956, 150, 232, 262)
const COUNT := [[5, 6], [6, 7], [7, 8]] # 난이도별, 장별 줄 수
## 그 가운데 국외 문헌. 보통에서 같은 사람을 섞으려면 국내 문헌이 넉 줄, 어려움에서 같은 해까지 섞으려면 여섯 줄은 있어야 한다
const ABROAD := [[2, 2], [2, 2], [1, 2]]
## 쪽지에 적는 규칙. 쉬움은 둘, 보통은 셋, 어려움은 넷을 보여 준다
const RULES := ["1. 국내 문헌 가나다순", "2. 국외 문헌은 뒤에 ABC순", "3. 같은 사람은 이른 해 먼저", "4. 같은 해면 제목 가나다순"]
const NOTE_PX := 26
## 단추 글. 하린에게 건네는 말이라 반말로 쓰고, 맞은 뒤에도 존댓말로 바꾸지 않는다
const LABELS := {check = "다 됐어", right = "맞았어"}

var sheets := 2
var sheet := 0
var cards: Array = [] # 놓인 차례대로 {name, year, title, rest, abroad, y, mark}
var tries := 0
var points: Array = []
var at := -1 # 고른 줄. cards.size()면 '다 됐어'
var grabbed := -1 # 끌고 있는 줄
var by_key := false
var pull := Vector2.ZERO
var state := &"play" # play, right(맞아서 넘어가는 중)
var wait := 0.0
var _words: Dictionary = {}
var _front := Control.new()
var _talked := false
var _told_abroad := false # 국외 문헌이 앞에 있다고 한 번 알려 줬다
var _plan: Array = []


func _begin() -> void:
	_words = JSON.parse_string(FileAccess.get_file_as_string((get_script() as Script).resource_path.get_base_dir().path_join("words.json")))
	add_child(picture("bg_papers", Vector2.ZERO, SIZE))
	_front.size = SIZE
	_front.draw.connect(_draw_front)
	add_child(_front)
	_deal()
	say("start")


## 새 종이 한 장
func _deal() -> void:
	var count: int = COUNT[level - 1][sheet]
	var far: int = ABROAD[level - 1][sheet]
	var near := count - far
	var people: Array = rng.some(_words.families, near).map(func(f: String) -> String: return f + rng.pick(_words.givens))
	var titles := rng.some(_words.titles, near)
	cards = []
	for i in near:
		cards.append({name = people[i], year = 2008 + rng.below(18), title = titles[i], mark = false, abroad = false})
	if level >= 2: # 같은 사람이 쓴 것
		cards[1].name = cards[0].name
		while cards[1].year == cards[0].year:
			cards[1].year = 2008 + rng.below(18)
		var twin := cards[3].name as String
		while twin == cards[3].name: # 성이 같은 다른 사람
			twin = cards[3].name.left(1) + rng.pick(_words.givens)
		cards[2].name = twin
	if level == 3: # 같은 해에 쓴 것까지
		cards[4].name = cards[5].name
		cards[4].year = cards[5].year
	for c: Dictionary in cards:
		c.rest = _where(_words.journals)
	var abroad: Dictionary = _words.abroad
	var authors := rng.some(abroad.families, far)
	var heads := rng.some(abroad.titles, far)
	for i in far:
		cards.append({name = "%s, %s" % [authors[i], rng.pick(abroad.initials)], year = 2008 + rng.below(18), title = heads[i], mark = false, abroad = true, rest = _where(abroad.journals)})
	var right := sorted(cards)
	while true: # 이미 맞은 차례나, 한 줄만 옮기면 끝나는 차례로는 시작하지 않는다
		cards = rng.shuffled(cards)
		if misplaced(cards, right).size() >= mini(3, count - 2):
			break
	for i in cards.size():
		cards[i].y = _y(i)
	tries = 0
	at = -1
	grabbed = -1
	state = &"play"
	_plan = []
	progress(sheet, sheets, "%d줄" % count)


## 학술지 이름, 권(호), 쪽
func _where(journals: Array) -> String:
	return "%s, %d(%d), %d–%d" % [rng.pick(journals), 1 + rng.below(30), 1 + rng.below(4), 10 + rng.below(80), 95 + rng.below(40)]


## 맞는 차례: 국내 문헌 먼저, 그 안에서 저자, 연도, 제목 차례
static func sorted(list: Array) -> Array:
	var out := list.duplicate()
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if a.get("abroad", false) != b.get("abroad", false):
			return not a.get("abroad", false)
		if a.name != b.name:
			return a.name < b.name
		return a.year < b.year if a.year != b.year else a.title < b.title)
	return out


## 국외 문헌이 국내 문헌보다 앞에 놓인 데가 있는지
static func abroad_first(list: Array) -> bool:
	var seen := false
	for c: Dictionary in list:
		if c.get("abroad", false):
			seen = true
		elif seen:
			return true
	return false


## 가장 적게 옮겨서 맞추려면 어느 줄을 옮겨야 하는지(가장 긴 오름차순을 남긴다)
static func misplaced(list: Array, right: Array) -> Array:
	var order := list.map(func(c: Dictionary) -> int: return right.find(c))
	var best: Array = []
	for i in order.size():
		var longest: Array = []
		for j in i:
			if order[j] < order[i] and best[j].size() > longest.size():
				longest = best[j]
		best.append(longest + [i])
	var keep: Array = []
	for b: Array in best:
		if b.size() > keep.size():
			keep = b
	return range(order.size()).filter(func(i: int) -> bool: return i not in keep)


func _y(i: int) -> float:
	return TOP + i * ROW


func _tick(dt: float) -> void:
	wait = maxf(0.0, wait - dt)
	for i in cards.size():
		if i != grabbed or by_key:
			cards[i].y = lerpf(cards[i].y, _y(i), minf(1.0, dt * 16.0))
	if state == &"right" and wait <= 0.0:
		sheet += 1
		if sheet >= sheets:
			_end()
			return
		_deal()
		say("next")
	if not _talked and time > 14.0 and state == &"play":
		_talked = true
		say("titles")
	_front.queue_redraw()


func check() -> void:
	if state != &"play" or grabbed >= 0:
		return
	tries += 1
	var wrong := misplaced(cards, sorted(cards))
	for i in cards.size():
		cards[i].mark = i in wrong
	if wrong.is_empty():
		points.append([100, 78, 60, 45][mini(tries, 4) - 1])
		state = &"right"
		wait = 1.6
		sound("good")
		say("right")
		progress(sheet + 1, sheets)
	else:
		sound("soft")
		if abroad_first(cards) and not _told_abroad: # 가장 흔한 실수라 처음 한 번은 규칙을 짚어 준다
			_told_abroad = true
			say("abroad")
		else:
			say("one" if wrong.size() == 1 else "some", {n = wrong.size()})


func _end() -> void:
	var sum := 0
	for p: int in points:
		sum += p
	var first := points.count(100)
	finish(roundi(sum / float(points.size())), "두 장 모두 한 번에 맞춤" if first == sheets else "참고문헌 %d장을 정리함" % sheets, {sheets = sheets, first = first})


func move(from: int, to: int) -> void:
	to = clampi(to, 0, cards.size() - 1)
	if from != to:
		var c: Dictionary = cards.pop_at(from)
		cards.insert(to, c)
		c.mark = false
		sound("tick", 1.1)
	if grabbed == from:
		grabbed = to
	at = to


# ---------- 입력 ----------
func _row_at(p: Vector2) -> int:
	if p.x < LEFT - 20 or p.x > LEFT + WIDE + 20:
		return -1
	var i := floori((p.y - TOP + (ROW - TALL) / 2.0) / ROW)
	return i if i >= 0 and i < cards.size() else -1


func _pointer(what: StringName, p: Vector2, _press: float, _eraser: bool) -> void:
	if state != &"play":
		return
	by_key = false
	match what:
		&"hover":
			at = cards.size() if DONE.has_point(p) else _row_at(p)
		&"down":
			grabbed = -1
			if DONE.has_point(p):
				check()
				return
			at = _row_at(p)
			if at >= 0:
				grabbed = at
				pull = Vector2(0, cards[at].y - p.y)
				sound("paper", 1.1)
		&"move":
			if grabbed >= 0:
				cards[grabbed].y = clampf(p.y + pull.y, TOP - 24.0, _y(cards.size() - 1) + 24.0)
				move(grabbed, roundi((cards[grabbed].y - TOP) / ROW))
		&"up":
			if grabbed >= 0:
				sound("paper", 0.9)
			grabbed = -1


func _key(name: StringName) -> void:
	if state != &"play":
		return
	if grabbed >= 0 and not by_key:
		return
	by_key = true
	match name:
		&"up", &"down", &"left", &"right":
			var step := -1 if name in [&"up", &"left"] else 1
			if grabbed >= 0:
				move(grabbed, grabbed + step)
			else:
				at = clampi(at + step, 0, cards.size()) if at >= 0 else 0
		&"act":
			if at == cards.size() and grabbed < 0:
				check()
			elif at >= 0:
				grabbed = -1 if grabbed >= 0 else at
				sound("paper", 0.9 if grabbed < 0 else 1.1)
		&"back":
			grabbed = -1
		&"next":
			if grabbed < 0:
				at = cards.size()


# ---------- 그리기 ----------
func _draw_front() -> void:
	_front.draw_string(font(680), Vector2(LEFT + 6, 56), "참고문헌", HORIZONTAL_ALIGNMENT_LEFT, -1, 24, INK)
	_draw_note()
	for i in cards.size():
		if i != grabbed:
			_draw_card(i)
	if grabbed >= 0:
		_draw_card(grabbed)
	var on := at == cards.size()
	if state == &"play":
		_box(DONE, Color("#0f55b8") if on else Color("#1667d9"), 12, Color("#0a2f66") if on and by_key else Color.TRANSPARENT)
		_center(LABELS.check, DONE, 20, Color.WHITE)
	else: # 맞았다. 같은 자리의 단추가 초록으로 바뀌고 표시가 붙는다
		_box(DONE, Color("#13694c"), 12)
		_center(LABELS.right, DONE, 20, Color.WHITE, true)


func _draw_card(i: int) -> void:
	var c: Dictionary = cards[i]
	var up := i == grabbed
	var r := Rect2(LEFT + (6 if up else 0), c.y, WIDE, TALL)
	var back := Color("#fff4d9") if c.mark else Color("#ffffff")
	if state == &"right":
		back = Color("#e6f5ec")
	if up:
		_box(Rect2(r.position + Vector2(2, 7), r.size), Color(0.1, 0.12, 0.2, 0.16), 10)
	_box(r, back, 10, Color("#1667d9") if up or (i == at and by_key) else Color("#d0852a") if c.mark else Color("#c3c9d6") if i == at else Color("#dde1ea"), 2 if up or c.mark or (i == at and by_key) else 1)
	for k in 6: # 잡는 곳
		_front.draw_circle(r.position + Vector2(16 + (k % 2) * 7, 19 + floori(k / 2.0) * 8), 1.8, Color("#8a93a6"), true, -1.0, true)
	var x := r.position.x + 40.0
	var name_wide := font(620).get_string_size("%s (%d)" % [c.name, c.year], HORIZONTAL_ALIGNMENT_LEFT, -1, 19).x
	_front.draw_string(font(620), Vector2(x, r.position.y + 25), "%s (%d)" % [c.name, c.year], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, INK)
	_front.draw_string(font(450), Vector2(x + name_wide + 12, r.position.y + 25), c.title, HORIZONTAL_ALIGNMENT_LEFT, WIDE - name_wide - 70, 19, INK)
	_front.draw_string(font(450), Vector2(x, r.position.y + 45), c.rest, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#5b6476"))


## 규칙을 적은 쪽지. 외우지 않아도 되게 늘 보인다
func _draw_note() -> void:
	_front.draw_set_transform(NOTE.position, 0.035)
	_front.draw_rect(Rect2(Vector2(4, 6), NOTE.size), Color(0.15, 0.08, 0.02, 0.2))
	_front.draw_rect(Rect2(Vector2.ZERO, NOTE.size), Color("#ffeb9c"))
	var y := 44.0
	_front.draw_string(hand(), Vector2(18, y), "놓는 순서", HORIZONTAL_ALIGNMENT_LEFT, -1, 33, INK)
	y += 6.0
	for t: String in rules():
		y += 42.0
		_front.draw_string(hand(), Vector2(18, y), t, HORIZONTAL_ALIGNMENT_LEFT, -1, NOTE_PX, INK)
	_front.draw_set_transform(Vector2.ZERO)


## 이 난이도에서 쪽지에 적는 규칙
func rules() -> Array:
	return RULES.slice(0, clampi(level, 1, 3) + 1)


func _box(r: Rect2, fill: Color, radius: int, edge := Color.TRANSPARENT, wide := 2) -> void:
	var b := StyleBoxFlat.new()
	b.bg_color = fill
	b.set_corner_radius_all(radius)
	if edge.a > 0.0:
		b.border_color = edge
		b.set_border_width_all(wide)
	_front.draw_style_box(b, r)


## 글을 가운데에 쓴다. check면 앞에 맞았다는 표시를 붙이고 둘을 함께 가운데에 놓는다
func _center(text: String, r: Rect2, px: int, color: Color, check := false) -> void:
	var f := font(620)
	var mark := 18.0 if check else 0.0
	var gap := 8.0 if check else 0.0
	var wide := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	var x := r.get_center().x - (mark + gap + wide) / 2.0
	var y := r.get_center().y
	if check:
		_front.draw_polyline(PackedVector2Array([Vector2(x, y), Vector2(x + 6, y + 6), Vector2(x + mark, y - 7)]), color, 3.0, true)
	_front.draw_string(f, Vector2(x + mark + gap, y + (f.get_ascent(px) - f.get_descent(px)) / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


# ---------- 혼자 놀기 ----------
func _demo(dt: float) -> void:
	if state != &"play" or wait > 0.0:
		return
	if grabbed >= 0: # 끌어서 옮기는 중
		var goal: float = _plan[0]
		var y := move_toward(ghost.y, goal, dt * 420.0)
		touch(&"move", Vector2(ghost.x, y))
		if absf(y - goal) < 1.0:
			touch(&"up", ghost)
			wait = 0.35
		return
	var right := sorted(cards)
	var wrong := misplaced(cards, right)
	if wrong.is_empty():
		touch(&"down", DONE.get_center())
		touch(&"up", ghost)
		return
	var i: int = wrong[0]
	# 그 줄을 뺀 나머지 사이에서 들어갈 자리를 찾는다
	var rest := cards.duplicate()
	var c: Dictionary = rest.pop_at(i)
	var to := 0
	while to < rest.size() and right.find(rest[to]) < right.find(c):
		to += 1
	for k in rest.size(): # 아직 제자리가 아닌 줄 때문에 어긋나지 않게, 가장 가까운 앞줄 뒤에 놓는다
		if right.find(rest[k]) < right.find(c) and k not in wrong:
			to = maxi(to, k + 1)
	touch(&"down", Vector2(600, _y(i) + TALL / 2.0))
	_plan = [_y(to) + TALL / 2.0]

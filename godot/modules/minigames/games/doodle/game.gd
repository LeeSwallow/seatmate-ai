extends "../../core/minigame.gd"
## 낙서 맞히기. 사용자가 그리고 하린이 맞힌다. 못 그려도 재미있어야 하므로 그림 솜씨에 점수를 매기지 않는다.
## 하린은 그리는 중에 세 번까지 헛짚고, '다 그렸어'를 누르면 떠오른 것 셋을 다 말해 본다.

const Matcher := preload("matcher.gd")

## 오른쪽 장은 x 603~1001, y 아래 끝 639이고, 스프링 고리가 x 619까지 나와 있다(art/bg_notebook.png를 잰 값).
## 단추는 고리와 장의 오른쪽 끝, 아래 끝에서 똑같이 15씩 떨어뜨리고, 그리는 곳은 고리와 단추에 닿지 않게 둔다.
const RING := 619.0
const PAPER := Rect2(626, 106, 368, 462) # 그리는 곳(오른쪽 장)
const LEFT := Rect2(206, 106, 376, 520) # 왼쪽 장
const UNDO := Rect2(634, 578, 110, 46)
const DONE := Rect2(854, 578, 132, 46)
## 단추 글. 하린에게 건네는 말은 반말("다 그렸어"), 도구는 "-기"로 쓰고 존댓말은 섞지 않는다.
## 빈 종이의 안내는 하린의 공책에 하린의 글씨로 적힌 말이라 이것도 반말이다.
const LABELS := {undo = "되돌리기", done = "다 그렸어", hint = "여기에 그려 봐"}
const SURE := 0.11 # 이보다 가까우면 자신 있게 말한다
const MAYBE := 0.16 # 이보다 멀면 그리는 중에는 아무 말도 하지 않는다

var rounds := 4
var round_at := 0
var matcher := Matcher.new()
var pool: Array = [] # 하린이 떠올릴 수 있는 것
var words: Array = [] # 이번에 그릴 것
var strokes: Array = [] # [{line: PackedVector2Array, press: PackedFloat32Array}]
var pen := {} # 지금 긋는 획
var guesses: Array = [] # 헛짚은 이름
var past: Array = [] # 그린 것들 {word, strokes, hit}
var points: Array = []
var state := &"draw" # draw, think, shown
var wait := 0.0
var quiet := 0.0 # 마지막으로 획을 그은 뒤 지난 초
var over_button := 0
var cursor := PAPER.get_center()
var show_cursor := false
var _held := {}
var _queue: Array = [] # 견줄 차례를 기다리는 낱말. 한 프레임에 몇 개씩만 본다
var _mine := {}
var _ranked: Array = []
var _final := false
var _stale := true # 그림이 바뀌어 다시 봐야 한다
var _since := 9.0 # 마지막으로 말한 뒤 지난 초
var _ink := Control.new()
var _front := Control.new()
var _path: Array = []


func _begin() -> void:
	rounds = [4, 5, 5][level - 1]
	matcher.open((get_script() as Script).resource_path.get_base_dir().path_join("shapes.json"))
	pool = matcher.words.filter(func(w: Dictionary) -> bool: return w.group <= level + (1 if level == 2 else 0))
	if level == 1:
		pool = matcher.words.filter(func(w: Dictionary) -> bool: return w.group == 1)
	words = rng.some(pool.filter(func(w: Dictionary) -> bool: return level == 1 or w.group >= 2 or rng.chance(0.3)), rounds)
	add_child(picture("bg_notebook", Vector2.ZERO, SIZE))
	for c: Control in [_ink, _front]:
		c.size = SIZE
		add_child(c)
	_ink.draw.connect(_draw_ink)
	_front.draw.connect(_draw_front)
	progress(0, rounds)
	say("start")


func word() -> Dictionary:
	return words[mini(round_at, words.size() - 1)]


func _tick(dt: float) -> void:
	wait = maxf(0.0, wait - dt)
	quiet += dt
	_since += dt
	_walk(dt)
	match state:
		&"draw":
			if not _queue.is_empty():
				_look_some(6)
			elif _stale and pen.is_empty() and quiet > 0.55 and strokes and _since > 1.7:
				_look(false)
		&"think":
			if not _queue.is_empty():
				_look_some(6)
			elif wait <= 0.0:
				_conclude()
		&"shown":
			if wait <= 0.0:
				_next()
	_front.queue_redraw()


# ---------- 하린이 보는 법 ----------
func _look(last: bool) -> void:
	_final = last
	_stale = false
	_mine = Matcher.dots(strokes.map(func(s: Dictionary) -> PackedVector2Array: return s.line))
	_queue = pool.duplicate()
	_ranked = []
	if _mine.is_empty():
		_queue = []


func _look_some(n: int) -> void:
	for i in mini(n, _queue.size()):
		var w: Dictionary = _queue.pop_back()
		_ranked.append({word = w, far = Matcher.distance(_mine, w)})
	if _queue.is_empty():
		_ranked.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.far < b.far)
		if not _final:
			_wonder()


## 그리는 중에 떠오른 것. 아직 획이 적으면 확실할 때만 말한다
func _wonder() -> void:
	if state != &"draw" or not pen.is_empty() or _ranked.is_empty():
		return
	var top: Dictionary = _ranked[0]
	if top.word == word() and top.far < SURE:
		_hit(100, "right")
	elif top.far < MAYBE and guesses.size() < 3 and top.word != word() and top.word.name not in guesses:
		guesses.append(top.word.name)
		_since = 0.0
		sound("pencil")
		say("guess", {guess = top.word.name})


func done() -> void:
	if state != &"draw":
		return
	if strokes.is_empty():
		say("empty")
		return
	pen = {}
	state = &"think"
	wait = 0.7
	_look(true)


func _conclude() -> void:
	var names := _ranked.slice(0, 3).map(func(r: Dictionary) -> Dictionary: return r.word)
	var other: Dictionary = names[0] if names and names[0] != word() else {name = guesses.back() if guesses else "양말"}
	if names and names[0] == word():
		_hit(90, "right")
	elif word() in names:
		_hit(75, "late", other.name)
	else:
		past.append(_keep(false))
		points.append(30)
		state = &"shown"
		wait = 2.6
		sound("soft")
		say("lost", {word = word().name, guess = other.name})
		progress(round_at + 1, rounds)


func _hit(score: int, group: String, guess := "") -> void:
	past.append(_keep(true))
	points.append(score)
	state = &"shown"
	wait = 2.0
	sound("good")
	say(group, {word = word().name, guess = guess})
	progress(round_at + 1, rounds)


func _next() -> void:
	round_at += 1
	if round_at >= rounds:
		var sum := 0
		for p: int in points:
			sum += p
		var got := past.filter(func(p: Dictionary) -> bool: return p.hit).size()
		finish(roundi(sum / float(rounds)), "하린이 %d개 가운데 %d개 맞힘" % [rounds, got], {hits = got, doodle = _best()})
		return
	strokes = []
	pen = {}
	guesses = []
	_queue = []
	_stale = true
	_since = 9.0
	state = &"draw"
	_path = []
	_ink.queue_redraw()


## 달력에 남길 한 장. 획이 가장 많은 것을 고르고, 점을 줄여 작게 만든다
func _best() -> Dictionary:
	var best := {}
	for p: Dictionary in past:
		if best.is_empty() or p.strokes.size() > best.strokes.size():
			best = p
	return {word = best.word, strokes = best.strokes} if best else {}


## 0~100의 정수로 줄인다. 획마다 점 60개까지
func _keep(hit: bool) -> Dictionary:
	var out := []
	for s: Dictionary in strokes.slice(0, 40):
		var line: PackedVector2Array = s.line
		var every := maxi(1, ceili(line.size() / 60.0))
		var small := []
		for i in line.size():
			if i % every == 0 or i == line.size() - 1:
				var p := ((line[i] - PAPER.position) * 100.0 / PAPER.size.y).round()
				small.append_array([int(p.x), int(p.y)])
		out.append(small)
	return {word = word().name, strokes = out, hit = hit}


# ---------- 긋기 ----------
func _start(at: Vector2, press: float) -> void:
	pen = {line = PackedVector2Array([at]), press = PackedFloat32Array([press])}
	strokes.append(pen)
	quiet = 0.0
	_stale = true
	_queue = []
	_ink.queue_redraw()


func _go(at: Vector2, press: float) -> void:
	at = at.clamp(PAPER.position, PAPER.end)
	var line: PackedVector2Array = pen.line
	var last := line[line.size() - 1]
	if last.distance_to(at) < 2.0:
		return
	pen.line.append(last.lerp(at, 0.8)) # 손떨림을 조금 줄인다
	pen.press.append(lerpf(pen.press[pen.press.size() - 1], press, 0.5))
	quiet = 0.0
	if line.size() % 9 == 0:
		sound("pencil", 0.95 + 0.1 * press)
	_ink.queue_redraw()


func undo() -> void:
	if state == &"draw" and strokes:
		strokes.pop_back()
		pen = {}
		quiet = 0.0
		_stale = true
		sound("tick")
		_ink.queue_redraw()


func erase(at: Vector2) -> void:
	for s: Dictionary in strokes.duplicate():
		for p: Vector2 in s.line:
			if p.distance_to(at) < 13.0:
				strokes.erase(s)
				_stale = true
				quiet = 0.0
				_ink.queue_redraw()
				break


func _pointer(what: StringName, at: Vector2, press: float, eraser: bool) -> void:
	show_cursor = false
	over_button = 1 if UNDO.has_point(at) else 2 if DONE.has_point(at) else 0
	if state != &"draw":
		return
	if what == &"down" and over_button == 1:
		undo()
	elif what == &"down" and over_button == 2:
		done()
	elif eraser and what in [&"down", &"move"]:
		erase(at)
	elif what == &"down" and PAPER.grow(6).has_point(at):
		_start(at.clamp(PAPER.position, PAPER.end), press)
	elif what == &"move" and pen:
		_go(at, press)
	elif what == &"up":
		pen = {}


# 키보드로도 그릴 수 있다. 누르고 있는 동안 펜이 움직인다
func _key(name: StringName) -> void:
	show_cursor = true
	match name:
		&"act":
			if state == &"draw":
				if pen:
					pen = {}
				else:
					_start(cursor, 0.5)
		&"back": undo()
		&"next": done()
		_: _held[name] = true


func _key_up(name: StringName) -> void:
	_held.erase(name)


func _walk(dt: float) -> void:
	var way := Vector2(float(_held.has(&"right")) - float(_held.has(&"left")), float(_held.has(&"down")) - float(_held.has(&"up")))
	if way == Vector2.ZERO:
		return
	cursor = (cursor + way.normalized() * 190.0 * dt).clamp(PAPER.position, PAPER.end)
	if pen and state == &"draw":
		_go(cursor, 0.5)


# ---------- 그리기 ----------
static func ink_on(node: CanvasItem, line: PackedVector2Array, press: PackedFloat32Array, wide: float, color := INK) -> void:
	if line.size() == 1:
		node.draw_circle(line[0], wide * 0.75, color, true, -1.0, true)
	for i in range(1, line.size()):
		var w := wide * lerpf(0.45, 1.55, press[i] if i < press.size() else 0.5)
		node.draw_line(line[i - 1], line[i], color, w, true)
		node.draw_circle(line[i], w / 2.0, color)


func _draw_ink() -> void:
	for s: Dictionary in strokes:
		ink_on(_ink, s.line, s.press, 4.2)


func _draw_front() -> void:
	var gray := Color("#667085")
	_front.draw_string(font(600), Vector2(LEFT.position.x + 18, 140), "그릴 것", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, gray)
	_front.draw_string(hand(), Vector2(LEFT.position.x + 16, 206), word().name, HORIZONTAL_ALIGNMENT_LEFT, LEFT.size.x - 30, 66, INK)
	var y := 262.0
	if guesses:
		_front.draw_string(font(600), Vector2(LEFT.position.x + 18, y), "하린의 생각", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, gray)
	for g: String in guesses:
		y += 42.0
		_front.draw_string(hand(), Vector2(LEFT.position.x + 20, y), g + "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 38, Color("#6f3d2b"))
		var wide := hand().get_string_size(g + "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x
		_front.draw_line(Vector2(LEFT.position.x + 16, y - 9), Vector2(LEFT.position.x + 26 + wide, y - 13), Color("#c0392b"), 2.5, true)
	for i in past.size(): # 지금까지 그린 것
		_small(Rect2(LEFT.position.x + 14 + i * 71, 542, 66, 80), past[i])
	if strokes.is_empty() and state == &"draw":
		_front.draw_string(hand(), Vector2(PAPER.position.x, PAPER.get_center().y), LABELS.hint, HORIZONTAL_ALIGNMENT_CENTER, PAPER.size.x, 32, Color(gray, 0.75))
	_button(UNDO, LABELS.undo, false, over_button == 1, strokes.is_empty() or state != &"draw")
	_button(DONE, LABELS.done, true, over_button == 2, state != &"draw")
	if show_cursor:
		_front.draw_circle(cursor, 7.0 if pen else 10.0, Color("#1667d9"), pen.size() > 0, -1.0 if pen else 2.5, true)


func _small(r: Rect2, p: Dictionary) -> void:
	var b := StyleBoxFlat.new()
	b.bg_color = Color(1, 1, 1, 0.75)
	b.border_color = Color("#13694c") if p.hit else Color("#c3c9d6")
	b.set_border_width_all(2)
	b.set_corner_radius_all(8)
	_front.draw_style_box(b, r)
	var k := minf(r.size.x / (PAPER.size.x * 100.0 / PAPER.size.y), r.size.y / 100.0) * 0.9 # _keep이 높이를 100으로 줄였다
	for s: Array in p.strokes:
		var line := PackedVector2Array()
		for i in range(0, s.size(), 2):
			line.append(r.position + Vector2(4, 4) + Vector2(s[i], s[i + 1]) * k)
		if line.size() > 1:
			_front.draw_polyline(line, INK, 1.4, true)


func _button(r: Rect2, text: String, main: bool, hover: bool, off: bool) -> void:
	var b := StyleBoxFlat.new()
	b.bg_color = (Color("#0f55b8") if hover else Color("#1667d9")) if main else (Color("#d9e0ec") if hover else Color("#e8ecf3"))
	b.set_corner_radius_all(12)
	if off:
		b.bg_color.a = 0.45
	_front.draw_style_box(b, r)
	var f := font(600)
	var ink := Color.WHITE if main else INK
	_front.draw_string(f, Vector2(r.position.x, r.get_center().y + (f.get_ascent(18) - f.get_descent(18)) / 2.0), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, 18, Color(ink, 0.55 if off and not main else 1.0))


# ---------- 혼자 놀기 ----------
## 본보기를 손으로 그린 듯 조금 흔들어 따라 그린다
func _demo(dt: float) -> void:
	if state != &"draw":
		_path = []
		return
	if _path.is_empty() and strokes.is_empty():
		var turn := rng.between(-0.09, 0.09)
		var big := rng.between(2.6, 3.2)
		for s: PackedVector2Array in word().strokes[rng.below(word().strokes.size())]:
			var line := PackedVector2Array()
			for p in s:
				line.append((PAPER.get_center() + (p - Vector2(50, 50)).rotated(turn) * big + Vector2(rng.between(-3, 3), rng.between(-3, 3))).clamp(PAPER.position, PAPER.end))
			_path.append(line)
	if _path.is_empty():
		if quiet > 2.2:
			touch(&"down", DONE.get_center())
			touch(&"up", ghost)
		return
	var walk := 620.0 * dt
	while walk > 0.0 and _path and state == &"draw":
		var line: PackedVector2Array = _path[0]
		if pen.is_empty():
			touch(&"down", line[0])
		if line.size() < 2:
			touch(&"up", ghost)
			_path.pop_front()
			return
		var far := ghost.distance_to(line[1])
		if far <= walk:
			walk -= maxf(far, 0.5)
			touch(&"move", line[1])
			line.remove_at(0)
			_path[0] = line
		else:
			touch(&"move", ghost.move_toward(line[1], walk))
			walk = 0.0

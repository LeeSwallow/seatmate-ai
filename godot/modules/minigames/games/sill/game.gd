extends "../../core/minigame.gd"
## 창가 기억하기. 물건을 봐 두고, 커튼이 닫힌 사이에 달라진 자리를 찾는다.
## 달라지는 방법: 바꿔치기(다른 물건), 자리 바꾸기, 빼기, 더하기. 어려울수록 닮은 물건으로 바꾼다.

const SILL := 573.0 # 물건이 놓이는 높이
const EDGE := Vector2(112, 1088) # 물건을 놓는 양 끝
const READY := Rect2(500, 646, 200, 50)
const LOOK: Array[float] = [9.0, 8.0, 8.0] # 봐 둘 수 있는 시간(초)
const NEAR := {"mug_blue": "mug_coral", "mug_coral": "mug_blue", "books_a": "books_b", "books_b": "books_a", "can_red": "can_green", "can_green": "can_red", "cat_white": "cat_black", "cat_black": "cat_white",
	"cactus_flower": "cactus_plain", "cactus_plain": "cactus_flower", "tumbler_mint": "tumbler_navy", "tumbler_navy": "tumbler_mint"}
const THINGS: Array[String] = ["mug_blue", "mug_coral", "books_a", "books_b", "pencils", "clock", "candy", "can_red", "can_green", "note", "headphones", "calculator", "globe", "camera", "cat_white", "cat_black", "cactus_flower", "cactus_plain", "tumbler_mint", "tumbler_navy"]

var rounds := 4
var round_at := 0
var slots: Array = [] # 자리마다 물건 이름. ""는 빈 자리
var before: Array = []
var changed: Array = [] # 달라진 자리
var found: Array = []
var misses := 0
var points: Array = []
var at := -1
var by_key := false
var state := &"look" # look, closing, swap, opening, find, tell, wrap, reveal
var wait := 0.0
var curtain := 0.0 # 0 열림, 1 닫힘
var _things := Node2D.new()
var _nodes: Array = []
var _cloth: Array[TextureRect] = []
var _sky := Control.new()
var _front := Control.new()
var _k := 1.0
var _dots: Array = []
var _shown := false


func _begin() -> void:
	_sky.size = SIZE
	_sky.draw.connect(_draw_sky)
	add_child(_sky)
	add_child(picture("bg_sill", Vector2.ZERO, SIZE))
	add_child(_things)
	for side in 2:
		var c := TextureRect.new()
		c.texture = art.get("curtain")
		c.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		c.stretch_mode = TextureRect.STRETCH_SCALE
		c.flip_h = side == 1
		add_child(c)
		_cloth.append(c)
	_front.size = SIZE
	_front.draw.connect(_draw_front)
	add_child(_front)
	for i in 90:
		_dots.append(Vector3(rng.unit(), rng.unit(), rng.between(0.6, 1.4)))
	_lay()
	_hang_curtain()
	say("start")


# ---------- 문제 ----------
func _lay() -> void:
	var count: int = [5, 7, 8][level - 1]
	slots = _fresh(count - 1)
	slots.insert(rng.below(count), "professor")
	if level == 1: # 한 자리는 비워 둔다. 더하기가 나올 수 있게
		slots.append("")
	found = []
	changed = []
	misses = 0
	at = -1
	state = &"look"
	wait = LOOK[level - 1]
	_show()
	progress(round_at, rounds)


## 겹치지 않는 물건들. 쉬울 때는 닮은 것을 함께 놓지 않는다
func _fresh(n: int) -> Array:
	var out: Array = []
	for t: String in rng.shuffled(THINGS):
		if out.size() < n and not (level < 3 and NEAR.get(t, "") in out):
			out.append(t)
	return out



func _change() -> void:
	before = slots.duplicate()
	for i in 2 if level == 3 else 1:
		_change_one()
	_show()


func _change_one() -> void:
	var free := range(slots.size()).filter(func(i: int) -> bool: return slots[i] not in ["", "professor"] and i not in changed)
	var gaps := range(slots.size()).filter(func(i: int) -> bool: return slots[i] == "" and i not in changed)
	var spare := THINGS.filter(func(t: String) -> bool: return t not in slots and t not in before)
	var way: String = rng.pick(["other", "other", "gone", "add"] if level == 1 else ["other", "near", "gone"] if level == 2 else ["near", "near", "other", "gone"])
	if way == "add" and gaps:
		var g: int = rng.pick(gaps)
		slots[g] = rng.pick(spare)
		changed.append(g)
		return
	var i: int = rng.pick(free)
	var near: String = NEAR.get(slots[i], "")
	if way == "gone":
		slots[i] = ""
	elif way == "near" and near != "" and near not in slots:
		slots[i] = near
	else:
		slots[i] = rng.pick(spare)
	changed.append(i)


# ---------- 놓기 ----------
func _x(i: int) -> float:
	var wide := (EDGE.y - EDGE.x) / slots.size()
	return EDGE.x + wide * (i + 0.5)


func _show() -> void:
	for n: Node in _nodes:
		n.queue_free()
	_nodes = []
	_k = [1.12, 0.94, 0.86][level - 1]
	for i in slots.size():
		if slots[i] == "":
			_nodes.append(Node2D.new())
			_things.add_child(_nodes[i])
			continue
		var node := stand(slots[i], Vector2(_x(i), SILL), _k * (1.12 if slots[i] == "professor" else 1.0))
		_nodes.append(node)
		_things.add_child(node)


func _slot_rect(i: int) -> Rect2:
	var wide := (EDGE.y - EDGE.x) / slots.size()
	return Rect2(_x(i) - wide / 2.0, SILL - 236.0 * _k, wide, 250.0 * _k)


func _hang_curtain() -> void:
	var open := smoothstep(0.0, 1.0, curtain)
	for side in 2:
		var wide := lerpf(86.0, 606.0, open) # 주름은 접힐수록 촘촘해진다
		_cloth[side].size = Vector2(wide, 610)
		_cloth[side].position = Vector2(0.0 if side == 0 else SIZE.x - wide, 22)


# ---------- 흐름 ----------
func _tick(dt: float) -> void:
	wait = maxf(0.0, wait - dt)
	match state:
		&"look":
			if wait <= 0.0:
				close()
		&"closing":
			curtain = minf(1.0, curtain + dt * 1.7)
			if curtain >= 1.0:
				state = &"swap"
				wait = 1.7
				_change()
				say("closed")
		&"swap":
			if wait <= 0.0:
				state = &"opening"
				sound("curtain", 1.1)
		&"opening":
			curtain = maxf(0.0, curtain - dt * 1.7)
			if curtain <= 0.0:
				state = &"find"
				say("open-two" if changed.size() > 1 else "open")
		&"tell":
			if wait <= 0.0:
				_next()
		&"wrap": # 다음 문제는 커튼 뒤에서 새로 놓는다
			curtain = minf(1.0, curtain + dt * 2.2)
			if curtain >= 1.0:
				_lay()
				state = &"reveal"
		&"reveal":
			curtain = maxf(0.0, curtain - dt * 2.2)
			if curtain <= 0.0:
				state = &"look"
				wait = LOOK[level - 1]
	_hang_curtain()
	_sky.queue_redraw()
	_front.queue_redraw()


func close() -> void:
	if state == &"look":
		state = &"closing"
		at = -1
		sound("curtain")


func answer(i: int) -> void:
	if state != &"find" or i < 0 or i >= slots.size() or i in found:
		return
	if i in changed:
		found.append(i)
		if found.size() == changed.size():
			points.append([100, 65, 40][mini(misses, 2)])
			sound("good")
			say("right")
			state = &"tell"
			wait = 1.7
			progress(round_at + 1, rounds)
		else:
			sound("good", 1.2)
			say("more")
		return
	misses += 1
	sound("soft")
	if misses >= 3: # 세 번 헤맸으면 알려 주고 넘어간다
		points.append(20)
		found = changed.duplicate()
		say("tell")
		state = &"tell"
		wait = 2.6
		progress(round_at + 1, rounds)
	else:
		say("professor" if slots[i] == "professor" and lines.has("professor") else "wrong")


func _next() -> void:
	round_at += 1
	if round_at < rounds:
		state = &"wrap"
		sound("curtain")
		return
	var sum := 0
	for p: int in points:
		sum += p
	var got := points.filter(func(p: int) -> bool: return p > 20).size()
	finish(roundi(sum / float(rounds)), "%d번 가운데 %d번 찾음" % [rounds, got], {found = got})


# ---------- 입력 ----------
func _pointer(what: StringName, p: Vector2, _press: float, _eraser: bool) -> void:
	by_key = false
	if what == &"hover" or what == &"down":
		at = -1
		for i in slots.size():
			if _slot_rect(i).has_point(p):
				at = i
		if state == &"look":
			at = -2 if READY.has_point(p) else -1
	if what == &"down":
		if state == &"look" and READY.has_point(p):
			close()
		elif state == &"find":
			answer(at)


func _key(name: StringName) -> void:
	by_key = true
	if state == &"look":
		if name == &"act":
			close()
		return
	if state != &"find":
		return
	match name:
		&"left", &"up": at = posmod(at - 1, slots.size()) if at >= 0 else slots.size() - 1
		&"right", &"down", &"next": at = posmod(at + 1, slots.size()) if at >= 0 else 0
		&"act": answer(at)


# ---------- 그리기 ----------
func _draw_sky() -> void:
	var month := int(day.substr(5, 2)) if day.length() == 10 else 5
	var pair: Array = [Color("#8fc4ee"), Color("#dff0fb")]
	if hour >= 17 and hour < 20:
		pair = [Color("#7a8fc9"), Color("#ffc79a")]
	elif hour >= 20 or hour < 5:
		pair = [Color("#1c2a50"), Color("#3d5486")]
	_sky.draw_polygon(PackedVector2Array([Vector2(100, 80), Vector2(1100, 80), Vector2(1100, 540), Vector2(100, 540)]), PackedColorArray([pair[0], pair[0], pair[1], pair[1]]))
	# 멀리 보이는 나무와 건물
	var far := (pair[1] as Color).lerp(Color("#5c7f6d") if month in range(4, 11) else Color("#7d8494"), 0.55 if hour >= 5 and hour < 20 else 0.35)
	for i in 9:
		_sky.draw_circle(Vector2(130 + i * 118, 548), 62.0 + 16.0 * sin(i * 2.4), far, true, -1.0, true)
	_sky.draw_rect(Rect2(640, 372, 210, 170), far.darkened(0.08))
	for x in 4:
		for y in 3:
			_sky.draw_rect(Rect2(660 + x * 46, 392 + y * 42, 26, 22), (pair[1] as Color).lightened(0.25))
	if month in [12, 1, 2]:
		for d: Vector3 in _dots:
			var p := Vector2(100 + 1000 * fposmod(d.x + 0.02 * sin(time * d.z + d.y * 9.0), 1.0), 80 + 460 * fposmod(d.y + time * 0.055 * d.z, 1.0))
			_sky.draw_circle(p, 2.6 * d.z, Color(1, 1, 1, 0.9), true, -1.0, true)


func _draw_front() -> void:
	if state == &"look":
		_button("다 봤어", at == -2 or by_key)
		_front.draw_arc(Vector2(READY.end.x + 30, READY.get_center().y), 13.0, -PI / 2, -PI / 2 + TAU * wait / LOOK[level - 1], 40, Color.WHITE, 5.0, true)
	for i in slots.size():
		var r := _slot_rect(i)
		if i in found:
			_mark(r, Color("#13694c"))
		elif state == &"find" and i == at:
			_mark(r, Color("#1667d9") if by_key else Color(0.09, 0.4, 0.85, 0.55))


func _mark(r: Rect2, color: Color) -> void:
	var b := StyleBoxFlat.new()
	b.bg_color = Color(color, 0.1)
	b.border_color = color
	b.set_border_width_all(4)
	b.set_corner_radius_all(16)
	_front.draw_style_box(b, r)


func _button(text: String, on: bool) -> void:
	var b := StyleBoxFlat.new()
	b.bg_color = Color("#0f55b8") if on else Color("#1667d9")
	b.set_corner_radius_all(25)
	_front.draw_style_box(b, READY)
	var f := font(620)
	_front.draw_string(f, Vector2(READY.position.x, READY.get_center().y + (f.get_ascent(20) - f.get_descent(20)) / 2.0), text, HORIZONTAL_ALIGNMENT_CENTER, READY.size.x, 20, Color.WHITE)


# ---------- 혼자 놀기 ----------
func _demo(_dt: float) -> void:
	if state == &"look" and wait < 6.0:
		touch(&"down", READY.get_center())
	elif state == &"find" and not _shown:
		_shown = true
		wait = 1.1
	elif state == &"find" and wait <= 0.0:
		var left := changed.filter(func(i: int) -> bool: return i not in found)
		# 한 판에 한 번쯤은 틀려 본다
		var i: int = left[0] if misses > 0 or round_at != 1 else posmod(left[0] + 1, slots.size())
		_shown = false
		touch(&"down", Vector2(_x(i), SILL - 60))
		touch(&"up", ghost)

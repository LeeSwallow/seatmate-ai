extends "../../core/minigame.gd"
## 캔 쌓기. 흔들리는 캔을 때맞춰 놓는다. 무너져도 떨어진 캔만 굴러가고 남은 캔으로 계속한다.
## 물리 엔진을 쓰지 않는다. 위에 얹힌 캔들의 무게중심이 아래 캔 밖으로 나가면 넘어진다는 규칙 하나로 셈해서, 같은 때에 누르면 늘 같은 결과가 나온다.

const FLOOR := Vector2(600, 570) # 배경 그림에서 캔이 놓이는 책상 위
const K := 0.5 # 캔 그림을 얼마나 줄여 놓을지
const GRAVITY := 2600.0
const HANG := 74.0 # 쌓은 것 위로 얼마나 띄워 매달지
const TRAY := Rect2(1000, 24, 180, 0)
## 그림의 크기와 같은 값: [반지름, 높이]. 1이 200픽셀이다
const CANS := {
	"redbean": [0.43, 1.14, "단팥죽"], "greentea": [0.36, 1.46, "녹차"], "coffee": [0.35, 0.88, "커피"],
	"peach": [0.43, 1.14, "복숭아"], "lemon": [0.36, 1.30, "레몬"], "corn": [0.43, 0.98, "옥수수"],
}
const CM := 6.2 # 1이 몇 센티미터인지. 진짜 캔 크기에 맞춘다

var tray: Array = [] # 남은 캔의 이름
var stack: Array = [] # 쌓인 캔 {name, x, y, r, h, node, lean}
var falling: Array = [] # 떨어져 구르는 캔 {node, v, spin}
var hold := {} # 떨어지는 중인 캔
var pick := 0
var total := 0
var perfect := 0
var swing := 0.0
var speed := 1.0
var reach := 105.0
var wait := 0.0
var _world := Node2D.new()
var _lines := Node2D.new() # 배경 위, 캔 아래에 그리는 줄
var _bg: Sprite2D
var _hang: Sprite2D
var _panel := Control.new()
var _shake := 0.0
var _zoom := 1.6
var _aim := 0.0


func _begin() -> void:
	total = [7, 8, 9][level - 1]
	speed = [1.5, 1.9, 2.3][level - 1]
	swing = rng.between(0.0, TAU)
	tray = rng.shuffled(rng.shuffled(CANS.keys()) + rng.shuffled(CANS.keys())).slice(0, total)
	add_child(_world)
	_bg = picture("bg_hall", Vector2.ZERO, SIZE)
	_world.add_child(_bg)
	_hang = stand("can_" + tray[0], Vector2.ZERO, K)
	_lines.draw.connect(_draw_lines)
	_world.add_child(_lines)
	_world.add_child(_hang)
	_panel.size = SIZE
	_panel.draw.connect(_draw_tray)
	add_child(_panel)
	_aim = FLOOR.x
	_look(1.0)
	progress(0, total)
	say("start")


func height() -> float:
	return stack.back().y if stack else FLOOR.y


func hang_x() -> float:
	return FLOOR.x + sin(swing) * reach


## 지금 고른 캔이 매달린 자리의 바닥
func hang_y() -> float:
	return height() - HANG


func _tick(dt: float) -> void:
	swing += speed * dt
	wait = maxf(0.0, wait - dt)
	_shake = maxf(0.0, _shake - dt * 0.9)
	if hold:
		hold.v += GRAVITY * dt
		hold.y += hold.v * dt
		hold.node.position = Vector2(hold.x, hold.y)
		if hold.y >= height():
			_land()
	for f: Dictionary in falling.duplicate():
		f.v.y += GRAVITY * 0.8 * dt
		f.node.position += f.v * dt
		f.node.rotation += f.spin * dt
		if f.node.position.y > FLOOR.y - 14.0 and f.v.y > 0.0 and absf(f.node.position.x - FLOOR.x) < 560.0: # 책상에 부딪혀 굴러간다
			f.node.position.y = FLOOR.y - 14.0
			if f.v.y > 260.0:
				sound("clink", 0.8)
			f.v = Vector2(f.v.x * 1.02, -f.v.y * 0.24)
			f.spin = f.v.x / 24.0
		if f.node.position.y > 900.0 or absf(f.node.position.x - FLOOR.x) > 760.0:
			f.node.queue_free()
			falling.erase(f)
	for c: Dictionary in stack:
		c.node.rotation = sin(time * 9.0) * _shake * 0.05 * (0.3 + stack.find(c) / 9.0)
	_hang.visible = not tray.is_empty() and hold.is_empty() and wait <= 0.0
	if _hang.visible:
		_hang.position = Vector2(hang_x(), hang_y())
	elif tray.is_empty() and hold.is_empty() and falling.is_empty() and wait <= 0.0:
		_end()
	_look(dt)
	_lines.queue_redraw()
	_panel.queue_redraw()


## 처음에는 가까이서 보다가 높아질수록 물러난다
func _look(dt: float) -> void:
	var tall := FLOOR.y - hang_y() + 120.0
	var want := clampf(540.0 / tall, 1.0, 1.6)
	_zoom = lerpf(_zoom, want, minf(1.0, dt * 3.0))
	_world.scale = Vector2.ONE * _zoom
	_world.position = Vector2(560.0, lerpf(570.0, 600.0, _zoom - 1.0)) - FLOOR * _zoom
	_world.position.x = clampf(_world.position.x, SIZE.x - SIZE.x * _zoom, 0.0)


func drop() -> void:
	if tray.is_empty() or hold or wait > 0.0:
		return
	var name: String = tray.pop_at(pick)
	var size_of: Array = CANS[name]
	hold = {name = name, x = hang_x(), y = hang_y(), v = 0.0, r = size_of[0] * 200.0 * 0.5 * K, h = size_of[1] * 200.0 * 0.5 * K, node = _hang}
	_hang = stand("can_" + (tray[0] if tray else name), Vector2.ZERO, K)
	_hang.visible = false
	_world.add_child(_hang)
	choose(mini(pick, tray.size() - 1))
	sound("tick")


func choose(i: int) -> void:
	pick = clampi(i, 0, maxi(0, tray.size() - 1))
	if tray:
		_hang.texture = art.get("can_" + tray[pick])
		_hang.offset = Vector2(0, 32.0 - 192.0)


func _land() -> void:
	var c := hold
	hold = {}
	wait = 0.35
	var under: Dictionary = stack.back() if stack else {x = FLOOR.x, r = 400.0}
	var off: float = c.x - under.x
	if absf(off) >= under.r: # 가운데가 아래 캔 밖이면 그대로 미끄러진다
		c.y = minf(c.y, height())
		_throw(c, signf(off))
		sound("clink", 1.1)
		say("fall")
	else:
		c.y = height()
		c.node.position.y = c.y
		if stack and absf(off) < under.r * 0.14: # 거의 맞으면 가운데로 붙는다
			c.x = under.x
			c.node.position.x = c.x
			perfect += 1
		c.y -= c.h # 이제부터 y는 이 캔의 윗면이다
		stack.append(c)
		var loose := _weakest()
		if loose.x >= 1.0:
			_topple(int(loose.y))
		else:
			sound("clink", 1.0 + stack.size() * 0.04)
			_shake = maxf(_shake, loose.x)
			_talk(off, loose.x)
	progress(stack.size(), total, "남은 캔 %d개" % tray.size())


func _talk(off: float, loose: float) -> void:
	if tray.size() == 1:
		say("last")
	elif loose > 0.72:
		say("wobble")
	elif stack.size() > 1 and off == 0.0 or absf(off) < 2.0 and stack.size() > 1:
		say("perfect")
	elif stack.size() % 2 == 0:
		say("good")


## 가장 불안한 곳. x는 아래 캔의 끝까지 얼마나 갔는지(1이면 넘어간다), y는 그 캔의 번호
func _weakest() -> Vector2:
	var worst := Vector2(0, 0)
	var mass := 0.0
	var sum := 0.0
	for i in range(stack.size() - 1, 0, -1):
		var c: Dictionary = stack[i]
		var m: float = c.r * c.r * c.h
		mass += m
		sum += m * c.x
		var lean: float = absf(sum / mass - stack[i - 1].x) / stack[i - 1].r
		if lean > worst.x:
			worst = Vector2(lean, i)
	return worst


func _topple(from: int) -> void:
	var side := signf(stack[from].x - stack[from - 1].x)
	if side == 0.0:
		side = 1.0
	for i in range(stack.size() - 1, from - 1, -1):
		var c: Dictionary = stack[i]
		c.y += c.h
		_throw(c, side, i - from)
	stack.resize(from)
	_shake = 0.5
	sound("fall")
	say("fall")


func _throw(c: Dictionary, side: float, up := 0) -> void:
	c.node.z_index = 2
	falling.append({node = c.node, v = Vector2(side * (150.0 + 40.0 * up), -60.0), spin = side * (2.4 + 0.5 * up)})
	wait = 0.6


func tower_cm() -> int:
	return roundi((FLOOR.y - height()) / (200.0 * 0.5 * K) * CM)


func _end() -> void:
	var score := roundi(88.0 * stack.size() / total + minf(12.0, perfect * 3.0))
	finish(score, "캔 %d개 가운데 %d개, 높이 %dcm" % [total, stack.size(), tower_cm()], {cans = stack.size(), cm = tower_cm()})


# ---------- 입력 ----------
func _slot(i: int) -> Rect2:
	return Rect2(TRAY.position + Vector2(12 + (i % 2) * 80, 44 + floori(i / 2.0) * 96), Vector2(76, 92))


func _pointer(what: StringName, at: Vector2, _press: float, _eraser: bool) -> void:
	if what != &"down":
		return
	for i in tray.size():
		if _slot(i).has_point(at):
			choose(i)
			sound("tick", 1.2)
			return
	if not Rect2(TRAY.position, Vector2(TRAY.size.x, _tray_height())).has_point(at):
		drop()


func _key(name: StringName) -> void:
	match name:
		&"act", &"down": drop()
		&"left", &"right", &"next", &"up":
			if tray:
				choose(posmod(pick + (-1 if name in [&"left", &"up"] else 1), tray.size()))
				sound("tick", 1.2)


# ---------- 그리기 ----------
func _draw_lines() -> void:
	if _hang.visible:
		var size_of: Array = CANS[tray[pick]]
		var top := _hang.position - Vector2(0, size_of[1] * 100.0 * K)
		_lines.draw_line(Vector2(top.x, top.y - 900.0), top - Vector2(0, 7), Color(INK, 0.75), 1.6, true)
		_lines.draw_arc(top - Vector2(0, 3.5), 4.0, 0, TAU, 20, INK, 1.8, true)
		# 바로 아래 어디쯤 떨어질지 옅게 보여 준다. 어려움에서는 없다
		if level < 3:
			_lines.draw_dashed_line(_hang.position + Vector2(0, 6), Vector2(_hang.position.x, height()), Color(INK, 0.28), 1.2, 5.0)


func _tray_height() -> float:
	return 60.0 + ceili(maxi(1, tray.size()) / 2.0) * 96


func _draw_tray() -> void:
	if tray.is_empty():
		return
	var box := StyleBoxFlat.new()
	box.bg_color = Color(1, 1, 1, 0.9)
	box.set_corner_radius_all(16)
	box.shadow_color = Color(0.2, 0.1, 0.05, 0.18)
	box.shadow_size = 10
	_panel.draw_style_box(box, Rect2(TRAY.position, Vector2(TRAY.size.x, _tray_height())))
	_panel.draw_string(font(620), TRAY.position + Vector2(18, 32), "남은 캔", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, INK)
	var on := StyleBoxFlat.new()
	on.bg_color = Color("#e0ebfc")
	on.border_color = Color("#1667d9")
	on.set_border_width_all(3)
	on.set_corner_radius_all(12)
	for i in tray.size():
		var r := _slot(i)
		if i == pick:
			_panel.draw_style_box(on, r)
		var t: Texture2D = art.get("can_" + tray[i])
		if t:
			_panel.draw_texture_rect(t, Rect2(r.position + Vector2(11, 6), Vector2(54, 81)), false)


# ---------- 혼자 놀기 ----------
func _demo(_dt: float) -> void:
	if tray.is_empty() or hold or wait > 0.0:
		return
	var wide := 0
	for i in tray.size(): # 넓고 낮은 것부터
		if CANS[tray[i]][0] > CANS[tray[wide]][0]:
			wide = i
	if pick != wide:
		ghost = _slot(wide).get_center()
		choose(wide)
		wait = 0.45
		_aim = (stack.back().x if stack else FLOOR.x) + rng.between(-7.0, 7.0)
		return
	ghost = Vector2(700, 420)
	ghost_down = false
	if absf(hang_x() - _aim) < speed * reach / 60.0 + 0.5:
		ghost_down = true
		drop()
		_aim = stack.back().x + rng.between(-7.0, 7.0) if stack else FLOOR.x

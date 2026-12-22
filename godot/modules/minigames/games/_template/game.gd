extends "res://modules/minigames/core/minigame.gd"
## 새 게임의 본보기. 이 파일만 고쳐도 게임 하나가 된다.
## 화면은 늘 1200×720이다. 쓸 수 있는 것은 core/minigame.gd 맨 위에 적혀 있다.

var cards: Array = [] # {n: 번호, at: 자리}
var next := 1
var pick := 0
var wrong := 0


## 문제를 만든다. 섞거나 뽑을 때는 꼭 rng를 쓴다. 그래야 같은 날 같은 문제가 나온다
func _begin() -> void:
	var count: int = [8, 12, 16][level - 1]
	var places: Array = rng.shuffled(range(20))
	for i in count:
		cards.append({n = i + 1, at = Vector2(200 + places[i] % 5 * 200, 140 + places[i] / 5 * 150)})
	progress(0, count)
	say("start")


## 1초에 60번쯤 불린다. dt는 지난 시간(초)
func _tick(_dt: float) -> void:
	queue_redraw()


## 마우스와 펜. what은 down, move, up, hover
func _pointer(what: StringName, at: Vector2, _press: float, _eraser: bool) -> void:
	for i in cards.size():
		if cards[i].at.distance_to(at) < 62:
			pick = i
			if what == &"down":
				_push(i)


## 키보드. name은 left, right, up, down, act, back, next
func _key(name: StringName) -> void:
	if name == &"act":
		_push(pick)
	else:
		pick = posmod(pick + (-1 if name in [&"left", &"up"] else 1), cards.size())


func _push(i: int) -> void:
	if cards[i].n < next:
		return
	if cards[i].n != next:
		wrong += 1
		sound("soft")
		say("wrong")
		return
	next += 1
	sound("tick", 1.0 + next * 0.03)
	progress(next - 1, cards.size())
	if next == cards.size() / 2 + 1:
		say("half")
	if next > cards.size(): # 끝. 점수는 0~100, 둘째는 결과 화면에 나올 한 줄
		finish(maxi(40, 100 - wrong * 10), "%d개를 %d초에 누름" % [cards.size(), roundi(time)])


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, SIZE), Color("#e9e2d3"))
	for i in cards.size():
		var c: Dictionary = cards[i]
		var done: bool = c.n < next
		draw_circle(c.at, 56, Color("#d9efe3") if done else Color.WHITE, true, -1.0, true)
		draw_circle(c.at, 56, Color("#1667d9") if i == pick else Color("#c3c9d6"), false, 4.0 if i == pick else 2.0, true)
		draw_string(font(650), c.at + Vector2(-56, 16), str(c.n), HORIZONTAL_ALIGNMENT_CENTER, 112, 44, Color(INK, 0.35 if done else 1.0))


## 혼자 노는 모습. 마켓의 미리보기와 시험이 쓴다. touch()를 부르면 사용자가 누른 것과 똑같이 움직인다
var _rest := 0.0

func _demo(dt: float) -> void:
	_rest -= dt
	if _rest <= 0.0:
		_rest = 0.9
		for c: Dictionary in cards:
			if c.n == next:
				touch(&"down", c.at)
				touch(&"up", c.at)
				return

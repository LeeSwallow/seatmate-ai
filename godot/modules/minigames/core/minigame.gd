extends Control
## 모든 미니게임의 바탕. 게임은 이 파일을 잇고 _로 시작하는 함수만 채우면 된다.
## 화면은 늘 1200×720으로 생각하고 만든다. 창 크기에 맞추는 일, 멈추기, 펜과 마우스와 키보드, 난이도, 결과 화면은 바깥에서 한다.
##
##   _begin()                      문제를 만든다. rng(씨앗이 든 뽑기)와 level(1~3)을 쓴다
##   _tick(dt)                     한 순간이 지났다. 멈춰 있을 때는 부르지 않는다
##   _pointer(what, at, press, eraser)   펜과 마우스. what은 down, move, up, hover
##   _key(name)                    left, right, up, down, act(스페이스, 엔터), back(백스페이스), next(탭)
##   _demo(dt)                     혼자 노는 모습. 마켓의 미리보기와 자동 시험이 쓴다
##   finish(점수, 한 줄, 남길 것)     끝. 점수는 0~100

const Seed := preload("seed_kit.gd")
const Builder := preload("../../theme/theme_builder.gd")

const SIZE := Vector2(1200, 720)
const INK := Color("#2b2a33")
const GREAT := 85
const GOOD := 50

signal said(line: Dictionary) # {text, emotion, motion}
signal played(sound: String, pitch: float)
signal progressed(at: int, count: int, note: String)
signal finished(result: Dictionary) # {score, outcome, line, detail}

var manifest: Dictionary = {}
var art: Dictionary = {} # art 폴더의 그림. art.bg처럼 쓴다
var lines: Dictionary = {} # lines.json. 하린이 게임 중에 하는 말
var rng := Seed.new()
var level := 1
var day := "" # 오늘 날짜. 계절에 맞춰 그림을 바꿀 때 쓴다
var hour := 14
var autoplay := false # 혼자 노는 중
var over := false
var time := 0.0 # 시작하고 지난 초
var ghost := Vector2(-1, -1) # 혼자 놀 때 보여 줄 손끝의 자리
var ghost_down := false
var _said: Dictionary = {}


# ---------- 게임이 채우는 곳 ----------
func _begin() -> void:
	pass


func _tick(_dt: float) -> void:
	pass


func _pointer(_what: StringName, _at: Vector2, _press: float, _eraser: bool) -> void:
	pass


func _key(_name: StringName) -> void:
	pass


## 키를 뗐을 때. 누르고 있는 동안 무언가 하는 게임만 쓴다
func _key_up(_name: StringName) -> void:
	pass


func _demo(_dt: float) -> void:
	finish(100, "")


# ---------- 게임이 쓰는 것 ----------
## 끝낸다. line은 결과 화면에 나올 한 줄("8개 가운데 7개 쌓음"), detail은 달력에 남길 것
func finish(score: int, line: String, detail: Dictionary = {}) -> void:
	if over:
		return
	over = true
	score = clampi(score, 0, 100)
	finished.emit({score = score, outcome = "great" if score >= GREAT else "good" if score >= GOOD else "done", line = line, detail = detail})


## lines.json의 묶음 하나에서 골라 말한다. 다 쓸 때까지 같은 말을 되풀이하지 않는다
func say(group: String, holes: Dictionary = {}) -> void:
	var all: Array = lines.get(group, [])
	if all.is_empty():
		return
	var left: Array = _said.get(group, [])
	if left.is_empty():
		left = rng.shuffled(range(all.size()))
	var one: Variant = all[left.pop_back()]
	_said[group] = left
	var line: Dictionary = {text = one} if one is String else one.duplicate()
	line.text = String(line.text).format(holes)
	said.emit({text = line.text, emotion = line.get("emotion", "neutral"), motion = line.get("motion", "none")})


func sound(name: String, pitch := 1.0) -> void:
	played.emit(name, pitch)


## 위쪽에 "2 / 5"처럼 보여 준다
func progress(at: int, count: int, note := "") -> void:
	progressed.emit(at, count, note)


static func font(weight := 450) -> Font:
	return Builder.font(weight)


static func hand() -> Font:
	return Builder.hand()


## 그림 한 장을 왼쪽 위 at에 size_px 크기로 놓는다
func picture(name: String, at: Vector2, size_px: Vector2) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = art.get(name)
	s.centered = false
	s.position = at
	if s.texture:
		s.scale = size_px / s.texture.get_size()
	return s


## 물건 그림 하나를 바닥 위의 점 at에 세운다. tools/blender/render_art.py가 뽑은 그림은 200픽셀이 1이고 바닥이 아래에서 32픽셀 위다
func stand(name: String, at: Vector2, k := 1.0) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = art.get(name)
	s.position = at
	s.scale = Vector2.ONE * 0.5 * k
	if s.texture:
		s.offset = Vector2(0, 32.0 - s.texture.get_height() / 2.0)
	return s


# ---------- 바깥이 부르는 것 ----------
func start_run(seed_value: int, difficulty: int, today := "", now_hour := 14) -> void:
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	rng = Seed.new(seed_value)
	level = clampi(difficulty, 1, 3)
	day = today
	hour = now_hour
	over = false
	time = 0.0
	_begin()


## dt만큼 흐른다. 시험에서는 화면 없이 이것만 빠르게 부른다
func step(dt: float) -> void:
	if over:
		return
	time += dt
	if autoplay:
		_demo(dt)
	if not over:
		_tick(dt)


func pointer(what: StringName, at: Vector2, press: float, eraser: bool) -> void:
	if not over and not autoplay:
		_pointer(what, at, press, eraser)


func key(name: StringName, down := true) -> void:
	if not over and not autoplay:
		if down:
			_key(name)
		else:
			_key_up(name)


## 혼자 놀 때 손끝을 옮기고 누른다. 실제 입력과 같은 길을 지난다
func touch(what: StringName, at: Vector2) -> void:
	ghost = at
	ghost_down = what == &"down" or (what == &"move" and ghost_down)
	_pointer(what, at, 0.6, false)

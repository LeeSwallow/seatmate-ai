extends Control
## 게임 하나가 혼자 노는 모습. 마켓의 미리보기가 games/<이름>/demo.tscn으로 불러 쓴다.
## 누르면 그 자리에서 직접 해 볼 수 있다. 점수와 기록은 남기지 않는다.

const Registry := preload("../core/registry.gd")
const Loader := preload("../core/loader.gd")
const Stage := preload("stage.gd")

@export var game := ""

var stage := Stage.new()
var _loader := Loader.new()
var _run := 0
var _rest := 0.0


func _ready() -> void:
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(stage)
	stage.touched.connect(func() -> void: _start(false))
	stage.sound_on = false
	var r := Registry.new()
	r.scan()
	if r.games.has(game):
		_loader.start(r.games[game])


func setup(_ctx: Dictionary) -> void:
	pass


## 마켓이 부른다. run이 늘어날 때마다 다른 문제를 보여 준다
func demo(run := 0) -> void:
	_run = run
	if stage.game:
		_start(true)


func teardown() -> void:
	stage.clear()
	_loader.drop()


func _process(dt: float) -> void:
	if stage.game == null and _loader.manifest and _loader.ready():
		_start(true)
	elif stage.game and stage.game.over:
		_rest += dt
		if _rest > 1.6:
			_run += 1
			_start(true)


func _start(alone: bool) -> void:
	var g := _loader.make()
	if g == null:
		set_process(false)
		return
	_rest = 0.0
	stage.put(g, _loader.sounds)
	g.autoplay = alone
	g.start_run(1000 + _run, 1, "2026-05-20", 15)
	stage.running = true

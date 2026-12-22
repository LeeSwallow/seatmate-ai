extends RefCounted
## 지금 보여 주는 미리보기 하나와, 잠깐 남겨 둔 미리보기 몇 개를 맡는다.
## 떠나면 부르던 것을 버린다. 들고 있는 크기가 한도를 넘으면 오래된 것부터 놓는다.

signal state_changed(state: String, message: String) # empty, loading, shown, failed

const MB := 1048576.0
const Preview := preload("../preview/preview.gd")

var state := "empty"
var message := ""
var current: Preview
var held := 0 # 지금 들고 있는 크기(바이트)
var peak := 0
var _market: Node
var _one: float
var _total: float
var _keep: int
var _kept: Array[Preview] = [] # 뒤에 있을수록 최근에 본 것
var _sizes: Dictionary[Preview, int] = {}
var _host: Control


func _init(market: Node, limits: Dictionary) -> void:
	_market = market
	_one = float(limits.one_mb) * MB
	_total = float(limits.total_mb) * MB
	_keep = int(limits.keep)


## host 안에 항목의 미리보기를 띄운다
func show(entry: Dictionary, host: Control, motion := true) -> void:
	leave()
	_host = host
	for p in _kept:
		if p.entry.id == entry.id:
			_kept.erase(p)
			current = p
			_place(p)
			p.process_mode = Node.PROCESS_MODE_INHERIT
			_say("shown")
			return
	var size: Variant = entry.item.get("size", {})
	var declared: float = float(size.get("vram_mb", 0)) * MB if size is Dictionary else 0.0
	if declared > _one:
		_say("failed", "미리보기가 커서(%.0fMB) 그림으로 보여 줍니다" % (declared / MB))
		return
	var provider: RefCounted = _market.providers.get(entry.kind)
	var made: Preview = provider.preview(entry) if provider else null
	if made == null:
		_say("failed", "이 갈래의 미리보기가 아직 없습니다")
		return
	_make_room(declared if declared > 0.0 else _one)
	current = made
	_place(made)
	made.visible = false
	made.shown.connect(_on_shown.bind(made))
	made.failed.connect(_on_failed.bind(made))
	_say("loading")
	made.begin(entry, _market.make_kit(motion))


func _place(p: Preview) -> void:
	if p.get_parent():
		p.get_parent().remove_child(p)
	_host.add_child(p)
	p.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	p.visible = true


func _on_shown(p: Preview) -> void:
	if p != current:
		return
	var bytes := p.bytes()
	if bytes > _one:
		_drop_current("미리보기가 커서(%.0fMB) 그림으로 보여 줍니다" % (bytes / MB))
		return
	_make_room(bytes)
	_sizes[p] = bytes
	p.visible = true
	_trim()
	_say("shown")


func _on_failed(text: String, p: Preview) -> void:
	if p == current:
		_drop_current(text)


func _drop_current(text: String) -> void:
	var p := current
	current = null
	_sizes.erase(p)
	p.end()
	_count()
	_say("failed", text)


## 자세히 보기를 떠난다. 다 불러온 것은 잠깐 남기고, 부르던 것은 버린다
func leave() -> void:
	if current:
		var p := current
		current = null
		if p.ready_now and _keep > 0:
			p.process_mode = Node.PROCESS_MODE_DISABLED
			p.visible = false
			if p.get_parent():
				p.get_parent().remove_child(p)
			_market.add_child(p) # 화면이 사라져도 남는다
			_kept.append(p)
		else:
			_sizes.erase(p)
			p.end()
		_trim()
	if state != "empty":
		_say("empty")


# 수와 크기 둘 다 넘지 않게 한다. 지금 보여 주는 것은 놓지 않는다
func _trim() -> void:
	_make_room(0.0)


# 새로 부르기 전에 그만큼 자리를 비운다. 부른 뒤에 비우면 잠깐 한도를 넘는다
func _make_room(bytes: float) -> void:
	_count()
	while not _kept.is_empty() and (_kept.size() > _keep or held + bytes > _total):
		var old: Preview = _kept.pop_front()
		_sizes.erase(old)
		old.end()
		_count()


func _count() -> void:
	held = 0
	for p in _sizes:
		held += _sizes[p]
	peak = maxi(peak, held)


## 다시 만들어야 할 때(옷을 갈아입었거나 글자 크기가 바뀜) 남겨 둔 것을 버린다
func clear() -> void:
	for p in _kept:
		_sizes.erase(p)
		p.end()
	_kept.clear()
	_count()


func kept() -> int:
	return _kept.size()


func _say(to: String, text := "") -> void:
	state = to
	message = text
	state_changed.emit(to, text)

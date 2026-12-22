extends CanvasLayer
## 개발자용 화면. F3으로 켜고 끈다. 꺼져 있을 때는 아무것도 재지 않는다.

const Wording := preload("../core/wording.gd")
const INK := Color("#e8ecf6")
const FAINT := Color("#9aa5bd")
const BACK := Color(0.05, 0.07, 0.11, 0.86)
const GOOD := Color("#6fd3a0")
const SLOW := Color("#ffc26b")
const BAD := Color("#ff7f87")

var diag: Node

var _graph: Control
var _texts: Dictionary = {}
var _wait := 0.0


func _ready() -> void:
	layer = 100
	var box := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = BACK
	style.set_corner_radius_all(10)
	style.set_content_margin_all(12)
	box.add_theme_stylebox_override("panel", style)
	box.position = Vector2(12, 12)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	var all := VBoxContainer.new()
	all.add_theme_constant_override("separation", 6)
	box.add_child(all)
	_graph = Control.new()
	_graph.custom_minimum_size = Vector2(384, 64)
	_graph.draw.connect(_draw_graph)
	all.add_child(_graph)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 3)
	all.add_child(grid)
	for name: String in ["화면", "그리기", "그래픽 메모리", "메모리", "불러온 것", "AI 대화", "목소리", "최근 기록"]:
		var head := _label(name, FAINT)
		head.vertical_alignment = VERTICAL_ALIGNMENT_TOP
		head.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
		grid.add_child(head)
		_texts[name] = _label("", INK)
		_texts[name].custom_minimum_size.x = 290
		grid.add_child(_texts[name])
	visibility_changed.connect(_on_shown)
	_ignore_mouse(box)
	_on_shown()


func _on_shown() -> void:
	set_process(visible)
	if is_inside_tree():
		RenderingServer.viewport_set_measure_render_time(get_viewport().get_viewport_rid(), visible)
	_wait = 0.0


func _process(delta: float) -> void:
	_graph.queue_redraw()
	_wait -= delta
	if _wait > 0.0:
		return
	_wait = 0.25 # 글은 천천히 바꿔야 읽힌다
	var lines := facts()
	for name: String in _texts:
		_texts[name].text = lines[name]


## 화면에 적을 글. 시험에서도 쓴다.
func facts() -> Dictionary:
	var f: Dictionary = diag.frames.summary()
	var rid := get_viewport().get_viewport_rid()
	var gpu: Dictionary = diag.machine.last
	var bytes := 0
	var kinds := {}
	for name: String in diag.held:
		bytes += diag.held[name]
		var kind := name.get_slice("/", 0)
		kinds[kind] = kinds.get(kind, 0) + 1
	var held := PackedStringArray()
	for kind: String in kinds:
		held.append("%s %d" % [{ "motion": "동작", "expression": "표정", "texture": "그림", "outfit": "옷", "minigame": "미니게임", "sound": "소리" }.get(kind, kind), kinds[kind]])
	var last := PackedStringArray()
	for row: Dictionary in diag.log_book.recent.slice(-5):
		last.append("%s %s %s" % [str(row.t).substr(11, 8), row.mod, row.code])
	return {
		"화면": "%.0f장/초   보통 %.1fms   느린 1%% %.1fms\n그래픽 %.1fms   계산 %.1fms" % [f.fps, f.middle, f.low,
			RenderingServer.viewport_get_measured_render_time_gpu(rid), RenderingServer.viewport_get_measured_render_time_cpu(rid) + RenderingServer.get_frame_setup_time_cpu()],
		"그리기": "%d번   물체 %d   삼각형 %s" % [_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), _info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), _many(_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))],
		"그래픽 메모리": "이 앱 %s%s" % [Wording.size(_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED) / 1048576.0),
			"   전체 %s / %s" % [Wording.size(gpu.gpu_used_mb), Wording.size(gpu.gpu_total_mb)] if gpu.has("gpu_used_mb") else ""],
		"메모리": "%s   노드 %d   떠도는 노드 %d" % [Wording.size(Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576.0), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))],
		"불러온 것": "%s   %s" % [", ".join(held), Wording.size(bytes / 1048576.0)] if held else "없음",
		"AI 대화": _service("llm", "첫 말"),
		"목소리": _service("voice", "첫 소리"),
		"최근 기록": "\n".join(last),
	}


func _service(id: String, first: String) -> String:
	if not diag.hosts.has(id):
		return "없음"
	var watch: Object = diag.hosts[id].watch
	var text: String = Wording.SERVICE_STATE[watch.state]
	if diag.latency.has(id):
		text += "   %s %.0fms   전체 %.0fms" % [first, diag.latency[id].first_ms, diag.latency[id].total_ms]
	if not watch.attempts.is_empty():
		text += "   다시 켬 %d번" % watch.attempts.size()
	return text


func _draw_graph() -> void:
	var times: PackedFloat32Array = diag.frames.times
	var size := _graph.size
	var wide := size.x / times.size()
	for i in times.size():
		var ms := times[(diag.frames.at + i) % times.size()]
		var high := minf(ms / 50.0, 1.0) * size.y
		_graph.draw_rect(Rect2(i * wide, size.y - high, wide, high), GOOD if ms < 18.0 else SLOW if ms < 36.0 else BAD)
	for ms: float in [16.7, 33.3]:
		var y := size.y - ms / 50.0 * size.y
		_graph.draw_line(Vector2(0, y), Vector2(size.x, y), Color(1, 1, 1, 0.28), 1.0)


static func _info(what: int) -> int:
	return RenderingServer.get_rendering_info(what)


static func _many(n: int) -> String:
	return "%.1f만" % (n / 10000.0) if n >= 10000 else str(n)


func _label(text: String, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", color)
	l.add_theme_constant_override("line_spacing", 2)
	return l


func _ignore_mouse(node: Control) -> void:
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_ignore_mouse(child)

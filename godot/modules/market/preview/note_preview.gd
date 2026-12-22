extends "preview.gd"
## 노트 서식의 미리보기. 노트 모듈의 진짜 속지를 종이 한 장으로 그린다. 펜으로 그어 볼 수 있고 저장되지 않는다.

const TEMPLATES := "res://modules/notes/core/templates.gd"
const BUILDER := "res://modules/theme/theme_builder.gd"
const EMPTY := 16.0 # 종이와 화면 끝 사이
# 줄에 맞춰 적어 보일 글. 서식마다 다르게 두고, 없으면 첫 줄 것을 쓴다
const WORDS := {
	"": ["12월 22일", "초고를 쓰기 전에 표부터 정리한다.", "그림 3은 다시 그린다. 축 이름이 빠졌다.", "", "교수님께 여쭐 것", "표본 40명이면 충분한지", "설문 문항을 줄여도 되는지"],
	"cornell": ["김 외(2024), 집중 시간과 휴식 간격", "25분 뒤 5분 쉬는 쪽이 오래 감", "참가자 48명, 2주", "", "50분 집중은 셋째 묶음부터 급히 떨어짐", "쉬는 동안 화면을 보면 효과가 줄어듦"],
	"meeting": ["설문 문항을 30개에서 18개로 줄인다", "예비 조사는 1월 첫째 주에 한다", "표 양식은 서하린이 만든다"],
	"seminar": ["표본이 작을 때 쓰는 검정부터 설명", "두 집단의 분산이 다르면 결과가 달라짐", "예시 자료는 발표자 누리집에 있음"],
	"blank": [],
}

var paper: Control


class Paper extends Control:
	var parts: Dictionary = {} # Templates.drawing()이 준 줄, 점, 글자
	var rule: Dictionary = {}
	var sheet := Vector2(2100, 2970)
	var words: Array = []
	var written := true
	var strokes: Array[PackedVector3Array] = [] # x, y는 종이의 0.1mm, z는 필압
	var hand: Font
	var print_font: Font
	const INK := Color("#27324a")

	func page() -> Rect2:
		var k := minf((size.x - EMPTY * 2) / sheet.x, (size.y - EMPTY * 2) / sheet.y)
		return Rect2((size - sheet * k) / 2.0, sheet * k)

	func _gui_input(ev: InputEvent) -> void:
		if not ev is InputEventMouse:
			return
		var r := page()
		var at: Vector2 = (ev.position - r.position) / r.size * sheet
		if ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
			if ev.pressed and r.has_point(ev.position):
				strokes.append(PackedVector3Array([Vector3(at.x, at.y, 0.5)]))
			accept_event()
		elif ev is InputEventMouseMotion and ev.button_mask & MOUSE_BUTTON_MASK_LEFT and not strokes.is_empty():
			at = at.clamp(Vector2.ZERO, sheet)
			strokes[-1].append(Vector3(at.x, at.y, ev.pressure if ev.pressure > 0.0 else 0.5))
			queue_redraw()
			accept_event()

	func _draw() -> void:
		var r := page()
		draw_rect(Rect2(r.position + Vector2(2, 4), r.size), Color(0, 0, 0, 0.14))
		draw_rect(r, Color("#fffdf8"))
		var k := r.size.x / sheet.x
		draw_set_transform(r.position, 0.0, Vector2(k, k))
		for l: Dictionary in parts.lines: # 가는 줄도 화면에서 한 점보다 얇아지지 않게 한다
			draw_line(l.a, l.b, l.color, maxf(l.width, 0.9 / k))
		for d: Dictionary in parts.dots:
			draw_circle(d.at, maxf(d.radius, 0.7 / k), d.color)
		draw_set_transform(Vector2.ZERO)
		for l: Dictionary in parts.labels:
			var px := maxi(1, roundi(l.size * k))
			draw_string(print_font, r.position + l.at * k + Vector2(0, print_font.get_ascent(px)), l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, Color("#5d6b82"))
		if written:
			var step: float = maxf(rule.step, 70.0)
			for i in words.size():
				var y: float = rule.first + step * (i + 1) if rule.first + step * (i + 1) < rule.bottom else -1.0
				if y > 0.0 and words[i] != "":
					draw_string(hand, r.position + Vector2(rule.left + 20.0, y - step * 0.2) * k, words[i], HORIZONTAL_ALIGNMENT_LEFT, (rule.right - rule.left) * k, maxi(1, roundi(step * 0.82 * k)), INK)
		for s in strokes:
			for i in range(1, s.size()):
				var a := r.position + Vector2(s[i - 1].x, s[i - 1].y) * k
				var b := r.position + Vector2(s[i].x, s[i].y) * k
				var w := (3.0 + s[i].z * 8.0) * k
				draw_line(a, b, INK, w, true)
				draw_circle(b, w * 0.5, INK, true, -1.0, true)


func _build(_found: Dictionary) -> String:
	if not ResourceLoader.exists(TEMPLATES) or not ResourceLoader.exists(BUILDER):
		return "노트 모듈이 없어 그림으로 보여 줍니다"
	var book := load(TEMPLATES)
	var id: String = entry.item.payload.template
	if not book.all().any(func(t: Dictionary) -> bool: return t.id == id):
		return "노트 모듈에 '%s' 속지가 없습니다" % id
	paper = Paper.new()
	paper.sheet = book.size_of("a4")
	paper.parts = book.drawing(id, paper.sheet)
	paper.rule = book.rule(id, paper.sheet)
	paper.words = WORDS.get(id, WORDS[""])
	paper.hand = load(BUILDER).hand()
	paper.print_font = load(BUILDER).font(500)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper.mouse_default_cursor_shape = Control.CURSOR_CROSS
	paper.accessibility_name = "종이 미리보기. 펜이나 마우스로 써 볼 수 있습니다"
	add_child(paper)
	return ""


func controls() -> Array[Dictionary]:
	if not ready_now:
		return []
	return [{"id": "written", "label": "적은 모습", "type": "toggle", "value": paper.written}, {"id": "erase", "label": "써 본 것 지우기", "type": "action"}]


func put(id: String, value: Variant) -> void:
	if id == "written":
		paper.written = value
	elif id == "erase":
		paper.strokes.clear()
	paper.queue_redraw()
	controls_changed.emit()

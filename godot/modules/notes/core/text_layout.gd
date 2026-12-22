extends RefCounted
## 친 글의 줄 나누기. 화면, PDF, 가져오기가 같은 결과를 쓴다.
## 글상자: { id, x, y, w, text, size, color, font, step, label }
##   step은 줄 사이다. 속지의 줄 간격과 같으면 글이 줄 위에 앉는다. label은 왼쪽 여백에 적는 짧은 말(시각)이다.

const KOREAN := "ko-u-lw-phrase"
const FONTS := {"dodum": "GowunDodum-Regular.ttf", "pen": "NanumPenScript-Regular.ttf"}
const FONT_NAMES := {"dodum": "고운돋움", "pen": "손글씨"}

const SIT := 0.87 # 글의 밑이 줄 바로 위에 오는 높이(줄 사이에 대한 비율)

static var _fonts := {}


static func font(id: String) -> FontFile:
	if not FONTS.has(id):
		id = "dodum"
	if not _fonts.has(id):
		var dir := (new() as RefCounted).get_script().resource_path.get_base_dir() as String
		var path := dir.path_join("../assets/fonts/" + FONTS[id]).simplify_path()
		var f: FontFile = load(path) if ResourceLoader.exists(path) else null
		if f == null: # 가져오기 전에 도는 시험에서는 파일을 바로 읽는다
			f = FontFile.new()
			f.load_dynamic_font(path)
		f.hinting = TextServer.HINTING_NONE # 키워 그려도 글자 사이가 달라지지 않게 한다
		f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_ONE_QUARTER
		f.force_autohinter = false
		_fonts[id] = f
	return _fonts[id]


static func release() -> void:
	_fonts.clear()


static func step_of(b: Dictionary) -> float:
	var step := float(b.get("step", 0.0))
	return step if step > 0.0 else float(b.get("size", 46)) * 1.65


static func lay(b: Dictionary) -> TextParagraph:
	var p := TextParagraph.new()
	p.width = float(b.get("w", 1600))
	p.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE | TextServer.BREAK_GRAPHEME_BOUND | TextServer.BREAK_TRIM_START_EDGE_SPACES | TextServer.BREAK_TRIM_END_EDGE_SPACES
	var text := String(b.get("text", ""))
	p.add_string(text if text != "" else " ", font(b.get("font", "dodum")), int(b.get("size", 46)), KOREAN)
	return p


static func baseline(b: Dictionary, line: int) -> float:
	return float(b.y) + step_of(b) * (line + SIT)


static func box(b: Dictionary, p: TextParagraph = null) -> Rect2:
	if p == null:
		p = lay(b)
	return Rect2(float(b.x), float(b.y), float(b.w), step_of(b) * p.get_line_count())

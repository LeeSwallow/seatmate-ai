extends RefCounted
## 페이지를 PDF로 내보낸다. 필기는 벡터로, 친 글은 찾고 복사할 수 있는 글자로 들어간다.
## 화면이 없어도 돌고, 밖의 도구를 쓰지 않는다.

const Stroke := preload("stroke.gd")
const PageDoc := preload("page_doc.gd")
const InkMath := preload("ink_math.gd")
const Templates := preload("templates.gd")
const TextLayout := preload("text_layout.gd")
const FontSubset := preload("font_subset.gd")

const POINT := 72.0 / 254.0 # 0.1mm → pt
const PAPER := "#fffdf8"

var _objects: Array[PackedByteArray] = []
var _pages: Array[int] = []
var _fonts := {} # 이름 -> { id, font, glyphs: {번호: 글자}, ref }
var _alphas := {} # 진하기(백분율) -> 이름
var _states_ref := 0
var _tree_ref := 0
var _paper := true


func _init(with_paper := true) -> void:
	_paper = with_paper
	_states_ref = _reserve()
	_tree_ref = _reserve()


func _reserve() -> int:
	_objects.append(PackedByteArray())
	return _objects.size()


func _object(body: String) -> int:
	_objects.append(body.to_utf8_buffer())
	return _objects.size()


func _stream(dict: String, raw: PackedByteArray) -> int:
	var small := raw.compress(FileAccess.COMPRESSION_DEFLATE)
	var out := ("<< %s /Length %d /Filter /FlateDecode >>\nstream\n" % [dict, small.size()]).to_utf8_buffer()
	out.append_array(small)
	out.append_array("\nendstream".to_ascii_buffer())
	_objects.append(out)
	return _objects.size()


static func _n(v: float) -> String:
	return String.num(v, 2)


static func _rgb(c: Color, op: String) -> String:
	return "%s %s %s %s\n" % [String.num(c.r, 3), String.num(c.g, 3), String.num(c.b, 3), op]


func _alpha(a: float, marker := false) -> String:
	var key := "%s%d" % ["M" if marker else "A", roundi(a * 20) * 5]
	_alphas[key] = true
	return "/%s gs\n" % key


func add_page(doc: PageDoc) -> void:
	var out := PackedStringArray()
	# 위에서 아래로, 0.1mm 단위로 그리도록 좌표를 뒤집는다
	out.append("%s 0 0 -%s 0 %s cm\n1 J 1 j\n" % [String.num(POINT, 6), String.num(POINT, 6), _n(doc.size.y * POINT)])
	if _paper:
		out.append(_rgb(Color(PAPER), "rg") + "0 0 %s %s re f\n" % [_n(doc.size.x), _n(doc.size.y)])
	var drawing := Templates.drawing(doc.template, doc.size)
	for l: Dictionary in drawing.lines:
		out.append(_rgb(l.color, "RG") + "%s w %s %s m %s %s l S\n" % [_n(l.width), _n(l.a.x), _n(l.a.y), _n(l.b.x), _n(l.b.y)])
	for d: Dictionary in drawing.dots: # 길이 없는 둥근 선은 점이 된다
		out.append(_rgb(d.color, "RG") + "%s w %s %s m %s %s l S\n" % [_n(d.radius * 2), _n(d.at.x), _n(d.at.y), _n(d.at.x), _n(d.at.y)])
	for g in doc.groups:
		if g.marker:
			for s in g.strokes:
				_stroke(out, s)
	out.append(_alpha(1.0))
	for l: Dictionary in drawing.labels:
		_text(out, {"x": l.at.x, "y": l.at.y, "w": 1200.0, "text": l.text, "size": l.size, "color": "#5d6b82", "font": "dodum"})
	for b in doc.blocks:
		_text(out, b)
		if b.get("label", "") != "":
			_text(out, {"x": float(b.x) - 190.0, "y": b.y, "w": 180.0, "text": b.label, "size": 30, "color": "#5d6b82", "font": "dodum", "step": TextLayout.step_of(b)})
	for g in doc.groups:
		if not g.marker:
			for s in g.strokes:
				_stroke(out, s)
	var content := _stream("", "".join(out).to_utf8_buffer())
	_pages.append(_reserve())
	_objects[_pages[-1] - 1] = ("<< /Type /Page /Parent %d 0 R /MediaBox [0 0 %s %s] /Contents %d 0 R /Resources << /ExtGState %d 0 R /Font @FONTS@ >> /Group << /S /Transparency /CS /DeviceRGB >> >>" % [_tree_ref, _n(doc.size.x * POINT), _n(doc.size.y * POINT), content, _states_ref]).to_utf8_buffer()


func _stroke(out: PackedStringArray, s: Stroke) -> void:
	var n := s.line.size()
	if n == 0:
		return
	var p := InkMath.pen(s.tool)
	out.append(_alpha(p.alpha + p.alpha_gain * 0.55, s.is_marker()))
	var thin := s.radii[0]
	var thick := thin
	for r in s.radii:
		thin = minf(thin, r)
		thick = maxf(thick, r)
	if n == 1 or thick - thin < 0.25: # 굵기가 한결같으면 선 하나로 적는다
		out.append(_rgb(s.color, "RG") + "%s w %s %s m" % [_n(thin + thick), _n(s.line[0].x), _n(s.line[0].y)])
		for i in range(mini(1, n - 1), n):
			out.append(" %s %s l" % [_n(s.line[i].x), _n(s.line[i].y)])
		out.append(" S\n")
		return
	# 굵기가 달라지면 양옆을 따라 도는 면으로 적고, 양 끝을 둥글게 막는다
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for i in n:
		var d := (s.line[mini(i + 1, n - 1)] - s.line[maxi(i - 1, 0)]).normalized().orthogonal() * s.radii[i]
		left.append(s.line[i] + d)
		right.append(s.line[i] - d)
	right.reverse()
	left.append_array(right)
	out.append(_rgb(s.color, "rg") + "%s %s m" % [_n(left[0].x), _n(left[0].y)])
	for i in range(1, left.size()):
		out.append(" %s %s l" % [_n(left[i].x), _n(left[i].y)])
	out.append(" h")
	for i: int in [0, n - 1]:
		out.append(_disc(s.line[i], s.radii[i]))
	for i in range(1, n - 1): # 꺾인 곳의 빈틈을 메운다
		if (s.line[i] - s.line[i - 1]).dot(s.line[i + 1] - s.line[i]) < 0.0:
			out.append(_disc(s.line[i], s.radii[i]))
	out.append(" f\n")


static func _disc(c: Vector2, r: float) -> String:
	# 면이 도는 쪽과 같은 쪽으로 돌아야 겹친 곳이 비지 않는다
	var k := r * 0.5523
	var out := " %s %s m" % [_n(c.x + r), _n(c.y)]
	for q: Array in [[r, k, k, r, 0, r], [-k, r, -r, k, -r, 0], [-r, -k, -k, -r, 0, -r], [k, -r, r, -k, r, 0]]:
		out += " %s %s %s %s %s %s c" % [_n(c.x + q[0]), _n(c.y + q[1]), _n(c.x + q[2]), _n(c.y + q[3]), _n(c.x + q[4]), _n(c.y + q[5])]
	return out


func _text(out: PackedStringArray, b: Dictionary) -> void:
	var text := String(b.get("text", ""))
	if text == "":
		return
	var para := TextLayout.lay(b)
	var ts := TextServerManager.get_primary_interface()
	out.append(_rgb(Color(b.get("color", "#1d2430")), "rg") + "BT\n")
	for i in para.get_line_count():
		var x := float(b.x)
		var y := TextLayout.baseline(b, i)
		for g: Dictionary in ts.shaped_text_get_glyphs(para.get_line_rid(i)):
			if g.index > 0 and g.font_rid.is_valid():
				var f := _font(g.font_rid, b.get("font", "dodum"))
				if f.is_empty(): # 글꼴에 없는 글자(이모지 따위)는 건너뛴다
					x += g.advance
					continue
				f.glyphs[g.index] = text.substr(g.start, g.end - g.start) if g.start < text.length() else ""
				out.append("/%s %d Tf 1 0 0 -1 %s %s Tm <%04X> Tj\n" % [f.name, int(g.font_size), _n(x + g.offset.x), _n(y + g.offset.y), g.index])
			x += g.advance
	out.append("ET\n")


func _font(rid: RID, id: String) -> Dictionary:
	var file := TextLayout.font(id)
	if not rid in file.get_rids():
		return {}
	if not _fonts.has(id):
		_fonts[id] = {"name": "F%d" % (_fonts.size() + 1), "file": file, "glyphs": {}}
	return _fonts[id]


func finish(title: String) -> PackedByteArray:
	var rows := PackedStringArray()
	for id: String in _fonts:
		rows.append("/%s %d 0 R" % [_fonts[id].name, _embed(_fonts[id])])
	var fonts := "<< %s >>" % " ".join(rows)
	for p in _pages:
		_objects[p - 1] = _objects[p - 1].get_string_from_utf8().replace("@FONTS@", fonts).to_utf8_buffer()
	var states := PackedStringArray()
	for key: String in _alphas:
		var a := String.num(int(key.substr(1)) / 100.0, 2)
		states.append("/%s << /Type /ExtGState /ca %s /CA %s /BM /%s >>" % [key, a, a, "Multiply" if key[0] == "M" else "Normal"])
	_objects[_states_ref - 1] = ("<< %s >>" % " ".join(states)).to_utf8_buffer()
	_objects[_tree_ref - 1] = ("<< /Type /Pages /Count %d /Kids [%s] >>" % [_pages.size(), " ".join(_pages.map(func(p: int) -> String: return "%d 0 R" % p))]).to_utf8_buffer()
	var root := _object("<< /Type /Catalog /Pages %d 0 R /Lang (ko-KR) >>" % _tree_ref)
	var info := _object("<< /Title <%s> /Producer (SeatMate notes) >>" % _utf16(title, true))
	var out := "%PDF-1.7\n".to_ascii_buffer()
	out.append_array(PackedByteArray([0x25, 0xE2, 0xE3, 0xCF, 0xD3, 0x0A]))
	var places := PackedInt64Array()
	for i in _objects.size():
		places.append(out.size())
		out.append_array(("%d 0 obj\n" % (i + 1)).to_ascii_buffer())
		out.append_array(_objects[i])
		out.append_array("\nendobj\n".to_ascii_buffer())
	var table := out.size()
	var tail := "xref\n0 %d\n0000000000 65535 f \n" % (_objects.size() + 1)
	for p in places:
		tail += "%010d 00000 n \n" % p
	tail += "trailer\n<< /Size %d /Root %d 0 R /Info %d 0 R >>\nstartxref\n%d\n%%%%EOF\n" % [_objects.size() + 1, root, info, table]
	out.append_array(tail.to_ascii_buffer())
	return out


static func _utf16(text: String, mark := false) -> String:
	var hex := "FEFF" if mark else ""
	for i in text.length():
		var c := text.unicode_at(i)
		if c > 0xFFFF:
			c -= 0x10000
			hex += "%04X%04X" % [0xD800 + (c >> 10), 0xDC00 + (c & 0x3FF)]
		else:
			hex += "%04X" % c
	return hex


func _embed(f: Dictionary) -> int:
	var file: FontFile = f.file
	var glyphs: Dictionary = f.glyphs
	var data := FontSubset.subset(file.data, glyphs.keys())
	var stream := _stream("/Length1 %d" % data.size(), data)
	var name := "SMNOTE+" + file.get_font_name().replace(" ", "")
	var up := file.get_ascent(1000)
	var down := file.get_descent(1000)
	var about := _object("<< /Type /FontDescriptor /FontName /%s /Flags 4 /FontBBox [-200 -%d 1200 %d] /ItalicAngle 0 /Ascent %d /Descent -%d /CapHeight %d /StemV 80 /FontFile2 %d 0 R >>" % [name, down, up, up, down, int(up * 0.75), stream])
	var ts := TextServerManager.get_primary_interface()
	var widths := PackedStringArray()
	var names := PackedStringArray()
	var order := glyphs.keys()
	order.sort()
	for g: int in order:
		widths.append("%d [%s]" % [g, _n(ts.font_get_glyph_advance(file.get_rids()[0], 1000, g).x)])
		if glyphs[g] != "":
			names.append("<%04X> <%s>" % [g, _utf16(glyphs[g])])
	var child := _object("<< /Type /Font /Subtype /CIDFontType2 /BaseFont /%s /CIDSystemInfo << /Registry (Adobe) /Ordering (Identity) /Supplement 0 >> /FontDescriptor %d 0 R /DW 1000 /W [%s] /CIDToGIDMap /Identity >>" % [name, about, " ".join(widths)])
	var map := "/CIDInit /ProcSet findresource begin\n12 dict begin\nbegincmap\n/CIDSystemInfo << /Registry (Adobe) /Ordering (UCS) /Supplement 0 >> def\n/CMapName /Adobe-Identity-UCS def\n/CMapType 2 def\n1 begincodespacerange\n<0000> <FFFF>\nendcodespacerange\n"
	for i in range(0, names.size(), 100):
		var part := names.slice(i, i + 100)
		map += "%d beginbfchar\n%s\nendbfchar\n" % [part.size(), "\n".join(part)]
	map += "endcmap\nCMapName currentdict /CMap defineresource pop\nend\nend"
	var to_text := _stream("", map.to_ascii_buffer())
	return _object("<< /Type /Font /Subtype /Type0 /BaseFont /%s /Encoding /Identity-H /DescendantFonts [%d 0 R] /ToUnicode %d 0 R >>" % [name, child, to_text])

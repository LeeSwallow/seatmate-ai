extends RefCounted
## 예전 앱(SeatMate 웹판)의 일지를 노트로 옮긴다. 원본 파일은 읽기만 한다.
## 하루가 한 페이지다. 다시 불러도 겹치지 않고, 여기서 고친 글은 덮어쓰지 않는다.

const Library := preload("library.gd")
const TextLayout := preload("text_layout.gd")
const Templates := preload("templates.gd")

const SOURCE := "seatmate-web"


## 저장 파일(companion.json)에서 일지만 꺼낸다. { rev, data } 꼴과 data만 있는 꼴을 모두 읽는다.
static func read(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {"error": "파일을 열 수 없습니다."}
	var raw: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if raw is Dictionary and raw.get("data") is Dictionary:
		raw = raw.data
	if not raw is Dictionary or not raw.get("journal") is Array:
		return {"error": "일지가 들어 있는 파일이 아닙니다."}
	var entries: Array[Dictionary] = []
	for e: Variant in raw.journal:
		if e is Dictionary and String(e.get("text", "")) != "" and String(e.get("day", "")).length() == 10:
			entries.append(e)
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.at < b.at)
	return {"entries": entries}


static func run(library: Library, path: String) -> Dictionary:
	var got := read(path)
	if got.has("error"):
		return got
	var book := {}
	for b: Dictionary in library.books:
		if b.get("source", "") == SOURCE:
			book = b
	var out := {"added": 0, "updated": 0, "kept": 0, "pages": 0, "book": ""}
	if got.entries.is_empty():
		return out
	if book.is_empty():
		book = library.add_book("일지", {"private": true, "source": SOURCE, "color": "#7a5c8e"})
	out.book = book.id
	var days := {}
	for e: Dictionary in got.entries:
		if not days.has(e.day):
			days[e.day] = []
		days[e.day].append(e)
	var order := days.keys()
	order.sort()
	for day: String in order:
		_day(library, book, day, days[day], out)
	library.close()
	return out


static func _day(library: Library, book: Dictionary, day: String, entries: Array, out: Dictionary) -> void:
	var mine: Array[String] = []
	for id: String in book.pages:
		if library.pages[id].get("source_day", "") == day:
			mine.append(id)
	var left: Array = entries.duplicate()
	for id in mine:
		var doc := library.open_now(id)
		var next: Array[Dictionary] = []
		var touched := false
		for b in doc.blocks:
			var c := b.duplicate(true)
			for e: Dictionary in entries:
				if c.get("source", {}).get("id", "") != e.id:
					continue
				left.erase(e)
				if float(e.get("edited", e.at)) > float(c.source.edited):
					if c.text.sha256_text() == c.source.hash:
						c.text = e.text
						c.source = _mark(e)
						touched = true
						out.updated += 1
					else:
						out.kept += 1
			next.append(c)
		if touched:
			doc.set_blocks(next, "일지 옮기기")
	if left.is_empty():
		return
	var page := mine[-1] if not mine.is_empty() else _page(library, book, day, 1, out)
	var doc := library.open_now(page)
	var rule := Templates.rule(doc.template, doc.size)
	var y: float = rule.first - rule.step
	for b in doc.blocks:
		y = maxf(y, TextLayout.box(b).end.y + rule.step)
	var blocks: Array[Dictionary] = doc.blocks.duplicate()
	var part := maxi(mine.size(), 1)
	for e: Dictionary in left:
		var b := {
			"id": "j" + String(e.id), "x": rule.left, "y": y, "w": rule.right - rule.left, "text": String(e.text),
			"size": 46, "font": "dodum", "color": "#1d2430", "step": rule.step, "label": _time(e.at), "source": _mark(e),
		}
		var high := TextLayout.box(b).size.y
		if not blocks.is_empty() and y + high > rule.bottom:
			doc.set_blocks(blocks, "일지 옮기기")
			part += 1
			page = _page(library, book, day, part, out)
			doc = library.open_now(page)
			blocks = []
			b.y = rule.first - rule.step
		blocks.append(b)
		y = float(b.y) + high + rule.step
		out.added += 1
	doc.set_blocks(blocks, "일지 옮기기")
	library.save_now()


static func _page(library: Library, book: Dictionary, day: String, part: int, out: Dictionary) -> String:
	var d := day.split("-")
	var title := "%d년 %d월 %d일" % [int(d[0]), int(d[1]), int(d[2])]
	# 날짜 순서대로 끼워 넣는다
	var at := 0
	for id: String in book.pages:
		if library.pages[id].get("source_day", "") <= day:
			at = book.pages.find(id) + 1
	out.pages += 1
	return library.add_page(book.id, {"title": title if part == 1 else "%s (%d)" % [title, part], "source_day": day, "links": [{"kind": "day", "date": day}]}, at)


static func _mark(e: Dictionary) -> Dictionary:
	return {"from": SOURCE, "id": e.id, "at": e.at, "edited": e.get("edited", e.at), "hash": String(e.text).sha256_text()}


static func _time(ms: float) -> String:
	var shift: int = Time.get_time_zone_from_system().bias * 60
	return Time.get_time_string_from_unix_time(int(ms / 1000.0) + shift).left(5)

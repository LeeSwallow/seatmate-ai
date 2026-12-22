extends RefCounted
## 속지. data/templates.json에 한 덩어리를 더하면 새 속지가 생긴다.
## 길이는 0.1mm이고, 음수는 오른쪽이나 아래 끝에서 잰 거리다.

static var _data := _load()


static func _load() -> Dictionary:
	var dir := (new() as RefCounted).get_script().resource_path.get_base_dir() as String
	var raw: Variant = JSON.parse_string(FileAccess.get_file_as_string(dir.path_join("../data/templates.json").simplify_path()))
	return raw if raw is Dictionary else {"sizes": {"a4": [2100, 2970]}, "templates": []}


static func all() -> Array:
	return _data.templates


static func get_template(id: String) -> Dictionary:
	for t: Dictionary in _data.templates:
		if t.id == id:
			return t
	return {"id": id, "name": id, "rule": {"first": 200, "step": 80, "left": 120, "right": -120}, "items": []}


static func size_of(id: String) -> Vector2:
	var s: Array = _data.sizes.get(id, [2100, 2970])
	return Vector2(s[0], s[1])


static func _edge(v: float, most: float) -> float:
	return v if v >= 0.0 else most + v


## 글상자를 줄에 맞출 때 쓰는 값. { first, step, left, right, bottom }
static func rule(id: String, page: Vector2) -> Dictionary:
	var r: Dictionary = get_template(id).get("rule", {})
	return {
		"first": float(r.get("first", 200)),
		"step": float(r.get("step", 80)),
		"left": _edge(r.get("left", 120), page.x),
		"right": page.x + float(r.get("right", -120)),
		"bottom": page.y + float(r.get("bottom", -120)),
	}


## 화면과 PDF가 함께 쓰는 그림 목록.
## lines: [{a, b, width, color}], dots: [{at, radius, color}], labels: [{text, at, size}]
static func drawing(id: String, page: Vector2) -> Dictionary:
	var lines: Array[Dictionary] = []
	var dots: Array[Dictionary] = []
	var labels: Array[Dictionary] = []
	for item: Dictionary in get_template(id).items:
		var color := Color(item.get("color", "#5d6b82"))
		match item.kind:
			"rows":
				var y := _edge(item.from, page.y)
				var right := page.x + float(item.right)
				while y <= page.y + float(item.to) + 0.01:
					lines.append({"a": Vector2(item.left, y), "b": Vector2(right, y), "width": float(item.width), "color": color})
					y += float(item.step)
			"columns":
				var x := _edge(item.from, page.x)
				while x <= page.x + float(item.to) + 0.01:
					lines.append({"a": Vector2(x, item.top), "b": Vector2(x, page.y + float(item.bottom)), "width": float(item.width), "color": color})
					x += float(item.step)
			"line":
				var a := Vector2(_edge(item.a[0], page.x), _edge(item.a[1], page.y))
				var b := Vector2(_edge(item.b[0], page.x), _edge(item.b[1], page.y))
				if item.get("stretch") == "x":
					b.x = page.x
				elif item.get("stretch") == "y":
					b.y = page.y
				lines.append({"a": a, "b": b, "width": float(item.width), "color": color})
			"dots":
				var y := float(item.from[1])
				while y <= page.y + float(item.to[1]):
					var x := float(item.from[0])
					while x <= page.x + float(item.to[0]):
						dots.append({"at": Vector2(x, y), "radius": float(item.radius), "color": color})
						x += float(item.step)
					y += float(item.step)
			"label":
				labels.append({"text": item.text, "at": Vector2(_edge(item.at[0], page.x), _edge(item.at[1], page.y)), "size": float(item.size)})
	return {"lines": lines, "dots": dots, "labels": labels}

extends RefCounted
## 트루타입 글꼴에서 쓴 글자의 모양만 남긴다. PDF에 넣는 크기를 줄인다(7MB → 수십 KB).
## 글자 번호는 그대로 두고 쓰지 않은 글자의 모양만 비운다.

const KEEP := ["cvt ", "fpgm", "glyf", "head", "hhea", "hmtx", "loca", "maxp", "prep"]


static func subset(data: PackedByteArray, glyphs: Array) -> PackedByteArray:
	var tables := _tables(data)
	if not tables.has("glyf") or not tables.has("loca"):
		return data # CFF 글꼴은 통째로 넣는다
	var long := _u16(data, tables.head.x + 50) == 1
	var count := _u16(data, tables.maxp.x + 4)
	var loca: int = tables.loca.x
	var glyf: int = tables.glyf.x
	var at := func(i: int) -> int:
		return _u32(data, loca + i * 4) if long else _u16(data, loca + i * 2) * 2
	# 합쳐 만든 글자는 재료가 되는 글자도 남긴다
	var keep := {0: true}
	var todo: Array = glyphs.duplicate()
	while not todo.is_empty():
		var g: int = todo.pop_back()
		if keep.has(g) and g != 0 or g < 0 or g >= count:
			continue
		keep[g] = true
		var from: int = glyf + at.call(g)
		var to: int = glyf + at.call(g + 1)
		if to - from < 10 or _u16(data, from) < 0x8000:
			continue
		var p := from + 10
		while true:
			var flags := _u16(data, p)
			var part := _u16(data, p + 2)
			if not keep.has(part):
				todo.append(part)
			p += 4 + (4 if flags & 1 else 2)
			if flags & 8: p += 2
			elif flags & 0x40: p += 4
			elif flags & 0x80: p += 8
			if not flags & 0x20:
				break
	var shapes := PackedByteArray()
	var places := PackedByteArray()
	places.resize((count + 1) * 4)
	var order := keep.keys()
	order.sort()
	var next := 0
	for i in order.size():
		var g: int = order[i]
		for k in range(next, g + 1):
			_put32(places, k * 4, shapes.size())
		next = g + 1
		shapes.append_array(data.slice(glyf + at.call(g), glyf + at.call(g + 1)))
		while shapes.size() % 4:
			shapes.append(0)
	for k in range(next, count + 1):
		_put32(places, k * 4, shapes.size())
	var parts := {}
	for name: String in KEEP:
		if tables.has(name):
			parts[name] = data.slice(tables[name].x, tables[name].x + tables[name].y)
	parts.glyf = shapes
	parts.loca = places
	parts.head[50] = 0
	parts.head[51] = 1
	return _write(parts)


static func _write(parts: Dictionary) -> PackedByteArray:
	var names := parts.keys()
	names.sort()
	var n := names.size()
	var power := 1
	var log2 := 0
	while power * 2 <= n:
		power *= 2
		log2 += 1
	var out := PackedByteArray([0, 1, 0, 0, 0, n, 0, power * 16, 0, log2, 0, (n - power) * 16])
	var head := out.size()
	out.resize(head + n * 16)
	for i in n:
		var body: PackedByteArray = parts[names[i]]
		var row := head + i * 16
		var tag: PackedByteArray = String(names[i]).to_ascii_buffer()
		for k in 4:
			out[row + k] = tag[k]
		_put32(out, row + 8, out.size())
		_put32(out, row + 12, body.size())
		out.append_array(body)
		while out.size() % 4:
			out.append(0)
	return out


static func _tables(data: PackedByteArray) -> Dictionary:
	var out := {}
	for i in _u16(data, 4):
		var row := 12 + i * 16
		out[data.slice(row, row + 4).get_string_from_ascii()] = Vector2i(_u32(data, row + 8), _u32(data, row + 12))
	return out


static func _u16(d: PackedByteArray, i: int) -> int:
	return d[i] << 8 | d[i + 1]


static func _u32(d: PackedByteArray, i: int) -> int:
	return d[i] << 24 | d[i + 1] << 16 | d[i + 2] << 8 | d[i + 3]


static func _put32(d: PackedByteArray, i: int, v: int) -> void:
	d[i] = v >> 24 & 255
	d[i + 1] = v >> 16 & 255
	d[i + 2] = v >> 8 & 255
	d[i + 3] = v & 255

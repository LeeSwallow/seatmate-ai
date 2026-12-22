extends RefCounted
## 필기를 담는 바이너리 형식 SMNK 1판. 자세한 모양은 docs/modules/notes.md에 있다.
##
## 파일은 머리글 하나와 이어지는 묶음(frame)이다. 묶음마다 길이와 확인값이 있어서
## 뒤가 잘리거나 한 묶음이 망가져도 나머지는 읽는다. 모르는 종류의 묶음은 버리지 않고 돌려준다.
##   머리글: "SMNK" | 판(u8) | 0(u8) | 0(u16)
##   묶음:   0xA5 | 종류(u8) | 길이(u32) | 확인값(8바이트, 내용의 MD5 앞부분) | 내용

const Stroke := preload("stroke.gd")

const VERSION := 1
const SYNC := 0xA5
const HEAD := 14 # 묶음 머리의 크기

## STROKES 획, REMOVE 지운 획의 번호, BLOCKS 글상자, END 여기까지 다 썼다는 표시
enum Kind { STROKES = 1, REMOVE = 2, BLOCKS = 3, END = 9 }
enum { WIDE = 1, PRESSURE = 2, GAPS = 4, TILT = 8, XF = 16, META = 32 }


static func header() -> PackedByteArray:
	var out := "SMNK".to_ascii_buffer()
	out.append_array(PackedByteArray([VERSION, 0, 0, 0]))
	return out


static func frame(kind: int, body: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray([SYNC, kind])
	out.resize(HEAD)
	out.encode_u32(2, body.size())
	var sum := _sum(body)
	for i in 8:
		out[6 + i] = sum[i]
	out.append_array(body)
	return out


static func _sum(body: PackedByteArray) -> PackedByteArray:
	var h := HashingContext.new()
	h.start(HashingContext.HASH_MD5)
	if not body.is_empty():
		h.update(body)
	return h.finish()


## 묶음을 차례로 꺼낸다. 망가진 묶음은 건너뛰고 다음 표식을 찾는다.
## 결과: { frames: [{kind, body}], damaged: 읽지 못한 곳이 있는가, version }
static func frames(data: PackedByteArray, with_header := true) -> Dictionary:
	var out: Array[Dictionary] = []
	var damaged := false
	var version := VERSION
	var at := 0
	if with_header:
		if data.size() < 8 or data.slice(0, 4).get_string_from_ascii() != "SMNK":
			return {"frames": out, "damaged": true, "version": 0}
		version = data[4]
		at = 8
	var n := data.size()
	while at < n:
		if data[at] == SYNC and at + HEAD <= n:
			var length := data.decode_u32(at + 2)
			if at + HEAD + length <= n:
				var body := data.slice(at + HEAD, at + HEAD + length)
				if _sum(body).slice(0, 8) == data.slice(at + 6, at + HEAD):
					out.append({"kind": data[at + 1], "body": body})
					at += HEAD + length
					continue
		damaged = true
		at = data.find(SYNC, at + 1)
		if at < 0:
			break
	return {"frames": out, "damaged": damaged, "version": version}


static func pack_json(value: Variant) -> PackedByteArray:
	return _squeeze(JSON.stringify(value).to_utf8_buffer())


static func unpack_json(body: PackedByteArray) -> Variant:
	return JSON.parse_string(_expand(body).get_string_from_utf8())


static func _squeeze(raw: PackedByteArray) -> PackedByteArray:
	var out := PackedByteArray()
	out.resize(4)
	out.encode_u32(0, raw.size())
	if not raw.is_empty():
		out.append_array(raw.compress(FileAccess.COMPRESSION_ZSTD))
	return out


static func _expand(body: PackedByteArray) -> PackedByteArray:
	var size := body.decode_u32(0) if body.size() >= 4 else 0
	return body.slice(4).decompress(size, FileAccess.COMPRESSION_ZSTD) if size > 0 else PackedByteArray()


static func pack_strokes(strokes: Array[Stroke]) -> PackedByteArray:
	var raw := PackedByteArray()
	raw.resize(4)
	raw.encode_u32(0, strokes.size())
	for s in strokes:
		raw.append_array(_write(s))
	return _squeeze(raw)


static func _write(s: Stroke) -> PackedByteArray:
	var n := s.points.size()
	var meta := s.extra.duplicate()
	if not s.fit.is_empty():
		meta["fit"] = s.fit
	var note := JSON.stringify(meta).to_utf8_buffer() if not meta.is_empty() else PackedByteArray()
	var pressed := s.pressure.size() == n
	var timed := s.gaps.size() == n
	var leaning := s.tilt.size() == n
	# 이웃한 점의 차이를 적는다. 차이가 51mm나 6.5초를 넘는 드문 획만 네 바이트를 쓴다
	var dx := PackedInt32Array()
	var dy := PackedInt32Array()
	dx.resize(n)
	dy.resize(n)
	var wide := false
	var px := 0
	var py := 0
	var pts := s.points
	for i in n:
		var v := pts[i]
		var x := roundi(v.x * Stroke.GRID)
		var y := roundi(v.y * Stroke.GRID)
		var ax := x - px
		var ay := y - py
		if i > 0 and (absi(ax) > 32767 or absi(ay) > 32767):
			wide = true
		dx[i] = ax
		dy[i] = ay
		px = x
		py = y
	if timed and not wide:
		for g in s.gaps:
			if g > 65535:
				wide = true
				break
	var flags := (WIDE if wide else 0) | (PRESSURE if pressed else 0) | (GAPS if timed else 0) | (TILT if leaning else 0)
	flags |= (XF if s.xf != Transform2D.IDENTITY else 0) | (META if not note.is_empty() else 0)
	var each := 4 if wide else 2
	var out := PackedByteArray()
	var size := 50 + (24 if flags & XF else 0) + (4 + note.size() if flags & META else 0)
	size += maxi(n - 1, 0) * each * 2 + (n * 2 if pressed else 0) + (n * each if timed else 0) + (n * 2 if leaning else 0)
	out.resize(size)
	out.encode_u32(0, s.id)
	out.encode_u32(4, s.order)
	out[8] = s.tool
	out[9] = flags
	out.encode_u32(10, s.color.to_rgba32())
	out.encode_double(14, s.width)
	out.encode_double(22, s.grain)
	out.encode_double(30, s.started)
	out.encode_u32(38, n)
	if n > 0:
		out.encode_s32(42, dx[0])
		out.encode_s32(46, dy[0])
	var at := 50
	if flags & XF:
		for k in 3:
			out.encode_float(at + k * 8, s.xf[k].x)
			out.encode_float(at + k * 8 + 4, s.xf[k].y)
		at += 24
	if flags & META:
		out.encode_u32(at, note.size())
		for k in note.size():
			out[at + 4 + k] = note[k]
		at += 4 + note.size()
	if wide:
		for i in range(1, n):
			out.encode_s32(at, dx[i])
			at += 4
		for i in range(1, n):
			out.encode_s32(at, dy[i])
			at += 4
	else:
		for i in range(1, n):
			out.encode_s16(at, dx[i])
			at += 2
		for i in range(1, n):
			out.encode_s16(at, dy[i])
			at += 2
	if pressed:
		for v in s.pressure:
			out.encode_u16(at, clampi(roundi(v * 1024.0), 0, 65535)) # 윈도우 잉크는 0..1024 단계다
			at += 2
	if timed:
		for g in s.gaps:
			if wide:
				out.encode_u32(at, g)
			else:
				out.encode_u16(at, g)
			at += each
	if leaning:
		for v in s.tilt:
			out.encode_s8(at, clampi(roundi(v.x * 90.0), -127, 127)) # 1도 단위
			out.encode_s8(at + 1, clampi(roundi(v.y * 90.0), -127, 127))
			at += 2
	return out


static func unpack_strokes(body: PackedByteArray) -> Array[Stroke]:
	var raw := _expand(body)
	var out: Array[Stroke] = []
	if raw.size() < 4:
		return out
	var at := 4
	for _i in raw.decode_u32(0):
		if at + 50 > raw.size():
			break
		var s := Stroke.new()
		s.id = raw.decode_u32(at)
		s.order = raw.decode_u32(at + 4)
		s.tool = raw[at + 8]
		var flags := raw[at + 9]
		s.color = Color.hex(raw.decode_u32(at + 10))
		s.width = raw.decode_double(at + 14)
		s.grain = raw.decode_double(at + 22)
		s.started = raw.decode_double(at + 30)
		var n := raw.decode_u32(at + 38)
		var x := raw.decode_s32(at + 42)
		var y := raw.decode_s32(at + 46)
		at += 50
		if flags & XF:
			s.xf = Transform2D(Vector2(raw.decode_float(at), raw.decode_float(at + 4)), Vector2(raw.decode_float(at + 8), raw.decode_float(at + 12)), Vector2(raw.decode_float(at + 16), raw.decode_float(at + 20)))
			at += 24
		if flags & META:
			var size := raw.decode_u32(at)
			var meta: Dictionary = JSON.parse_string(raw.slice(at + 4, at + 4 + size).get_string_from_utf8())
			s.fit = meta.get("fit", {})
			meta.erase("fit")
			s.extra = meta
			at += 4 + size
		var pts := PackedVector2Array()
		pts.resize(n)
		if n > 0:
			pts[0] = Vector2(x, y) / Stroke.GRID
		var each := 4 if flags & WIDE else 2
		var across := at
		var down := at + maxi(n - 1, 0) * each
		if flags & WIDE:
			for i in range(1, n):
				x += raw.decode_s32(across)
				y += raw.decode_s32(down)
				across += 4
				down += 4
				pts[i] = Vector2(x, y) / Stroke.GRID
		else:
			for i in range(1, n):
				x += raw.decode_s16(across)
				y += raw.decode_s16(down)
				across += 2
				down += 2
				pts[i] = Vector2(x, y) / Stroke.GRID
		at = down
		s.points = pts
		if flags & PRESSURE:
			var p := PackedFloat32Array()
			p.resize(n)
			for i in n:
				p[i] = raw.decode_u16(at) / 1024.0
				at += 2
			s.pressure = p
		if flags & GAPS:
			var g := PackedInt32Array()
			g.resize(n)
			for i in n:
				g[i] = raw.decode_u32(at) if each == 4 else raw.decode_u16(at)
				at += each
			s.gaps = g
		if flags & TILT:
			var t := PackedVector2Array()
			t.resize(n)
			for i in n:
				t[i] = Vector2(raw.decode_s8(at), raw.decode_s8(at + 1)) / 90.0
				at += 2
			s.tilt = t
		out.append(s)
	return out

## 하루의 빛. 시각을 넣으면 그 순간의 빛이 나온다. 색은 선형(linear) 값이다. (웹 light.ts)

const Data := preload("../core/data.gd")

const COLORS := ["top", "bottom", "city", "sun", "room"]
static var _rows: Array = []

static func at(hour: float, theme := "auto") -> Dictionary:
	if theme == "sunset":
		return _day(18.3)
	if theme == "snow":
		return _day(22).merged({ shaft = 0.0, roomPower = 0.85 }, true)
	var light := _day(hour)
	if theme != "rain":
		return light
	# 비구름은 해를 가리고 색을 빼앗는다. 대신 스탠드를 일찍 켠다
	var gray := Color("#8b99a8").srgb_to_linear()
	var dim: float = 1 - light.night * 0.75
	light.top = light.top.lerp(gray * (0.55 * dim), 0.8)
	light.bottom = light.bottom.lerp(gray * dim, 0.75)
	light.city = light.city.lerp(gray * (0.5 * dim), 0.6)
	light.sun = Color("#c9d6e6").srgb_to_linear()
	light.sunPower *= 0.18
	light.room = light.room.lerp(Color("#a9b6c6").srgb_to_linear(), 0.6)
	light.roomPower *= 0.85
	light.lamp = maxf(light.lamp, 1.8)
	light.screen = maxf(light.screen, 0.4)
	light.shaft = 0.0
	light.dust *= 0.15
	return light

static func mix(a: Dictionary, b: Dictionary, t: float) -> Dictionary:
	var out := {}
	for key: String in a:
		out[key] = a[key].lerp(b[key], t) if a[key] is Color else lerpf(a[key], b[key], t)
	return out

static func _day(hour: float) -> Dictionary:
	if _rows.is_empty():
		for row: Dictionary in Data.of("light"):
			var r := row.duplicate()
			for c: String in COLORS:
				r[c] = Color(r[c]).srgb_to_linear()
			_rows.append(r)
	for i in range(1, _rows.size()):
		if _rows[i].hour > hour:
			return mix(_rows[i - 1], _rows[i], (hour - _rows[i - 1].hour) / (_rows[i].hour - _rows[i - 1].hour))
	return _rows[-1].duplicate()

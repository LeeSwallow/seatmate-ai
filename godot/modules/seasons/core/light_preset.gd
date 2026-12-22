extends RefCounted
## 계절의 빛. 하루의 빛(game/data/light.json과 같은 이름들) 위에 덮는 값이다. 낮에는 거의 건드리지 않는다.
##   { "follow": "night", "weight": 1.0, "values": { "room": "#c89a72", "lamp": 3.6 } }
## follow가 "night"이면 어두운 만큼만, "always"면 늘 덮는다.


## base의 색은 선형 Color여야 한다(본 앱의 Daylight가 내는 값과 같다)
static func over(base: Dictionary, preset: Dictionary) -> Dictionary:
	var out := base.duplicate()
	var values: Dictionary = preset.get("values", {})
	var weight: float = preset.get("weight", 1.0)
	if preset.get("follow", "night") == "night":
		weight *= float(base.get("night", 0.0))
	if weight <= 0.0:
		return out
	for name: String in values:
		var now: Variant = base.get(name)
		if now is Color and values[name] is String and Color.html_is_valid(values[name]):
			out[name] = (now as Color).lerp(Color(values[name]).srgb_to_linear(), weight)
		elif (now is float or now is int) and (values[name] is float or values[name] is int):
			out[name] = lerpf(now, values[name], weight)
	return out

extends RefCounted
## 만들어진 Theme의 색 이름표(Seat)를 바꾸고, 그 색을 쓰던 판과 글자를 함께 칠한다.

## theme_builder가 섞어 만드는 색. 올렸을 때와 눌렀을 때의 색이 여기에 있다: [바탕, 섞는 색, 비율]
const MIXES := [
	["accent", "accent_down", 0.5], ["accent_soft", "accent", 0.12], ["accent_soft", "accent", 0.24],
	["inset", "text", 0.06], ["inset", "text", 0.12], ["surface", "text", 0.05], ["line", "inset", 0.45],
]


static func apply(base: Theme, colors: Dictionary) -> Theme:
	var out: Theme = base.duplicate() # 글꼴과 판은 나눠 쓰고, 바꾸는 판만 새로 만든다
	var old := {}
	var new := {}
	for name in base.get_color_list("Seat"):
		old[name] = base.get_color(name, "Seat")
		new[name] = Color(colors[name]) if colors.has(name) else old[name]
	var swap: Dictionary = {}
	for m: Array in MIXES:
		if old.has(m[0]) and old.has(m[1]):
			swap[old[m[0]].lerp(old[m[1]], m[2]).to_html()] = new[m[0]].lerp(new[m[1]], m[2])
	for name: String in colors:
		if old.has(name):
			swap[old[name].to_html()] = new[name]
	for type in base.get_type_list():
		for name in base.get_color_list(type):
			var to: Variant = _find(base.get_color(name, type), swap)
			if to != null and type != "Seat":
				out.set_color(name, type, to)
		for name in base.get_stylebox_list(type):
			var b := base.get_stylebox(name, type)
			if b is StyleBoxFlat:
				var made: StyleBoxFlat = null
				for part in ["bg_color", "border_color", "shadow_color"]:
					var to: Variant = _find(b.get(part), swap)
					if to != null:
						if made == null:
							made = b.duplicate()
						made.set(part, to)
				if made:
					out.set_stylebox(name, type, made)
	for name: String in colors:
		out.set_color(name, "Seat", new.get(name, Color(colors[name])))
	return out


# 투명도만 다른 색도 같은 색으로 본다. 완전히 투명한 색은 두고 간다
static func _find(c: Color, swap: Dictionary) -> Variant:
	if c.a == 0.0:
		return null
	var hit: Variant = swap.get(c.to_html())
	if hit != null:
		return hit
	hit = swap.get(Color(c, 1.0).to_html())
	return Color(hit, c.a) if hit != null else null

## 책상 위 높이. 손끝과 손목이 파묻히지 않게 한다. (웹 config/desk.ts의 groundAt)

const Data := preload("../core/data.gd")

static var DESK: float = Data.of("desk").desk
static var surfaces: Array = Data.of("desk").surfaces

static func ground_at(x: float, z: float) -> float:
	var top := 0.0
	for s: Dictionary in surfaces:
		var u: float = absf(x - s.x) / (s.width / 2)
		var v: float = absf(z - s.z) / (s.depth / 2)
		if s.round:
			top = maxf(top, s.height * sqrt(maxf(0, 1 - u * u - v * v)))
		else:
			var out := maxf(maxf((u - 1) * (s.width / 2), (v - 1) * (s.depth / 2)), 0)
			top = maxf(top, s.height * maxf(0, 1 - out / s.edge))
	return DESK + top

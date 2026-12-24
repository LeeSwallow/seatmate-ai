extends RefCounted
## NVIDIA 드라이버가 함께 까는 nvidia-smi에 묻는다. 빠르고 정확하지만 NVIDIA에만 있다. 없으면 {}를 돌려주고 다음 방법으로 넘어간다.

const Gpu := preload("gpu.gd")

static var _missing := false # 없는 프로그램을 30초마다 다시 부르지 않는다


static func measure() -> Dictionary:
	if _missing or not Gpu.may_be("nvidia"):
		return {}
	var lines: Array = []
	if OS.execute("nvidia-smi", ["--query-gpu=memory.used,memory.total,utilization.gpu", "--format=csv,noheader,nounits"], lines) != 0:
		_missing = true
		return {}
	return read(str(lines[0]))


## 카드가 둘이면 첫 줄이 화면을 맡는 카드다
static func read(text: String) -> Dictionary:
	var parts := text.get_slice("\n", 0).split(",")
	if parts.size() < 3 or not parts[0].strip_edges().is_valid_float() or not parts[1].strip_edges().is_valid_float():
		return {}
	var busy := parts[2].strip_edges()
	return Gpu.card(int(parts[0].to_float()), int(parts[1].to_float()), int(busy.to_float()) if busy.is_valid_float() else -1)

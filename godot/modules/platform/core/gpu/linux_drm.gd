extends RefCounted
## Linux 커널이 그래픽 카드마다 적어 두는 값을 읽는다. Radeon(amdgpu)이 전용 메모리를 적는다.
## Intel 내장 그래픽은 적는 값이 없어 컴퓨터 메모리로 셈하고, 그 밖의 카드는 모르는 것으로 둔다.

const Gpu := preload("gpu.gd")

const SCRIPT := """for d in /sys/class/drm/card[0-9]*/device; do
	[ -r "$d/mem_info_vram_total" ] || continue
	echo "$(cat "$d/mem_info_vram_used"),$(cat "$d/mem_info_vram_total"),$(cat "$d/mem_info_gtt_used" 2>/dev/null || echo -1),$(cat "$d/gpu_busy_percent" 2>/dev/null || echo -1)"
done"""


static func measure(ram_free_mb: int) -> Dictionary:
	var out: Array = []
	OS.execute("/bin/sh", ["-c", SCRIPT], out)
	return read(str(out[0]) if out else "", Gpu.on_integrated(), Gpu.physical_mb(), ram_free_mb)


## 카드가 여럿이면 전용 메모리가 가장 큰 것을 본다. 내장 그래픽으로 그리는 중이면 가장 작은 것이다
static func read(text: String, integrated: bool, physical_mb: int, ram_free_mb: int) -> Dictionary:
	var cards: Array = []
	for line in text.split("\n", false):
		var parts := line.split(",")
		if parts.size() == 4 and parts[1].is_valid_int():
			cards.append(Array(parts).map(func(p: String) -> int: return p.to_int()))
	cards.sort_custom(func(a: Array, b: Array) -> bool: return a[1] < b[1] if integrated else a[1] > b[1])
	if integrated:
		var used: int = (cards[0][0] + maxi(cards[0][2], 0)) / 1048576 if cards else -1
		return Gpu.shared(used, physical_mb, ram_free_mb, cards[0][3] if cards else -1)
	return Gpu.card(cards[0][0] / 1048576, cards[0][1] / 1048576, cards[0][3]) if cards else {}

extends RefCounted
## 그래픽 메모리를 셈하는 두 가지 방식. 제조사가 아니라 메모리가 따로 있는지로 나눈다.
##   card()   전용 메모리가 달린 카드(NVIDIA, Radeon, Arc)
##   shared() 컴퓨터 메모리를 나눠 쓰는 내장 그래픽(Intel, AMD APU, Snapdragon, Apple)
## busy와 used를 모르면 그 칸을 넣지 않는다. 0으로 적으면 "하나도 안 쓴다"로 읽힌다.

## 내장 그래픽이 쓸 수 있는 몫. Windows와 Linux의 기본값이 절반이다
const SHARE := 0.5


static func card(used_mb: int, total_mb: int, busy := -1) -> Dictionary:
	if total_mb <= 0 or used_mb < 0:
		return {}
	var out := { gpu_used_mb = used_mb, gpu_total_mb = total_mb, gpu_free_mb = maxi(total_mb - used_mb, 0) }
	if busy >= 0:
		out.gpu_busy = mini(busy, 100)
	return out


## 남은 양은 그래픽의 몫과 실제로 빈 메모리 가운데 작은 쪽이다
static func shared(used_mb: int, physical_mb: int, ram_free_mb: int, busy := -1, share := SHARE) -> Dictionary:
	if physical_mb <= 0 or (used_mb < 0 and ram_free_mb < 0):
		return {}
	var total := int(physical_mb * share)
	var left := maxi(total - maxi(used_mb, 0), 0)
	var out := { gpu_total_mb = total, gpu_free_mb = mini(left, ram_free_mb) if ram_free_mb >= 0 else left }
	if used_mb >= 0:
		out.gpu_used_mb = used_mb
	if busy >= 0:
		out.gpu_busy = mini(busy, 100)
	return out


static func physical_mb() -> int:
	return int(OS.get_memory_info().get("physical", 0)) / 1048576


## 앱이 지금 내장 그래픽으로 그리고 있나. 그래픽이 둘인 노트북에서는 앱이 쓰는 쪽을 재야 한다
static func on_integrated() -> bool:
	return RenderingServer.get_video_adapter_type() == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU


## 앱이 다른 회사의 카드로 그리고 있으면 false. 화면 없이 돌 때는 알 수 없어 true다
static func may_be(vendor: String) -> bool:
	var name := RenderingServer.get_video_adapter_vendor()
	return name == "" or name.to_lower().contains(vendor.to_lower())

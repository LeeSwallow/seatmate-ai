extends RefCounted
## Windows가 모든 그래픽 카드에 대해 세는 값을 읽는다. 작업 관리자가 보여 주는 숫자와 같은 것이라 제조사를 가리지 않는다.
## 성능 카운터의 이름은 Windows의 언어마다 다르지만 CIM 클래스의 이름은 언제나 영어라서 이쪽을 쓴다.

const Gpu := preload("gpu.gd")

## 한 줄로 "전용 쓴 양, 전용 전체, 나눠 쓰는 양, 바쁜 정도"를 적는다. 단위는 바이트와 %
## Win32_VideoController.AdapterRAM은 4GB까지만 적혀서 드라이버가 레지스트리에 적은 64비트 값을 읽는다.
const SCRIPT := """
$ErrorActionPreference = 'SilentlyContinue'
$m = @(Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUAdapterMemory) | Sort-Object DedicatedUsage -Descending
$s = @($m) | Sort-Object SharedUsage -Descending
$t = @(Get-ItemProperty 'HKLM:\\SYSTEM\\CurrentControlSet\\Control\\Class\\{4d36e968-e325-11ce-bfc1-08002be10318}\\0*' -Name 'HardwareInformation.qwMemorySize') | ForEach-Object { [uint64]$_.'HardwareInformation.qwMemorySize' } | Sort-Object -Descending
$e = @(Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine -Filter "Name LIKE '%engtype_3D'") | Measure-Object UtilizationPercentage -Sum
$used = if (@($m).Count) { [uint64]@($m)[0].DedicatedUsage } else { -1 }
$shared = if (@($s).Count) { [uint64]@($s)[0].SharedUsage } else { -1 }
$total = if (@($t).Count) { [uint64]@($t)[0] } else { 0 }
$busy = if ($e.Count) { [int]$e.Sum } else { -1 }
Write-Output "$used,$total,$shared,$busy"
"""


static func measure(ram_free_mb: int) -> Dictionary:
	var out: Array = []
	if OS.execute("powershell.exe", ["-NoProfile", "-NonInteractive", "-Command", SCRIPT], out) != 0:
		return {}
	return read(str(out[0]), Gpu.on_integrated(), Gpu.physical_mb(), ram_free_mb)


static func read(text: String, integrated: bool, physical_mb: int, ram_free_mb: int) -> Dictionary:
	var parts := text.strip_edges().split(",")
	if parts.size() != 4:
		return {}
	var mb := func(i: int) -> int: return parts[i].to_int() / 1048576 if parts[i].to_int() >= 0 else -1
	var busy := parts[3].to_int()
	if not integrated:
		return Gpu.card(mb.call(0), mb.call(1), busy)
	# 내장 그래픽도 "전용"으로 조금 떼어 두고 쓴다. 둘을 더한 것이 실제로 쓰는 양이다
	var used := -1 if parts[2].to_int() < 0 else maxi(mb.call(0), 0) + int(mb.call(2))
	return Gpu.shared(used, physical_mb, ram_free_mb, busy)

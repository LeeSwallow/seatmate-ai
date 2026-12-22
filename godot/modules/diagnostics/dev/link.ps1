# 시험 프로젝트가 이 모듈을 res://modules/ 로 보게 이어 준다. 저장소를 새로 받았을 때 한 번 실행한다.
# 꾸밈 모듈은 잇지 않고 복사한다. 이으면 Godot가 글꼴을 가져오면서 그쪽 폴더의 파일을 고친다.
$here = $PSScriptRoot
$modules = (Resolve-Path "$here\..\..").Path
New-Item -ItemType Directory -Force "$here\modules" | Out-Null
if (-not (Test-Path "$here\modules\diagnostics")) {
	New-Item -ItemType Junction -Path "$here\modules\diagnostics" -Target "$modules\diagnostics" | Out-Null
}
if (Test-Path "$modules\theme") {
	robocopy "$modules\theme" "$here\modules\theme" /MIR /XD dev tests tools .godot /NFL /NDL /NJH /NJS /NP | Out-Null
}
exit 0

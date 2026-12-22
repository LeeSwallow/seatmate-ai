# 모듈 하나를 따로 켜고 시험한다. 본 앱과 같은 res://modules/... 경로로 묶은 임시 프로젝트를 만든다.
#   pwsh modules/theme/tools/dev.ps1 -Module tasks              시험
#   pwsh modules/theme/tools/dev.ps1 -Module tasks -Do demo     시연 창
#   pwsh modules/theme/tools/dev.ps1 -Module tasks -Do shots    화면 찍기 (임시 프로젝트의 shots/)
param(
  [ValidateSet('theme', 'tasks')][string]$Module = 'tasks',
  [ValidateSet('test', 'demo', 'shots', 'import')][string]$Do = 'test',
  [string]$Godot = '',
  [string]$Project = "$env:TEMP/seatmate-dev-ui",
  [string[]]$More = @()
)
$ErrorActionPreference = 'Stop'
$modules = (Resolve-Path "$PSScriptRoot/../..").Path
if (-not $Godot) {
  $Godot = (Get-ChildItem "$modules/../tools/godot/*/Godot_v*_console.exe" | Sort-Object FullName | Select-Object -Last 1).FullName
}
if (-not $Godot) { throw 'Godot을 찾지 못했습니다. -Godot으로 실행 파일을 알려 주세요.' }

New-Item -ItemType Directory -Force "$Project/modules", "$Project/tests" | Out-Null
foreach ($name in 'theme', 'tasks') {
  if ((Test-Path "$modules/$name") -and -not (Test-Path "$Project/modules/$name")) {
    New-Item -ItemType Junction -Path "$Project/modules/$name" -Target "$modules/$name" | Out-Null
  }
}
@"
config_version=5
[application]
config/name="SeatMate UI dev"
[display]
window/size/viewport_width=1280
window/size/viewport_height=720
[gui]
common/drag_threshold=8
[internationalization]
locale/include_text_server_data=true
[rendering]
renderer/rendering_method="forward_plus"
"@ | Set-Content -Encoding utf8NoBOM "$Project/project.godot"
"extends ""res://modules/$Module/tests/run.gd""" | Set-Content -Encoding utf8NoBOM "$Project/tests/run.gd"

& $Godot --headless --path $Project --import 2>&1 | Where-Object { $_ -match 'ERROR|error|warning' }
switch ($Do) {
  'test' { & $Godot --headless --path $Project -s res://tests/run.gd @More; exit $LASTEXITCODE }
  'demo' { & $Godot --path $Project "res://modules/$Module/demo.tscn" @More; exit $LASTEXITCODE }
  'shots' { & $Godot --path $Project "res://modules/$Module/tests/shots.tscn" @More; exit $LASTEXITCODE }
}

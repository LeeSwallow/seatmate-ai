# events, calendar, minigames를 본 앱 없이 켜고 시험한다. 본 앱과 같은 res://modules/... 경로로 묶은 임시 프로젝트를 만든다.
#   pwsh modules/events/tools/dev.ps1                                  세 모듈의 시험을 모두 돌린다
#   pwsh modules/events/tools/dev.ps1 -Module minigames -Do demo       시연 창
#   pwsh modules/events/tools/dev.ps1 -Module calendar -Do shots       화면 찍기 (임시 프로젝트의 shots/)
#   pwsh modules/events/tools/dev.ps1 -Do check                        내가 넣은 이벤트와 미니게임 검사
param(
  [ValidateSet('all', 'events', 'calendar', 'minigames')][string]$Module = 'all',
  [ValidateSet('test', 'demo', 'shots', 'check', 'import')][string]$Do = 'test',
  [string]$Godot = '',
  [string]$Project = "$env:TEMP/seatmate-dev-days",
  [string[]]$More = @()
)
$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$modules = (Resolve-Path "$PSScriptRoot/../..").Path
if (-not $Godot) {
  $Godot = (Get-ChildItem "$modules/../tools/godot/*/Godot_v*_console.exe" | Sort-Object FullName | Select-Object -Last 1).FullName
}
if (-not $Godot) { throw 'Godot을 찾지 못했습니다. -Godot으로 실행 파일을 알려 주세요.' }

New-Item -ItemType Directory -Force "$Project/modules", "$Project/tests" | Out-Null
foreach ($name in 'theme', 'events', 'calendar', 'minigames') {
  if ((Test-Path "$modules/$name") -and -not (Test-Path "$Project/modules/$name")) {
    New-Item -ItemType Junction -Path "$Project/modules/$name" -Target "$modules/$name" | Out-Null
  }
}
@"
config_version=5
[application]
config/name="SeatMate days dev"
[display]
window/size/viewport_width=1280
window/size/viewport_height=720
[input_devices]
pointing/emulate_touch_from_mouse=false
[internationalization]
locale/include_text_server_data=true
[rendering]
renderer/rendering_method="forward_plus"
"@ | Set-Content -Encoding utf8NoBOM "$Project/project.godot"

& $Godot --headless --path $Project --import 2>&1 | Where-Object { $_ -match '^(SCRIPT )?ERROR|^\s+at: ' }
$list = if ($Module -eq 'all') { 'events', 'calendar', 'minigames' } else { , $Module }
$bad = 0
switch ($Do) {
  'test' {
    foreach ($name in $list) {
      "extends ""res://modules/$name/tests/run.gd""" | Set-Content -Encoding utf8NoBOM "$Project/tests/run.gd"
      & $Godot --headless --path $Project -s res://tests/run.gd @More
      if ($LASTEXITCODE) { $bad = 1 }
    }
  }
  'check' { & $Godot --headless --path $Project -s res://modules/events/tools/check.gd @More; $bad = $LASTEXITCODE }
  'demo' { foreach ($name in $list) { & $Godot --path $Project "res://modules/$name/demo.tscn" @More } }
  'shots' { foreach ($name in $list) { & $Godot --path $Project "res://modules/$name/tests/shots.tscn" @More; if ($LASTEXITCODE) { $bad = 1 } } }
}
exit $bad

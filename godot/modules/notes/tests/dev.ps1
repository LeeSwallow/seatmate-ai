# 이 모듈만 돌리는 임시 프로젝트를 만들고 고돗을 실행한다. 본 앱과 똑같이 res://modules/notes에 놓는다.
# 임시 프로젝트는 %TEMP%에 두므로 모듈 폴더에는 .import 파일 말고는 생기지 않는다.
#   powershell -File tests/dev.ps1 test                시험
#   powershell -File tests/dev.ps1 demo                시연
#   powershell -File tests/dev.ps1 run <고돗에 줄 값>    그 밖
param([string]$Mode = 'demo', [Parameter(ValueFromRemainingArguments = $true)][string[]]$Rest)
$ErrorActionPreference = 'Stop'
$module = Split-Path $PSScriptRoot -Parent
$root = Split-Path (Split-Path $module -Parent) -Parent
$godot = $env:GODOT
if (-not $godot) { $godot = Get-ChildItem "$root/tools/godot" -Recurse -Filter 'Godot_v*_console.exe' | Sort-Object FullName | Select-Object -Last 1 -ExpandProperty FullName }
$dev = Join-Path $env:TEMP 'seatmate-notes-dev'
New-Item -ItemType Directory -Force "$dev/modules", "$dev/.out" | Out-Null
@'
config_version=5
[application]
config/name="SeatMate notes (dev)"
run/main_scene="res://modules/notes/demo.tscn"
config/features=PackedStringArray("4.8", "Forward Plus")
[display]
window/size/viewport_width=1920
window/size/viewport_height=1080
window/dpi/allow_hidpi=true
[rendering]
textures/vram_compression/import_etc2_astc=false
'@ | Set-Content -Encoding utf8NoBOM "$dev/project.godot" -ErrorAction SilentlyContinue
if (-not (Test-Path "$dev/project.godot")) { throw 'PowerShell 7(pwsh)로 실행하세요.' }
if (-not (Test-Path "$dev/modules/notes")) { New-Item -ItemType Junction -Path "$dev/modules/notes" -Target $module | Out-Null }
# 태블릿 모델은 다른 폴더의 것이라 복사해서만 쓴다(가져오기 파일이 그 폴더에 생기지 않게)
if ((Test-Path "$root/assets/desk/tablet_rig.gd") -and -not (Test-Path "$dev/assets/desk")) {
  New-Item -ItemType Directory -Force "$dev/assets/desk/models" | Out-Null
  Copy-Item "$root/assets/desk/tablet_rig.gd", "$root/assets/desk/screen.gdshader" "$dev/assets/desk"
  Copy-Item "$root/assets/desk/models/tablet.glb", "$root/assets/desk/models/stylus.glb" "$dev/assets/desk/models"
  Copy-Item "$root/assets/desk/textures" "$dev/assets/desk/textures" -Recurse
  & $godot --headless --path $dev --import 2>&1 | Out-Null
}
if (-not (Test-Path "$dev/.godot/imported")) { & $godot --headless --path $dev --import 2>&1 | Out-Null }
switch ($Mode) {
  'test' {
    & $godot --headless --path $dev -s res://modules/notes/tests/run.gd
    $first = $LASTEXITCODE
    & $godot --headless --path $dev -s res://modules/notes/tests/ui.gd
    if ($first -ne 0) { exit $first }
  }
  'demo' { & $godot --path $dev @Rest }
  default { & $godot --path $dev @Rest }
}
exit $LASTEXITCODE

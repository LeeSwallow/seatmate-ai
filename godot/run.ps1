# SeatMate를 한 줄로 켠다. 저장소 맨 위에서: pwsh godot/run.ps1 [무엇]
#   app(기본), market, wardrobe, notes, tasks, minigames, theme   모듈은 시연 화면이 열린다
#   -Import  에셋을 새로 가져온다   -Screen 0  그 번호의 화면에서 켠다(Godot이 세는 번호라 Windows의 번호와 다를 수 있다)   -Check  켜서 6초 뒤 스스로 끄고 오류를 센다
# Godot은 GODOT 환경 변수, PATH의 godot, C:\Applications 순서로 찾는다.
param(
  [ValidateSet('app', 'market', 'wardrobe', 'notes', 'tasks', 'minigames', 'theme')][string]$What = 'app',
  [int]$Screen = -1, [switch]$Import, [switch]$Check
)
$ErrorActionPreference = 'Stop'
$here = $PSScriptRoot
$exe = $env:GODOT
if (-not $exe) { $exe = (Get-Command godot -ErrorAction SilentlyContinue).Source }
if (-not $exe) {
  $exe = Get-ChildItem 'C:\Applications\Godot_v4.8*\*.exe' -ErrorAction SilentlyContinue |
    Sort-Object { $_.Name -notmatch 'console' } | Select-Object -First 1 -ExpandProperty FullName
}
if (-not $exe) { Write-Host 'Godot 4.8을 찾지 못했다. GODOT 환경 변수에 실행 파일의 자리를 적는다.'; exit 2 }

if ($Import -or -not (Test-Path "$here\.godot\imported")) {
  Write-Host '에셋을 가져온다. 처음에는 몇 분 걸린다.'
  & $exe --headless --path $here --import | Out-Null
  if ($LASTEXITCODE) { Write-Host "가져오기가 실패했다($LASTEXITCODE)."; exit $LASTEXITCODE }
}

$run = @('--path', $here)
if ($Screen -ge 0) { $run += @('--screen', "$Screen") }
if ($What -ne 'app') { $run += "res://modules/$What/demo.tscn" }
if (-not $Check) { & $exe @run; exit $LASTEXITCODE }

$log = & $exe @run --audio-driver Dummy --quit-after 360 2>&1 | ForEach-Object { "$_" }
$code = $LASTEXITCODE
$bad = @($log | Where-Object { $_ -match 'SCRIPT ERROR|Parse Error|Failed to load' })
Write-Host "$What 끝난 값 $code, 스크립트 오류 $($bad.Count)"
$bad | Select-Object -First 5 | ForEach-Object { Write-Host "  $_" }
if ($code -ne 0 -or $bad.Count -gt 0) { exit 1 }
exit 0

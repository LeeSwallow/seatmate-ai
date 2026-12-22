# 탈의실: 하린에게 옷을 입혀 정해 둔 자세로 1920x1080 사진을 찍는다. 한 줄로 돈다.
#   powershell -ExecutionPolicy Bypass -File godot/modules/wardrobe/dev/fitting.ps1 -Item outfit.varsity-jacket -Shots C:/temp/shots
#   powershell -ExecutionPolicy Bypass -File godot/modules/wardrobe/dev/fitting.ps1 -Wear stripe_tee:red,straight_jeans -Shots C:/temp/shots
#   -Views typing,asleep 처럼 구도를 고를 수 있다(빼면 typing,typing_side,asleep,raised,front,back).
#   -Shots를 빼면 창을 띄워 둔다(1~6 구도, Q/W/E... 옷 입고 벗기, 0 기본 옷).
#   -Thumb <경로.webp>를 주면 마켓의 대표 그림(480x600)을 쓴다.
#   -Colors all을 주면 옷마다 파는 색을 모두 한 장씩 찍는다(-Shots와 함께). 새 옷이나 새 색을 올리기 전에 꼭 본다.
#     -Colors "stripe_tee,crew_socks"처럼 고를 수도 있다
#   -Test를 주면 사진 대신 시험(tests/run.gd)을 돌린다.
param(
  [string]$Item = "",
  [string]$Wear = "",
  [string]$Shots = "",
  [string]$Views = "",
  [string]$Thumb = "",
  [string]$Name = "",
  [string]$Colors = "",
  [switch]$Test,
  [string]$Godot = $(if ($env:GODOT) { $env:GODOT } else { "C:/Applications/Godot_v4.8-stable_win64/godot.exe" })
)
$ErrorActionPreference = "Stop"
$here = $PSScriptRoot
& "$here/link.ps1"
# 고도는 경고를 stderr로 쓴다. Stop이면 PowerShell 5.1이 그 줄을 오류로 여겨 멈추므로 여기부터는 Continue로 둔다
$ErrorActionPreference = "Continue"
$console = $Godot -replace "godot\.exe$", "godot_console.exe"
if (-not (Test-Path $console)) { $console = $Godot }
# 처음 한 번은 그림과 모델을 들여온다(1~3분). 다 들여온 뒤에만 표를 남기고, 실패하면 반쯤 든 캐시를 지운다
# 그 뒤에 옷을 다시 지었으면 바뀐 것만 다시 들여온다. 그러지 않으면 새로 지은 옷 대신 앞의 옷이 찍힌다
$stamp = "$here/.godot/fitting-import.ok"
$fresh = Test-Path $stamp
if ($fresh) {
  $when = (Get-Item $stamp).LastWriteTime
  $new = Get-ChildItem "$here/assets/outfits/*" -Include *.glb, *.png -Recurse | Where-Object { $_.LastWriteTime -gt $when } | Select-Object -First 1
  if ($new) { $fresh = $false }
}
if (-not $fresh) {
  if (Test-Path $stamp) { Write-Host "import: outfits changed" } else { Write-Host "import: $here (first run, 1-3 min)" }
  $log = "$here/import.log"
  $p = Start-Process -FilePath $console -ArgumentList @("--headless", "--path", "`"$here`"", "--import") `
    -NoNewWindow -Wait -PassThru -RedirectStandardOutput $log -RedirectStandardError "$here/import.err.log"
  $vrm = Get-ChildItem "$here/.godot/imported" -Filter "character.vrm-*" -ErrorAction SilentlyContinue
  if ($p.ExitCode -ne 0 -or -not $vrm) {
    Remove-Item -Recurse -Force "$here/.godot/imported" -ErrorAction SilentlyContinue
    Write-Host "import failed (exit $($p.ExitCode)). log: $log"
    exit 1
  }
  Set-Content -Path $stamp -Value (Get-Date -Format o)
}
if ($Test) {
  & $console --headless --path $here -s res://modules/wardrobe/tests/run.gd
  exit $LASTEXITCODE
}
$rest = @()
if ($Item) { $rest += @("--item", $Item) }
if ($Wear) { $rest += @("--wear", $Wear) }
if ($Shots) { $rest += @("--shots", $Shots) }
if ($Views) { $rest += @("--views", $Views) }
if ($Thumb) { $rest += @("--thumb", $Thumb) }
if ($Name) { $rest += @("--name", $Name) }
if ($Colors -eq "all") { $rest += "--colors" } elseif ($Colors) { $rest += @("--colors", $Colors) }
# 사진은 창을 띄워 찍는다(헤드리스에서는 그리지 않는다). 콘솔판은 창이 닫힐 때까지 기다린다
& $console --path $here res://modules/wardrobe/demo.tscn -- @rest
exit $LASTEXITCODE

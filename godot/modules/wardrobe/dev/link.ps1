# 옷장 시험 프로젝트를 채운다. 관리자 권한은 필요 없다. 여러 번 돌려도 된다.
#   powershell -ExecutionPolicy Bypass -File godot/modules/wardrobe/dev/link.ps1
# 모듈과 옷 폴더는 연결(junction)로 잇는다. 고친 것이 바로 보인다.
# 캐릭터와 addons는 복사한다. 고도가 .import 파일을 다시 쓰더라도 본 앱의 파일이 바뀌지 않게 하려는 것이다.
$here = $PSScriptRoot
$godot = Resolve-Path "$here/../../.."
New-Item -ItemType Directory -Force "$here/modules", "$here/assets", "$here/assets/character" | Out-Null
$links = @{
  "modules/wardrobe" = "$godot/modules/wardrobe"
  "modules/market"   = "$godot/modules/market"
  "assets/outfits"   = "$godot/assets/outfits"
}
foreach ($name in $links.Keys) {
  $link = Join-Path $here $name
  if (-not (Test-Path $link)) {
    New-Item -ItemType Junction -Path $link -Target $links[$name] | Out-Null
  }
}
if (-not (Test-Path "$here/addons")) {
  Copy-Item -Recurse "$godot/game/addons" "$here/addons"
}
# 시험 장면의 책상
New-Item -ItemType Directory -Force "$here/assets/props" | Out-Null
foreach ($f in Get-ChildItem "$godot/game/assets/props" | Where-Object { $_.Name -like "lecture_desk*" -and $_.Extension -ne ".import" }) {
  if (-not (Test-Path "$here/assets/props/$($f.Name)")) { Copy-Item $f.FullName "$here/assets/props/" }
}
$vrm = "$here/assets/character/character.vrm"
if (-not (Test-Path $vrm) -or (Get-FileHash $vrm).Hash -ne (Get-FileHash "$godot/game/assets/character/character.vrm").Hash) {
  Copy-Item -Force "$godot/game/assets/character/character.vrm" $vrm
}

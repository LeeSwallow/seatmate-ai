# 시험 프로젝트 안에서 modules/memory와 modules/theme가 보이게 잇는다. 관리자 권한은 필요 없다.
$here = $PSScriptRoot
New-Item -ItemType Directory -Force "$here/modules" | Out-Null
foreach ($name in 'memory', 'theme') {
  $link = "$here/modules/$name"
  if (-not (Test-Path $link)) {
    New-Item -ItemType Junction -Path $link -Target (Resolve-Path "$here/../../$name") | Out-Null
  }
}

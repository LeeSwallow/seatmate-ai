# 이 모듈만 돌리는 임시 프로젝트를 만들고 고돗을 실행한다. 본 앱과 똑같이 res://modules/notes에 놓는다.
# 임시 프로젝트는 %TEMP%에 두므로 모듈 폴더에는 .import 파일 말고는 생기지 않는다.
#   powershell -File tests/dev.ps1 test                시험
#   powershell -File tests/dev.ps1 demo                시연
#   powershell -File tests/dev.ps1 quit                창을 띄운 채로 끌 때 죽지 않는지(모두 0으로 끝나야 한다)
#   powershell -File tests/dev.ps1 run <고돗에 줄 값>    그 밖
# GODOT에 고돗(콘솔판)을, NOTES_DEV에 임시 프로젝트 폴더를 줄 수 있다. 작업 폴더가 여럿이면 NOTES_DEV를 따로 준다.
param([string]$Mode = 'demo', [Parameter(ValueFromRemainingArguments = $true)][string[]]$Rest)
$ErrorActionPreference = 'Stop'
$module = Split-Path $PSScriptRoot -Parent
$root = Split-Path (Split-Path $module -Parent) -Parent
$godot = $env:GODOT
if (-not $godot) { $godot = Get-ChildItem "$root/tools/godot" -Recurse -Filter 'Godot_v*_console.exe' | Sort-Object FullName | Select-Object -Last 1 -ExpandProperty FullName }
$dev = if ($env:NOTES_DEV) { $env:NOTES_DEV } else { Join-Path $env:TEMP 'seatmate-notes-dev' }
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
$linked = (Get-Item "$dev/modules/notes").Target
if ($linked -and ((Resolve-Path $linked).Path.TrimEnd('\') -ne (Resolve-Path $module).Path.TrimEnd('\'))) {
  Write-Warning "$dev 는 다른 폴더의 노트($linked)를 씁니다. NOTES_DEV에 다른 폴더를 주세요."
}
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
  'quit' {
    # 엔진이 끝나는 순간에 죽으면 스크립트로는 알 수 없어서 프로세스가 끝난 값을 센다. 창이 있어야 드러난다.
    Add-Type @'
using System; using System.Text; using System.Runtime.InteropServices;
public static class NotesWindow {
  delegate bool Each(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern bool EnumWindows(Each f, IntPtr l);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] static extern bool PostMessage(IntPtr h, uint m, IntPtr w, IntPtr l);
  // 창의 X 단추와 같은 WM_CLOSE를 보낸다
  public static bool Close(int process) {
    IntPtr found = IntPtr.Zero;
    EnumWindows((h, l) => { uint pid; GetWindowThreadProcessId(h, out pid); var t = new StringBuilder(256); GetWindowText(h, t, 256);
      if (pid == process && t.Length > 0 && !t.ToString().StartsWith("__")) { found = h; return false; } return true; }, IntPtr.Zero);
    return found != IntPtr.Zero && PostMessage(found, 0x0010, IntPtr.Zero, IntPtr.Zero);
  }
}
'@
    $gui = $godot -replace '_console\.exe$', '.exe' # 창을 가진 프로세스를 바로 다룬다
    $failed = 0
    $run = {
      param([string]$name, [string[]]$more, [bool]$byHand)
      $log = Join-Path $dev ".out/quit-$name.log"
      $p = Start-Process -FilePath $gui -ArgumentList (@('--path', "`"$dev`"", '--log-file', "`"$log`"") + $more) -PassThru
      if ($byHand) {
        $sent = $false
        for ($t = 0; $t -lt 60 -and -not $sent -and -not $p.HasExited; $t++) { Start-Sleep -Milliseconds 500; if ($t -ge 8) { $sent = [NotesWindow]::Close($p.Id) } }
      }
      if (-not $p.WaitForExit(60000)) { $p.Kill(); $code = 'timeout' } else { $code = $p.ExitCode }
      Write-Host ("{0,-22} {1}" -f $name, $(if ($code -eq 0) { '0' } else { "실패 ($code)" }))
      return $code -eq 0
    }
    for ($i = 1; $i -le 5; $i++) { if (-not (& $run "demo-quit-after-$i" @('--quit-after', '2000') $false)) { $failed++ } }
    for ($i = 1; $i -le 3; $i++) { if (-not (& $run "demo-close-button-$i" @() $true)) { $failed++ } }
    foreach ($case in 'idle', 'thumb', 'turn', 'png', 'tablet', 'bare', 'orphan') {
      for ($i = 1; $i -le 2; $i++) { if (-not (& $run "$case-$i" @('-s', 'res://modules/notes/tests/exit_check.gd', '--', $case) $false)) { $failed++ } }
    }
    Write-Host "끌 때 실패 $failed"
    exit [int]($failed -gt 0)
  }
  default { & $godot --path $dev @Rest }
}
exit $LASTEXITCODE

; SeatMate Windows 설치 파일. scripts/godot-export.ts가 makensis로 부른다.
;   makensis -DVERSION=0.1.0 -DSOURCE=<내보낸 폴더> -DOUTPUT=<설치 파일> installer.nsi
; 관리자 권한 없이 지금 사용자에게만 깐다. 지울 때 할 일과 설정(%APPDATA%\Godot\app_userdata\SeatMate)은 남긴다.
Unicode true
SetCompressor /SOLID lzma
!include "MUI2.nsh"

!define NAME "SeatMate"
!define KEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\${NAME}"

Name "${NAME}"
OutFile "${OUTPUT}"
InstallDir "$LOCALAPPDATA\Programs\${NAME}"
InstallDirRegKey HKCU "Software\${NAME}" "Folder"
RequestExecutionLevel user
BrandingText " "

!define MUI_ABORTWARNING
!define MUI_FINISHPAGE_RUN "$INSTDIR\${NAME}.exe"
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_COMPONENTS
!insertmacro MUI_PAGE_INSTFILES
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "Korean"
!insertmacro MUI_LANGUAGE "English"

LangString DESKTOP ${LANG_KOREAN} "바탕 화면에 바로 가기"
LangString DESKTOP ${LANG_ENGLISH} "Desktop shortcut"
LangString RUNNING ${LANG_KOREAN} "SeatMate가 켜져 있습니다. 끈 다음 다시 시도해 주세요."
LangString RUNNING ${LANG_ENGLISH} "SeatMate is running. Close it and try again."

VIProductVersion "${VERSION}.0"
VIAddVersionKey /LANG=${LANG_KOREAN} "ProductName" "${NAME}"
VIAddVersionKey /LANG=${LANG_KOREAN} "FileDescription" "${NAME} 설치"
VIAddVersionKey /LANG=${LANG_KOREAN} "FileVersion" "${VERSION}"
VIAddVersionKey /LANG=${LANG_KOREAN} "ProductVersion" "${VERSION}"
VIAddVersionKey /LANG=${LANG_KOREAN} "LegalCopyright" ""

; 켜져 있으면 실행 파일을 덮어쓸 수 없다. 반만 바뀐 앱이 남지 않게 먼저 본다
!macro CheckClosed
  ${If} ${FileExists} "$INSTDIR\${NAME}.exe"
    ClearErrors
    FileOpen $0 "$INSTDIR\${NAME}.exe" a
    ${If} ${Errors}
      MessageBox MB_OK|MB_ICONEXCLAMATION "$(RUNNING)" /SD IDOK
      Abort
    ${EndIf}
    FileClose $0
  ${EndIf}
!macroend

Section "${NAME}" SecApp
  SectionIn RO
  !insertmacro CheckClosed
  SetOutPath "$INSTDIR"
  File "${SOURCE}/${NAME}.exe"
  File "${SOURCE}/${NAME}.pck"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateShortcut "$SMPROGRAMS\${NAME}.lnk" "$INSTDIR\${NAME}.exe"
  WriteRegStr HKCU "Software\${NAME}" "Folder" "$INSTDIR"
  WriteRegStr HKCU "${KEY}" "DisplayName" "${NAME}"
  WriteRegStr HKCU "${KEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${KEY}" "DisplayIcon" "$INSTDIR\${NAME}.exe"
  WriteRegStr HKCU "${KEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${KEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegStr HKCU "${KEY}" "QuietUninstallString" '"$INSTDIR\Uninstall.exe" /S'
  WriteRegDWORD HKCU "${KEY}" "NoModify" 1
  WriteRegDWORD HKCU "${KEY}" "NoRepair" 1
  SectionGetSize ${SecApp} $0
  WriteRegDWORD HKCU "${KEY}" "EstimatedSize" $0
SectionEnd

Section "$(DESKTOP)" SecDesktop
  CreateShortcut "$DESKTOP\${NAME}.lnk" "$INSTDIR\${NAME}.exe"
SectionEnd

; 우리가 깐 파일만 이름을 적어 지운다. 폴더를 통째로 지우면 사용자가 그 폴더에 둔 것까지 사라진다
Section "Uninstall"
  !insertmacro CheckClosed
  Delete "$INSTDIR\${NAME}.exe"
  Delete "$INSTDIR\${NAME}.pck"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  Delete "$SMPROGRAMS\${NAME}.lnk"
  Delete "$DESKTOP\${NAME}.lnk"
  DeleteRegKey HKCU "${KEY}"
  DeleteRegKey HKCU "Software\${NAME}"
SectionEnd

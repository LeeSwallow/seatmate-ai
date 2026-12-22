@echo off
rem Korean IME check. How to use: docs/port-map.md
chcp 65001 >nul
set "APPDATA=%~dp0user"
set "LOCALAPPDATA=%~dp0user"
"%~dp04.8-stable\Godot_v4.8-stable_win64_console.exe" --path "%~dp0..\..\game" res://tests/run.tscn -- ime=memo seconds=60 > "%~dp0out\ime-check.log" 2>&1
findstr /c:"[ime]" "%~dp0out\ime-check.log"
pause

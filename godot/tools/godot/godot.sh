#!/bin/bash
# 고도를 이 폴더 안에서만 쓰게 띄운다. 사용자 폴더(셰이더 캐시, 기록)도 tools/godot/user로 돌린다.
here="$(cd "$(dirname "$0")" && pwd)"
export APPDATA="$(cygpath -w "$here/user")"
export LOCALAPPDATA="$APPDATA"
exec "$here/4.8-stable/Godot_v4.8-stable_win64_console.exe" --path "$(cygpath -m "$here/../../game")" "$@"

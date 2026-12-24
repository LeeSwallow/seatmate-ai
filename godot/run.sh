#!/bin/sh
# SeatMate를 한 줄로 켠다(macOS, Linux). 저장소 맨 위에서: godot/run.sh [app|모듈] [--screen 번호]
# Godot이 없으면 먼저: node scripts/godot.ts setup
exec node "$(dirname "$0")/../scripts/godot.ts" run "$@"

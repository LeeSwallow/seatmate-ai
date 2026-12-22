#!/bin/sh
# 불러오고, 시험하고, 찍는다. sh run.sh import|test|shots [이름=값 ...]
cd "$(dirname "$0")" || exit 1
GD="../../../godot/4.8-stable/Godot_v4.8-stable_win64_console.exe"
what=$1; shift
case "$what" in
	import) sh prepare.sh; "$GD" --headless --path . --import 2>&1 | grep -a "ERROR\|WARNING\|Error" ;;
	test) "$GD" --headless --path . -s res://tests/run.gd ;;
	shots) "$GD" --path . --resolution 640x360 --position 0,0 -- "$@" ;;
esac

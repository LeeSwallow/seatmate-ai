#!/bin/sh
# 묶음 하나를 다시 굽는다. sh run.sh desk_tablet [--size 1024 --samples 8]
cd "$(dirname "$0")" && "/c/Program Files/Blender Foundation/Blender 5.2/blender.exe" --background --factory-startup --python make.py -- "$@" 2>&1 | grep -a "책상\|Error\|Traceback\|File\|error\|WARN\|재질"

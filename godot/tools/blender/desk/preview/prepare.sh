#!/bin/sh
# 미리보기에 필요한 것을 잇는다: assets/desk 바로가기(정션)와 책상 모델 사본(있을 때만). 모두 .gitignore에 있다
cd "$(dirname "$0")" || exit 1
mkdir -p assets campus
[ -e assets/desk ] || cmd //c mklink //J "assets\\desk" "..\\..\\..\\..\\assets\\desk"
for f in ../../../../assets/campus/models/table.glb; do [ -f "$f" ] && cp "$f" campus/; done
exit 0

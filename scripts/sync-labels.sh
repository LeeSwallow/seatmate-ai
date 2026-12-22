#!/bin/sh
# sync-labels.sh [owner/repo]: .github/labels.txt의 라벨을 GitHub에 만들거나 고친다.
# 파일에 없는 라벨은 그대로 둔다. REST만 쓴다(gh api).
set -eu
repo="${1:-LeeSwallow/seatmate-ai}"
file="$(dirname "$0")/../.github/labels.txt"
existing="$(gh api "repos/$repo/labels?per_page=100" --jq '.[].name')"
grep -v '^#' "$file" | grep -v '^$' | while IFS='|' read -r name color desc; do
	if printf '%s\n' "$existing" | grep -qxF "$name"; then
		enc="$(printf '%s' "$name" | sed 's/ /%20/g')"
		gh api -X PATCH "repos/$repo/labels/$enc" -f color="$color" -f description="$desc" --silent
	else
		gh api -X POST "repos/$repo/labels" -f name="$name" -f color="$color" -f description="$desc" --silent
	fi
	echo "라벨: $name"
done

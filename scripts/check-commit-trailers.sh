#!/bin/sh
# check-commit-trailers.sh [범위]: 범위 안의 커밋이 AI 도구를 공동 작성자로 적거나
# 그것으로 만들었다고 적으면 실패한다. CI가 PR의 커밋에 돌리고, .githooks/commit-msg가
# 커밋하기 전에 그런 줄을 지운다. 범위를 주지 않으면 main에 없는 커밋이다.
set -eu
range="${1:-origin/main..HEAD}"
patterns="$(dirname "$0")/ai-trailers.txt"
bad=0
for c in $(git rev-list "$range"); do
	if git log -1 --format=%B "$c" | grep -qiEf "$patterns"; then
		echo "$(git log -1 --format='%h %s' "$c"): AI 도구를 작성자로 적었다"
		git log -1 --format=%B "$c" | grep -iEf "$patterns" | sed 's/^/    /'
		bad=1
	fi
done
if [ "$bad" -ne 0 ]; then
	echo
	echo "그 줄을 지우고(git rebase -i, reword) 다시 올린다."
	echo "저절로 지우려면: git config core.hooksPath .githooks"
	exit 1
fi
echo "$range에 AI 공동 작성자 줄이 없다"

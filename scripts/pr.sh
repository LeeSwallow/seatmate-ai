#!/bin/sh
# pr.sh ["feat: 무엇이 바뀌나"]: issue.sh가 만든 브랜치를 올리고 PR을 연다. 본문은
# 이슈를 닫고, 종류 라벨은 이슈에서 가져온다. 제목을 주지 않으면 첫 커밋의 제목이다.
# REST만 쓴다(gh api).
set -eu
repo="${REPO:-LeeSwallow/seatmate-ai}"
branch="$(git rev-parse --abbrev-ref HEAD)"
n="$(printf '%s' "$branch" | sed -nE 's|^[a-z]+/([0-9]+)-.*|\1|p')"
if [ -z "$n" ]; then
	echo "$branch는 이슈 브랜치가 아니다. scripts/issue.sh <번호>로 시작한다" >&2
	exit 1
fi
title="${1:-$(git log --reverse --format=%s origin/main..HEAD | head -1)}"
kinds="$(gh api "repos/$repo/issues/$n" --jq '[.labels[].name | select(. == "feature" or . == "enhancement" or . == "bug" or . == "breaking change" or . == "docs" or . == "chore")] | join(",")')"
case "$branch" in
fix/*) default=bug ;;
docs/*) default=docs ;;
chore/*) default=chore ;;
*) default=enhancement ;;
esac
sh "$(dirname "$0")/check-commit-trailers.sh" "origin/main..HEAD"
git push -u origin "$branch"
body="Closes #$n

$(git log --reverse --format='- %s' origin/main..HEAD)"
pr="$(gh api -X POST "repos/$repo/pulls" -f title="$title" -f head="$branch" -f base=main -f body="$body" --jq .number)"
old_ifs="$IFS"
IFS=,
for l in ${kinds:-$default}; do
	gh api -X POST "repos/$repo/issues/$pr/labels" -f "labels[]=$l" --silent
done
IFS="$old_ifs"
echo "PR #$pr: https://github.com/$repo/pull/$pr"

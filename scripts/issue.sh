#!/bin/sh
# issue.sh <번호>: GitHub 이슈의 일을 시작한다. 최신 main에서 이슈 이름을 딴 브랜치
# (fix/12-show-readme 같은)를 만든다. 그러면 commit-msg 훅이 커밋마다 "Refs: #12"를
# 붙이고, pr.sh가 그 이슈를 닫는 PR을 연다. REST만 쓴다(gh api).
set -eu
n="${1:?쓰는 법: scripts/issue.sh <이슈 번호>}"
repo="${REPO:-LeeSwallow/seatmate-ai}"
info="$(gh api "repos/$repo/issues/$n" --jq '[.state, .title, ([.labels[].name] | join(","))] | join("\t")')"
state="$(printf '%s' "$info" | cut -f1)"
title="$(printf '%s' "$info" | cut -f2)"
labels="$(printf '%s' "$info" | cut -f3)"
if [ "$state" != "open" ]; then
	echo "이슈 #$n은 $state 상태다" >&2
	exit 1
fi
# 브랜치의 종류는 이슈의 라벨을 따른다.
case ",$labels," in
*,bug,*) kind=fix ;;
*,docs,*) kind=docs ;;
*,chore,*) kind=chore ;;
*) kind=feat ;;
esac
# 한글 제목은 슬러그에서 빠지므로, 남는 것이 없으면 work가 된다.
slug="$(printf '%s' "$title" | sed -E 's/^\[[a-z]+\] *//' | tr '[:upper:]' '[:lower:]' | sed -E 's/[^a-z0-9]+/-/g; s/^-+//; s/-+$//' | cut -c1-40 | sed -E 's/-+$//')"
branch="$kind/$n-${slug:-work}"
git fetch --quiet origin main
git switch -c "$branch" origin/main
echo "#$n($title)을 $branch에서 한다."
echo "커밋하고 scripts/pr.sh로 PR을 연다."

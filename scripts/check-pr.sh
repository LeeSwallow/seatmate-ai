#!/bin/sh
# check-pr.sh: PR이 CONTRIBUTING.md의 흐름을 따르는지 본다. PR_TITLE, PR_BODY,
# PR_LABELS(한 줄에 하나), PR_AUTHOR를 환경에서 읽으므로 CI와 손으로 똑같이 돈다.
#
#   1. 제목이 Conventional Commit이다. squash하면 main의 커밋이 되기 때문이다.
#   2. 본문이 이슈를 닫는다("Closes #12"). 작은 수정은 no-issue 라벨. 봇은 뺀다.
#   3. 종류 라벨이 하나 있다. 릴리스 노트의 갈래를 정한다(.github/release.yml).
set -u
fail=0
say() { echo "✗ $*"; fail=1; }

title="${PR_TITLE:-}"
body="${PR_BODY:-}"
labels="${PR_LABELS:-}"
author="${PR_AUTHOR:-}"
has_label() { printf '%s\n' "$labels" | grep -qxF "$1"; }

if ! printf '%s' "$title" | grep -qE '^(feat|fix|perf|refactor|docs|test|build|ci|chore|revert)(\([a-z0-9/._-]+\))?!?: .+'; then
	say "제목 \"$title\"이 Conventional Commit이 아니다: type(scope): 무엇이 바뀌나. 예: \"fix(godot): 의자가 떠 보이지 않게 한다\""
fi

case "$author" in
*\[bot\] | dependabot*) ;;
*)
	if ! has_label no-issue && ! printf '%s' "$body" | grep -qiE '(close[sd]?|fix(e[sd])?|resolve[sd]?) +(([a-z0-9_.-]+/[a-z0-9_.-]+)?#[0-9]+)'; then
		say "본문이 닫는 이슈가 없다: \"Closes #<이슈>\"를 넣거나, 작은 수정이면 no-issue 라벨"
	fi
	;;
esac

kinds=0
for k in feature enhancement bug "breaking change" docs chore dependencies; do
	if has_label "$k"; then kinds=$((kinds + 1)); fi
done
if [ "$kinds" -eq 0 ]; then
	say "종류 라벨이 없다: feature, enhancement, bug, breaking change, docs, chore 가운데 하나"
fi

if [ "$fail" -eq 0 ]; then
	echo "✓ PR이 흐름을 따른다"
fi
exit "$fail"

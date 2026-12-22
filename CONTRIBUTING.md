# 기여하는 법

- [이슈에서 main까지](#이슈에서-main까지)
- [이슈 열기](#이슈-열기)
- [준비](#준비)
- [바꾸기](#바꾸기)
- [PR](#pr)
- [판매 수준 심사](#판매-수준-심사)
- [AI 에이전트와 함께](#ai-에이전트와-함께)

## 이슈에서 main까지

사람이든 에이전트든 같은 길을 간다. 라벨이 이슈가 어디 있는지 말한다.

```mermaid
flowchart LR
  issue["이슈: needs triage"] --> accepted
  issue --> proposal --> accepted
  accepted --> progress[in progress]
  progress --> pr[PR]
  pr --> gate[심사]
  gate --> main[main에 squash]
```

| 라벨 | 뜻 |
| --- | --- |
| `needs triage` | 새 이슈. 모든 이슈가 여기서 시작한다 |
| `needs info` | 이슈를 연 사람의 답을 기다린다 |
| `proposal` | 만들기 전에 이야기할 큰 변경 |
| `accepted` | 합의됐다. 누구든 맡는다 |
| `in progress` | 누군가 맡았다 |
| `needs user` | 사람이 직접 듣고 보고 골라야 한다 |
| `ship-gate passed`, `ship-gate failed` | 판매 수준 심사의 결과 |

### GitHub에 올리기 전

지금은 로컬에서 같은 흐름을 따른다. 일은 [docs/backlog.md](docs/backlog.md)에 적고,
브랜치는 `종류/아이디-이름`, 끝나면 심사를 거쳐 `git merge --squash`로 `main`에 합친다.
squash 커밋의 본문에 심사 결과를 적는다. GitHub로 옮길 때 목록의 줄이 이슈가 된다.

## 이슈 열기

양식을 쓴다. 이슈 하나에 일 하나. 버그는 무엇을 했고 무엇을 봤는지, 화면이 있으면 화면을 붙인다.

## 준비

```sh
git clone git@github.com:LeeSwallow/seatmate-ai.git
cd seatmate-ai
git config core.hooksPath .githooks   # 한 번만: 커밋 검사
npm install
npm test
```

GitHub 일은 `gh`로 한다. `gh auth login`이 되어 있어야 한다.

## 바꾸기

- **브랜치**는 최신 `main`에서 `scripts/issue.sh 12`로 만든다. 이슈의 라벨에 따라 `feat/12-제목`, `fix/12-제목`처럼 된다.
- **커밋**은 [Conventional Commits](https://www.conventionalcommits.org/ko/v1.0.0/)다. `feat: ...`, `fix: ...`, `docs: ...`, `refactor: ...`, `chore: ...`, 호환이 깨지면 `!`. 훅을 켜 두면 브랜치의 커밋마다 `Refs: #12`가 붙는다.
- **시험**은 변경과 함께 온다. 웹은 `tests/`, Godot은 `godot/`의 시험 폴더다.
- **문서**: 동작이 바뀌면 README와 설계 문서도 바꾼다.

## PR

`scripts/pr.sh`가 브랜치를 올리고 `Closes #12`와 이슈의 종류 라벨을 붙여 PR을 연다. CI가 보는 것:

- 웹 시험(`npm test`)
- 제목이 릴리스 노트 한 줄로 쓴 Conventional Commit인지. squash하면 제목이 main의 커밋이 된다
- 본문이 이슈를 닫는지, 아니면 `no-issue` 라벨이 있는지
- 종류 라벨 하나: `feature`, `enhancement`, `bug`, `breaking change`, `docs`, `chore`
- AI 도구를 작성자로 적은 커밋이 없는지

PR은 `main`에 squash로 합친다.

## 판매 수준 심사

Godot 버전의 기능은 [godot/docs/SHIP-GATE.md](godot/docs/SHIP-GATE.md)로 심사한다.

1. 만든 사람이 아닌 심사자가 직접 켜서 써 보고, 기준의 점수(1~5)와 근거, 화면을 PR 댓글로 남긴다.
2. 4 미만이 하나라도 있으면 `ship-gate failed`. 무엇을 어떻게 고쳐야 4가 되는지 적는다.
3. 고친 뒤에는 처음과 다른 심사자가 다시 본다. 세 번 고쳐도 안 되면 빼거나 사람에게 넘긴다.
4. 모두 4 이상이고 CI가 통과하면 `ship-gate passed`를 달고 합친다.
5. 목소리, 말맛, 취향은 심사자가 통과시키지 못한다. `needs user`를 달고 비교 자료를 PR에 올린다.

## AI 에이전트와 함께

에이전트와 함께 쓴 기여도 환영한다. PR을 열기 전에 diff를 직접 읽고, 무엇을 확인했는지 PR에 적는다. 에이전트가 읽는 규칙은 [AGENTS.md](AGENTS.md)에 있다.

커밋한 사람이 작성자이므로 커밋에 AI 도구를 공동 작성자로 적지 않는다. `.githooks/commit-msg`가 그런 줄을 지우고 사람 공동 작성자는 그대로 둔다. CI도 PR마다 확인한다.

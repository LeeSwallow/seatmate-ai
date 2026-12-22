# AGENTS.md

코딩 에이전트가 이 저장소를 바꾸기 전에 알아야 할 것. 사람에게는 같은 내용이
[CONTRIBUTING.md](CONTRIBUTING.md)에 더 길게 있다.

## 무엇인가

SeatMate AI는 옆자리 짝 하린과 함께하는 3D 뽀모도로 앱이다. 두 갈래가 있다.

| 자리 | 무엇 | 확인 |
| --- | --- | --- |
| 저장소 루트 | 웹 버전(three.js, VRM, Node) | `npm test` |
| `godot/` | Godot 4.8로 다시 만드는 판매용 버전 | `godot/` 안의 README가 말하는 시험 |

## 끝내기 전에

```sh
npm test                 # 웹: tsc와 node --test
```

`godot/`를 바꿨다면 그 안의 시험도 돌린다. 시험이 명세다. 동작을 바꾸려는 것이 아니면
시험을 고치지 않고, 고쳤다면 PR에 그렇게 적는다.

## 규칙

- **요청 목록.** 사용자가 고치거나 더하라고 한 것은 모두 [docs/requirements.md](docs/requirements.md)에 한 줄씩 있다. 새 요청은 줄을 더하고, 일을 합칠 때마다 그 줄의 상태와 근거를 고친 뒤 `npm run requirements`로 요약을 다시 센다. 근거 없이 `완료`로 바꾸지 않는다.
- **이슈에서 시작한다.** 일 하나에 이슈 하나, 브랜치 하나, PR 하나. `scripts/issue.sh <번호>`가 브랜치를 만들고 `scripts/pr.sh`가 PR을 연다.
- **커밋**은 Conventional Commits로, 변경 하나씩. 제목은 한국어로 써도 된다(`feat(godot): 세미나실 의자를 바꾼다`). AI 도구를 `Co-Authored-By`나 "Generated with"로 적지 않는다. 커밋하는 사람이 작성자다. `git config core.hooksPath .githooks`를 해 두면 훅이 그런 줄을 지운다.
- **판매 수준 심사.** `godot/docs/SHIP-GATE.md`가 기준이다. 만든 에이전트는 자기 것을 심사하지 않는다. 심사자는 직접 켜서 보고 점수와 근거를 PR에 남긴다.
- **사람만 정하는 것**(목소리, 말맛, 취향, 저작권이 분명하지 않은 에셋)은 `needs user` 라벨을 달고 합치지 않는다.
- **에셋**은 상업 이용과 재배포가 되는 것만 넣고, 출처와 조건을 함께 적는다. 저장소는 공개다.
- **올리지 않는 것:** 모델 가중치(GGUF 등), CUDA와 llama.cpp 실행 파일, 파이썬 환경, `.godot/` 캐시, `data/companion.json`. 100MB가 넘는 파일은 넣지 않는다.
- **돈이 드는 일**(`npm run eval`, 유료 API)은 사람에게 먼저 묻는다.

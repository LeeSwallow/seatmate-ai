Closes #

## 왜

<!-- 무엇을 왜 바꾸는지. 한두 문장이면 된다. -->

## 어떻게 확인했나

<!-- 돌린 시험, 직접 본 화면, 붙인 화면. AI 에이전트가 쓴 부분이 있으면 무엇을 직접 읽고 확인했는지. -->

## 판매 수준 심사

<!-- godot/ 기능이면: 심사할 SHIP-GATE 번호(R1~R20)와 심사자가 볼 곳. 심사 결과는 만들지 않은 심사자가 댓글로 남긴다. -->

## 확인

- [ ] 제목이 릴리스 노트 한 줄로 쓴 Conventional Commit이다 ("feat: 세미나실 의자를 바꾼다", "fix bug"는 안 된다)
- [ ] 종류 라벨 하나: feature, enhancement, bug, breaking change, docs, chore
- [ ] `npm test`가 통과한다. `godot/`를 바꿨다면 그 시험도
- [ ] 동작이 바뀌면 README와 설계 문서가 지금 동작을 말한다
- [ ] 이슈 없는 작은 수정이면 no-issue 라벨

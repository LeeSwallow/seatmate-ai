# 코드 구조

무엇을 바꾸려면 어디를 고치면 되는지 정리했다.

## 큰 그림

```
main.ts ── 부품을 만들어 잇는다. 동작은 없다
 ├ app/        앱의 흐름: 집중, 대화, 이야기, 화면
 ├ voice/      목소리: 방식마다 파일 하나, 고르는 일은 voice.ts
 ├ scene.ts    3D의 창구. app은 이 함수들만 부른다
 │  ├ character/  하린의 몸: 하는 일, 시선, 몸짓, 타자, 팔, 손
 │  └ stage/      카메라, 노출, 하트
 ├ config/     숫자와 이름: 자세, 속도, 구도
 └ core/       Machine, MachineManager, Bus, Spring
```

- **상태 머신(`Machine`)**: 흐름을 표로 적는다. `on`은 사건, `after`는 시간이 지나면 넘어가는 상태다.
- **관리자(`MachineManager`)**: 모든 머신이 여기에 등록된다. 디버그 패널은 관리자만 보고 그린다. 새 머신을 등록하면 패널에 저절로 나타난다.
- **통로(`Bus`)**: 모듈이 서로를 부르지 않고 소식을 주고받는다. 소식의 목록은 `app/events.ts`에 있다.
- **스프링(`Spring`, `Turn`)**: 값이 갑자기 바뀌지 않게 잇는다. 자세와 카메라가 모두 이것을 쓴다.

상태가 바뀔 때 할 일은 각 모듈의 `onChange`에 있다. 그래서 디버그 패널에서 상태를 옮겨도 실제와 똑같이 움직인다.

## 상태 머신 13개

| 이름 | 상태 | 파일 |
|---|---|---|
| `session` 집중과 휴식 | 시작 전 → 집중 ⇄ 그만할지 묻는 중 → 끝난 뒤 이야기 → 휴식 | `app/machines.ts` |
| `view` 보는 곳 | 옆자리 ⇄ 내 모니터, 옆자리 ⇄ 전체 화면 | `app/machines.ts` |
| `talk` 대화창 | 조용함, 생각 중, 말하는 중, 넘기기 기다림, 대답 고르는 중 | `app/machines.ts` |
| `flow` 진행 | 말 걸 수 있음, 이야기 중, 대답 준비 중 | `app/machines.ts` |
| `mic` 음성 대화 | 꺼짐, 기다림, 듣는 중 | `app/machines.ts` |
| `voice` 하린 목소리 | 꺼짐, 불러오는 중, 말할 수 있음, 말하는 중 | `app/machines.ts` |
| `controls` 집중 중 버튼 | 보임, 숨음 | `app/machines.ts` |
| `camera` 카메라 | 멈춤, 옮기는 중, 덮는 중, 걷는 중 | `stage/camera.ts` |
| `activity` 하는 일 | 쉬는 중, 말하는 중, 일하는 중, 일하다 대답 | `character/activity.ts` |
| `gaze` 시선 | `character/gaze.ts` 참고 | `character/gaze.ts` |
| `gesture` 몸짓 | `character/gestures.ts` 참고 | `character/gestures.ts` |
| `typing` 타자 | 손 뗌, 치는 중, 잠깐 멈춤, 화면 읽기 | `character/typist.ts` |
| `blink` 눈 깜빡임 | 뜸, 감음 | `character/character.ts` |

## 팔과 손

손이 갈 곳만 정하면 나머지 관절이 따라온다.

1. 사람 모션(`public/motions.json`)이 있으면 먼저 얹는다.
2. `ArmRig`가 손목을 목표에 놓고 팔꿈치를 내린다. 비틀림은 위팔이 아니라 아래팔과 손목이 맡는다. 위팔이 비틀리면 소매와 리본이 늘어난다.
3. `HandRig`가 손가락마다 정한 각도로 손 모양을 만든다.
4. `touch`가 켜진 자세에서는 손가락마다 따로 풀어 손끝을 책상이나 글쇠에 댄다.

| 바꾸고 싶은 것 | 고칠 곳 |
|---|---|
| 손의 위치와 방향 | `config/poses.ts`의 `Hand` |
| 손가락 모양 | `config/poses.ts`의 `HANDS` |
| 하린의 모니터, 키보드, 마우스의 자리와 높이 | `config/desk.ts` |
| 움직임의 빠르기 | `config/motion.ts`의 `SPEED` |

## 목소리

```
dialogue.ts → Voice(voice.ts) → VoiceEngine(engine.ts)
                                 ├ OsVoice(os.ts)
                                 └ SupertonicVoice(supertonic.ts) ⇄ supertonic.worker.ts
```

- 대화창은 `say`, `prepare`, `hush`만 부르고 어떤 방식인지 모른다.
- `prepare`는 다음 대사를 미리 만든다. 그래서 이어지는 대사는 기다림이 없다.
- 감정별 말투는 `config/voice.ts`의 `TONE`, 음질과 속도의 균형은 `SUPERTONIC.steps`에서 고친다.
- CPU로는 대사 하나에 5초 넘게 걸려서, WebGPU가 없으면 컴퓨터 목소리로 넘어간다.

**방식 추가:** `VoiceEngine`을 구현한 파일을 만들고 `prefs.ts`의 `CHOICES.engine`과 `voice.ts`의 `ENGINES`에 한 줄씩 넣는다.

## 자주 하는 일

**몸짓 추가:** `shared/rules.ts`의 `GESTURE_NAMES`에 이름을, `config/poses.ts`의 `GESTURES`에 자세를 넣는다. AI도 쓰게 하려면 `server/prompt.ts`의 설명에 한 줄 더한다.

**사람 모션 추가:** Unreal 뼈 이름을 쓰는 GLB를 받아 아래처럼 바꾼다. 앞으로 쓸 동작을 모두 적어야 한다. 적지 않은 동작은 파일에서 빠진다.

```bash
node scripts/retarget.ts public/character.vrm 기준자세.glb public/motions.json talk=말하기.glb ...
```

캐릭터를 바꾸면 뼈의 방향이 달라지므로 이 명령을 다시 실행한다.

**구도 추가:** `config/camera.ts`의 `SHOTS`. **장면 추가:** [장면 만드는 법](interaction-design.md).

**하린이 할 수 있는 일 추가:** `shared/commands.ts`에 종류를 넣으면 타입 검사가 나머지 고칠 곳(`app/commands.ts`, `story.ts`)을 알려 준다.

## 장소와 옷차림

- 장소 목록과 장소마다 따로 저장하는 항목은 `shared/place.ts`에 있다. 장소를 옮기면 지금 사이를 `state.parked`에 넣어 두고 그곳의 사이를 꺼낸 뒤 앱을 새로 연다.
- 대본은 `src/script.ts`가 고른다(회사 `story.ts`, 대학교 `campus.ts`). 책상 위 화면의 크기는 `src/config/places.ts`, 창밖은 `src/stage/campus-view.ts`에 있다.
- AI 설정은 `server/prompt.ts`가 원본이고, `server/campus.ts`가 다른 절만 갈아 끼운다. 원본에 절을 더하면 대학교에도 들어간다.
- 옷은 `src/wardrobe/looks.ts`에서 옷감 그림을 새로 그려 입힌다. 안에 받쳐 입은 옷도 옷감 위에 그린다.

## 디버그 패널

주소에 `?debug`를 붙인다. 기록은 따로 저장된다.

- 표정, 몸짓, 시선, 구도, 전환을 하나씩 또는 차례로 본다
- 시각을 움직여 빛을 본다
- 상태 머신을 옮기고, 사건을 보내고, 멈춘다. 바뀐 순서가 아래에 남는다
- 장면을 골라 재생한다

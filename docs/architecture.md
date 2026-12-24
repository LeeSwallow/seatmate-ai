# 코드 구조

무엇을 바꾸려면 어디를 고치면 되는지 정리했다.

## 큰 그림

```
main.ts ── 부품을 만들어 잇는다. 동작은 없다
 ├ app/        앱의 흐름: 집중, 대화, 이야기, 화면
 ├ voice/      목소리: 방식마다 파일 하나, 고르는 일은 voice.ts
 ├ loading/    불러오기: 순서(loader.ts)와 화면(screen.ts)
 ├ scene.ts    3D의 창구. app은 이 함수들만 부른다
 │  ├ character/  하린의 몸: 하는 일, 시선, 몸짓, 타자, 팔, 손
 │  └ stage/      카메라, 렌즈와 색(film), 책상 반사(gloss), 물건에 비치는 빛(ambience), 큰 가구(interior), 노출, 하트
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
- 목소리는 `config/voice.ts`의 `voices`에서 만든다. `style`은 섞는 비율, `lift`는 높이, `sweet`는 말끝을 감아 올리는 크기다.
- CPU로는 대사 하나에 5초 넘게 걸려서, WebGPU가 없으면 컴퓨터 목소리로 넘어간다.

**방식 추가:** `VoiceEngine`을 구현한 파일을 만들고 `prefs.ts`의 `CHOICES.engine`과 `voice.ts`의 `ENGINES`에 한 줄씩 넣는다.

## 옷장

```
scene.wear({ outfit, hair }) → Wardrobe(wardrobe.ts)
                                ├ 옷: outfits/*.ts 가 paint.ts 의 도구로 그린다 (atlas.ts 가 그림의 점이 몸의 어디인지 알려 준다)
                                └ 머리 색: hair.ts 의 dye
```

- 모델 파일은 그대로 두고 재질의 그림만 새로 그린다. 어느 재질이 어느 자리인지는 `wardrobe.ts`의 `SLOTS`가 재질 이름으로 가린다.
- 몸 그림에는 머리카락 밑의 두피도 들어 있다. 몸에 칠하는 속옷은 `paint.ts`의 `TORSO` 안에서만 칠한다.

| 하고 싶은 것 | 고칠 곳 |
|---|---|
| 옷 추가 | `wardrobe/outfits/`에 파일을 만들고 `outfits/index.ts`의 `OUTFITS`에 한 줄 |
| 머리 색 추가 | `wardrobe/hair.ts`의 `HAIRS`에 한 줄 |
| 꾸밀 자리 추가(신발, 눈 등) | `SLOTS`에 재질 이름을 넣고 `Style`과 `wear`에 그릴 방법을 더한다. 선택지는 `prefs.ts`의 `CHOICES`와 `index.html`의 `data-pref`에 한 줄씩 |

`OUTFITS`와 `HAIRS`에 넣은 것은 설정 화면과 디버그 패널에 저절로 나타난다.

## 만지기

- `app/petting.ts`: 머리 위에서는 손바닥, 볼과 어깨 위에서는 손가락이 커서 대신 나타난다. 머리를 누른 채 문지르면 쓰다듬는다. 볼과 어깨, 머리를 한 번 누르는 것은 전과 같이 클릭이다.
- `app/rub.ts`: 방향을 바꿔 쓸어 준 횟수를 센다. 화면과 상관없는 계산이라 따로 두고 테스트한다.
- `app/comfort.ts`: 쓸어 줄수록 오르고 손을 떼면 가라앉는 편안함(0~1). 가까운 사이일수록 빨리, 끝까지 오른다. 처음 만난 사이에서는 `PET.shy`에서 멈춰서 눈을 감지 않는다.
- 누르고 있는 동안 `scene.pet`이 손의 위치와 편안함을 하린에게 넘긴다. 하린은 손 쪽으로 고개를 숙이고, 편안해진 만큼 눈을 감고 웃으며 손에 기댄다. 무언가 말하는 동안에는 그 표정이 먼저다. `scene.hold`는 둘러보기를 멈춘다.
- 한 번 쓸 때마다 손 옆에 선이 번지고 사각거리는 소리(`sound.ts`의 `pat`)가 난다. 마음이 놓인 뒤로는 하트가 떠오른다.
- `PET.strokes`번 쓸면 한마디 하고(`headpat`), 그 뒤로도 계속 쓰다듬으면 한 번 더 반응한다(`headpatMore`). 대사는 단계마다 다르다.
- 길이와 횟수, 고개와 표정이 움직이는 크기는 `config/motion.ts`의 `PET`에서 고친다.

## 불러오기

무엇을 언제 불러오는지는 `main.ts`의 `open()` 한 곳에서 정한다. 같은 묶음은 함께, 묶음끼리는 차례로 한다.

| 순서 | 하는 일 | 잰 시간(개발 서버) |
|---|---|---|
| 1 | 기록, 3D 엔진 | 0.1초 안쪽 |
| 2 | 방과 소품 | 약 0.2초 |
| 3 | 하린(15.3MB), 동작, 가구(0.2MB) | 약 1초. 인터넷으로 받으면 가장 길다 |
| 4 | 빛과 그림자: 셰이더를 만들고 구도 다섯 개를 미리 그린다 | 0.5~0.7초 |

| 장면이 바뀌는 때 | 로딩 화면 | 이유 |
|---|---|---|
| 앱을 열 때, 장소를 옮길 때 | 띄운다 | 방과 대본이 모두 바뀐다 |
| 그래픽 설정을 바꿀 때 | 띄운다 | 셰이더를 다시 만드는 동안 화면이 멈춘다 |
| 구도, 시각, 날씨, 옷을 바꿀 때 | 띄우지 않는다 | 미리 준비해 두어 바로 바뀐다 |
| AI 음성 | 위쪽에 작게 | 뒤에서 불러오며, 그동안 앱을 쓸 수 있다 |

**불러올 것 추가:** `config/loading.ts`의 `STEPS`에 이름과 무게를 넣고, `open()`의 알맞은 묶음에 `step(...)`을 넣는다. 다른 곳에서 덮어야 하면 `loading.during(제목, 묶음)`을 부른다. 콘솔의 `companion.loading.times`에서 걸린 시간을 본다.

## 가구

받아 온 가구의 자리와 색은 `config/furniture.ts`의 표 하나에 있다. 줄을 더하거나 숫자를 고치면 된다. `stage/furniture.ts`가 모델을 다른 소품과 같은 재질과 외곽선으로 바꾼다. 파일을 받지 못하면 가구 없이 앱이 열린다.

`public/furniture.glb`는 [SereinArt Bedroom Furniture](https://sereinart.itch.io/bedroom-furniture) 무료판(CC0, 52MB)에서 쓸 것만 골라 묶은 것이다. 다른 가구를 더하려면 `scripts/pack-furniture.py`의 `MODELS`에 이름을 넣고 다시 묶는다.

```bash
python3 -I scripts/pack-furniture.py FreeBedroomProps.zip public/furniture.glb
```

대학교 세미나실의 물건(합판 의자, 강의 책상, 백팩, 교탁, 방열기)은 `stage/classroom.ts`에서 코드로 만든다. 받아 온 가구는 쓰지 않으므로 파일도 받지 않는다.

## 화면 느낌

배경 흐림, 빛 번짐, 색, 책상 반사, 전구의 세기는 모두 `config/film.ts`에 있다. 화면이 느려지면 `stage/pace.ts`가 해상도와 반사를 네 단계로 줄이고, 여유가 생기면 되돌린다. 설정의 '그래픽'에서 '가볍게'를 고르면 효과를 모두 끈다.

## 자주 하는 일

**몸짓 추가:** `shared/rules.ts`의 `GESTURE_NAMES`에 이름을, `config/poses.ts`의 `GESTURES`에 자세를 넣는다. AI도 쓰게 하려면 `server/prompt.ts`의 설명에 한 줄 더한다.

**사람 모션 추가:** Unreal 뼈 이름을 쓰는 GLB를 받아 아래처럼 바꾼다. 앞으로 쓸 동작을 모두 적어야 한다. 적지 않은 동작은 파일에서 빠진다.

```bash
node scripts/retarget.ts public/character.vrm 기준자세.glb public/motions.json talk=말하기.glb ...
```

캐릭터를 바꾸면 뼈의 방향이 달라지므로 이 명령을 다시 실행한다.

**구도 추가:** `config/camera.ts`의 `SHOTS`. 구도마다 `keep`(화면이 좁아져도 꼭 보여야 하는 것)을 적어 두면, 세로 화면처럼 그것이 잘릴 때만 `stage/framing.ts`가 화각을 넓히거나 옆으로 옮기거나 물러서서 맞춘다. 가로 화면에서는 적은 값을 그대로 쓴다. 둘러보는 범위는 `ORBIT`이고 움직임은 `stage/orbit.ts`에 있다. **장면 추가:** [장면 만드는 법](interaction-design.md).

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

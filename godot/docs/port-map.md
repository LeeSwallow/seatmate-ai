# 웹에서 Godot으로 옮기는 지도

웹 앱(Study-Companion)의 부품이 Godot에서 무엇이 되는지, 그대로 옮길 수 있는 것과 새로 만들어야 하는 것이 무엇인지 적었다. 2026-12-22에 작은 시험판(지금의 `godot/app/`)을 만들어 돌려 보고 쓴 것이다. 아래 표의 Godot 자리에서 `scripts/`, `data/`, `shaders/`, `tests/`는 모두 `godot/app/` 아래이고, `assets/`와 `modules/`는 `godot/` 바로 아래다. 웹 쪽의 `app/`은 `src/app/`이다. 숫자는 따로 적지 않으면 이 컴퓨터(RTX 5070 Ti, Ryzen 5 9600X)에서 잰 값이다.

## 결론

- **Godot 4.8로 옮길 수 있다.** 하린의 앉은 자세, 몸짓, 표정, 시선, 말하는 입, 만화풍 재질, 외곽선, 배경 흐림, 책상 반사가 웹과 거의 같게 나온다.
- **화면은 여유가 많다.** 1920×1080에서 GPU가 한 장에 약 1 ms를 쓴다. 60장으로 묶어 두면 GPU의 10% 안팎이고, VRAM은 약 0.9 GB다. 나머지를 LLM과 음성에 줄 수 있다.
- **기울어진 태블릿 화면은 된다.** 28도 누운 화면 위에서 누르기, 표시하기, 한글 입력을 확인했다.
- **가장 큰 일은 3D가 아니라 화면 UI다.** 웹의 HTML과 CSS는 하나도 옮길 수 없어 모두 다시 만들어야 한다.
- **사용자가 쓰던 기능은 아직 거의 앱에 없다.** 무엇이 되고 안 되는지는 [웹 기능 대조표](#웹-기능-대조표)에서 센다. 빼려는 다섯 가지는 [사용자의 확인](#뺀-기능과-사용자-확인)을 기다린다.
- **아직 모르는 것이 하나 있다.** 한글 입력기로 조합하는 도중의 동작은 이 환경에서 시험할 수 없었다. 컴퓨터 앞에서 `tools/godot/ime-check.cmd`를 한 번 돌려 보아야 한다.

![왼쪽이 Godot, 오른쪽이 웹](images/port-map/compare.jpg)

왼쪽이 Godot 시험판이고 오른쪽이 지금의 웹이다. 시험판에는 책, 스탠드, 가방, 칠판 같은 소품을 넣지 않았다. 그 자리는 Blender로 새로 만드는 에셋이 채운다.

## 고른 것

| 무엇 | 판 | 이유 |
|---|---|---|
| Godot | 4.8-stable (2026-12-10) | 지금의 안정판. **4.7.2는 쓰지 않는다.** 윈도우 한글 입력기에서 새 글자가 앞 글자를 덮어쓴다([이슈 123269](https://github.com/godotengine/godot/issues/123269)). 4.7.3과 4.8에서 고쳤다([123274](https://github.com/godotengine/godot/pull/123274)) |
| godot-vrm | master `e15199f` (2026-07-08) | 4.8에서 오류 없이 하린을 읽는다. MToon 셰이더가 들어 있다 |
| 그리기 | Forward+, Vulkan | 아래 'Vulkan과 D3D12' 참고 |
| 글꼴 | Pretendard 1.3.9(화면), Gowun Dodum(대사) | 웹과 같은 느낌. 둘 다 OFL |

내려받은 주소와 SHA256은 맨 아래에 있다.

## 확인한 것

| 항목 | 결과 |
|---|---|
| `character.vrm` 가져오기 | 뼈 104개, 표정 모양 56개, MToon 재질 17개가 모두 들어온다 |
| 앉은 자세 | 웹의 자세표를 그대로 읽어 같은 자세가 나온다. 손끝도 책상에 닿는다 |
| `motions.json` 재생 | `wave`(greeting), `shake`(reject), `scratch`(confused), `clap`, `thumbs_up`(yes)을 눈으로 확인했다 |
| 표정 | 16가지를 모두 찍어 보았다. 한쪽만 웃는 입꼬리도 된다 |
| 눈 깜빡임 | 2.7초 만에 감기는 것을 확인했다 |
| 입 모양 | 'Voice' 버스의 소리 크기로 움직인다. 소리가 멎으면 0으로 돌아온다. 만든 모음 소리로 시험했다. '아'는 잘 맞고 '이'는 약하다 |
| 노멀맵을 입힌 Blender 소품 | 강의 책상(1,816삼각형)과 태블릿(1,992삼각형)이 만화풍 하린 옆에서 어색하지 않다 |
| `furniture.glb` | 들어온다. 재질은 웹처럼 다시 입힌다 |
| 태블릿 화면 | 화면 좌표를 되돌린 오차 0.001화소. 단추, 체크, 입력 칸, 지우기, 엔터, 여러 줄, 자동 줄바꿈, 한자, 이모지가 된다 |
| 낮과 밤 | 빛의 표를 그대로 읽어 바뀐다. 밤에는 얼굴의 그늘이 조금 푸르스름해서 색을 더 맞춰야 한다 |

![표정](images/port-map/faces.jpg)
![몸짓](images/port-map/gestures.jpg)
![태블릿에 쓴 글](images/port-map/tablet-typing.jpg)

### 속도와 메모리

Vulkan, MSAA 4배, 세로 동기화 끔, `seat` 구도, 배경 흐림 품질 '보통' 기준이다. 잰 뒤에 흐림 품질의 기본을 '낮음'으로 바꾸었고, 그러면 1920×1080은 0.93 ms, 3840×2160은 5.11 ms가 된다.

| 해상도 | GPU | 한 장 | 엔진이 센 VRAM |
|---|---|---|---|
| 1280×720 | 0.55 ms | 1.53 ms | 415 MB |
| 1920×1080 | 1.28 ms | 1.58 ms | 518 MB |
| 2560×1440 | 2.91 ms | 3.05 ms | 665 MB |
| 3840×2160 | 12.15 ms | 12.29 ms | 1,071 MB |

- 그리기 횟수 213, 삼각형 약 13만 8천(그림자와 거울에 다시 그리는 것까지)이다. 머리카락 73조각을 가져올 때 4조각으로 합쳤다.
- 프로세스가 실제로 잡은 VRAM은 1920×1080에서 928 MB, RAM은 761 MB다.
- 60장으로 묶으면 GPU 약 9%, CPU 코어 하나의 27%. 30장이면 GPU 4~8%, CPU 16%다. GPU 클럭이 오르내려서 대략의 값이다.
- 켜서 첫 장면까지 약 2초다. 웹은 하린 하나를 읽는 데 약 1.7초, 셰이더를 준비하는 데 약 0.9초가 걸렸다.
- 자세를 푸는 스크립트는 한 장에 약 0.4 ms, 머리카락 흔들림은 0.26 ms다. 둘 다 GDScript라서 캐릭터가 여럿이면 먼저 부담이 된다.

효과 하나를 켜고 끌 때의 차이(1920×1080):

| 효과 | GPU | VRAM | 판단 |
|---|---|---|---|
| 배경 흐림(DOF) | +0.5 ms, 품질을 '낮음'으로 하면 +0.17 ms | | **'낮음'을 기본으로 했다.** 눈으로 차이가 거의 없다. 4K에서는 '보통'이 약 10 ms, '낮음'이 약 3 ms를 쓴다 |
| 빛 번짐 | +0.13 ms | | 쓴다 |
| 외곽선(껍질 방식) | 0.01 ms 안쪽 | | 쓴다 |
| 해 그림자 4096 | +0.1 ms | | 쓴다 |
| 거울 카메라로 비친 책상 | 한 장의 시간으로 약 0.15 ms(두 장에 한 번 그린다. GPU 시간은 따로 재지 못했다) | | **쓴다.** 창과 옷이 실제로 비친다 |
| SSR | +0.4~0.8 ms | +95 MB | 쓰지 않는다. 거친 나무에서는 거의 비치지 않는다 |
| ReflectionProbe | +0.04 ms | 기본값으로 +517 MB, 칸을 4개로 줄이면 +28 MB | 유리나 금속 소품이 늘면 쓴다. **기본값 그대로 켜면 안 된다** |
| SSAO | +0.15 ms | +12 MB | 방에만 쓸 만하다 |
| SSIL | +0.3 ms | +36 MB | 차이가 작아 뺀다 |

![왼쪽부터 거울 카메라, SSR, ReflectionProbe](images/port-map/reflection.jpg)

### Vulkan과 D3D12

두 방식 모두 같은 그림이 나온다. 속도는 Vulkan만 쟀다. 시험한 곳이 아무도 로그인하지 않은 서비스 세션이라 D3D12는 창에 그림을 내보내는 부분(스왑체인)을 만들지 못했고, 그때 나온 시간은 쓸 수 없는 값이다. 지금은 Vulkan을 쓰고, D3D12는 컴퓨터 앞에서 다시 재 본다.

## 부품마다 무엇이 되는가

옮기는 방법은 네 가지로 적었다. **자료**는 값을 그대로 읽는다. **번역**은 계산이 같고 언어만 바뀐다. **새로**는 처음부터 만든다. **없앰**은 필요가 없어진다. '시험판'에 파일이 적힌 것은 이미 돌아간다.

### 하린의 몸

| 웹 | Godot | 방법 | 시험판 |
|---|---|---|---|
| `character/character.ts` | `Character`(Node3D) | 번역 | `scripts/character/character.gd` |
| `character/arm-rig`, `hand-rig` | `ArmRig`, `HandRig`. 내장 `TwoBoneIK3D`로는 손끝 맞추기와 비틀림 나누기를 대신할 수 없다 | 번역 | `arm_rig.gd`, `hand_rig.gd` |
| three-vrm의 표준 뼈 | `HumanRig`. 뼈마다 기준 방향을 되돌려 웹의 각도를 그대로 쓴다 | 새로 | `human_rig.gd` |
| `activity`, `gaze`, `gestures`, `typist` | `Minds` 안의 네 머신 | 번역 | `minds.gd` |
| `face.ts`, `emotions.ts` | `Face`. 표정표는 자료 | 번역, 자료 | `face.gd`, `data/emotions.json` |
| 한쪽 입꼬리(`addHalfSmile`) | 가져올 때 한 번 만들어 저장한다 | 번역 | `vrm_post_import.gd` |
| `public/motions.json` | `MotionLibrary`가 그대로 읽는다. 나중에 `AnimationLibrary`로 바꾸면 섞기와 미리보기가 쉽다 | 자료 | `motion_library.gd` |
| three-vrm의 흔들림 뼈 | godot-vrm의 것을 쓴다. 느려지면 내장 `SpringBoneSimulator3D`로 바꾼다 | 자료 | 가져오기만 함 |
| `wardrobe/*`(캔버스로 옷 그리기) | 구운 그림을 갈아 끼운다. 그리는 코드는 `tools/godot/export`에서 돌린다 | 자료 | `wardrobe.gd`, `assets/character/outfits` |
| `stage/exposure.ts` | `Wardrobe.expose()` | 번역 | `wardrobe.gd` |

`modules/character`에서 동작과 표정 묶음을 따로 만들고 있다. 합칠 때는 그쪽을 쓰고, 여기서는 `HumanRig`, 팔과 손 계산, 가져오기 스크립트, 재질 맞추기만 가져가면 된다.

### 방과 카메라

| 웹 | Godot | 방법 | 시험판 |
|---|---|---|---|
| `light.ts` | `Daylight.at(시각, 분위기)` | 번역, 자료 | `daylight.gd`, `data/light.json` |
| `room.ts` | `Stage`. 해, 채움빛, 스탠드, 하늘, 빛줄기 | 번역 | `stage.gd` |
| `props.ts`, `stage/classroom.ts`, `interior.ts` | Blender로 만든 GLB와 배치표 | **새로** | 책상과 태블릿만 |
| `stage/furniture.ts`, `config/furniture.ts` | 가져올 때 재질을 입히는 스크립트 | 번역, 자료 | 놓기만 함 |
| 껍질 외곽선 | `ShaderMaterial`을 `next_pass`나 겹친 메시로 | 번역 | `shaders/hull.gdshader` |
| `stage/campus-view.ts` | 구운 그림 두 겹. 계절마다 다시 굽거나 셰이더로 만든다 | 자료 | `assets/stage/*.png` |
| `stage/film.ts` | 배경 흐림은 `CameraAttributesPractical`, 번짐은 `Environment`, 색은 3D LUT, 비네트는 `ColorRect` 셰이더 | 번역 | `film.gd` |
| `stage/gloss.ts` | 거울 카메라 `SubViewport`와 책상 셰이더 | 번역 | `gloss.gd` |
| `stage/ambience.ts` | `Sky` 셰이더 | 번역 | `shaders/room_sky.gdshader` |
| `stage/camera.ts`, `config/camera.ts` | `CameraRig`(Camera3D). 구도는 자료 | 번역, 자료 | `camera_rig.gd`, `data/camera.json` |
| `stage/orbit.ts`, `app/petting.ts`, `app/rub.ts` | 카메라와 입력 스크립트. 머리와 볼은 `Area3D`로 찾는다 | 번역 | 아직 |
| `stage/hearts.ts`, 먼지, 비, 눈 | `GPUParticles3D` | 새로 | 아직 |
| `stage/pace.ts` | `Viewport.scaling_3d_scale`과 효과 끄기 | 번역 | 아직 |
| `loading/*` | `ResourceLoader.load_threaded_request`와 화면 | 번역 | 아직 |

### 앱의 흐름과 기록

| 웹 | Godot | 방법 | 시험판 |
|---|---|---|---|
| `core/machine.ts`, `manager.ts` | `Machine`. 표는 자료 | 번역, 자료 | `machine.gd`, `data/machines.json` |
| `core/spring.ts` | `Spring` | 번역 | `spring.gd` |
| `core/bus.ts`, `app/events.ts` | [모듈 규약](MODULE-CONTRACT.md)의 `ctx.bus`(자동으로 올라오는 노드) | 번역 | 아직 |
| `story.ts`, `campus.ts`, `script.ts` | JSON 대본. 조건도 모두 자료라 빠진 것이 없다 | **자료** | `data/story_*.json` |
| `director.ts`, `app/storyteller.ts`, `app/conversation.ts` | 이야기 고르기와 대화 스크립트 | 번역 | 아직 |
| `app/session.ts`, `tasks.ts`, `moments.ts`, `shared/rules.ts`, `shared/stats.ts` | 계산만 하는 부품. 웹의 시험도 같이 옮긴다 | 번역 | 아직 |
| `shared/commands.ts`, `app/commands.ts` | 하린이 할 수 있는 일. LLM 출력 형식(JSON 스키마)으로도 쓴다 | 번역, 자료 | 아직 |
| `store.ts`, `sync.ts`, `server/data.ts`, `shared/data.ts` | `ctx.store`. 파일 하나에 바로 쓰고, 처음 켤 때 웹의 `companion.json`을 읽어 온다 | 번역 | 아직 |
| `prefs.ts`, `app/settings.ts` | `ConfigFile`과 설정 화면 | 번역 | 아직 |
| `debug.ts` | 디버그 화면. 머신 목록은 `Machine.all`에 모인다 | 새로 | `tests/run.gd` |

### 화면(UI)

모두 새로 만든다. 색, 둥글기, 간격, 글자 크기 같은 값만 옮긴다.

| 웹 | Godot | 시험판 |
|---|---|---|
| `style.css` | `Theme`와 `StyleBoxFlat`. 색은 `Look`에 모았고, 실제 앱은 `modules/theme`를 쓴다 | `scripts/ui/look.gd` |
| `monitor.ts`, `dashboard.ts`, `board.ts`, `calendar.ts`, `journal.ts`, `panels.ts` | 태블릿 화면 `SubViewport` 안의 `Control` 장면들 | `scripts/ui/tablet_screen.gd` |
| `dialogue.ts` | `RichTextLabel`의 `visible_ratio`로 한 글자씩 | 대사 한 줄 |
| `app/hud.ts`, `app/view.ts`, `app/controls.ts`, `app/spots.ts` | `CanvasLayer`. 물건 위 단추는 `unproject_position`으로 자리를 잡는다 | 아직 |
| `dom.ts`, `index.html` | 장면 파일 | 없앰 |

### 소리와 AI

| 웹 | Godot | 방법 |
|---|---|---|
| `sound.ts`, `music.ts` | 오디오 버스(Music, Ambient, Voice). 말할 때 줄이는 것은 Compressor의 사이드체인으로 한다 | 새로 |
| `voice/voice.ts`, `engine.ts` | 음성 서버를 부르는 노드. `Voice` 버스로 내보내기만 하면 입이 따라 움직인다 | 새로 |
| `voice/supertonic*`, `voice/os.ts` | 음성 작업에서 고른 엔진. 컴퓨터 목소리는 `DisplayServer.tts_*`가 있지만 버스를 거치지 않아 입 모양은 `fake_talk`로 대신한다 | 없앰 |
| `voice/listen.ts`, `app/mic.ts` | 브라우저의 음성 인식이 없어진다. whisper.cpp 같은 것을 따로 붙여야 한다 | **새로** |
| `server/companion.ts`, `prompt.ts`, `campus.ts` | llama-server를 부르는 노드. 성격 글은 자료 | 새로, 자료 |
| `server/handler.ts`, `index.ts`, `api.ts`, `metrics.ts`, `env.ts` | 서버가 없어진다. 유료 API와 비용 계산도 같이 없어진다 | 없앰 |
| `ticker.ts` | 가려진 탭에서 느려지는 일이 없다 | 없앰 |

## 웹 기능 대조표

웹에서 사용자가 쓰던 기능이 Godot 앱에 있는지 한 줄씩 본다. 2026-12-22 심사의 52줄을 옮기고, 웹 코드를 다시 읽어 빠진 10줄(53~62)을 더했다. 경로와 상태는 `main`(7745899) 기준이다. **기능을 합칠 때마다 그 줄의 근거와 상태를 고친다.**

| 상태 | 뜻 |
| --- | --- |
| 있음 | 앱을 켜서 그 기능을 쓸 수 있다 |
| 부분 | 모듈, 자료, 에셋만 있고 앱에서는 못 쓴다. 또는 일부만 된다 |
| 없음 | 앱에도 모듈에도 없다 |
| 뺌(확인 대기) | 빼기로 하고 이유를 적었지만 사용자가 아직 답하지 않았다 |
| 뺌(사용자 확인) | 사용자가 빼도 된다고 했다. 날짜와 말이 [뺀 기능](#뺀-기능과-사용자-확인)에 있다 |
| 뺌(기능 아님) | 브라우저 때문에 넣었던 부품이라 없어져도 사용자가 잃는 것이 없다 |

끝나는 조건은 두 가지이고, 둘 다 맞아야 한다([SHIP-GATE](SHIP-GATE.md)의 R4).

1. **기능:** 부분, 없음, 뺌(확인 대기)이 모두 0이다. '없음'만 세면 '부분'을 놓친다.
2. **화면:** 웹보다 못한 구도가 없다. 2026-12-23에 14시의 구도 11개와 21시의 구도 3개를 찍어 보니 아직 아니다.
   - `tablet` 구도의 오른쪽 위에 방 밖의 검은 빈 곳이 보인다. 웹에는 없던 구도다. r2-black-void가 막고, r4-tablet-window-fix가 다시 찍어 확인한다.
   - 창밖 하늘(줄 7), 빈 방과 책상(줄 8, 9), 밤에도 하얀 태블릿(줄 61)은 표의 그 줄에서 고친다.

상태는 늘 마지막 칸에 위의 말 그대로 적고, 아래 명령으로 센다.

```bash
awk -F' *[|] *' '/^[|] [0-9]+ [|]/ { n[$(NF-1)]++; all++ } END { for (s in n) print s, n[s]; print "모두", all }' godot/docs/port-map.md
```

2026-12-23: 모두 62줄. 있음 4, 부분 29, 없음 26, 뺌(확인 대기) 2, 뺌(사용자 확인) 0, 뺌(기능 아님) 1

'맡은 일'은 할 일 아이디이고, 제목은 [맡은 일 목록](#맡은-일-목록)에 있다. **정함 필요**는 그 부분을 맡은 할 일이 아직 없다는 뜻이고, [표 아래](#맡은-일이-아직-없는-것)에 모아 두었다.

### 3D와 하린

| # | 기능 | 웹 | Godot 근거 | 맡은 일 | 상태 |
| --- | --- | --- | --- | --- | --- |
| 1 | 하린 불러오기, 앉은 자세, 손끝이 책상에 닿음 | `character/*` | `scripts/character/*` | r8-game-integration | 있음 |
| 2 | 표정 16가지, 눈 깜빡임, 말하는 입 | `face.ts`, `emotions.ts` | `face.gd`, `mouth.gd`, `data/emotions.json`. 찍기 도구(`tests/run.gd`)가 빠진 표정을 세어 `[face] missing []`를 찍는다. 앱은 찍지 않는다 | fb-mouth-i | 있음 |
| 3 | 몸짓 13가지, 시선, 타자 치기 | `character/gestures`, `gaze`, `typist` | `minds.gd`, `data/poses.json` | r8-game-integration | 있음 |
| 4 | 옷 3벌, 머리색 4가지 고르기 | `wardrobe/*`, 설정의 '하린' | `wardrobe.gd`에 모두 있지만 고르는 화면이 없어 늘 대학생룩이다 | r14-wardrobe-module, r4-settings | 부분 |
| 5 | 외곽선, 배경 흐림, 번짐, 색, 책상 반사 | `stage/film.ts`, `gloss.ts` | `film.gd`, `gloss.gd`, `hull.gdshader` | — | 있음 |
| 6 | 시각마다 바뀌는 빛 | `light.ts` | `daylight.gd`. 앱은 늘 14시로 켜지고, 시각은 찍기 도구의 `hour=`로만 바뀐다 | 정함 필요 | 부분 |
| 7 | 창밖 캠퍼스 그림 | `stage/campus-view.ts` | `assets/stage/*.png`. 하늘의 구름이 네모나게 잘리고 점선이 두 줄 보인다(`window` 구도) | r1-window-sky, r4-tablet-window-fix | 부분 |
| 8 | 세미나실 가구(의자, 방열기, 수납장, 액자, 백팩, 교탁, 벽시계, 칠판, 커튼, 화분) | `stage/classroom.ts`, `interior.ts`, `props.ts` | 앱에는 의자, 방열기, 수납장, 액자만 있다. 강의실 한 벌은 `assets/campus`에 있고 앱이 부르지 않는다 | r1-campus-room, r4-desk-props | 부분 |
| 9 | 책상 위 소품(스탠드, 키보드, 컵, 휴대폰, 책, 필통), 하린의 쪽지가 있을 때만 놓이는 접은 쪽지 | `props.ts`, `room.ts` | 앱에는 태블릿 두 대뿐이고, 밤에는 스탠드 없이 빛만 고인다. 소품 한 벌은 `assets/desk`에 있다. 접은 쪽지도 있지만 배치표에는 늘 놓여 있다 | r1-desk-set, r4-desk-props, 정함 필요(쪽지를 치우고 놓기) | 부분 |
| 10 | 회사 장소(방, 대본 84장면, 장소마다 따로 쌓이는 사이) | `room.ts`, `story.ts`, `shared/place.ts` | 방은 세미나실뿐이다. 회사 대본(`modules/events/data/office`)과 책상 소품(`assets/desk`의 `office`)은 있다 | places-switch, r4-places-office | 뺌(확인 대기) |
| 11 | 배경 고르기(자동, 비, 노을, 눈)와 내리는 비·눈, 먼지 | `shared/rules.ts` THEMES, `room.ts` | `daylight.gd`가 빛만 바꾼다. 고르는 화면, 비, 눈, 먼지가 없다. 웹은 호감도로 배경을 잠갔지만 Godot은 잠그지 않는다(마켓을 잠그지 않기로 한 [DECISIONS](DECISIONS.md) 1번과 맞춘다) | r4-settings(고르기), 정함 필요(비·눈·먼지) | 부분 |
| 12 | 단계가 오를 때 하트 | `stage/hearts.ts` | 없다 | r4-spots-petting | 없음 |
| 13 | 끌어서 둘러보기, 휠로 다가가기, 그때 하린을 가리는 내 화면 잠깐 치우기 | `stage/orbit.ts`, `scene.ts` | 없다 | r4-camera-orbit | 없음 |
| 14 | 구도와 넘어가는 방법, '시점' 단추 | `stage/camera.ts` | `camera_rig.gd`, `data/camera.json`. 숫자 키(개발용)로만 바뀐다 | r4-camera-orbit, r4-hud | 부분 |
| 15 | 느려지면 화질을 낮추는 것 | `stage/pace.ts` | 없다(`scaling_3d_scale`을 쓰는 곳이 없다) | r4-loading-pace | 없음 |
| 16 | 불러오기 화면(단계 표시, 실패 안내) | `loading/*` | 없다. 첫 장면까지 약 2초 동안 엔진 기본 그림만 보인다 | r4-loading-pace | 없음 |

### 앱의 흐름

| # | 기능 | 웹 | Godot 근거 | 맡은 일 | 상태 |
| --- | --- | --- | --- | --- | --- |
| 17 | **집중과 휴식(10/25/50분, 껐다 켜도 이어짐, 집중 중 옆모습과 큰 시계)**, 집중 중에는 마우스를 움직일 때만 나오는 단추, 그만두기 전에 '종료할까요?'로 한 번 더 묻기 | `app/session.ts`, `app/machines.ts`, `app/view.ts`, `app/hud.ts` | 없다. 태블릿의 '집중 시작'은 글자만 '멈춤'으로 바꾼다(`tablet_screen.gd`) | r4-focus-session | 없음 |
| 18 | 할 일(오늘/예정/완료, 끌어 옮기기, 고치기, 과녁, 하린이 적은 일) | `app/task-list.ts`, `board.ts`, `tasks.ts` | `modules/tasks`에 화면과 시험이 있다. 앱의 태블릿은 저장되지 않는 세 줄이다 | r4-host-wiring, apps-mount-in-game | 부분 |
| 19 | 캘린더(한 달, 고른 날의 일·집중·일지) | `calendar.ts` | `modules/calendar`에는 날짜 셈(`core/day_kit.gd`)과 시험 가짜뿐이다 | r10-calendar-module, r4-calendar | 없음 |
| 20 | 일지(하루 여러 번, 날짜별, AI에 안 보냄) | `journal.ts` | `modules/notes`가 웹 일지를 가져온다. 앱 태블릿의 '일지' 칸은 저장하지 않는다 | apps-mount-in-game | 부분 |
| 21 | 기록(집중 시간, 7일 막대)과 업적 14개 | `moments.ts`, `shared/stats.ts`, `panels.ts` | 업적 자료만 있다(`modules/events/data/moments.json`, 웹 14개와 새것 1개). 화면이 없다 | r4-stats-moments | 부분 |
| 22 | 음악(내 폴더의 곡, 재생, 이전·다음 곡, 목록) | `music.ts`, `server/data.ts` | 없다 | music-player, 정함 필요(내 폴더의 곡) | 없음 |
| 23 | 알림음, 빗소리, 하린이 말할 때 소리 줄이기 | `sound.ts` | 오디오 버스만 있다(`default_bus_layout.tres`) | r4-focus-session(알림음), music-player(줄이기), 정함 필요(빗소리) | 없음 |
| 24 | 다른 창을 볼 때 끝났다고 알리기 | `app/settings.ts` | 없다 | r4-focus-session | 없음 |
| 25 | 내 태블릿 대시보드(위젯 5개, 앱 6개, 왼쪽에 타이머·음악·대화하기) | `dashboard.ts`, `monitor.ts` | `tablet_screen.gd`의 고정된 세 칸. 날짜와 시각도 적어 둔 글자다 | r4-host-wiring(앱), 정함 필요(위젯과 왼쪽 칸) | 부분 |
| 26 | 옆자리와 내 태블릿 오가기(M, 화살표, 오른쪽 끝 단추) | `monitor.ts`, `app/view.ts` | `monitor` 구도는 있지만 앱에서 갈 수 없다. 숫자 키는 앞의 아홉 구도까지다 | r2-tablet-view-key, r4-hud | 부분 |
| 27 | 위쪽 표시(시각, 날짜, 사이와 하트, 쪽지 내기 전적)와 오른쪽 메뉴(시점, 대화 기록, 설정, 전체 화면) | `app/hud.ts` | 없다 | r4-hud | 없음 |
| 28 | 아래 바(음악, 남은 휴식, 대화하기)와 하린의 화면을 누르면 열리는 오늘 할 일 판(할 일 입력, 10/25/50분, 집중 시작) | `index.html`, `app/hud.ts` | 없다 | r4-hud | 없음 |
| 29 | 장면 속 물건 누르기(하린, 하린의 화면, 내 태블릿, 휴대폰, 스탠드, 창), 힐끔 보다 들킨 표정 | `app/spots.ts`, `app/controls.ts` | 내 태블릿 화면만 눌린다. 들킨 표정은 `minds.gd`에 상태만 있고 부르는 곳이 없다 | r4-spots-petting | 없음 |
| 30 | 쓰다듬기, 문지르기, 볼 찌르기, 어깨 톡톡, 몸에 손대면 거절하고 1분 동안 어떤 손길도 받지 않기 | `app/petting.ts`, `app/rub.ts`, `app/storyteller.ts` `touch` | `modules/character`가 `character.pet`에 반응하지만 앱에 누르는 곳이 없다. 거절하는 대사는 `modules/events`에 있고, 1분 동안 받지 않는 것은 없다 | r4-spots-petting | 부분 |
| 31 | 이야기(회사 84장면, 대학교 59장면, 쪽지 내기, 약속, 호감도 단계, 말 놓기, 먼저 말 걸기) | `story.ts`, `campus.ts`, `director.ts`, `app/storyteller.ts`, `notes.ts` | `modules/events`에 웹의 143장면과 새것 38개, 웹과 같은지 보는 시험(`web_parity.json`)이 있다. 앱에 안 실린다 | r4-dialogue-ui, r10-events-view | 부분 |
| 32 | 대화창(이름표, 한 글자씩, 누를 때까지 기다림, 선택지 1~4, 자동, 속마음, 자막, 다른 창을 보는 동안 기다리기, 이야기 때 위아래 띠) | `dialogue.ts` | `main.gd`의 `say()` 한 줄 상자뿐이고, 부르는 곳은 찍기 도구다 | r4-dialogue-ui | 없음 |
| 33 | 자유 대화(첫말 세 가지, AI가 안 될 때 이유 한 줄)와 준비된 대답 | `app/conversation.ts`, `script.ts` | 없다. 입력 칸이 없다 | r5-chat-client, r5-scripted-fallback | 없음 |
| 34 | AI 없이 부탁 알아듣기(할 일 추가·미루기·끝내기·목록, 25분 시작, 음악 틀기) | `shared/commands.ts` | `modules/tasks/core/chat_commands.gd`가 할 일 부분만 옮겼다 | 정함 필요(집중과 음악 부탁, 대화창에 잇기) | 부분 |
| 35 | AI 연결(웹은 Claude, Godot은 로컬 LLM), AI가 부탁을 실행하고 먼저 권한 일은 단추로 고르기 | `server/companion.ts`, `prompt.ts`, `app/conversation.ts` | `ai/llm`에 재는 도구만 있다. 앱에서 부르는 코드가 없다 | r5-llm-service, r5-chat-client, 정함 필요(부탁 실행과 권한 일) | 없음 |
| 36 | **위험한 말에 도움받을 곳 화면** | `app/conversation.ts`, `app/view.ts` | 없다. 판정과 화면은 `fix/crisis`에서 만들고 있다. 대화 입력(33)보다 늦게 들어가면 안 된다 | crisis-godot, r4-crisis-care | 없음 |
| 37 | 하린이 기억하는 것(메모리) 보고 지우기 | `server/data.ts`, `panels.ts` | `modules/memory`가 저장하고 꺼낸다. 화면(`ui/memory_screen.gd`)은 빈 껍데기이고 앱에 안 실린다 | memory-screen, wire-modules | 부분 |
| 38 | 대화 기록 서랍 | `panels.ts` | 없다 | r4-dialogue-ui, r4-hud | 없음 |
| 39 | 설정(화면, 집중, 대화, 소리, 알림, 하린의 옷·머리·목소리) | `app/settings.ts`, `prefs.ts` | 없다 | r20-settings-screen, r4-settings | 없음 |
| 40 | 하린 목소리(AI 음성, 컴퓨터 목소리, 안 되면 글자만, 들어 보기) | `voice/*` | 없다. `Voice` 버스와 입 모양만 있다 | r7-voice-module, r4-voice-mic | 없음 |
| 41 | 음성 대화(마이크) | `app/mic.ts`, `voice/listen.ts` | 없다 | r4-voice-mic | 없음 |
| 42 | 저장(파일 하나, 직전 저장본, 깨진 값 살리기, 예전 판 읽기) | `store.ts`, `sync.ts`, `server/data.ts` | `modules/diagnostics/core/save_guard.gd`가 바꿔 끼우기, `.bak`, 깨진 파일 살리기를 한다. 앱은 아무것도 저장하지 않는다 | r4-host-wiring, wire-modules | 부분 |
| 43 | 웹 기록 가져오기(새로 필요한 것) | — | 모듈마다 있다: `tasks/core/web_import.gd`, `memory/parts/web_import.gd`, `notes/core/journal_import.gd`, `events/core/migrate.gd`. 앱의 첫 실행 화면이 없고, 지난 대화 글을 옮기는 코드가 없다 | r4-web-import-first-run, 정함 필요(대화 글) | 부분 |
| 44 | 두 번 켜서 같은 기록을 덮어쓰지 않게 막기 | `main.ts` `claimTab` | 없다 | r4-single-instance | 없음 |
| 45 | 글쇠(Space·Enter 다음 대사, 1~4 선택, M, F, Esc 차례로 닫기, 화살표) | `app/controls.ts` | 없다. 숫자 키는 구도 바꾸기에 쓰인다(개발용) | r4-hud | 없음 |
| 46 | 글자 크기, 유리 투명도, 그래픽(고급, 가볍게), 움직임 줄이기 | `prefs.ts`, `style.css` | `modules/theme`(글자 100~150%, 고대비, 움직임), `modules/character`(`reduce_motion`). 효과를 켜고 끄는 `main.gd`의 `feature()`는 있지만 고르는 화면이 없고, 앱의 화면은 위 설정을 따르지 않는다 | r20-settings-screen, r20-text-scale | 부분 |
| 47 | 빠른 시간(`?fast`), 시각 정하기(`hour`) | `main.ts` | 찍기 도구(`tests/run.gd`)의 `hour=`만 | r4-dev-tools | 부분 |
| 48 | 개발용 패널(`?debug`) | `debug.ts` | `tests/run.gd`, `modules/diagnostics/ui/dev_overlay.gd`. 앱에서 열 수 없다 | r4-dev-tools | 부분 |
| 49 | 서버 동기화, '동기화 대기 중' 표시 | `sync.ts`, `server/*` | 서버가 없어진다 | r4-parity-doc | 뺌(확인 대기) |
| 50 | 유료 AI의 하루 한도와 비용, 대사 평가 | `server/handler.ts`, `metrics.ts`, `scripts/eval.ts` | 2026-12-23에 사용자가 API도 되게 하라고 했다. 자기 API 키로 대답하는 것은 `modules/chat`에 있다. 하루 한도와 비용 표시, 유료 대사 평가는 없다 | r4-parity-doc | 부분 |
| 51 | 가려진 탭에서도 시계가 가게 하는 워커 | `ticker.ts` | 앱은 브라우저 탭이 아니라서 필요 없다. 창을 가려도 시계가 가는지는 17에서 확인한다 | r4-focus-session | 뺌(기능 아님) |
| 52 | 주소만 열면 되는 것, 휴대폰과 좁은 화면 | `style.css`(900px 이하), `config/camera.ts` PORTRAIT | 2026-12-23에 사용자가 Android 앱을 만들라고 했다. 가로 화면의 APK가 있다(`export_presets.cfg`). 세로 화면과 주소만 여는 것은 없다 | r4-parity-doc | 부분 |
| 53 | 화면 안 알림(세 개까지, 끝내기와 지우기는 8초 안에 되돌리기) | `dom.ts` | `modules/tasks`에만 되돌리기(`undo_entry`)와 알림이 있다 | r4-toasts-undo | 부분 |
| 54 | 집중이 끝난 뒤 "다 끝났어?"라고 묻고 할 일에 체크, 한 줄 일지 칸 | `app/storyteller.ts` `askAbout`, `app/hud.ts` `jot` | 묻는 장면만 있다(`modules/events/data/*/45_flow.json`). 한 줄 일지 칸은 없다 | r4-dialogue-ui(묻기), 정함 필요(일지 칸) | 부분 |
| 55 | 집중 중에 떠오른 일을 그 자리에서 적어 두기 | `index.html` `park`, `app/controls.ts` | `modules/tasks`의 빠른 추가(`quick_add.gd`)가 있다. 집중 화면이 없다 | 정함 필요 | 부분 |
| 56 | 창 제목에 남은 시간 | `app/hud.ts` `tick` | 없다 | 정함 필요 | 없음 |
| 57 | 단추를 모두 숨기고 하린만 보기 | `app/view.ts` `bare` | 없다 | 정함 필요 | 없음 |
| 58 | 지운 글을 직전 저장본에서도 지우기, 대화 기록과 기억 한꺼번에 지우기 | `app/records.ts` `forget`, `app/notebook.ts` `bindClear` | `modules/memory`가 `purge_backup`을 부르지만 받아 줄 저장소가 없다. 일지와 대화 기록은 다루는 곳이 없다 | wire-modules, memory-screen, 정함 필요(일지·대화 기록) | 부분 |
| 59 | 3D를 못 쓰는 컴퓨터에서도 타이머와 대화 | `main.ts` `safeScene` | 없다. Vulkan이 안 되면 어떻게 되는지 시험하지 않았다 | 정함 필요 | 없음 |
| 60 | 화면 낭독기로 쓰기(단추 이름, 대사를 문장째 읽기) | `index.html`의 `aria-label`, `spoken` | `modules/theme`, `tasks`, `notes`, `market`의 부품에 이름이 있다. 앱의 화면과 대사에는 없다 | 정함 필요 | 부분 |
| 61 | 밤에는 흰 화면을 낮추고, 태블릿의 배경 그림이 시각과 날씨를 따라 바뀌기 | `style.css`(`data-light`, `data-theme`), `app/settings.ts` `applyTheme` | 앱의 태블릿은 21시에도 낮과 똑같이 하얗다. 색은 `tablet_screen.gd`에, 밝기는 `screen.gdshader`에 고정돼 있고 배경 그림도 하나뿐이다. 어두운 화면은 `modules/theme`에 있지만(19시부터 7시까지) 앱이 쓰지 않는다 | r4-night-screen(밤에 낮추기), 정함 필요(배경 그림) | 부분 |
| 62 | 서랍이나 대화창이 화면을 덮으면 하린을 남은 자리로 옮기기 | `app/view.ts` `layout`, `stage/camera.ts` `inset` | 없다. 빠르기 값만 `data/camera.json`에 있고 `camera_rig.gd`가 쓰지 않는다 | 정함 필요 | 없음 |

### 맡은 일이 아직 없는 것

할 일을 새로 만들거나 옆에 적은 일에 넣는다. 정해지면 표의 '맡은 일'을 고친다.

| # | 무엇 | 어디에 넣으면 되는가 |
| --- | --- | --- |
| 줄 6 | 앱이 컴퓨터의 시각을 따라 빛을 바꾸기 | r4-host-wiring(`ctx.clock`이 생기는 곳) |
| 줄 9 | 하린이 쪽지를 접으면 책상에 놓고, 펼치면 치우기 | r1-desk-set. `modules/events`가 `events.note`로 접힘과 펼침을 알린다 |
| 줄 11, 23 | 내리는 비와 눈, 먼지, 빗소리 | 새 할 일 하나. 눈은 `modules/seasons`의 `snowfall.gdshader`를 고쳐 쓸 수 있다 |
| 줄 22 | 사용자가 폴더에 넣은 곡 틀기. music-player는 앱에 든 곡(`tracks.json`)만 읽는다 | music-player |
| 줄 25 | 태블릿 첫 화면의 위젯 5개와 왼쪽 칸 | 새 할 일. r4-host-wiring은 모듈 화면을 띄우는 데까지다 |
| 줄 34 | "25분 시작", "음악 틀어 줘"와 대화창에 잇기 | r5-scripted-fallback |
| 줄 35 | AI의 대답에 든 부탁(할 일 추가, 집중 시작)을 실행하고, 먼저 권한 일은 단추로 고르기 | r5-chat-client. r5-reply-guard는 틀린 부탁을 막는 데까지다 |
| 줄 43 | 지난 대화 글 옮기기 | r4-web-import-first-run |
| 줄 54, 55, 56 | 한 줄 일지 칸, 집중 중에 적어 두기, 창 제목의 남은 시간 | r4-focus-session |
| 줄 57 | 단추를 모두 숨기기 | r4-hud |
| 줄 58 | 지운 일지와 대화를 `.bak`에서도 지우기 | r4-host-wiring(`ctx.store`) |
| 줄 59, 60 | 3D가 안 될 때, 화면 낭독기 | 할지 뺄지부터 정한다. 빼면 아래 표에 올려 사용자에게 묻는다 |
| 줄 61 | 태블릿의 배경 그림이 아침, 노을, 밤, 비를 따라 바뀌기 | r4-night-screen. 이 일은 지금 밤에 태블릿을 어둡게 하는 데까지다. 위아래 표시와 대화창도 밤에 낮추려면 r4-hud, r4-dialogue-ui가 `theme.changed`를 따른다 |
| 줄 62 | 화면을 덮은 만큼 하린을 옮기기 | 대화창은 r4-dialogue-ui, 서랍은 r4-hud |

### 맡은 일 목록

위의 두 표와 끝나는 조건에 나온 아이디의 제목이다. 2026-12-22 심사 뒤에 나눈 작은 할 일이라 [backlog.md](../../docs/backlog.md)에는 아직 없다(합친 r4-parity-doc만 있다). 새 아이디를 표에 적으면 여기에도 한 줄을 더한다. '표의 줄'에는 아직 맡은 일이 없어 그 일에 넣자고 한 줄도 들어 있다. '먼저 볼 일'은 같은 것을 맡은 다른 할 일이다. 그 일이 이미 풀었는지 보고 빠진 것만 한다. `crisis`는 backlog.md에 있다.

| 아이디 | 제목 | 표의 줄 | 먼저 볼 일 |
| --- | --- | --- | --- |
| r1-campus-room | 본 앱의 상자 방을 강의실 배치표로 조립한 방으로 바꾸기 | 8 | — |
| r1-desk-set | 본 앱 책상 위에 대학생 소품 한 벌 놓기 | 9 | — |
| r1-window-sky | 창밖 하늘의 네모 조각과 점선, 네모 별 고치기 | 7 | — |
| r2-black-void | 태블릿 구도의 검은 빈 곳 없애기 | 화면 조건 | — |
| r2-tablet-view-key | 내 태블릿 구도로 가는 키와 단추 만들기 | 26 | — |
| r4-calendar | 캘린더 모듈 만들기 | 19 | r10-calendar-module |
| r4-camera-orbit | 끌어서 둘러보기와 시점 단추 넣기 | 13, 14 | — |
| r4-crisis-care | 위험한 말에 도움받을 곳 화면 띄우기 | 36 | crisis-godot |
| r4-desk-props | 책상 위 소품과 강의실 물건 채우기 | 8, 9 | — |
| r4-dev-tools | 빠른 시간 모드와 개발용 패널 옮기기 | 47, 48 | — |
| r4-dialogue-ui | 대화창 만들기(이름표, 선택지, 자동, 기록, 속마음, 자막) | 31, 32, 38, 54, 61, 62 | — |
| r4-focus-session | 집중·휴식 타이머 옮기기 | 17, 23, 24, 51, 54, 55, 56 | — |
| r4-host-wiring | 본 앱이 모듈을 실제로 불러 쓰게 잇기 | 6, 18, 25, 42, 58 | — |
| r4-hud | 옆자리 화면 위 표시와 글쇠 만들기 | 14, 26, 27, 28, 38, 45, 57, 61, 62 | — |
| r4-loading-pace | 불러오기 화면과 자동 화질 조절 넣기 | 15, 16 | — |
| r4-night-screen | 밤에 태블릿 화면 밝기 낮추기 | 61 | — |
| r4-parity-doc | 웹 기능 대조표를 고치고 뺀 기능을 사용자에게 알리기 | 49, 50, 52 | — |
| r4-places-office | 회사 장소를 옮길지 뺄지 정하기 | 10 | — |
| r4-settings | 설정 화면 만들기 | 4, 11, 39 | r20-settings-screen |
| r4-single-instance | 앱을 두 번 켜지 못하게 막기 | 44 | — |
| r4-spots-petting | 장면 속 물건 누르기와 쓰다듬기 옮기기 | 12, 29, 30 | — |
| r4-stats-moments | 기록과 업적 화면 만들기 | 21 | — |
| r4-tablet-window-fix | 태블릿 구도의 빈 곳과 창밖 하늘 조각 고치기 | 7, 화면 조건 | r2-black-void |
| r4-toasts-undo | 화면 안 알림과 8초 되돌리기 넣기 | 53 | — |
| r4-voice-mic | 하린 목소리와 음성 대화 붙이기 | 40, 41 | — |
| r4-web-import-first-run | 처음 켤 때 웹 기록 가져오기 흐름 만들기 | 43 | — |
| r5-chat-client | 성격 프롬프트를 옮기고 스트리밍 대화 클라이언트와 대화창 만들기 | 33, 35 | — |
| r5-llm-service | 대화 AI 모듈을 만들어 앱이 llama-server를 켜고 끄게 하기 | 35 | — |
| r5-reply-guard | 모양은 맞지만 뜻이 틀린 답을 화면과 명령에서 거르기 | 35 | — |
| r5-scripted-fallback | AI가 꺼져 있을 때 준비된 대사로 대화하고 위기 표현을 알아듣기 | 33, 34 | — |
| r7-voice-module | 음성 모듈 만들기: 켜고 끄기, 끄면 VRAM 비우기, 문장 단위 재생, 입 모양 | 40 | — |
| r8-game-integration | 본 앱 캐릭터를 캐릭터 모듈로 바꾸기 | 1, 3 | — |
| r10-calendar-module | 달력 모듈 만들기 | 19 | — |
| r10-events-view | 이벤트 대사와 고르기를 화면에 보여 주기 | 31 | — |
| r14-wardrobe-module | 옷장 모듈 규약 갖추기 | 4 | outfit-pipeline |
| r20-settings-screen | 그래픽과 화면 설정 화면 만들기 | 39, 46 | — |
| r20-text-scale | 본 앱 말풍선과 태블릿 화면에 글자 크기 150% 연결하기 | 46 | — |
| apps-mount-in-game | 모듈들을 본 앱에 연결하기 | 18, 20 | — |
| crisis-godot | Godot에 위기 감지와 도움 화면 만들기 | 36 | crisis |
| fb-mouth-i | '이' 모음 입 모양을 또렷하게 하기 | 2 | — |
| memory-screen | 기억 보기·고치기·지우기·끄기 화면 만들기 | 37, 58 | — |
| music-player | 음악 모듈 만들기: 곡 목록, 끊기지 않게 이어 틀기, 말할 때 줄이기 | 22, 23 | — |
| outfit-pipeline | 옷 하나를 만들고 입히고 시험하는 길 만들기(`feat/outfit-pipeline`) | 4 | — |
| places-switch | 장소를 바꾸는 틀 만들기(세미나실, 메이드 카페, 회사) | 10 | — |
| wire-modules | 본 앱에 기억 모듈과 진단 모듈 잇기 | 37, 42, 58 | — |

### 심사표에서 고친 것

- 심사표의 합계(있음 9, 부분 18, 없음 21, 뺌 4)는 표와 맞지 않았다. 심사표의 줄을 세면 있음 5, 부분 17, 없음 26, 뺌 4다.
- 6번은 '있음'에서 '부분'으로 내렸다. 앱이 늘 14시로 켜지고 시각을 따라가지 않는다.
- 9, 11, 42번은 '없음'에서 '부분'으로 바꿨다. 에셋, 빛, 저장 부품이 저장소에 있다. 앱에서 못 쓰는 것은 그대로다.
- 대학교 대본은 35장면이 아니라 59장면이다(`src/campus.ts`).
- 2026-12-23에 웹 코드를 한 번 더 읽어 61, 62번을 더하고, 9, 13, 28, 32, 33, 35, 46번에 빠져 있던 작은 동작을 보탰다. 합칠 때 심사자가 찾은 것을 17, 30번에 더 보탰다. 이 줄들의 상태는 바뀌지 않았다.

## 뺀 기능과 사용자 확인

아래 다섯 가지를 빼려고 한다. **사용자는 아직 하나도 확인하지 않았다.** 답을 받기 전에는 A로 일을 계속하고, 되돌릴 수 없는 일(자료 지우기)은 하지 않는다. "전부 A" 또는 "회사만 B"처럼 답하면 된다.

| 표의 줄 | 뺀 것 | 웹에서 실제로 하던 일 | Godot에서는 | 잃는 것 |
| --- | --- | --- | --- | --- |
| 줄 10 | 회사 장소 | 방과 대본이 대학교와 다르고, 사이와 기억, 대화도 따로 쌓인다 | 세미나실만 있다. 두 번째 장소는 메이드 카페다 | 웹 대본 143장면 가운데 회사의 84장면이 쉰다. 가장 큰 손실이다 |
| 줄 49 | 서버 동기화 | 브라우저와 이 컴퓨터의 파일에 두 번 저장하고, 서버가 꺼지면 '동기화 대기 중'을 띄웠다. 서버는 이 컴퓨터에서만 열려(`127.0.0.1`) 여러 기기가 함께 쓰는 기능은 아니었다 | 앱이 파일에 바로 저장한다 | 없다 |
| 줄 50-1 | 유료 AI(Claude)와 하루 한도, 비용 | 로그인하거나 API 키를 넣으면 Claude에게 묻게 만들어 두었다. 하루 300번 한도와 추정 비용을 세는 코드도 있다. **성공한 호출 기록은 없다.** [기획서](../../docs/plan.md#아직-확인하지-못한-것)에 '한 번도 성공한 호출이 없다'고 적혀 있고, 이 컴퓨터의 호출 기록(`logs/ai-calls.jsonl`, 저장소에는 없다)에 남은 두 번(2026-12-19)도 로그인이 없어 실패했다. 그럴 때는 준비된 대사로 답한다 | 로컬 Gemma가 대답한다. 돈이 들지 않고 대화가 밖으로 나가지 않는다. 로컬로 바꾸는 것은 사용자가 정했다([요청 6](../../docs/requirements.md)) | 지금까지 쓰던 것으로 확인된 것은 없다. 앞으로 그래픽 카드가 약한 사람이 AI 대화를 쓸 길이 없어진다 |
| 줄 50-2 | 대사 평가(`npm run eval`)와 호출 기록 요약(`npm run metrics`) | 만드는 사람만 쓰는 명령이고 앱 화면에는 없다. `npm run eval`은 상황 19개를 Claude에게 보내 답을 검사하며, 돌릴 때마다 돈이 든다. 돌려 본 결과는 아직 없다(기획서) | `ai/tone/eval.jsonl` 69문항을 `ai/llm/bench/bench.py`가 풀고 `ai/tone/lint.py`가 채점한다. 무료다. 웹의 두 명령은 지우지 않아 웹 버전에 그대로 남는다 | 로컬 AI의 대답을 Claude의 대답과 견주는 길. 앱을 쓰는 사람이 잃는 것은 없다 |
| 줄 52 | 주소만 열면 되는 것, 휴대폰 | `npm start`로 연 앱은 이 컴퓨터에서만 열린다. 휴대폰에서 열 수 있던 것은 아티팩트로 올린 판([요청 39](../../docs/requirements.md))뿐이고, 준비된 대사만 나온다 | 윈도우에 설치한다. 휴대폰과 좁은 화면 배치는 없다 | 설치 없이 열기, 휴대폰에서 보기 |

| 표의 줄 | A (지금 기본) | B | C | 사용자 확인 |
| --- | --- | --- | --- | --- |
| 줄 10 | 출시 때는 뺀다. 대본, 책상 소품, 웹에서 쌓은 회사의 사이와 기억은 지우지 않고 두었다가 방을 만들면 연다 | 출시 전에 회사 방을 만든다. 세미나실(모델 43개)만큼의 방 하나와 84장면의 말투 교정, 심사가 더 든다 | 아주 뺀다. 회사 대본을 지우고, 회사에서 쌓은 사이를 대학교에 더할지 버릴지도 정한다 | 아직 |
| 줄 49 | 뺀다 | 저장 폴더를 고르게 해서 클라우드 폴더로 여러 컴퓨터가 이어 쓰게 한다. 웹에 없던 새 기능이다 | — | 아직 |
| 줄 50-1 | 뺀다. 로컬 AI만 쓰고, 안 되면 준비된 대사로 이야기한다 | 원하는 사람만 자기 API 키를 넣어 Claude를 쓴다. 한도와 비용 표시, 대화가 밖으로 나간다는 안내를 다시 만든다 | — | 아직 |
| 줄 50-2 | 뺀다. Godot의 대사는 무료 로컬 평가로만 본다. 웹의 `npm run eval`은 웹 버전에 그대로 남는다 | 유료 평가도 Godot에 옮긴다. 같은 문항을 Claude에게도 보내 로컬 AI의 대답과 견준다. 돌릴 때마다 돈이 들고, 만드는 사람에게 API 키가 있어야 한다 | — | 아직 |
| 줄 52 | 뺀다. 웹 버전은 지금 모습으로 남겨 두고 더 고치지 않는다 | 웹 버전도 계속 같이 고친다. 새 기능을 두 번 만든다 | Godot 앱을 휴대폰으로도 내보낸다. 지금 그래픽과 로컬 AI가 휴대폰에서 도는지 아직 모른다 | 아직 |

**회사를 A로 둘 때 지킬 것.** `modules/events/core/migrate.gd`는 웹 기록의 장소를 그대로 쓰고, 장소가 적혀 있지 않은 예전 기록은 회사로 읽는다. 그대로 두면 세미나실에서 회사 대본이 나온다. 웹 기록을 가져온 뒤에는 `campus`로 열고, 회사의 기록은 `bonds.office`에 남겨 둔다(r4-web-import-first-run).

**답을 받으면** 위 '사용자 확인' 칸에 날짜와 사용자의 말을 그대로 적는다. A거나 회사를 C(아주 뺀다)로 정하면 대조표의 상태를 `뺌(사용자 확인)`으로, 그 밖의 답이면 `없음`으로 바꾸고 맡은 일을 적는다. 50번은 둘 다 답을 받아야 바꾼다. [요청 목록](../../docs/requirements.md)의 '사용자가 정할 것'에서도 그 줄을 고치고, 회사는 [DECISIONS.md](DECISIONS.md)에도 적는다.

## 자료로 그대로 온 것

`node tools/godot/export/export.mjs`를 돌리면 웹의 소스에서 아래를 다시 뽑는다. 웹 폴더는 읽기만 한다.

| 파일 | 내용 |
|---|---|
| `data/story_office.json`, `story_campus.json` | 대본 전부 |
| `data/poses.json`, `motion.json`, `desk.json`, `emotions.json` | 자세 13개, 손 모양, 빠르기, 책상 위 자리, 감정 16개 |
| `data/camera.json`, `film.json`, `light.json` | 구도, 흐림, 색, 시각마다의 빛 |
| `data/machines.json` | 앱의 상태표 |
| `data/motions.json` | 사람 모션 |
| `data/wardrobe.json`과 그림 18장 | 옷 여섯 장, 머리 색 열두 장 |

값을 옮길 때 지킬 것:

- three.js의 빛 세기는 **π로 나눈다.** 색을 섞을 때는 선형 색으로 섞는다.
- three.js의 오일러 각은 XYZ 차례이고 Godot은 YXZ다. `Character._xyz()`를 쓴다.
- 가져온 하린은 +Z를 본다. 웹처럼 뒤집을 필요가 없다.
- MToon의 `toony`와 `shift`는 1.0식 값을 0.x식으로 바꿔 넣는다(`Wardrobe._shading`, [godot-vrm 이슈 156](https://github.com/V-Sekai/godot-vrm/issues/156)).
- 배경 흐림의 크기는 화소 수라서 화면 높이에 맞춰 늘려야 한다(`Film.focus`).

## 새로 만들어야 하는 것

큰 갈래만 적는다. 기능마다의 상태와 맡은 일은 [웹 기능 대조표](#웹-기능-대조표)에 있다.

1. **UI 전부.** 대시보드, 할 일, 캘린더, 일지, 기록, 음악, 설정, 지난 대화, 대화창, 위쪽 표시.
2. **방의 물건.** 웹은 코드로 만든 물건이라 파일이 없다. 급하면 three.js의 `GLTFExporter`로 뽑아 임시로 놓을 수 있지만, 노멀맵도 LOD도 없으니 Blender로 새로 만드는 편이 낫다.
3. **음성 인식.** 웹은 브라우저의 기능을 썼다.
4. **입자 효과, 음악 줄이기, 저장, 설정.**
5. **설치 파일.** 내보내기 템플릿(1.35 GB)은 아직 받지 않았다. 실행 파일이 LLM과 음성 서버를 켜고 끄는 일도 맡아야 한다.

## 웹보다 나빠지는 것

- **UI를 만들고 고치는 속도.** CSS, 브라우저 개발자 도구, 끌어 놓기, 접근성 트리가 없다. 글자 그림자나 유리처럼 흐린 판 같은 것은 셰이더로 만들어야 한다. 화면 낭독기는 4.5부터 되지만 웹만큼 다듬어져 있지 않다.
- **글자.** 태블릿 화면이 멀거나 비스듬하면 글자가 부서진다. `SubViewport` 그림에 밉맵이 없기 때문이다. `shaders/screen.gdshader`로 16번 나눠 읽어 줄였지만, 브라우저의 글자만큼 또렷하지는 않다. 긴 글을 읽고 쓸 때는 태블릿에 다가간 구도나 평면 창을 쓴다.
- **한글 입력기.** 3D 화면 위의 입력 칸은 입력기 창의 자리가 어긋난다([이슈 103555](https://github.com/godotengine/godot/issues/103555), 아직 열려 있음). 시험판은 `TabletScreen._place_ime()`에서 자리를 직접 알려 준다. 실제 입력기로는 확인하지 못했다.
- **주소만 열면 되는 편리함.** 설치가 필요하다. 웹 서버도 이 컴퓨터에서만 열리므로, 휴대폰에서 못 열게 되는 것은 아티팩트로 올린 판뿐이다. 웹을 남길지는 [뺀 기능](#뺀-기능과-사용자-확인)의 줄 52에서 사용자가 정한다.
- **VRM.** `.vrma` 동작 파일을 읽지 못하고, 1.0 모델의 만화풍 값이 틀리게 들어온다. 실행 중에 새 VRM을 읽으면 모양이 틀어진다는 보고도 있다(godot-vrm 이슈 157, 4.7.2). 캐릭터를 나중에 더하는 마켓을 만들려면 미리 가져와 둔 `.scn`이나 `.pck`으로 나눠 주는 편이 안전하다.
- **배경 흐림을 마음대로 고치기.** 엔진의 흐림을 쓰므로 웹처럼 불빛만 더 크게 번지게 할 수 없다. 꼭 필요하면 `CompositorEffect`로 새로 만든다.

반대로 좋아지는 것은 GPU를 LLM, 음성과 나눠 쓰기 쉬운 것, 노멀맵과 그림자를 넉넉히 쓰는 것, 화면을 가려도 타이머가 느려지지 않는 것, 창과 트레이를 다루는 것, 스팀에 올릴 수 있는 것이다.

## 위험

| 위험 | 얼마나 | 할 일 |
|---|---|---|
| 한글 조합 중 엔터, 방향키가 사라짐 | 맥에서 보고됨([123780](https://github.com/godotengine/godot/issues/123780)). 윈도우는 모름 | `ime-check.cmd`로 확인한다. 안 되면 글쓰기만 작은 네이티브 창으로 뺀다 |
| UI가 가장 오래 걸림 | 높음 | 대시보드, 할 일, 대화창부터 만들고 나머지는 쓰면서 옮긴다 |
| godot-vrm의 관리가 끊김 | 보통. 마지막 변경이 2026-07-08이다 | 하린은 가져온 결과를 저장해 두면 되므로 애드온은 개발할 때만 필요하다 |
| 셰이더 수정이 덮임 | 낮음 | `mtoon_common.gdshaderinc`에 `SEATMATE_DESK` 부분을 더했다(거울에 다리가 비치지 않게). 애드온을 새로 받으면 다시 넣는다 |
| 텍스처가 압축되지 않음 | 낮음 | 재질에 붙은 그림만 123 MB다. 하린의 그림을 BC7로 바꾸면 4분의 1쯤으로 준다 |
| 하린 모델의 이용 조건 | 확인 필요 | 아래 참고 |

## 저작권

| 무엇 | 조건 | 팔아도 되는가 |
|---|---|---|
| Godot 4.8 | MIT | 된다. 저작권 표시를 넣는다 |
| godot-vrm, Godot-MToon-Shader | MIT(폴더의 `LICENSE`를 읽었다) | 된다. 저작권 표시를 넣는다 |
| Pretendard, Gowun Dodum | SIL OFL 1.1(파일을 읽었다) | 된다. 글꼴만 따로 팔 수 없고, 고친 Pretendard는 이름을 바꿔야 한다 |
| `furniture.glb`, `motions.json` | CC0라고 웹 저장소의 `docs/plan.md`에 적혀 있다. 원본 페이지는 다시 읽지 않았다 | 된다고 보지만 공개 전에 확인한다 |
| `character.vrm`(AvatarSample_A) | 파일 안의 정보는 상업 이용 허용, 라이선스 이름은 '기타'다. [공식 조건 페이지](https://vroid.pixiv.help/hc/en-us/articles/4402394424089)는 접근이 막혀 이번에 읽지 못했다. 웹 저장소에는 파일을 유료로 다시 나눠 주면 안 된다고 적혀 있다 | **유료로 내기 전에 반드시 확인한다.** 파일을 꺼낼 수 있는 꼴로 팔면 걸릴 수 있다. VRoid Studio로 직접 만든 모델로 바꾸면 이 문제가 없어진다 |

## 돌려 보기

```bash
tools/godot/godot.sh                                                 # 앱. 숫자 키로 구도를 바꾸고 태블릿을 누른다
tools/godot/godot.sh -e                                              # 편집기
tools/godot/godot.sh res://app/tests/run.tscn -- shots               # 구도마다 찍기. hour=22 theme=night
tools/godot/godot.sh res://app/tests/run.tscn -- act ui              # 몸짓과 표정, 태블릿 누르기와 한글
tools/godot/godot.sh res://app/tests/run.tscn -- mouth wav=소리.wav  # 입 모양
tools/godot/godot.sh res://app/tests/run.tscn -- bench               # 속도. quick size=3840x2160
tools/godot/godot.sh --headless --import                             # names.gd 전에 먼저. 전역 이름 목록을 새로 만든다
tools/godot/godot.sh --headless -s res://app/tests/names.gd          # 이름 규칙과 모든 스크립트가 읽히는지. 틀리면 1로 끝난다
```

`godot.sh`는 사용자 폴더를 `tools/godot/user`로 돌려 컴퓨터의 다른 곳에 아무것도 남기지 않는다. 그림은 `tools/godot/out`에 쌓이며 지워도 된다. `--headless`로는 그림이 나오지 않는다.

프로젝트는 `godot/project.godot` 하나다. 본 앱은 `res://app/`, 모듈은 `res://modules/<이름>/`, 에셋은 `res://assets/<묶음>/`이라서 복사하거나 잇지 않고 서로를 부른다. 폴더마다의 쓰임은 [README](../README.md#폴더)에 있다.

전역 이름(`class_name`)은 쓰지 않는다. 예전에는 본 앱이 `Mouth`, `Spring`, `Stage`, `Look`, `Face` 등 20개를 전역으로 써서 모듈의 같은 이름 상수와 부딪혔다. 본 앱과 모듈을 한 프로젝트에 넣으면 스크립트 284개 중 8개(cast `person.gd`, character `body_modifier.gd`, `character_rig.gd`, `tools/baker.gd`, `tools/shoot.gd`, market `market.gd`, `tests/run.gd`, `tools/shoot_thumbs.gd`)가 읽히지 않았다. 지금은 부품을 `preload` 상수로 불러 0개다. 규칙은 [MODULE-CONTRACT.md의 '이름'](MODULE-CONTRACT.md#이름)에 있고 `tests/names.gd`가 확인한다. 하나 더 읽히지 않던 seasons `core/stage.gd`는 상수 `Window`가 Godot의 `Window`와 같아서였고, 모듈 혼자서도 읽히지 않아 따로 고쳤다(r4-seasons-window, 합침).

### 한글 입력기 확인하기

컴퓨터 앞에서 `tools/godot/ime-check.cmd`를 두 번 누르면 태블릿의 일지 칸이 60초 동안 열린다. 한글을 치면서 아래를 본다. 바뀐 값은 `tools/godot/out/ime-check.log`에 남는다.

- 조합 중인 글자가 바로 보이는가
- 앞 글자를 덮어쓰지 않고 이어지는가
- 조합 중에 스페이스, 엔터, 백스페이스, 방향키, 마침표를 눌러도 글자나 키가 사라지지 않는가
- 한자 키를 눌렀을 때 고르는 창이 글자 옆에 뜨는가

## 시험하지 못한 것

- 실제 한글 입력기로 조합하기. 다른 프로세스에서 확정된 글자를 창으로 보내는 것(입력기가 글자를 확정할 때와 같은 길)까지만 확인했다. 이 세션에는 윈도우 입력기 기능이 아예 없었다.
- D3D12의 속도와 창 출력.
- 실제 모니터에서의 끊김, 화면 배율(125%, 150%), HDR.
- 몇 시간 켜 두었을 때의 메모리.
- 스피커로 나는 소리와 입이 맞는 정도. 입을 움직이는 값만 재었다.
- 내보낸 실행 파일.

## 내려받은 것

| 파일 | 주소 | SHA256 |
|---|---|---|
| Godot 4.8 (win64) | https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_win64.exe.zip | `a7e86c1dcbf8a1846f5f26c3d35a2bdd222459b5fc74c52f13f4422941e38001`(공식 SHA512와 대조함) |
| godot-vrm | https://github.com/V-Sekai/godot-vrm/archive/e15199f980.zip | `5cb7978e3ae79e0de647bdc2e0e593ad7d79924c336fc421984ceedb290a42d7` |
| Pretendard 1.3.9 | https://github.com/orioncactus/pretendard (v1.3.9) | `3090ccde0442bb347aa7685d9ba8b17436a60682df6e8f92a9a670de14056e22` |
| Gowun Dodum | https://github.com/google/fonts (main, `ofl/gowundodum`. 커밋은 기록하지 못함) | `a6e457933227483a11758fd0947bc74422a106d46f0bf057fdaa5af94a30067d` |

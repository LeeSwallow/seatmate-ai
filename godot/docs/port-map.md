# 웹에서 Godot으로 옮기는 지도

웹 앱(Study-Companion)의 부품이 Godot에서 무엇이 되는지, 그대로 옮길 수 있는 것과 새로 만들어야 하는 것이 무엇인지 적었다. 2026-12-22에 `game/`에 작은 시험판을 만들어 돌려 보고 쓴 것이다. 숫자는 따로 적지 않으면 이 컴퓨터(RTX 5070 Ti, Ryzen 5 9600X)에서 잰 값이다.

## 결론

- **Godot 4.8로 옮길 수 있다.** 하린의 앉은 자세, 몸짓, 표정, 시선, 말하는 입, 만화풍 재질, 외곽선, 배경 흐림, 책상 반사가 웹과 거의 같게 나온다.
- **화면은 여유가 많다.** 1920×1080에서 GPU가 한 장에 약 1 ms를 쓴다. 60장으로 묶어 두면 GPU의 10% 안팎이고, VRAM은 약 0.9 GB다. 나머지를 LLM과 음성에 줄 수 있다.
- **기울어진 태블릿 화면은 된다.** 28도 누운 화면 위에서 누르기, 표시하기, 한글 입력을 확인했다.
- **가장 큰 일은 3D가 아니라 화면 UI다.** 웹의 HTML과 CSS는 하나도 옮길 수 없어 모두 다시 만들어야 한다.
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

1. **UI 전부.** 대시보드, 할 일, 캘린더, 일지, 기록, 음악, 설정, 지난 대화, 대화창, 위쪽 표시.
2. **방의 물건.** 웹은 코드로 만든 물건이라 파일이 없다. 급하면 three.js의 `GLTFExporter`로 뽑아 임시로 놓을 수 있지만, 노멀맵도 LOD도 없으니 Blender로 새로 만드는 편이 낫다.
3. **음성 인식.** 웹은 브라우저의 기능을 썼다.
4. **입자 효과, 음악 줄이기, 저장, 설정.**
5. **설치 파일.** 내보내기 템플릿(1.35 GB)은 아직 받지 않았다. 실행 파일이 LLM과 음성 서버를 켜고 끄는 일도 맡아야 한다.

## 웹보다 나빠지는 것

- **UI를 만들고 고치는 속도.** CSS, 브라우저 개발자 도구, 끌어 놓기, 접근성 트리가 없다. 글자 그림자나 유리처럼 흐린 판 같은 것은 셰이더로 만들어야 한다. 화면 낭독기는 4.5부터 되지만 웹만큼 다듬어져 있지 않다.
- **글자.** 태블릿 화면이 멀거나 비스듬하면 글자가 부서진다. `SubViewport` 그림에 밉맵이 없기 때문이다. `shaders/screen.gdshader`로 16번 나눠 읽어 줄였지만, 브라우저의 글자만큼 또렷하지는 않다. 긴 글을 읽고 쓸 때는 태블릿에 다가간 구도나 평면 창을 쓴다.
- **한글 입력기.** 3D 화면 위의 입력 칸은 입력기 창의 자리가 어긋난다([이슈 103555](https://github.com/godotengine/godot/issues/103555), 아직 열려 있음). 시험판은 `TabletScreen._place_ime()`에서 자리를 직접 알려 준다. 실제 입력기로는 확인하지 못했다.
- **주소만 열면 되는 편리함.** 설치가 필요하고, 휴대폰이나 다른 컴퓨터에서 열 수 없다. 이 기능을 쓰고 있었다면 웹을 남겨 두어야 한다.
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
tools/godot/godot.sh                                              # 앱. 숫자 키로 구도를 바꾸고 태블릿을 누른다
tools/godot/godot.sh -e                                           # 편집기
tools/godot/godot.sh res://tests/run.tscn -- shots                # 구도마다 찍기. hour=22 theme=night
tools/godot/godot.sh res://tests/run.tscn -- act ui               # 몸짓과 표정, 태블릿 누르기와 한글
tools/godot/godot.sh res://tests/run.tscn -- mouth wav=소리.wav   # 입 모양
tools/godot/godot.sh res://tests/run.tscn -- bench                # 속도. quick size=3840x2160
tools/godot/godot.sh --headless --import                          # names.gd 전에 먼저. 전역 이름 목록을 새로 만든다
tools/godot/godot.sh --headless -s res://tests/names.gd           # 이름 규칙과 모든 스크립트가 읽히는지. 틀리면 1로 끝난다
```

`godot.sh`는 사용자 폴더를 `tools/godot/user`로 돌려 컴퓨터의 다른 곳에 아무것도 남기지 않는다. 그림은 `tools/godot/out`에 쌓이며 지워도 된다. `--headless`로는 그림이 나오지 않는다.

`modules/`와 `assets/`는 프로젝트 폴더 밖에 있다. 합칠 때 `game/` 안으로 들이는 방법(복사하는 스크립트나 폴더 연결)을 정해야 한다.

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

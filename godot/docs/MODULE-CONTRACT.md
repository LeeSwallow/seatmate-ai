# 모듈 규약

여러 사람이 동시에 만들어도 합쳐지도록 정한 최소한의 약속이다. 바꿔야 하면 이 파일을 고치지 말고 자기 보고에 이유를 적는다.

## 폴더

| 위치 | 내용 | 주인 |
|---|---|---|
| `project.godot`, `app/`, `addons/` | 하나뿐인 Godot 프로젝트의 설정, 본 앱, 애드온 | Godot 기반 작업 |
| `modules/<이름>/` | 기능 모듈 하나. 다른 모듈의 파일을 고치지 않는다 | 그 모듈 작업 |
| `assets/<묶음>/` | Blender에서 뽑은 GLB와 그림 | 그 에셋 작업 |
| `tools/blender/<묶음>/` | 에셋을 다시 만드는 Python 스크립트 | 그 에셋 작업 |
| `ai/` | LLM, 음성, 파인튜닝 | AI 작업 |
| `docs/` | 문서. 자기 문서만 쓴다 | 각자 |

`godot/` 폴더가 하나뿐인 프로젝트라서 `modules/`는 `res://modules/`, `assets/`는 `res://assets/`, 본 앱은 `res://app/`이다. 모듈이나 에셋 안에 `project.godot`을 새로 만들지 않는다. `ai/`, `tools/`, `docs/`는 `.gdignore`로 빠지므로 앱이 읽을 자료를 두지 않는다. 모듈 안에서는 상대 경로나 `module.json`의 경로만 쓴다.

## 모듈의 모양

- `module.json`: `id`, `version`, `entry`(스크립트), `depends`, `emits`, `listens`, `data_version`
- 진입 스크립트는 `Node`를 잇고 아래 함수를 가진다.
  - `setup(ctx: Dictionary) -> void`: `ctx.bus`(신호 통로), `ctx.store`(저장), `ctx.clock`(시각. 시험할 때 바꿀 수 있다), `ctx.settings`
  - `teardown() -> void`: 불러온 것을 모두 놓는다
- 모듈은 서로를 직접 부르지 않는다. `ctx.bus.publish(name: StringName, data: Dictionary)`와 `ctx.bus.subscribe(name, callable)`만 쓴다.
- 저장은 `ctx.store.read(id)`와 `ctx.store.write(id, data)`만 쓴다. `data.version`을 넣고, 예전 판을 읽는 함수를 둔다. 모르는 값은 버리지 않는다.
- 각 모듈은 `ctx`의 가짜 구현(`tests/fake_ctx.gd`)과 단독 시연 장면(`demo.tscn`)을 가진다.

## 불러오기

- 무거운 것(동작, 표정, 그림, 미니게임)은 목록 파일만 먼저 읽고, 쓸 때 `ResourceLoader.load_threaded_request`로 부른다.
- 쓰지 않는 것은 놓는다. 묶음마다 동시에 들고 있을 수 있는 수나 크기를 정한다.
- 불러오지 못해도 앱은 계속 돌아야 하며, 정해 둔 기본값으로 넘어간다.

## 통로로 오가는 소식

| 이름 | 내용 |
|---|---|
| `character.play` | `{ motion, priority, fade }` |
| `character.express` | `{ expression, weight, fade, hold }` |
| `character.look` | `{ target }` |
| `dialogue.say` | `{ text, emotion, motion }` |
| `event.started`, `event.finished` | `{ id, result }` |
| `calendar.day_opened` | `{ date }` |
| `minigame.start`, `minigame.finished` | `{ id, seed, difficulty }`, `{ id, score, outcome }` |
| `task.created`, `task.changed`, `task.completed` | `{ id, ... }` |
| `focus.started`, `focus.finished` | `{ minutes, task_id }` |
| `note.saved` | `{ id, title }` |

새 소식은 `모듈.사건` 꼴로 짓고 `module.json`에 적는다.

## 코드와 시험

- Godot 4.x 최신 안정판, Forward+, 자료형을 적은 GDScript. 주석과 화면 글은 쉬운 한국어로 쓴다.
- 시험은 `godot --headless --path godot -s res://modules/<이름>/tests/run.gd`로 돌고, 실패하면 0이 아닌 값으로 끝난다.
- 화면이 있는 것은 1920×1080, 1280×720에서 찍어 직접 본다.

## 이름

본 앱, 모듈, 에셋의 스크립트는 결국 한 프로젝트에 들어간다. 전역 이름(`class_name`)은 프로젝트 전체에 하나뿐이라서 한 곳이 쓰면 다른 곳의 같은 이름과 부딪힌다. 예전에 본 앱이 `Mouth`, `Spring`, `Stage`, `Look`, `Face` 같은 전역 이름 20개를 써서, 같은 이름의 상수를 둔 모듈 스크립트 8개가 한 프로젝트에서 읽히지 않았다.

- `class_name`을 쓰지 않는다. 다른 스크립트는 `const Spring := preload("../core/spring.gd")`처럼 상대 경로의 상수로 부른다. 상수는 그 파일 안에서만 통하므로 다른 파일과 이름이 같아도 된다.
- 전역 이름이 꼭 있어야 하면(편집기의 노드 목록에 보여야 할 때 등) `SeatMate`로 시작하는 이름을 짓고, 아래 표와 `app/tests/names.gd`의 `ALLOW`에 함께 적는다.
- `const`, 안쪽 `class`, `enum`의 이름을 Godot의 기본 클래스(`Window`, `Timer`, `Theme` 등)나 애드온의 전역 이름(`VRMTopLevel` 등)과 같게 짓지 않는다. 기본 클래스와 같으면 Godot 4.8은 그 스크립트를 읽지 못하고, 전역 이름과 같으면 자료형이 엉뚱한 스크립트를 가리켜 읽히지 않는다.
- 남이 만든 애드온(`addons/`)은 고치지 않으므로 이름 규칙에서 뺀다.
- 확인: 먼저 `godot --headless --path godot --import`, 그다음 `godot --headless --path godot -s res://app/tests/names.gd`. Godot은 전역 이름 목록을 가져올 때만 새로 만든다. 가져오지 않았거나 스크립트를 바꾼 뒤 다시 가져오지 않으면 옛 목록을 읽어 틀리지 않은 것까지 틀렸다고 센다. 프로젝트의 모든 스크립트를 읽혀 보고, 규칙을 어긴 것이 있으면 1로 끝난다. 본 앱, 모듈, 에셋, 애드온을 모두 본다.

| 허용한 전역 이름 | 자리 | 이유 |
|---|---|---|
| 없음 | | |

규칙보다 먼저 있던 것: `assets/desk/desk_set.gd`의 `DeskSet`, `tablet_rig.gd`의 `TabletRig`. 지금은 아무것과도 겹치지 않아 `names.gd`가 알리기만 한다. 책상 묶음을 본 앱에 들일 때 preload 상수로 바꾸고 `PENDING`에서 지운다.

## 그래픽

- 단위는 미터, 원점은 물건이 놓이는 바닥, 앞은 +Z(glTF 기준).
- 그림은 나눠서 낸다: `<이름>_albedo`(sRGB), `<이름>_normal`(OpenGL, +Y), `<이름>_orm`(R=AO, G=거칠기, B=금속).
- GPU 하나를 LLM, 음성과 나눠 쓴다. 게임 전체가 쓰는 VRAM은 2.5GB 안쪽을 목표로 한다.
- 이름은 `이름_LOD0`, `이름_LOD1`처럼 짓는다. 되풀이되는 물건은 모델 하나를 여러 번 놓는다.

### 예산

숫자는 `tools/blender/kit/budget.json`에 있고, `tools/blender/kit/check_budget.py`가 `assets/` 아래 `models` 폴더의 GLB와 `assets/`의 그림을 모두 읽어 확인한다. 이 표와 파일이 다르면 파일이 맞다.

| 무엇 | 한도 |
|---|---|
| 손에 드는 소품(가장 긴 변 0.35m까지)의 LOD0 | 세모 1,500개 |
| 가구와 더 큰 물건의 LOD0 | 세모 2,500개 |
| 창밖 배경의 LOD0(파일 하나) | 세모 6,000개. 늘 멀리 있어 LOD1은 없어도 된다 |
| LOD1 | LOD0이 500개를 넘으면 있어야 하고, LOD0의 45%까지 |
| 그림 한 장 | 2048×2048의 넓이까지. PNG나 JPEG로 GLB 밖에 두고, 재질 하나는 albedo, normal, orm 한 벌만 쓴다 |
| 방에 놓인 것의 합계(LOD0) | 방과 가구 60,000개, 책상 위 14,000개, 계절 장식 35,000개, 창밖 90,000개 |
| 한 장소의 그림이 쓰는 VRAM | 200MB. 함께 커밋한 `.import`의 설정대로 가져온 크기이고, 책상과 계절 장식까지 더한 값이다 |
| 게임 전체의 VRAM | 2.5GB |

- GLB 하나를 물건 하나로 센다. 이름에 `_LOD`가 없는 노드(화면, 전구)는 멀리서도 그리므로 LOD0과 LOD1에 모두 센다. LOD2부터는 두지 않는다. 합계는 배치표에 놓인 수만큼 곱한 것이다.
- **그림마다 `.import`를 함께 커밋한다.** 그림의 VRAM은 이 파일의 설정으로 셈한다. 없으면 받는 사람의 Godot이 기본값(압축 없음, 밉맵 없음)으로 가져와 VRAM을 세 배로 쓴다. 검사도 그 크기로 세고, 빠진 그림의 이름을 넘은 것으로 알린다. 설정은 `tools/blender/kit/README.md`의 'Godot으로 가져오는 설정'대로 맞춘다(색과 ORM은 BC7, 노말맵은 BC5, 밉맵).
- 지금 세미나실의 그림 50장은 169.0MB다. 같은 그림을 Godot 4.8에 띄워 GPU에서 재면 171.2MB다. 강의실 그림 27장의 `.import`가 없고 크리스마스 그림 3장이 압축되지 않던 때는 352.6MB였고, GPU에서 재면 354.4MB였다.
- 확인: `python -I godot/tools/blender/kit/check_budget.py`. 넘은 것이 있으면 1로 끝난다. `--all`은 모델마다 적고, `--self-test`는 스크립트를 시험한다. `git config core.hooksPath .githooks`를 해 두면 에셋을 바꾸는 커밋마다 저절로 돌고, `.import`를 빠뜨린 그림도 막는다.
- 한도를 넘겨야 하는 까닭이 있으면 `budget.json`의 `exceptions`에 물건, 지금 값, 까닭(`why`)을 적는다. 고쳐야 할 것이면 `fix`에 얼마까지 줄일지도 적는다. 적어 둔 값보다 나빠지면 걸린다. 한도 자체를 올려 맞추지 않는다. `--strict`는 `fix`가 남은 것까지 넘은 것으로 센다.
- 새 장소는 `places`에 더한다. 적지 않으면 물건 하나하나만 보고 합계는 세지 않으며, 그렇다고 알린다.
- 장소에 든 묶음과 `textures` 폴더에는 크기를 알 수 없는 형식(WebP, EXR, HDR, TGA, DDS, KTX, SVG 등)을 두지 못한다. 다른 자리에 두면 합계에 넣지 않은 그림으로 이름을 알린다.
- 합계에 세지 않는 것: 인물과 옷(VRM과 옷 GLB)의 세모와 그림, 장소에 적지 않은 묶음의 그림, `not_loaded`에 적은 그림. 세지 않은 파일은 이름을 적어 알리고, PNG와 JPEG는 VRAM도 적는다. 실행 중에 만드는 그림과 게임 전체의 VRAM은 앱을 켜야 알 수 있어 보지 않는다.

## 저작권

- 남의 게임, 캐릭터, 그림, 음악의 겉모습을 베끼지 않는다. 가져온 자료는 출처, 주소, 조건을 `CREDITS.md`에 적는다.

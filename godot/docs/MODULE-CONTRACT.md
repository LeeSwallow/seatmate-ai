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

## 저작권

- 남의 게임, 캐릭터, 그림, 음악의 겉모습을 베끼지 않는다. 가져온 자료는 출처, 주소, 조건을 `CREDITS.md`에 적는다.

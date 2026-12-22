# 모듈 규약

여러 사람이 동시에 만들어도 합쳐지도록 정한 최소한의 약속이다. 바꿔야 하면 이 파일을 고치지 말고 자기 보고에 이유를 적는다.

## 폴더

| 위치 | 내용 | 주인 |
|---|---|---|
| `game/` | 본 앱(Godot 프로젝트) | Godot 기반 작업 |
| `modules/<이름>/` | 기능 모듈 하나. 다른 모듈의 파일을 고치지 않는다 | 그 모듈 작업 |
| `assets/<묶음>/` | Blender에서 뽑은 GLB와 그림 | 그 에셋 작업 |
| `tools/blender/<묶음>/` | 에셋을 다시 만드는 Python 스크립트 | 그 에셋 작업 |
| `ai/` | LLM, 음성, 파인튜닝 | AI 작업 |
| `docs/` | 문서. 자기 문서만 쓴다 | 각자 |

본 앱에서는 `modules/`가 `res://modules/`로, `assets/`가 `res://assets/`로 들어간다. 모듈 안에서는 상대 경로나 `module.json`의 경로만 쓴다.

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
- 시험은 `godot --headless --path <시험 프로젝트> -s res://tests/run.gd`로 돌고, 실패하면 0이 아닌 값으로 끝난다.
- 화면이 있는 것은 1920×1080, 1280×720에서 찍어 직접 본다.

## 그래픽

- 단위는 미터, 원점은 물건이 놓이는 바닥, 앞은 +Z(glTF 기준).
- 그림은 나눠서 낸다: `<이름>_albedo`(sRGB), `<이름>_normal`(OpenGL, +Y), `<이름>_orm`(R=AO, G=거칠기, B=금속).
- GPU 하나를 LLM, 음성과 나눠 쓴다. 게임 전체가 쓰는 VRAM은 2.5GB 안쪽을 목표로 한다.
- 이름은 `이름_LOD0`, `이름_LOD1`처럼 짓는다. 되풀이되는 물건은 모델 하나를 여러 번 놓는다.

## 저작권

- 남의 게임, 캐릭터, 그림, 음악의 겉모습을 베끼지 않는다. 가져온 자료는 출처, 주소, 조건을 `CREDITS.md`에 적는다.

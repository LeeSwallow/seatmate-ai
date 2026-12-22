# SeatMate (Godot)

웹 버전을 Godot 4.8로 다시 만드는 판매용 버전이다. 무엇을 정했는지는 [docs/DECISIONS.md](docs/DECISIONS.md), 판매 수준인지는 [docs/SHIP-GATE.md](docs/SHIP-GATE.md)로 심사한다.

## 폴더

이 폴더(`godot/`)가 하나뿐인 Godot 프로젝트다. 본 앱, 모듈, 에셋이 모두 `res://` 아래에 있어서 복사하거나 잇지 않고 서로를 부른다.

| 자리 | `res://`에서 | 내용 |
| --- | --- | --- |
| `project.godot` | `res://project.godot` | 프로젝트 설정 |
| `app/` | `res://app/` | 본 앱. 켜면 뜨는 장면은 `app/main.tscn` |
| `modules/<이름>/` | `res://modules/<이름>/` | 기능 모듈. 규칙은 [docs/MODULE-CONTRACT.md](docs/MODULE-CONTRACT.md) |
| `assets/<묶음>/` | `res://assets/<묶음>/` | 캐릭터, 글꼴, Blender에서 뽑은 GLB와 그림 |
| `addons/` | `res://addons/` | 남이 만든 애드온(godot-vrm, MToon) |
| `tools/` | 읽지 않음 | 에셋을 다시 만드는 스크립트(`tools/blender/`), 웹 자료를 옮기는 도구(`tools/godot/`) |
| `ai/` | 읽지 않음 | 로컬 LLM, 말투, 파인튜닝 |
| `docs/` | 읽지 않음 | 설계, 조사, 웹 기능 대조표([port-map](docs/port-map.md)) |

`ai/`, `tools/`, `docs/`에는 `.gdignore`가 있어서 Godot이 훑지 않는다. 6GB가 넘는 모델과 파이썬 환경이 여기에 있으므로 지우지 않는다. 앱이 읽어야 하는 자료는 이 세 폴더에 두지 않는다.

`modules/*/dev/`는 프로젝트를 합치기 전에 모듈을 혼자 돌리던 작은 프로젝트다. 본 앱은 읽지 않으며 곧 없앤다(r4-remove-dev-copies). 새로 만들지 않는다.

## 켜기

한 줄로 켜려면 저장소 맨 위에서 `pwsh godot/run.ps1`을 친다. 처음이면 가져오기도 스스로 한다. 모듈 시연은 `pwsh godot/run.ps1 market`, 켜지는지만 보려면 `-Check`를 붙인다.

손으로 할 때는, 저장소를 새로 받았거나 에셋이 바뀌었으면 가져오기를 먼저 한다. 저장소 맨 위에서:

```sh
godot --headless --path godot --import               # 처음에는 몇 분 걸린다
godot --path godot                                   # 본 앱
godot --path godot res://modules/market/demo.tscn    # 모듈 하나만. demo.tscn이 있는 모듈
godot -e --path godot                                # 편집기
```

처음 가져올 때 글꼴을 읽을 수 없다는 `ERROR` 네 줄이 한 번 나온다. 글꼴을 가져오기 전에 테마가 먼저 찾아서 그렇고, 다시 가져오면 나오지 않는다.

## 저장소에 없는 것

크거나 받아 오는 것은 올리지 않는다(`.gitignore`). 다시 받는 스크립트는 설치 작업(`install`)에서 만든다.

| 무엇 | 자리 |
| --- | --- |
| Gemma 4 12B QAT GGUF(6.4GB) | `ai/llm/models/` |
| llama.cpp b13598 CUDA 13.5 | `ai/llm/bin/` |
| 파인튜닝 파이썬 환경과 캐시 | `ai/finetune/.venv`, `.cache`, `.python` |
| Godot 4.8 실행 파일 | `tools/godot/4.8-stable/` 또는 PATH의 `godot` |
| 각 모듈 `dev/`의 시연용 복사본과 화면 | 모듈의 `dev/.gitignore`가 말한다 |
| 시험과 도구가 남기는 화면과 파일 | `shots/`, `out/`, `.out/`, `export/`, `tools/godot/out/` |

## 시험

모듈마다 `tests/run.gd`가 있다. 실패하면 0이 아닌 값으로 끝난다.

```sh
godot --headless --path godot -s res://modules/<이름>/tests/run.gd
godot --headless --path godot -s res://app/tests/names.gd    # 이름 규칙과 모든 스크립트가 읽히는지
```

모든 작업 폴더가 같은 사용자 폴더(`app_userdata/SeatMate`)를 쓴다. 시험을 여럿 함께 돌릴 때는 저마다 `APPDATA`를 다른 빈 폴더로 준다. 그러지 않으면 서로의 저장 파일을 덮어써 틀린다(r4-test-all이 대신 해 줄 때까지).

`app/tests/run.gd`는 시험이 아니라 화면을 찍고 재는 도구다. `godot --path godot res://app/tests/run.tscn -- shots`처럼 켜고, 그림은 `tools/godot/out`에 남는다.

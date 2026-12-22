# SeatMate (Godot)

웹 버전을 Godot 4.8로 다시 만드는 판매용 버전이다. 무엇을 정했는지는 [docs/DECISIONS.md](docs/DECISIONS.md), 판매 수준인지는 [docs/SHIP-GATE.md](docs/SHIP-GATE.md)로 심사한다.

## 폴더

| 자리 | 내용 |
| --- | --- |
| `game/` | 본 앱(Godot 프로젝트) |
| `modules/<이름>/` | 기능 모듈. 규칙은 [docs/MODULE-CONTRACT.md](docs/MODULE-CONTRACT.md) |
| `assets/<묶음>/` | Blender에서 뽑은 GLB와 그림 |
| `tools/blender/` | 에셋을 다시 만드는 스크립트 |
| `ai/` | 로컬 LLM, 말투, 파인튜닝 |
| `docs/` | 설계, 조사, 웹 기능 대조표([port-map](docs/port-map.md)) |

## 저장소에 없는 것

크거나 받아 오는 것은 올리지 않는다(`.gitignore`). 다시 받는 스크립트는 설치 작업(`install`)에서 만든다.

| 무엇 | 자리 |
| --- | --- |
| Gemma 4 12B QAT GGUF(6.4GB) | `ai/llm/models/` |
| llama.cpp b13598 CUDA 13.5 | `ai/llm/bin/` |
| 파인튜닝 파이썬 환경과 캐시 | `ai/finetune/.venv`, `.cache`, `.python` |
| Godot 4.8 실행 파일 | `tools/godot/4.8-stable/` 또는 PATH의 `godot` |
| 각 모듈 `dev/`의 시연용 복사본과 화면 | 모듈의 `dev/.gitignore`가 말한다 |

## 시험

모듈마다 `tests/run.gd`가 있다. 실패하면 0이 아닌 값으로 끝난다.

```sh
godot --headless --path <시험 프로젝트> -s res://tests/run.gd
```

`game/tests/run.gd`는 시험이 아니라 화면을 찍고 재는 도구다(`run.tscn`으로 켠다).

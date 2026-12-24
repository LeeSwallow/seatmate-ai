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

저장소 맨 위에서 친다. Windows, macOS, Linux에서 같고, Node 22.18 이상이 있어야 한다. 처음이면 가져오기도 스스로 한다.

```sh
node scripts/godot.ts setup          # Godot 4.8이 없을 때만. tools/godot/에 받고 해시를 확인한다
node scripts/godot.ts run            # 본 앱
node scripts/godot.ts run market     # 모듈 시연
node scripts/godot.ts check          # 켜지는지만 보고 스스로 끈다
```

macOS와 Linux에서는 `godot/run.sh`, Windows에서는 `pwsh godot/run.ps1`도 된다. OS마다 다른 것은 [platform](docs/modules/platform.md) 모듈에 모여 있다.

손으로 할 때는, 저장소를 새로 받았거나 에셋이 바뀌었으면 가져오기를 먼저 한다. 저장소 맨 위에서:

```sh
godot --headless --path godot --import               # 처음에는 몇 분 걸린다
godot --path godot                                   # 본 앱
godot --path godot res://modules/market/demo.tscn    # 모듈 하나만. demo.tscn이 있는 모듈
godot -e --path godot                                # 편집기
```

처음 가져올 때 글꼴을 읽을 수 없다는 `ERROR` 네 줄이 한 번 나온다. 글꼴을 가져오기 전에 테마가 먼저 찾아서 그렇고, 다시 가져오면 나오지 않는다.

## 설치 파일

```sh
node scripts/godot.ts setup --templates            # 한 번만. 내보내기 틀 1.3GB
node scripts/godot.ts export                       # 셋 다. mac, windows, android 가운데 골라도 된다
```

결과는 `godot/export/`에 놓이고 저장소에는 올라가지 않는다.

| 무엇 | 파일 | 만드는 데 필요한 것 | 받은 사람이 겪는 것 |
| --- | --- | --- | --- |
| macOS 11 이상(Apple 칩, Intel) | `SeatMate-<판>-mac.dmg` | macOS | Apple 인증을 받지 않아 처음에 막힌다. 시스템 설정 → 개인정보 보호 및 보안에서 '그래도 열기' |
| Windows 10 이상(64비트) | `SeatMate-<판>-windows-setup.exe`, `.zip` | `makensis`(macOS: `brew install makensis`, Windows: `winget install NSIS.NSIS`) | 서명이 없어 SmartScreen이 알린다. '추가 정보 → 실행' |
| Android(64비트 ARM, Vulkan) | `SeatMate-<판>-android.apk` | JDK 17 이상, Android SDK의 `build-tools;36.1.0`과 `platforms;android-36` | 시험용 열쇠로 서명했다. '출처를 알 수 없는 앱'을 허락해야 깔린다 |

- 판은 `export_presets.cfg`의 세 곳과 `project.godot`의 `config/version`을 함께 올린다. 세 곳이 다르면 만들지 않는다.
- Windows 설치 파일은 관리자 권한 없이 지금 사용자에게만 깔고, 지울 때 저장한 기록은 남긴다.
- 스토어용 Android 서명은 `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER`, `_PASSWORD`로 준다. 열쇠는 저장소에 두지 않는다.
- 앱 이름표 `app.seatmate.companion`과 아이콘은 임시다. 스토어에 올린 뒤에는 이름표를 바꿀 수 없으니 그 전에 정한다.

## 저장소에 없는 것

크거나 받아 오는 것은 올리지 않는다(`.gitignore`). 다시 받는 스크립트는 설치 작업(`install`)에서 만든다.

| 무엇 | 자리 |
| --- | --- |
| Gemma 4 12B QAT GGUF(6.4GB) | `ai/llm/models/` |
| llama.cpp b13598. 받아 둔 것은 CUDA 13.5판이지만 Vulkan, Metal, CPU판도 된다 | `ai/llm/bin/` |
| 파인튜닝 파이썬 환경과 캐시 | `ai/finetune/.venv`, `.cache`, `.python` |
| Godot 4.8 실행 파일 | `tools/godot/4.8-stable/` 또는 PATH의 `godot` |
| 각 모듈 `dev/`의 시연용 복사본과 화면 | 모듈의 `dev/.gitignore`가 말한다 |
| 시험과 도구가 남기는 화면과 파일 | `shots/`, `out/`, `.out/`, `export/`, `tools/godot/out/` |

## 시험

```sh
node scripts/godot.ts test                  # 모두. 저마다 빈 사용자 폴더에서 함께 돈다. 1분쯤 걸린다
node scripts/godot.ts test host chat voice  # 골라서. host는 본 앱과 모듈의 연결, names는 이름 규칙
```

모듈마다 `tests/run.gd`가 있다. 실패하면 0이 아닌 값으로 끝난다. 하나를 손으로 돌리려면:

```sh
godot --headless --path godot -s res://modules/<이름>/tests/run.gd
godot --headless --path godot -s res://app/tests/names.gd    # 이름 규칙과 모든 스크립트가 읽히는지
```

모든 작업 폴더가 같은 사용자 폴더(`app_userdata/SeatMate`)를 쓴다. 시험을 여럿 함께 돌릴 때는 저마다 `APPDATA`를 다른 빈 폴더로 준다. 그러지 않으면 서로의 저장 파일을 덮어써 틀린다. `node scripts/godot.ts test`는 이것을 대신 해 준다.

`app/tests/run.gd`는 시험이 아니라 화면을 찍고 재는 도구다. `godot --path godot res://app/tests/run.tscn -- shots`처럼 켜고, 그림은 `tools/godot/out`에 남는다.

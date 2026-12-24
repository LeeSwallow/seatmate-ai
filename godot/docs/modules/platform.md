# 기기마다 다른 것 (platform)

Windows, macOS, Linux, Android에서 다르게 해야 하는 일을 `modules/platform` 한곳에 모았다. 다른 모듈은 OS 이름을 묻지 않고 **할 수 있는지**를 묻는다.

```gdscript
const Platform := preload("../platform/platform.gd")

if Platform.here().can(Platform.SERVERS):   # 다른 프로그램을 켜고 끌 수 있는지. Android는 못 한다
	...
Platform.here().command_held(event)          # Windows는 Ctrl, macOS는 ⌘
```

`module.json`의 `depends`에 `"platform"`을 적는다.

## 짜임

| 자리 | 하는 일 |
| --- | --- |
| `platform.gd` | `here()`가 `OS.get_name()`을 한 번 보고 알맞은 어댑터를 고른다. 시험은 `pretend(Platform.pick("Android"))`로 다른 기기인 척한다 |
| `core/adapter.gd` | 물을 수 있는 것과 기본 대답. 모르는 OS도 이것으로 켜진다 |
| `adapters/*.gd` | OS마다 다른 대답만 적는다 |
| `core/gpu/` | 그래픽 카드의 메모리를 재는 법 |
| `core/secrets.gd` | API 키처럼 설정 파일에 두지 않는 것 |

| | Windows | macOS | Linux | Android |
| --- | --- | --- | --- | --- |
| 단축키 | Ctrl | ⌘ | Ctrl | Ctrl |
| 다른 프로그램(로컬 AI) 켜기 | 됨 | 됨 | 됨 | 안 됨 |
| 3D를 그리는 높이의 한도 | 없음 | 1440 | 없음 | 900 |
| 그래픽 '자동' | 높음 | 높음 | 높음 | 낮음 |
| 버튼 크기 | 그대로 | 그대로 | 그대로 | 화면 밀도에 맞춰 최대 1.7배 |

## 그래픽 카드는 NVIDIA라고 여기지 않는다

`gpu()`는 `{gpu_used_mb, gpu_total_mb, gpu_free_mb}`를 돌려주고, 잴 수 없으면 빈 사전이다. 빈 사전은 '카드가 없다'가 아니라 '모른다'이므로 막지 않고 그냥 지나간다.

- NVIDIA는 `nvidia-smi`로 잰다. 없으면 다음으로 넘어간다.
- Windows의 AMD, Intel 등은 Windows가 세는 GPU 메모리와 레지스트리의 전체 크기로 잰다.
- Linux의 AMD는 `/sys/class/drm`에서 읽는다.
- Apple 칩과 내장 그래픽은 메모리를 나눠 쓰므로 남은 RAM으로 본다.

로컬 AI도 마찬가지다. 앱은 주소로만 말을 걸기 때문에 llama.cpp의 CUDA, Vulkan, Metal, CPU 판이나 Ollama, LM Studio 가운데 무엇이든 된다.

## 더하는 법

새로 다르게 해야 할 것이 생기면 `core/adapter.gd`에 기본 대답이 있는 함수를 하나 더하고, 다른 OS의 어댑터에서만 덮어쓴다. 부르는 쪽에 `OS.get_name()`을 쓰지 않는다. `tests/run.gd`가 네 어댑터를 모두 돌려 본다.

## 확인한 것과 못 한 것

- macOS(M5, 27.2): 시험과 앱을 이 기기에서 돌렸다.
- Android 14 에뮬레이터: 설치, 터치, 자판, 뒤로 가기를 확인했다. **실제 휴대폰의 속도와 발열은 재지 않았다.**
- Windows: GPU를 재는 스크립트를 PowerShell 7에서 가짜 값으로 확인했다. **진짜 Windows에서는 돌리지 않았다.**
- Linux: 시험으로만 확인했다.

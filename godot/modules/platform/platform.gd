extends RefCounted
## OS마다 다른 일의 입구. 다른 모듈과 본 앱은 이 파일만 부르고 OS의 이름은 묻지 않는다.
##   const Platform := preload("res://modules/platform/platform.gd")
##   if Platform.here().can(Platform.SERVERS): ...
## 할 수 있는 일의 목록과 약속은 core/adapter.gd, 새 OS를 더하는 법은 docs/modules/platform.md에 있다.

const Adapter := preload("core/adapter.gd")
const Secrets := preload("core/secrets.gd")

const SERVERS := Adapter.SERVERS
const FOLDERS := Adapter.FOLDERS
const GPU_MEMORY := Adapter.GPU_MEMORY

const ADAPTERS := {
	"Windows": preload("adapters/windows.gd"),
	"macOS": preload("adapters/macos.gd"),
	"Linux": preload("adapters/linux.gd"),
	"Android": preload("adapters/android.gd"),
}

static var _here: Adapter


## 지금 켜진 OS의 어댑터. 한 번만 만든다
static func here() -> Adapter:
	if _here == null:
		_here = pick(OS.get_name())
	return _here


## 모르는 OS는 "할 수 없다"고 대답하는 기본 어댑터를 받는다. 앱은 그 기능 없이 돈다
static func pick(os: String) -> Adapter:
	return ADAPTERS[os].new() if ADAPTERS.has(os) else Adapter.new()


## 시험할 때만 쓴다. null을 주면 다시 진짜 OS를 본다
static func pretend(other: Adapter) -> void:
	_here = other

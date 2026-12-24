extends RefCounted
## 모든 OS가 지키는 약속. 기본값은 "그 기능이 없다"이고, 할 수 있는 OS만 덮어쓴다.
## 그래서 새 OS를 더하거나 어댑터가 없어도 앱은 멈추지 않는다.

## can()에 묻는 것
const SERVERS := &"servers" # 다른 프로그램(로컬 LLM)을 켜고 끈다
const FOLDERS := &"folders" # 파일 관리자로 폴더를 연다
const GPU_MEMORY := &"gpu_memory" # 그래픽 메모리가 얼마나 남았는지 안다


func id() -> StringName:
	return &"unknown"


func can(_what: StringName) -> bool:
	return false


## 손가락이 먼저인 기기인가. 글쇠 안내를 줄이고 누를 자리를 키운다
func touch_first() -> bool:
	return false


# ---------- 프로세스 ----------

## 그 번호로 도는 프로그램의 파일 이름. 모르면 ""
func program_of(_pid: int) -> String:
	return ""


## 자식까지 함께 끝낸다. wait이면 끝날 때까지 기다린다(앱이 꺼지는 중일 때)
func end_tree(_pid: int, _wait := false) -> void:
	pass


# ---------- 기계 ----------

## { gpu_used_mb, gpu_total_mb, gpu_free_mb, gpu_busy }. 제조사를 가리지 않는다(core/gpu/). 모르는 칸은 빼고, 하나도 모르면 {}
## 오래 걸릴 수 있어 다른 스레드에서 부른다
func gpu() -> Dictionary:
	return {}


## 쓸 수 있는 메모리(MB). 모르면 -1
func ram_free_mb() -> int:
	var free := int(OS.get_memory_info().get("available", -1))
	return free / 1048576 if free >= 0 else -1


# ---------- 글쇠 ----------

## 단축키의 기본 글쇠를 누르고 있나. Mac은 ⌘, 나머지는 Ctrl
func command_held(event: InputEventWithModifiers) -> bool:
	return event.ctrl_pressed


## 시험에서 단축키를 누른 것처럼 만든다. command_held와 짝이다
func hold_command(event: InputEventWithModifiers, on := true) -> void:
	event.ctrl_pressed = on


## "Ctrl+Z"처럼 적은 안내를 이 OS의 글쇠 이름으로 바꾼다
func key_text(text: String) -> String:
	return text


# ---------- 파일 ----------

## 파일 관리자에서 보여 준다. 열 수 없으면 false. 내보낸 앱의 res://는 진짜 폴더가 아니라서 열 수 없다
func reveal(path: String) -> bool:
	if not can(FOLDERS):
		return false
	var real := ProjectSettings.globalize_path(path)
	if DirAccess.dir_exists_absolute(real) and not real.begins_with("res://"):
		return OS.shell_open(real) == OK
	return FileAccess.file_exists(real) and OS.shell_show_in_file_manager(real) == OK


# ---------- 개인정보 ----------

## 계정이나 컴퓨터의 이름이 든 환경 변수. 기록에서 지울 때 쓴다
func private_variables() -> PackedStringArray:
	return ["HOME", "USER", "LOGNAME", "HOSTNAME"]


# ---------- 그림 ----------

## 화면 위의 버튼과 글자를 몇 배로 키울지. 기준 화면(1920x1080)의 60칸 버튼이 손가락 크기(48dp)가 되게 한다
##   dpi: 화면의 밀도, stretch: 기준 한 칸이 실제로 몇 화소인지
func ui_scale(dpi: float, stretch: float) -> float:
	return clampf(48.0 * dpi / 160.0 / (60.0 * maxf(stretch, 0.1)), 1.0, 1.7) if touch_first() else 1.0


## 그래픽을 '자동'으로 두었을 때의 세기: &"high" 또는 &"low". 무엇을 끄는지는 본 앱이 정한다
func quality() -> StringName:
	return &"high"


## '자동'일 때 3D를 이 높이(화소)까지만 그리고 화면에는 늘려서 보여 준다. 0이면 제한하지 않는다
func render_height() -> int:
	return 0

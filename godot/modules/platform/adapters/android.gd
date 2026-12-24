extends "../core/adapter.gd"
## 다른 프로그램을 켤 수 없다. 로컬 LLM은 같은 공유기의 컴퓨터에 켜 둔 것을 주소로 쓴다.


func id() -> StringName:
	return &"android"


## 자판을 붙인 태블릿이라도 화면을 누르는 일이 먼저다
func touch_first() -> bool:
	return true


## 휴대폰의 그래픽은 장면을 여러 번 그리는 효과를 버티지 못한다
func quality() -> StringName:
	return &"low"


func render_height() -> int:
	return 900
